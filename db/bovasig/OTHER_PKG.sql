--------------------------------------------------------
--  DDL for Package Body OTHER_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."OTHER_PKG" 
AS
    --create context my_ctx using OTHER_PKG ;
    --seteaza variabile din contextul my_ctx locale doar in sesiunea curenta
    --trebuie sa ruleze inainte de select din view

    FUNCTION set_trn_attr_ctx (pac_no   IN fcbov.actb_daily_log.ac_no%TYPE,
                               pdata       DATE)
        RETURN VARCHAR2
    IS
        wcust_no       fcbov.sttm_cust_account.cust_no%TYPE;
        wdata_mig      bovsecurity.bv_system_parameters.fcc_start_date%TYPE;
        wdatabancara   fcbov.sttm_dates.today%TYPE;

        exceptie       EXCEPTION;
        wmesaj         VARCHAR2 (4000);
    --listacl ref_cursor;
    BEGIN
        --customer_no
        BEGIN
            SELECT cust_no
              INTO wcust_no
              FROM fcbov.sttm_cust_account
             WHERE cust_ac_no = pac_no AND ROWNUM = 1;
        EXCEPTION
            WHEN NO_DATA_FOUND
            THEN
                wmesaj :=
                       'set_trn_attr_ctx: Couldnt get CUST_NO for ac_no: '
                    || pac_no;
                RAISE exceptie;
        END;

        --data mig
        BEGIN
            SELECT fcc_start_date
              INTO wdata_mig
              FROM bovsecurity.bv_system_parameters
             WHERE ROWNUM = 1;
        EXCEPTION
            WHEN NO_DATA_FOUND
            THEN
                wmesaj := 'set_trn_attr_ctx: Couldnt get FCC_START_DATE';
                RAISE exceptie;
        END;

        --data_bancara
        BEGIN
            SELECT t.today
              INTO wdatabancara
              FROM fcbov.sttm_dates t
             WHERE t.branch_code = '301' AND ROWNUM = 1;
        EXCEPTION
            WHEN NO_DATA_FOUND
            THEN
                wmesaj := 'set_trn_attr_ctx: Couldnt get BANK DATE';
                RAISE exceptie;
        END;

        --pdata folosit pentru filtrare pt filtrare pdate

        --cand le setezi trebuie sa fie char
        DBMS_SESSION.set_context ('my_ctx', 'ac_no', pac_no);
        DBMS_SESSION.set_context ('my_ctx', 'cust_no', wcust_no);
        DBMS_SESSION.set_context ('my_ctx',
                                  'mig_date',
                                  TO_CHAR (wdata_mig, 'dd/mm/yyyy'));
        DBMS_SESSION.set_context ('my_ctx',
                                  'bank_date',
                                  TO_CHAR (wdatabancara, 'dd/mm/yyyy'));
        DBMS_SESSION.set_context ('my_ctx',
                                  'pdata',
                                  TO_CHAR (pdata, 'dd/mm/yyyy'));
        --cv cu trn date


        wmesaj := 'OK';
        RETURN wmesaj;
    EXCEPTION
        WHEN exceptie
        THEN
            DBMS_OUTPUT.put_line ('set_trn_attr_ctx Err:' || wmesaj);

            DBMS_SESSION.set_context ('my_ctx', 'ac_no', NULL);
            DBMS_SESSION.set_context ('my_ctx', 'cust_no', NULL);
            DBMS_SESSION.set_context ('my_ctx', 'mig_date', NULL);
            DBMS_SESSION.set_context ('my_ctx', 'bank_date', NULL);
            DBMS_SESSION.set_context ('my_ctx', 'pdata', NULL);


            RETURN wmesaj;
        WHEN OTHERS
        THEN
            wmesaj :=
                SUBSTR (DBMS_UTILITY.format_error_backtrace || SQLERRM,
                       1,
                        255);
            DBMS_OUTPUT.put_line ('set_trn_attr_ctx Err:' || wmesaj);

            DBMS_SESSION.set_context ('my_ctx', 'ac_no', NULL);
            DBMS_SESSION.set_context ('my_ctx', 'cust_no', NULL);
            DBMS_SESSION.set_context ('my_ctx', 'mig_date', NULL);
            DBMS_SESSION.set_context ('my_ctx', 'bank_date', NULL);
            DBMS_SESSION.set_context ('my_ctx', 'pdata', NULL);

    --abcd
            RETURN wmesaj;
    END set_trn_attr_ctx;

