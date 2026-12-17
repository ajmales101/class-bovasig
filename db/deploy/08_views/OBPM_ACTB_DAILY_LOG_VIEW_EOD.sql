--------------------------------------------------------
--  DDL for View OBPM_ACTB_DAILY_LOG_VIEW_EOD
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "BOVASIG"."OBPM_ACTB_DAILY_LOG_VIEW_EOD" ("MODULE", "TRN_REF_NO", "EVENT_SR_NO", "EVENT", "AC_ENTRY_SR_NO", "AC_BRANCH", "AC_NO", "AC_CCY", "DRCR_IND", "TRN_CODE", "AMOUNT_TAG", "FCY_AMOUNT", "EXCH_RATE", "LCY_AMOUNT", "RELATED_CUSTOMER", "RELATED_ACCOUNT", "TRN_DT", "VALUE_DT", "BATCH_NO", "BALANCE_UPD", "AUTH_STAT", "CUST_GL", "DELETE_STAT", "STMT_DT", "SAVE_TIMESTAMP", "AUTH_TIMESTAMP", "RELATED_AC_ENTRY_SR_NO", "TMPLDET_TEMPLATE_ID", "TRANSFER_TYPE", "TMPL_DB_CR") AS 
  select
fcc.MODULE,
fcc.TRN_REF_NO,
fcc.EVENT_SR_NO,
fcc.EVENT,
fcc.AC_ENTRY_SR_NO,
fcc.AC_BRANCH,
fcc.AC_NO,
fcc.AC_CCY,
fcc.DRCR_IND,
fcc.TRN_CODE,
fcc.AMOUNT_TAG,
fcc.FCY_AMOUNT,
fcc.EXCH_RATE,
fcc.LCY_AMOUNT,
fcc.RELATED_CUSTOMER,
fcc.RELATED_ACCOUNT,
fcc.TRN_DT,
fcc.VALUE_DT,
fcc.BATCH_NO,
fcc.BALANCE_UPD,
fcc.AUTH_STAT,
fcc.CUST_GL,
fcc.DELETE_STAT,
fcc.STMT_DT,
fcc.SAVE_TIMESTAMP,
fcc.AUTH_TIMESTAMP,
fcc.RELATED_AC_ENTRY_SR_NO,
tmpldet_template_id,
TRANSFER_TYPE,
TMPL_DB_CR
from FCUBS.ACTB_DAILY_LOG@fcrptprd fcc
INNER join (select a.*, b.tmpldet_trn_code, b.tmpldet_template_id from bv_templates a, bv_template_details b where a.tmpl_id=b.TMPLDET_TEMPLATE_ID and b.tmpldet_status='1') bv_template_details
          on (fcc.TRN_CODE=bv_template_details.tmpldet_trn_code
              and fcc.module like bv_template_details.like_module
              and fcc.module not like bv_template_details.not_like_module
              and 1=
              case
               when TMPL_DB_CR is null then 1
               when TMPL_DB_CR is not null and fcc.drcr_ind=TMPL_DB_CR then 1 else 0
              end
)
inner join (select today from bv_sttm_dates bankdate
where (1=1)
and branch_code='301') bankdate on (fcc.trn_dt=bankdate.today) -- victor 20250506 to avoid trn duplicate during FlexCube EOD
where fcc.AC_ENTRY_SR_NO not in (select ac_entry_sr_no from bovasig.OBPM_TRANSACTIONS_EOD) --## NEW DOAR TRANZACTIILE NOI DE LA ULTIMA RULARE
and nvl(fcc.delete_stat, 'N') <> 'D' --CPRD-10950 01.08.2024 Doru
and nvl(fcc.balance_upd, 'N') = 'U'  --CPRD-10950
and fcc.trn_code <> 'MGR'--CPRD-10950
and module='PM'
and fcc.cust_gl='A'
and 1=case when fcc.ac_ccy<>'EUR' and fcc.fcy_amount is null then 0--CPRD-10950 --adaugat pt excluderea tranzactiilor revaluation CPRD-1681
           else 1 end
;
