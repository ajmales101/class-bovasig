-- ============================================================================
-- BOVASIG Local DB — Step 1: Loopback Database Links
-- ============================================================================
-- Creates all 3 DB links referenced across BOVASIG SQL/PLSQL units:
--   1. FCRPTPRD          (referenced by 36 units — Flexcube reporting)
--   2. PHUB              (referenced by 10 units — Payment Hub / OBPM)
--   3. PHUB_BOVASIG_LINK (referenced by  4 units — Payment Hub online details)
--
-- All 3 links are configured as LOOPBACK links pointing to the SAME local
-- Oracle database into which you are deploying.
-- ============================================================================

PROMPT
PROMPT >>> Deploying Loopback Database Links (FCRPTPRD, PHUB, PHUB_BOVASIG_LINK)...

DECLARE
    v_user      VARCHAR2(128) := UPPER(NVL(NULLIF('&BOVASIG_USER', ''), USER));
    v_pass      VARCHAR2(128) := '&BOVASIG_PASS';
    v_raw_conn  VARCHAR2(512) := TRIM('&LOCAL_CONNECT_STRING');
    v_conn_str  VARCHAR2(512);
    v_service   VARCHAR2(256);
    v_test_db   VARCHAR2(256);

    TYPE t_links IS TABLE OF VARCHAR2(64);
    v_links t_links := t_links('FCRPTPRD', 'PHUB', 'PHUB_BOVASIG_LINK');
BEGIN
    IF v_raw_conn IS NULL OR UPPER(v_raw_conn) = 'AUTO' THEN
        v_service  := SYS_CONTEXT('USERENV', 'SERVICE_NAME');
        v_conn_str := 'localhost:1521/' || v_service;
        DBMS_OUTPUT.PUT_LINE('[INFO] LOCAL_CONNECT_STRING=AUTO resolved to: ' || v_conn_str);
    ELSE
        v_conn_str := v_raw_conn;
        DBMS_OUTPUT.PUT_LINE('[INFO] Using explicit LOCAL_CONNECT_STRING: ' || v_conn_str);
    END IF;

    FOR i IN 1 .. v_links.COUNT LOOP
        -- Drop existing link if present (idempotent)
        BEGIN
            EXECUTE IMMEDIATE 'DROP DATABASE LINK "' || v_links(i) || '"';
            DBMS_OUTPUT.PUT_LINE('[INFO] Dropped existing DB link ' || v_links(i));
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE != -2024 THEN -- ORA-02024: database link not found
                    DBMS_OUTPUT.PUT_LINE('[WARN] Drop ' || v_links(i) || ': ' || SQLERRM);
                END IF;
        END;

        -- Create loopback DB link pointing to the same local DB
        EXECUTE IMMEDIATE
            'CREATE DATABASE LINK "' || v_links(i) || '"' ||
            ' CONNECT TO "' || v_user || '" IDENTIFIED BY "' || v_pass || '"' ||
            ' USING ''' || REPLACE(v_conn_str, '''', '''''') || '''';
        DBMS_OUTPUT.PUT_LINE('[OK] Created loopback DB link ' || v_links(i) || ' -> ' || v_conn_str);

        -- Live loopback verification
        BEGIN
            EXECUTE IMMEDIATE
                'SELECT SYS_CONTEXT(''USERENV'', ''DB_NAME'') || '' / '' || SYS_CONTEXT(''USERENV'', ''SERVICE_NAME'')' ||
                ' FROM DUAL@"' || v_links(i) || '"'
                INTO v_test_db;
            DBMS_OUTPUT.PUT_LINE('     Verified @' || v_links(i) || ' -> ' || v_test_db);
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE('[WARN] Loopback test failed for @' || v_links(i) || ': ' || SQLERRM);
                DBMS_OUTPUT.PUT_LINE('       Check listener host/port/service (' || v_conn_str || ') and ensure GLOBAL_NAMES=FALSE.');
        END;
    END LOOP;
END;
/

PROMPT <<< Completed Loopback Database Links.
