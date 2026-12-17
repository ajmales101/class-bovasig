-- ============================================================================
-- BOVASIG Local DB — BOVSECURITY Object Grants Core (6 Referenced Tables)
-- ============================================================================
-- Expects DEFINEs: BOVSECURITY_SCHEMA (default 'BOVASIG'),
--                  BOVASIG_USER       (default 'BOVASIG')
-- Run as BOVSECURITY owner or as SYS AS SYSDBA / SYSTEM.
--
-- Breakdown of granted privileges (when source <> target):
--   - 1 Table  : SELECT, INSERT, UPDATE (H_UTILIZATORI)
--   - 1 Table  : SELECT, UPDATE         (BV_SYSTEM_PARAMETERS)
--   - 4 Tables : SELECT                 (H_DREPTURI_VERIFICARE, H_ERORI,
--                                        H_MENIU, H_VERIFICARE)
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK ON
SET VERIFY OFF

PROMPT ========================================================================
PROMPT Granting BOVSECURITY Objects to BOVASIG (if separate schema)
PROMPT ========================================================================

DECLARE
    v_src     VARCHAR2(128) := UPPER(NVL(NULLIF('&BOVSECURITY_SCHEMA', ''), 'BOVASIG'));
    v_grantee VARCHAR2(128) := UPPER(NVL(NULLIF('&BOVASIG_USER', ''), 'BOVASIG'));
    v_ok      PLS_INTEGER   := 0;
    v_skipped PLS_INTEGER   := 0;
    v_failed  PLS_INTEGER   := 0;

    PROCEDURE grant_obj(p_privs IN VARCHAR2, p_obj IN VARCHAR2) IS
        v_sql VARCHAR2(500);
    BEGIN
        v_sql := 'GRANT ' || p_privs || ' ON "' || v_src || '"."' || p_obj || '" TO "' || v_grantee || '"';
        EXECUTE IMMEDIATE v_sql;
        v_ok := v_ok + 1;
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE IN (-942, -4042) THEN
                v_skipped := v_skipped + 1;
                DBMS_OUTPUT.PUT_LINE('[SKIP] ' || v_src || '.' || p_obj || ' (object not found in ' || v_src || ')');
            ELSE
                v_failed := v_failed + 1;
                DBMS_OUTPUT.PUT_LINE('[WARN] ' || v_sql || ' -> ' || SQLERRM);
            END IF;
    END grant_obj;
BEGIN
    DBMS_OUTPUT.PUT_LINE('[INFO] Source Schema : ' || v_src);
    DBMS_OUTPUT.PUT_LINE('[INFO] Target Schema : ' || v_grantee);

    IF v_src = v_grantee THEN
        DBMS_OUTPUT.PUT_LINE('[INFO] Source and target schema are identical (' || v_grantee || ') — no cross-schema grants required.');
        RETURN;
    END IF;

    -- ------------------------------------------------------------------------
    -- 1. Tables requiring SELECT, INSERT, UPDATE (1 object)
    -- ------------------------------------------------------------------------
    grant_obj('SELECT, INSERT, UPDATE', 'H_UTILIZATORI');

    -- ------------------------------------------------------------------------
    -- 2. Tables requiring SELECT, UPDATE (1 object)
    -- ------------------------------------------------------------------------
    grant_obj('SELECT, UPDATE', 'BV_SYSTEM_PARAMETERS');

    -- ------------------------------------------------------------------------
    -- 3. Tables requiring SELECT (4 objects)
    -- ------------------------------------------------------------------------
    grant_obj('SELECT', 'H_DREPTURI_VERIFICARE');
    grant_obj('SELECT', 'H_ERORI');
    grant_obj('SELECT', 'H_MENIU');
    grant_obj('SELECT', 'H_VERIFICARE');

    DBMS_OUTPUT.PUT_LINE('========================================================================');
    DBMS_OUTPUT.PUT_LINE('BOVSECURITY Grants Summary -> Granted: ' || v_ok ||
                         ' | Skipped (not found): ' || v_skipped ||
                         ' | Failed: ' || v_failed);
    DBMS_OUTPUT.PUT_LINE('========================================================================');
END;
/
