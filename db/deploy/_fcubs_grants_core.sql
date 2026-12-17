-- ============================================================================
-- BOVASIG Local DB — FCUBS Object Grants Core (107 Referenced FCUBS Objects)
-- ============================================================================
-- Expects DEFINEs: FCUBS_SCHEMA (default 'FCUBS'), BOVASIG_USER (default 'BOVASIG')
-- Run as FCUBS owner or as SYS AS SYSDBA / SYSTEM.
--
-- Breakdown of granted privileges:
--   - 98 Tables / Views  : SELECT
--   -  4 Tables          : SELECT, UPDATE
--   -  2 Tables          : SELECT, INSERT, UPDATE
--   -  3 PL/SQL Units    : EXECUTE
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK ON
SET VERIFY OFF

PROMPT ========================================================================
PROMPT Granting FCUBS Objects to BOVASIG
PROMPT ========================================================================

DECLARE
    v_fcubs   VARCHAR2(128) := UPPER(NVL(NULLIF('&FCUBS_SCHEMA', ''), 'FCUBS'));
    v_grantee VARCHAR2(128) := UPPER(NVL(NULLIF('&BOVASIG_USER', ''), 'BOVASIG'));
    v_ok      PLS_INTEGER   := 0;
    v_skipped PLS_INTEGER   := 0;
    v_failed  PLS_INTEGER   := 0;

    PROCEDURE grant_obj(p_privs IN VARCHAR2, p_obj IN VARCHAR2) IS
        v_sql VARCHAR2(500);
    BEGIN
        v_sql := 'GRANT ' || p_privs || ' ON "' || v_fcubs || '"."' || p_obj || '" TO "' || v_grantee || '"';
        EXECUTE IMMEDIATE v_sql;
        v_ok := v_ok + 1;
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE IN (-942, -4042) THEN
                -- ORA-00942 (table/view does not exist) or ORA-04042 (procedure/function/package does not exist)
                v_skipped := v_skipped + 1;
                DBMS_OUTPUT.PUT_LINE('[SKIP] ' || v_fcubs || '.' || p_obj || ' (object not found in ' || v_fcubs || ')');
            ELSE
                v_failed := v_failed + 1;
                DBMS_OUTPUT.PUT_LINE('[WARN] ' || v_sql || ' -> ' || SQLERRM);
            END IF;
    END grant_obj;
