--------------------------------------------------------
--  DDL for Package Body EOD_BATCH_STUBS
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."EOD_BATCH_STUBS" AS

  -- Helper to get dates
  FUNCTION get_prev_date RETURN DATE IS
    v_date DATE;
  BEGIN
    SELECT prev_working_day INTO v_date FROM bv_sttm_dates WHERE rownum = 1;
    RETURN v_date;
  END get_prev_date;

  ---------------------------------------------------------
  -- 1. Daily Transactions (Steps 1, 2, 3)
  ---------------------------------------------------------
  PROCEDURE p_daily_trn IS
    wid NUMBER := NULL; wdata DATE := NULL; wbranch VARCHAR2(3) := NULL; result VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE 'truncate table bovasig.DAILY_TRN_ONLINE';
    result := statementgen_adhoc.get_daily_trn_step1(wid, wdata, 'admin', wbranch);
    IF result = 'OK' THEN
      wdata := NULL; wbranch := NULL;
      result := statementgen_adhoc.get_daily_trn_step2(wid, wdata, 'admin', wbranch);
      IF result = 'OK' THEN
        wdata := NULL; wbranch := NULL;
        result := statementgen_adhoc.get_daily_trn_step3(wid, wdata, 'admin', wbranch);
      END IF;
    END IF;
  END p_daily_trn;

  ---------------------------------------------------------
  -- 2. Date Rollover & Readiness
  ---------------------------------------------------------
  PROCEDURE p_date_rollover IS
    wbanking_date DATE; wnext_working_day DATE; wprevbanking_date DATE; who_branch_code VARCHAR2(3);
  BEGIN
    SELECT ho_branch_code INTO who_branch_code FROM bovsecurity.bv_system_parameters WHERE type = 'FCUBE';
    
    SELECT f.today, f.next_working_day, f.PREV_WORKING_DAY
    INTO wbanking_date, wnext_working_day, wprevbanking_date
    FROM fcbov.sttm_dates f WHERE f.branch_code = who_branch_code;

    INSERT INTO fcbov.bov_handoff_readiness (system_name, system_date, ready, created_date) VALUES ('BOVASIG_DAILY_TRN_END', wprevbanking_date, 'Y', sysdate);
    INSERT INTO fcbov.bov_handoff_readiness (system_name, system_date, ready, created_date) VALUES ('BOVASIG', wprevbanking_date, 'Y', sysdate);
    
    INSERT INTO bv_sttm_dates_hist (branch_code, today, prev_working_day, next_working_day, record_stat, auth_stat, mod_no, maker_id, maker_dt_stamp, checker_id, checker_dt_stamp, once_auth, created_by, date_created)
    SELECT branch_code, today, prev_working_day, next_working_day, record_stat, auth_stat, mod_no, maker_id, maker_dt_stamp, checker_id, checker_dt_stamp, once_auth, created_by, sysdate FROM bv_sttm_dates;

    UPDATE bv_sttm_dates SET prev_working_day = today, today = wbanking_date, next_working_day = wnext_working_day, updated_by = 'admin', date_updated = sysdate;
    COMMIT;
    
    EXECUTE IMMEDIATE 'truncate table bovasig.daily_obpm_online_trn';
  END p_date_rollover;

  ---------------------------------------------------------
  -- 3. Core Accounts Set
  ---------------------------------------------------------
  PROCEDURE p_accounts_set IS
    wid NUMBER := NULL; wdata DATE := NULL; wbranch VARCHAR2(3) := NULL; result VARCHAR2(4000);
  BEGIN
    result := statementgen_adhoc.accounts_set(wid, wdata, 'admin', wbranch, 'batch');
  END p_accounts_set;

  ---------------------------------------------------------
  -- 4. Loan Statements
  ---------------------------------------------------------
  PROCEDURE p_loan_statements IS
    wid NUMBER := NULL; wdata DATE := NULL; wbranch VARCHAR2(3) := NULL; 
    wcont VARCHAR2(30) := NULL; wmotiv VARCHAR2(255) := NULL; result VARCHAR2(4000);
  BEGIN
    result := loan_statements.loan_accounts_set(wid, wdata, 'admin', wbranch, 'batch', wcont, wmotiv);
  END p_loan_statements;

  ---------------------------------------------------------
  -- 5. Corona & Downstream Reports
  ---------------------------------------------------------
  PROCEDURE p_corona IS
    wid NUMBER; wmesaj VARCHAR2(4000); result VARCHAR2(4000); v_prev_date DATE;
  BEGIN
    v_prev_date := get_prev_date;
    wmesaj := actualizari.add_manual_process(wid, 4, TO_CHAR(v_prev_date,'dd/mm/yyyy'), 'admin', 'EOD', 'EN', NULL, 'automatic', NULL, 'new');
    IF wmesaj = 'OK' THEN COMMIT; result := corona_rep_pkg.corona_set(wid); result := corona_rep_pkg.corona_files(wid); END IF;
  END p_corona;

  PROCEDURE p_fw_bank IS
    wid NUMBER; wmesaj VARCHAR2(4000); result VARCHAR2(4000); v_prev_date DATE;
  BEGIN
    v_prev_date := get_prev_date;
    wmesaj := actualizari.add_manual_process(wid, 5, TO_CHAR(v_prev_date,'dd/mm/yyyy'), 'admin', 'EOD', 'EN', NULL, 'automatic', NULL, 'new');
    IF wmesaj = 'OK' THEN COMMIT; result := fw_contracts_pkg.FW_NEWContracts_Bank(wid); END IF;
  END p_fw_bank;

  PROCEDURE p_fw_customer IS
    wid NUMBER; wmesaj VARCHAR2(4000); result VARCHAR2(4000); v_prev_date DATE;
  BEGIN
    v_prev_date := get_prev_date;
    wmesaj := actualizari.add_manual_process(wid, 6, TO_CHAR(v_prev_date,'dd/mm/yyyy'), 'admin', 'EOD', 'EN', NULL, 'automatic', NULL, 'new');
    IF wmesaj = 'OK' THEN COMMIT; result := fw_contracts_pkg.FW_NEWContracts_Customer(wid); END IF;
  END p_fw_customer;

  PROCEDURE p_fw_mktomk IS
    wid NUMBER; wmesaj VARCHAR2(4000); result VARCHAR2(4000); v_prev_date DATE;
  BEGIN
    v_prev_date := get_prev_date;
    wmesaj := actualizari.add_manual_process(wid, 7, TO_CHAR(v_prev_date,'dd/mm/yyyy'), 'admin', 'EOD', 'EN', NULL, 'automatic', NULL, 'new');
    IF wmesaj = 'OK' THEN COMMIT; result := fw_contracts_pkg.FW_Contracts_MKtoMK(wid); END IF;
  END p_fw_mktomk;

  PROCEDURE p_fw_utilised IS
    wid NUMBER; wmesaj VARCHAR2(4000); result VARCHAR2(4000); v_prev_date DATE;
  BEGIN
    v_prev_date := get_prev_date;
    wmesaj := actualizari.add_manual_process(wid, 8, TO_CHAR(v_prev_date,'dd/mm/yyyy'), 'admin', 'EOD', 'EN', NULL, 'automatic', NULL, 'new');
    IF wmesaj = 'OK' THEN COMMIT; result := fw_contracts_pkg.FW_NEWContracts_Utilised(wid); END IF;
  END p_fw_utilised;

  PROCEDURE p_fw_collat IS
    wid NUMBER; wmesaj VARCHAR2(4000); result VARCHAR2(4000); v_prev_date DATE;
  BEGIN
    v_prev_date := get_prev_date;
    wmesaj := actualizari.add_manual_process(wid, 9, TO_CHAR(v_prev_date,'dd/mm/yyyy'), 'admin', 'EOD', 'EN', NULL, 'automatic', NULL, 'new');
    IF wmesaj = 'OK' THEN COMMIT; result := fw_contracts_pkg.FW_Collat(wid); END IF;
  END p_fw_collat;

  PROCEDURE p_fee_statements IS
    wid NUMBER; wmesaj VARCHAR2(4000); result VARCHAR2(4000); v_prev_date DATE;
  BEGIN
    v_prev_date := get_prev_date;
    wmesaj := actualizari.add_manual_process(wid, 10, TO_CHAR(v_prev_date,'dd/mm/yyyy'), 'admin', 'EOD', 'EN', NULL, 'automatic', NULL, 'new');
    IF wmesaj = 'OK' THEN COMMIT; result := fee_statements_pkg.accounts_set(wid); END IF;
  END p_fee_statements;

  PROCEDURE p_utility_cor83 IS
    wid NUMBER; wmesaj VARCHAR2(4000); result VARCHAR2(4000); v_prev_date DATE;
  BEGIN
    v_prev_date := get_prev_date;
    wmesaj := actualizari.add_manual_process(wid, 11, TO_CHAR(v_prev_date,'dd/mm/yyyy'), 'admin', 'EOD', 'EN', NULL, 'automatic', NULL, 'new');
    IF wmesaj = 'OK' THEN COMMIT; result := utility_rep_pkg.insert_utility_COR83_EOD(wid); END IF;
  END p_utility_cor83;

  PROCEDURE p_audit_si IS
    wid NUMBER; wmesaj VARCHAR2(4000); result VARCHAR2(4000); v_prev_date DATE;
  BEGIN
    v_prev_date := get_prev_date;
    wmesaj := actualizari.add_manual_process(wid, 12, TO_CHAR(v_prev_date,'dd/mm/yyyy'), 'admin', 'EOD', 'EN', NULL, 'automatic', NULL, 'new');
    IF wmesaj = 'OK' THEN COMMIT; result := audit_rep_pkg.insert_audit_si_activity(wid); END IF;
  END p_audit_si;

  PROCEDURE p_vat_statements IS
    wid NUMBER; result VARCHAR2(4000); v_prev_date DATE;
  BEGIN
    v_prev_date := get_prev_date;
    wid := bv_processes_sq.nextval;
    INSERT INTO bv_processes (pr_id, pr_type, pr_status, pr_bank_date, pr_errors, pr_started, pr_date_created, pr_created_by, pr_reason, pr_run_type)
    VALUES (wid, 14, 1, v_prev_date, 0, sysdate, sysdate, 'admin', 'EOD', 'automatic');
    COMMIT;
    result := vat_rep_pkg.prepare_statements(wid);
  END p_vat_statements;

END eod_batch_stubs;

/