--------------------------------------------------------------------------------------------------------------

    FUNCTION select_view_det_trn_as_tbl (
        pac_no   IN fcbov.actb_daily_log.ac_no%TYPE,
        pdata       DATE)
        RETURN osb_view_rec_set
        pipelined
    IS
        listacl     osb_view_rec_set;
        exceptie    EXCEPTION;
        wmesaj      VARCHAR2 (4000);
        outcursor   SYS_REFCURSOR;
        p           view_full_trn_desc_v0_1%rowtype;
    BEGIN
        outcursor := select_view_det_trn (pac_no, pdata);

        loop
        fetch outcursor into p;
        exit when outcursor%notfound;
        pipe row(p);
        end loop;

        CLOSE outcursor;

        RETURN ;
    EXCEPTION
        WHEN exceptie
        THEN
            DBMS_OUTPUT.put_line ('select_view_det_trn Err:' || wmesaj);
            RETURN ;
        WHEN OTHERS
        THEN
            wmesaj :=
                SUBSTR (DBMS_UTILITY.format_error_backtrace || SQLERRM,
                        1,
                        255);
            DBMS_OUTPUT.put_line ('select_view_det_trn Err:' || wmesaj);
            RETURN ;
    END select_view_det_trn_as_tbl;

----------------------------------------------------------------------------------------------------------------------
--a
 FUNCTION select_view_det_trn_ref_cur (
        pac_no   IN fcbov.actb_daily_log.ac_no%TYPE,
        pdata       DATE)
        RETURN ref_cursor
    IS
        listacl    ref_cursor;
        exceptie   EXCEPTION;
        wmesaj     VARCHAR2 (4000);
    BEGIN
        EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML';

        wmesaj := set_trn_attr_ctx (pac_no, pdata);

        IF wmesaj <> 'OK'
        THEN
            NULL;
        END IF;

        OPEN listacl FOR
            SELECT
                   --"PROCESS_NUMBER", --comentat 21.08.2020 pentru CPRD-2275
                   "AC_NO",
                   "BRANCH_CODE",
                   "MODULE",
                   "TRN_REF_NO",
                   "AC_ENTRY_SR_NO",
                   "AC_CCY",
                   "TRN_CODE",
                   "TRN_DT",
                   "VALUE_DT",
                   "FCY_AMOUNT",
                   "LCY_AMOUNT",
                   "DRCR_IND",
                   "EXTERNAL_REF_NO",
                   "TXN_ACC",
                   "TXN_CCY",
                   "TXN_AMOUNT",
                   "OFS_ACC",
                   "OFS_CCY",
                   "OFS_AMOUNT",
                   "EXCH_RATE",
                   "NARRATIVE",
                   "TRN_DESC",
                   "CHEQUE_NUMBER",
                   "OTHER_ACCOUNT",
                   "ACCOUNT_DESIGNATION",
                   "RELATED_ACCOUNT",
                   "RELATED_CUSTOMER",
                   "EVENT_CODE",
                   "DETAILS1",
                   "DETAILS2",
                   "DETAILS3",
                   "DETAILS4",
                   "DETAILS5",
                   "DETAILS6",
                   "DETAILS7",
                   "DETAILS8",
                   "DONT_SHOWIN_STMT",
                   "IC_BAL_INCLUSION",
                   "DELETE_STAT",
                   "BALANCE_UPD",
                   "UTIL_DETAILS1",
                   "UTIL_DETAILS2",
                   "UTIL_DETAILS3",
                   "UTIL_DETAILS4",
                   "UTIL_DETAILS5",
                   "USER_ID",
                   "FINAL_DETAILS1",
                   "FINAL_DETAILS2",
                   "FINAL_DETAILS3",
                   "FINAL_DETAILS4",
                   "FINAL_DETAILS5",
                   "FINAL_DETAILS6",
                   "FINAL_DETAILS7",
                   "FINAL_DETAILS8",
                   "PRODUCT_CODE",
                   nvl("UTILITY_ACCOUNT_FLAG",'N') as UTILITY_ACCOUNT_FLAG, --modificat 21.08.2020 pentru CPRD-2275 --in view se pune nvl
                   "AMOUNT_TAG",
                   "FT_PAYMENT_DETAILS1",
                   format_details_for_osb (
                                       final_details1,
                                       final_details2,
                                       final_details3,
                                       final_details4,
                                       final_details5,
                                       final_details6,
                                       final_details7,
                                       final_details8,
                                       narrative, trn_ref_no, ac_entry_sr_no,UTIL_DETAILS1,
                   UTIL_DETAILS2,
                   UTIL_DETAILS3,
                   UTIL_DETAILS4,
                   UTIL_DETAILS5) narrative
              FROM view_full_trn_desc_v0_1                                 --;
            UNION
            SELECT
            --"PROCESS_NUMBER", --comentat 21.08.2020 pentru CPRD-2275
                   "AC_NO",
                   "BRANCH_CODE",
                   "MODULE",
                   "TRN_REF_NO",
                   "AC_ENTRY_SR_NO",
                   "AC_CCY",
                   "TRN_CODE",
                   "TRN_DT",
                   "VALUE_DT",
                   "FCY_AMOUNT",
                   "LCY_AMOUNT",
                   "DRCR_IND",
                   "EXTERNAL_REF_NO",
                   "TXN_ACC",
                   "TXN_CCY",
                   "TXN_AMOUNT",
                   "OFS_ACC",
                   "OFS_CCY",
                   "OFS_AMOUNT",
                   "EXCH_RATE",
                   "NARRATIVE",
                   trim("TRN_DESC"||' '||cheque_number) as TRN_DESC, --modificat 31.08.2020 pentru CPRD-2329
                   "CHEQUE_NUMBER",
                   "OTHER_ACCOUNT",
                   "ACCOUNT_DESIGNATION",
                   "RELATED_ACCOUNT",
                   "RELATED_CUSTOMER",
                   "EVENT_CODE",
                   "DETAILS1",
                   "DETAILS2",
                   "DETAILS3",
                   "DETAILS4",
                   "DETAILS5",
                   "DETAILS6",
                   "DETAILS7",
                   "DETAILS8",
                   "DONT_SHOWIN_STMT",
                   "IC_BAL_INCLUSION",
                   "DELETE_STAT",
                   "BALANCE_UPD",
                   "UTIL_DETAILS1",
                   "UTIL_DETAILS2",
                   "UTIL_DETAILS3",
                   "UTIL_DETAILS4",
                   "UTIL_DETAILS5",
                   "USER_ID",
                   "FINAL_DETAILS1",
                   "FINAL_DETAILS2",
                   "FINAL_DETAILS3",
                   "FINAL_DETAILS4",
                   "FINAL_DETAILS5",
                   "FINAL_DETAILS6",
                   "FINAL_DETAILS7",
                   "FINAL_DETAILS8",
                   "PRODUCT_CODE",
                   nvl("UTILITY_ACCOUNT_FLAG",'N') as UTILITY_ACCOUNT_FLAG, --modificat 21.08.2020 pentru CPRD-2275 --in view se pune nvl
                   "AMOUNT_TAG",
                   "FT_PAYMENT_DETAILS1",
                    format_details_for_osb (
                                       final_details1,
                                       final_details2,
                                       final_details3,
                                       final_details4,
                                       final_details5,
                                       final_details6,
                                       final_details7,
                                       final_details8,
                                       narrative, trn_ref_no, ac_entry_sr_no,UTIL_DETAILS1,
                   UTIL_DETAILS2,
                   UTIL_DETAILS3,
                   UTIL_DETAILS4,
                   UTIL_DETAILS5) narrative
              FROM bv_all_ac_entries t
             WHERE ac_no = pac_no AND (pdata IS NULL OR (t.trn_dt >= pdata)) ; -- de la pdata in viitor
        RETURN listacl;
    EXCEPTION
        WHEN exceptie
        THEN
            DBMS_OUTPUT.put_line ('select_view_det_trn Err:' || wmesaj);
            RETURN listacl;
        WHEN OTHERS
        THEN
            wmesaj :=
                SUBSTR (DBMS_UTILITY.format_error_backtrace || SQLERRM,
                        1,
                        255);
            DBMS_OUTPUT.put_line ('select_view_det_trn Err:' || wmesaj);
            RETURN listacl;
    END select_view_det_trn_ref_cur;

