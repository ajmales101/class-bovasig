--------------------------------------------------------
--  DDL for Type OSB_LOAN_RECORD
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE TYPE "BOVASIG"."OSB_LOAN_RECORD" is object (
  rn                      NUMBER,
  account_number          VARCHAR2(35),
  drcr                    VARCHAR2(1),
  save_timestamp          TIMESTAMP(6),
  auth_timestamp          TIMESTAMP(6),
  transaction_date        DATE,
  value_date              DATE,
  amount_tag              VARCHAR2(35),
  customer_id             VARCHAR2(35),
  credit_account          VARCHAR2(35),
  debit_account           VARCHAR2(35),
  credit_account_currency VARCHAR2(3),
  debit_account_currency  VARCHAR2(3),
  event_code              VARCHAR2(4),
  transaction_details     VARCHAR2(255),
  Payment_details         VARCHAR2(255),
  transaction_amount      NUMBER,
  trn_ref_no              VARCHAR2(16),
  running_balance         NUMBER
)

/