BEGIN
    DBMS_OUTPUT.PUT_LINE('[INFO] Source Schema : ' || v_fcubs);
    DBMS_OUTPUT.PUT_LINE('[INFO] Target Schema : ' || v_grantee);

    -- ------------------------------------------------------------------------
    -- 1. Tables requiring SELECT, INSERT, UPDATE (2 objects)
    -- ------------------------------------------------------------------------
    grant_obj('SELECT, INSERT, UPDATE', 'BOVASIG_HANDOFF_READINESS');
    grant_obj('SELECT, INSERT, UPDATE', 'BOV_HANDOFF_READINESS');

    -- ------------------------------------------------------------------------
    -- 2. Tables requiring SELECT, UPDATE (4 objects)
    -- ------------------------------------------------------------------------
    grant_obj('SELECT, UPDATE', 'STTM_CUST_ACCOUNT');
    grant_obj('SELECT, UPDATE', 'STTM_CUST_SOF_CUSTOM');
    grant_obj('SELECT, UPDATE', 'STTM_CUST_STMT_CUSTOM');
    grant_obj('SELECT, UPDATE', 'VATB_DAILY_LOG');

    -- ------------------------------------------------------------------------
    -- 3. PL/SQL Packages & Functions requiring EXECUTE (3 objects)
    -- ------------------------------------------------------------------------
    grant_obj('EXECUTE', 'GLOBAL');
    grant_obj('EXECUTE', 'FN#_GET_FINAL_INT_RATE_BEX7');
    grant_obj('EXECUTE', 'FN#_GET_FINAL_INT_RATE_BL02');

    -- ------------------------------------------------------------------------
    -- 4. Tables & Views requiring SELECT (98 objects)
    -- ------------------------------------------------------------------------
    grant_obj('SELECT', 'ACTBS_DAILY_LOG');
    grant_obj('SELECT', 'ACTBS_HISTORY');
    grant_obj('SELECT', 'ACTB_DAILY_LOG');
    grant_obj('SELECT', 'ACTB_HISTORY');
    grant_obj('SELECT', 'ACVW_ALL_AC_ENTRIES');
    grant_obj('SELECT', 'BPTB_ORION_IC_RATES');
    grant_obj('SELECT', 'CATMS_STOP_PAYMENTS');
    grant_obj('SELECT', 'CATM_STOP_PAYMENTS');
    grant_obj('SELECT', 'CLTBS_ACCOUNT_COMPONENTS');
    grant_obj('SELECT', 'CLTBS_ACC_DEQ_EE_CU');
    grant_obj('SELECT', 'CLTBS_LIQ');
    grant_obj('SELECT', 'CLTB_ACCOUNT_ADDR_CUSTOM');
    grant_obj('SELECT', 'CLTB_ACCOUNT_APPS_MASTER');
    grant_obj('SELECT', 'CLTB_ACCOUNT_DSBR_DETAIL');
    grant_obj('SELECT', 'CLTB_ACCOUNT_EVENTS_DIARY');
    grant_obj('SELECT', 'CLTB_ACCOUNT_EVENT_USERDEF');
    grant_obj('SELECT', 'CLTB_ACCOUNT_MASTER');
    grant_obj('SELECT', 'CLTB_ACCOUNT_SCHEDULES');
    grant_obj('SELECT', 'CLTB_ACCOUNT_UDE_VALUES');
    grant_obj('SELECT', 'CLTB_AMOUNT_PAID');
    grant_obj('SELECT', 'CLTB_AMOUNT_RECD');
    grant_obj('SELECT', 'CLTB_EVENT_ENTRIES');
    grant_obj('SELECT', 'CLTM_PRODUCT');
    grant_obj('SELECT', 'CLTM_PRODUCT_COMPONENTS');
    grant_obj('SELECT', 'CLTM_PRODUCT_COMP_FRM');
    grant_obj('SELECT', 'CLTM_PRODUCT_UDF');
    grant_obj('SELECT', 'CSTBS_ADDL_TEXT');
    grant_obj('SELECT', 'CSTBS_MARGIN_DETAIL_EE_CU');
    grant_obj('SELECT', 'CSTB_ADDL_TEXT');
    grant_obj('SELECT', 'CSTB_CC_PAYMENT_DTLS');
    grant_obj('SELECT', 'CSTB_CLEARING_MASTER');
    grant_obj('SELECT', 'CSTB_CONTRACT');
    grant_obj('SELECT', 'CSTB_CONTRACT_EVENT_LOG');
    grant_obj('SELECT', 'CSTB_EVENT');
    grant_obj('SELECT', 'CSTM_CONTRACT_USERDEF_FIELDS');
    grant_obj('SELECT', 'CSTM_FUNCTION_UDF_FIELDS_MAP');
    grant_obj('SELECT', 'CSTM_FUNCTION_USERDEF_FIELDS');
    grant_obj('SELECT', 'CSTM_PRODUCT');
    grant_obj('SELECT', 'CSTM_PRODUCT_EVENT_ACCT_ENTRY');
    grant_obj('SELECT', 'CYTMS_RATES');
    grant_obj('SELECT', 'CYTM_CCY_COUNTRY_MAP_MASTER');
    grant_obj('SELECT', 'CYTM_RATES');
    grant_obj('SELECT', 'DETB_JRNL_TXN_DETAIL');
    grant_obj('SELECT', 'DETB_RTL_TELLER');
    grant_obj('SELECT', 'DETB_RT_MIC_MASTER_EE_CU');
    grant_obj('SELECT', 'DETM_RT_PREFERENCES');
    grant_obj('SELECT', 'FBTB_OVD_CU');
    grant_obj('SELECT', 'FTTBS_CONTRACT_MASTER');
    grant_obj('SELECT', 'FTTB_CONTRACT_MASTER');
    grant_obj('SELECT', 'FXTB_CONTRACT_MASTER');
    grant_obj('SELECT', 'FXTB_CONTRACT_REVALUATION');
    grant_obj('SELECT', 'FXTB_PAYMENT');
    grant_obj('SELECT', 'FXTM_PRODUCT_DEFINITION');
    grant_obj('SELECT', 'GETM_FACILITY');
    grant_obj('SELECT', 'ICTB_ACC_PR');
    grant_obj('SELECT', 'ICTB_ENTRIES_HISTORY');
    grant_obj('SELECT', 'ICTB_ICALC_STMT_EE_CU');
    grant_obj('SELECT', 'ICTB_UDEVALS');
    grant_obj('SELECT', 'ICTMS_ACC');
    grant_obj('SELECT', 'ICTMS_TDPAYOUT_DETAILS');
    grant_obj('SELECT', 'ICTM_ACC');
    grant_obj('SELECT', 'ICTM_TD_CLOSURE_RENEW');
    grant_obj('SELECT', 'ISTBS_CONTRACTIS');
    grant_obj('SELECT', 'ISTM_INSTR_TXN');
    grant_obj('SELECT', 'PCTB_CONTRACT_MASTER');
    grant_obj('SELECT', 'SITBS_CONTRACT_MASTER');
    grant_obj('SELECT', 'SITB_CONTRACT_MASTER');
    grant_obj('SELECT', 'SITB_TEMPLATE_DATE_EE_CU');
    grant_obj('SELECT', 'SITB_TEMPLATE_NUM_EE_CU');
    grant_obj('SELECT', 'SITB_TEMPLATE_TEXT_EE_CU');
    grant_obj('SELECT', 'STTB_ACCOUNT');
    grant_obj('SELECT', 'STTMS_CUSTOMER');
    grant_obj('SELECT', 'STTMS_CUSTOMER_CUSTOM');
    grant_obj('SELECT', 'STTMS_CUST_ACCOUNT');
    grant_obj('SELECT', 'STTMS_CUST_CORPORATE_EE_CU');
    grant_obj('SELECT', 'STTMS_CUST_PERSONAL_EE_CU');
    grant_obj('SELECT', 'STTMS_TRN_CODE_CHG_DETAIL');
    grant_obj('SELECT', 'STTM_ACCOUNT_CLASS');
    grant_obj('SELECT', 'STTM_AC_LINKED_ENTITIES');
    grant_obj('SELECT', 'STTM_BRANCH');
    grant_obj('SELECT', 'STTM_COUNTRY');
    grant_obj('SELECT', 'STTM_CUSTOMER');
    grant_obj('SELECT', 'STTM_CUSTOMER_CUSTOM');
    grant_obj('SELECT', 'STTM_CUST_ACCOUNT_CUSTOM');
    grant_obj('SELECT', 'STTM_CUST_ACCOUNT_LINKAGES');
    grant_obj('SELECT', 'STTM_DATES');
    grant_obj('SELECT', 'STTM_LCL_HOLIDAY');
    grant_obj('SELECT', 'STTM_STATIC_TYPE');
    grant_obj('SELECT', 'STTM_TEMPLATE_DATE_EE_CU');
    grant_obj('SELECT', 'STTM_TEMPLATE_DATE_RT_EE_CU');
    grant_obj('SELECT', 'STTM_TEMPLATE_EE_CU');
    grant_obj('SELECT', 'STTM_TEMPLATE_NUM_EE_CU');
    grant_obj('SELECT', 'STTM_TEMPLATE_NUM_RT_EE_CU');
    grant_obj('SELECT', 'STTM_TEMPLATE_TEXT_EE_CU');
    grant_obj('SELECT', 'STTM_TEMPLATE_TEXT_RT_EE_CU');
    grant_obj('SELECT', 'STTM_TRN_CODE');
    grant_obj('SELECT', 'STTM_TRN_CODE_FEELOG_CU');
    grant_obj('SELECT', 'STVW_CUSTOMER_QUERY');

    DBMS_OUTPUT.PUT_LINE('========================================================================');
    DBMS_OUTPUT.PUT_LINE('FCUBS Grants Summary -> Granted: ' || v_ok ||
                         ' | Skipped (not found): ' || v_skipped ||
                         ' | Failed: ' || v_failed);
    DBMS_OUTPUT.PUT_LINE('========================================================================');
END;
/