--------------------------------------------------------------------------------------------------------------
    --return ref cursor
    FUNCTION select_view_det_trn (
        pac_no   IN fcbov.actb_daily_log.ac_no%TYPE,
        pdata       DATE)
        RETURN ref_cursor
    IS
        listacl    ref_cursor;
        exceptie   EXCEPTION;
        wmesaj     VARCHAR2 (4000);
    BEGIN
        EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML';

        wmesaj := set_trn_attr_ctx (pac_no, pdata);

        IF wmesaj <> 'OK'
        THEN
            NULL;
        END IF;

        OPEN listacl FOR
            SELECT --"PROCESS_NUMBER", --comentat 21.08.2020 pentru CPRD-2275
                   "AC_NO",
                   "BRANCH_CODE",
                   "MODULE",
                   "TRN_REF_NO",
                   "AC_ENTRY_SR_NO",
                   "AC_CCY",
                   "TRN_CODE",
                   "TRN_DT",
                   "VALUE_DT",
                   "FCY_AMOUNT",
                   "LCY_AMOUNT",
                   "DRCR_IND",
                   "EXTERNAL_REF_NO",
                   "TXN_ACC",
                   "TXN_CCY",
                   "TXN_AMOUNT",
                   "OFS_ACC",
                   "OFS_CCY",
                   "OFS_AMOUNT",
                   "EXCH_RATE",
                   "NARRATIVE",
                   "TRN_DESC", --trim ("TRN_DESC" --||' '|| cheque_number) as TRN_DESC, --am adaugat in view sa se ruleze mai repede
                   "CHEQUE_NUMBER",
                   "OTHER_ACCOUNT",
                   "ACCOUNT_DESIGNATION",
                   "RELATED_ACCOUNT",
                   "RELATED_CUSTOMER",
                   "EVENT_CODE",
                   "DETAILS1",
                   "DETAILS2",
                   "DETAILS3",
                   "DETAILS4",
                   "DETAILS5",
                   "DETAILS6",
                   "DETAILS7",
                   "DETAILS8",
                   "DONT_SHOWIN_STMT",
                   "IC_BAL_INCLUSION",
                   "DELETE_STAT",
                   "BALANCE_UPD",
                   "UTIL_DETAILS1",
                   "UTIL_DETAILS2",
                   "UTIL_DETAILS3",
                   "UTIL_DETAILS4",
                   "UTIL_DETAILS5",
                   "USER_ID",
                   "FINAL_DETAILS1",
                   "FINAL_DETAILS2",
                   "FINAL_DETAILS3",
                   "FINAL_DETAILS4",
                   "FINAL_DETAILS5",
                   "FINAL_DETAILS6",
                   "FINAL_DETAILS7",
                   "FINAL_DETAILS8",
                   "PRODUCT_CODE",
                   nvl("UTILITY_ACCOUNT_FLAG",'N') as UTILITY_ACCOUNT_FLAG, --modificat 21.08.2020 pentru CPRD-2275 --in view se pune nvl
                   "AMOUNT_TAG",
                   "FT_PAYMENT_DETAILS1",
                   "SAVE_TIMESTAMP",
                   "AUTH_TIMESTAMP"
              FROM view_full_trn_desc_v0_1                                 --;
            UNION
            SELECT --t."PROCESS_NUMBER", --comentat 21.08.2020 pentru CPRD-2275
                   t."AC_NO",
                   t."BRANCH_CODE",
                   t."MODULE",
                   t."TRN_REF_NO",
                   t."AC_ENTRY_SR_NO",
                   t."AC_CCY",
                   t."TRN_CODE",
                   t."TRN_DT",
                   t."VALUE_DT",
                   t."FCY_AMOUNT",
                   t."LCY_AMOUNT",
                   t."DRCR_IND",
                   t."EXTERNAL_REF_NO",
                   t."TXN_ACC",
                   t."TXN_CCY",
                   t."TXN_AMOUNT",
                   t."OFS_ACC",
                   t."OFS_CCY",
                   t."OFS_AMOUNT",
                   t."EXCH_RATE",
                   t."NARRATIVE",
                   trim (t."TRN_DESC" ||' '|| cheque_number) as TRN_DESC, --modificat 31.08.2020 pentru CPRD-2329
                   t."CHEQUE_NUMBER",
                   t."OTHER_ACCOUNT",
                   t."ACCOUNT_DESIGNATION",
                   t."RELATED_ACCOUNT",
                   t."RELATED_CUSTOMER",
                   t."EVENT_CODE",
                   t."DETAILS1",
                   t."DETAILS2",
                   t."DETAILS3",
                   t."DETAILS4",
                   t."DETAILS5",
                   t."DETAILS6",
                   t."DETAILS7",
                   t."DETAILS8",
                   t."DONT_SHOWIN_STMT",
                   t."IC_BAL_INCLUSION",
                   t."DELETE_STAT",
                   t."BALANCE_UPD",
                   t."UTIL_DETAILS1",
                   t."UTIL_DETAILS2",
                   t."UTIL_DETAILS3",
                   t."UTIL_DETAILS4",
                   t."UTIL_DETAILS5",
                   t."USER_ID",
                   trim(t."FINAL_DETAILS1"),
                   trim(t."FINAL_DETAILS2"),
                   trim(t."FINAL_DETAILS3"),
                   trim(t."FINAL_DETAILS4"),
                   trim(t."FINAL_DETAILS5"),
                   trim(t."FINAL_DETAILS6"),
                   trim(t."FINAL_DETAILS7"),
                   trim(t."FINAL_DETAILS8"),
                   t."PRODUCT_CODE",
                   nvl(t."UTILITY_ACCOUNT_FLAG",'N') as UTILITY_ACCOUNT_FLAG, --modificat 21.08.2020 pentru CPRD-2275 --in view se pune nvl
                   t."AMOUNT_TAG",
                   t."FT_PAYMENT_DETAILS1",
                   t.save_timestamp as SAVE_TIMESTAMP,
                   t.auth_timestamp as AUTH_TIMESTAMP
              FROM bv_all_ac_entries t
              --LEFT JOIN fcbov.actb_history b ON (t.ac_entry_sr_no=b.ac_entry_sr_no) --comentat 10.04.2020 -- am adaugat coloanele save_timestamp si auth_timestamp pe bv_all_ac_entries
             WHERE t.ac_no = pac_no AND (pdata IS NULL OR (t.trn_dt >= pdata));
        RETURN listacl;
    EXCEPTION
        WHEN exceptie
        THEN
            DBMS_OUTPUT.put_line ('select_view_det_trn Err:' || wmesaj);
            RETURN listacl;
        WHEN OTHERS
        THEN
            wmesaj :=
                SUBSTR (DBMS_UTILITY.format_error_backtrace || SQLERRM,
                        1,
                        255);
            DBMS_OUTPUT.put_line ('select_view_det_trn Err:' || wmesaj);
            RETURN listacl;
    END select_view_det_trn;
