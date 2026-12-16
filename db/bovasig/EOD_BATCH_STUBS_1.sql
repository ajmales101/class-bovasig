--------------------------------------------------------
--  DDL for Package EOD_BATCH_STUBS
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."EOD_BATCH_STUBS" AS
  -- Pre-requisites
  PROCEDURE p_daily_trn;
  PROCEDURE p_date_rollover;
  
  -- The Parallelizable Core Sets
  PROCEDURE p_accounts_set;
  PROCEDURE p_loan_statements;
  
  -- Downstream Reports
  PROCEDURE p_corona;
  PROCEDURE p_fw_bank;
  PROCEDURE p_fw_customer;
  PROCEDURE p_fw_mktomk;
  PROCEDURE p_fw_utilised;
  PROCEDURE p_fw_collat;
  PROCEDURE p_fee_statements;
  PROCEDURE p_utility_cor83;
  PROCEDURE p_audit_si;
  PROCEDURE p_vat_statements;
END eod_batch_stubs;

/
