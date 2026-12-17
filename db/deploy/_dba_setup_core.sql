-- ============================================================================
-- BOVASIG Local DB — Step 0: DBA Setup Core (Tablespace, Schema, Privileges)
-- ============================================================================
-- Expects DEFINEs: BOVASIG_USER, BOVASIG_PASS
-- Called by 00_dba_setup.sql (via config.sql) or deploy_local.ps1 / .sh.
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK ON
SET VERIFY OFF

PROMPT ========================================================================
PROMPT BOVASIG Local DBA Setup
PROMPT ========================================================================

DECLARE
    v_user        VARCHAR2(128) := UPPER('&BOVASIG_USER');
    v_pass        VARCHAR2(128) := '&BOVASIG_PASS';
    v_cnt         NUMBER;
    v_omf_dest    VARCHAR2(513);
    v_users_file  VARCHAR2(513);
    v_sep         VARCHAR2(1);
    v_dir         VARCHAR2(513);
    v_datafile    VARCHAR2(513);
BEGIN
    -- 1. Ensure GLOBAL_NAMES = FALSE so loopback DB link names do not have to match local global_name
    BEGIN
        EXECUTE IMMEDIATE 'ALTER SYSTEM SET GLOBAL_NAMES = FALSE SCOPE = BOTH';
        DBMS_OUTPUT.PUT_LINE('[OK] Set GLOBAL_NAMES = FALSE (SCOPE=BOTH)');
    EXCEPTION
        WHEN OTHERS THEN
            BEGIN
                EXECUTE IMMEDIATE 'ALTER SYSTEM SET GLOBAL_NAMES = FALSE SCOPE = MEMORY';
                DBMS_OUTPUT.PUT_LINE('[OK] Set GLOBAL_NAMES = FALSE (SCOPE=MEMORY)');
            EXCEPTION
                WHEN OTHERS THEN
                    DBMS_OUTPUT.PUT_LINE('[WARN] Could not alter GLOBAL_NAMES (' || SQLERRM || '). Ensure GLOBAL_NAMES=FALSE if DB links fail with ORA-02085.');
            END;
    END;

    -- 2. Create tablespace BOVASIG if it does not exist
    SELECT COUNT(*) INTO v_cnt FROM dba_tablespaces WHERE tablespace_name = 'BOVASIG';
    IF v_cnt = 0 THEN
        BEGIN
            SELECT value INTO v_omf_dest FROM v$parameter WHERE name = 'db_create_file_dest';
        EXCEPTION
            WHEN OTHERS THEN v_omf_dest := NULL;
        END;

        IF v_omf_dest IS NOT NULL THEN
            EXECUTE IMMEDIATE 'CREATE TABLESPACE BOVASIG DATAFILE SIZE 200M AUTOEXTEND ON NEXT 50M MAXSIZE UNLIMITED';
            DBMS_OUTPUT.PUT_LINE('[OK] Created tablespace BOVASIG (Oracle-Managed Files)');
        ELSE
            SELECT file_name INTO v_users_file
              FROM dba_data_files
             WHERE tablespace_name IN ('USERS', 'SYSTEM')
             ORDER BY CASE WHEN tablespace_name = 'USERS' THEN 1 ELSE 2 END
             FETCH FIRST 1 ROWS ONLY;

            IF INSTR(v_users_file, '\') > 0 THEN
                v_sep := '\';
            ELSE
                v_sep := '/';
            END IF;
            v_dir := SUBSTR(v_users_file, 1, INSTR(v_users_file, v_sep, -1));
            v_datafile := v_dir || 'bovasig01.dbf';

            EXECUTE IMMEDIATE 'CREATE TABLESPACE BOVASIG DATAFILE ''' || v_datafile ||
                              ''' SIZE 200M AUTOEXTEND ON NEXT 50M MAXSIZE UNLIMITED';
            DBMS_OUTPUT.PUT_LINE('[OK] Created tablespace BOVASIG at ' || v_datafile);
        END IF;
    ELSE
        DBMS_OUTPUT.PUT_LINE('[SKIP] Tablespace BOVASIG already exists.');
    END IF;

    -- 3. Create or update BOVASIG user
    SELECT COUNT(*) INTO v_cnt FROM dba_users WHERE username = v_user;
    IF v_cnt = 0 THEN
        EXECUTE IMMEDIATE 'CREATE USER "' || v_user || '" IDENTIFIED BY "' || v_pass || '"' ||
                          ' DEFAULT TABLESPACE BOVASIG TEMPORARY TABLESPACE TEMP' ||
                          ' QUOTA UNLIMITED ON BOVASIG';
        DBMS_OUTPUT.PUT_LINE('[OK] Created user ' || v_user);
    ELSE
        EXECUTE IMMEDIATE 'ALTER USER "' || v_user || '" DEFAULT TABLESPACE BOVASIG' ||
                          ' QUOTA UNLIMITED ON BOVASIG ACCOUNT UNLOCK';
        DBMS_OUTPUT.PUT_LINE('[SKIP] User ' || v_user || ' already exists (default tablespace & quota ensured).');
    END IF;

    -- 4. Grant required privileges
    EXECUTE IMMEDIATE 'GRANT CREATE SESSION, ALTER SESSION TO "' || v_user || '"';
    EXECUTE IMMEDIATE 'GRANT CREATE TABLE, CREATE VIEW, CREATE SEQUENCE TO "' || v_user || '"';
    EXECUTE IMMEDIATE 'GRANT CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE TO "' || v_user || '"';
    EXECUTE IMMEDIATE 'GRANT CREATE SYNONYM, CREATE MATERIALIZED VIEW TO "' || v_user || '"';
    EXECUTE IMMEDIATE 'GRANT CREATE DATABASE LINK, CREATE JOB TO "' || v_user || '"';
    EXECUTE IMMEDIATE 'GRANT UNLIMITED TABLESPACE TO "' || v_user || '"';
    DBMS_OUTPUT.PUT_LINE('[OK] Granted core DDL, Scheduler, and DB Link privileges to ' || v_user);

    -- Optional grants used by some PL/SQL units (safe if unavailable)
    FOR r IN (
        SELECT 'GRANT EXECUTE ON SYS.DBMS_LOCK TO "' || v_user || '"' AS stmt FROM dual
        UNION ALL
        SELECT 'GRANT EXECUTE ON SYS.DBMS_CRYPTO TO "' || v_user || '"' FROM dual
    ) LOOP
        BEGIN
            EXECUTE IMMEDIATE r.stmt;
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE('[INFO] Optional grant skipped: ' || r.stmt || ' (' || SQLERRM || ')');
        END;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('========================================================================');
    DBMS_OUTPUT.PUT_LINE('DBA setup complete. Next step: connect as ' || v_user || ' and run @deploy_all.sql');
    DBMS_OUTPUT.PUT_LINE('========================================================================');
END;
/