--------------------------------------------------------------------------------------------------------------------------
    FUNCTION get_trn_det_sch (puser IN VARCHAR2)
        RETURN VARCHAR2
    IS
        wmesaj     VARCHAR2 (4000);
        exceptie   EXCEPTION;
    /*
    creat 17.02.2020 -> pune intr-un tabel stg_final_trn_daily_log tranzactiile de astazi din actb_daily_log
    --stergerea tabelei zilnice o putem face la eod. Cand se termina is_eod, sa stearga si tabela asta, sa o pregateasca pt o noua zi.
    */

    BEGIN
        --### PAS 1 : populare tabel stg_calc_trn_desc -> cu ac_entry_sr_no care nu s-au pus inca.
        --ca sa nu recalculeze din nou pt o tranzactie

        EXECUTE IMMEDIATE 'truncate table stg_calc_trn_desc';

        --execute immediate 'truncate table stg_final_trn_daily_log';
        --### DE CREAT INDEXI

        BEGIN
            RETURN 'ok';
        EXCEPTION
            WHEN OTHERS
            THEN
                wmesaj := 'ERROR final insert';
                RAISE exceptie;
        END;


        COMMIT;
        RETURN 'OK';
    ------
    EXCEPTION
        WHEN exceptie
        THEN
            ROLLBACK;
            RETURN wmesaj;
        WHEN OTHERS
        THEN
            ROLLBACK;
            wmesaj :=
                SUBSTR (DBMS_UTILITY.format_error_backtrace || SQLERRM,
                        1,
                        255);
            RETURN wmesaj;
    END get_trn_det_sch;
END other_pkg;
/* Formatted on 09/03/2020 13:17:07 (QP5 v5.206) */

/
