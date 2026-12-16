--------------------------------------------------------
--  DDL for View BV_TRANSACTION_TYPE_CODE_V
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "BOVASIG"."BV_TRANSACTION_TYPE_CODE_V" ("ACCTP", "TRN_TYPE_CODE", "MODULE", "TRN_REF_NO", "EVENT_SR_NO", "EVENT", "AC_ENTRY_SR_NO", "AC_BRANCH", "AC_NO", "AC_CCY", "DRCR_IND", "TRN_CODE", "AMOUNT_TAG", "FCY_AMOUNT", "EXCH_RATE", "LCY_AMOUNT", "RELATED_CUSTOMER", "RELATED_ACCOUNT", "RELATED_REFERENCE", "MIS_FLAG", "MIS_HEAD", "TRN_DT", "VALUE_DT", "TXN_INIT_DATE", "FINANCIAL_CYCLE", "PERIOD_CODE", "INSTRUMENT_CODE", "BATCH_NO", "CURR_NO", "USER_ID", "BANK_CODE", "TYPE", "AUTH_ID", "PRINT_STAT", "CATEGORY", "CUST_GL", "IB", "FLG_POSITION_STATUS", "GLMIS_UPDATE_FLAG", "PRODUCT_ACCRUAL", "PRODUCT", "GLMIS_VAL_UPD_FLAG", "EXTERNAL_REF_NO", "DONT_SHOWIN_STMT", "IC_BAL_INCLUSION", "AML_EXCEPTION", "ORIG_PNL_GL", "STMT_DT", "ENTRY_SEQ_NO", "VIRTUAL_AC_NO", "CLAIM_AMOUNT", "SAVE_TIMESTAMP", "AUTH_TIMESTAMP", "GRP_REF_NO", "PRODUCT_PROCESSOR", "RELATED_AC_ENTRY_SR_NO", "DONT_SHOWIN_STMT_FEE", "REL_EVENT_SR_NO", "IL_BVT_PROCESSED", "CUST_GL_UPDATE", "MIS_SPREAD", "PROCESSED_FLAG", "VDBAL_UPDATE_FLAG", "GLMIS_UPDATE_STATUS", "NETTING_IND", "NODE_SR_NO", "UPDACT", "ON_LINE", "DELETE_STAT", "NODE", "DISTRIBUTED", "AUTH_STAT", "BALANCE_UPD", "AVLDAYS") AS 
  select ---count(*)
--user_id,
tipcont.ac_or_gl acctp,
case when trnd.user_id='SYSTEM' then '0-No Update'
     when tipcont.ac_or_gl='G' and substr(ac_no,1,1)='9' then decode(DRCR_IND,'D','5-Off Balance Sheet (Dr)','6-Off Balance Sheet (Cr)')
     when cash.trn_ref_no is not null and f.cash_gl_posting_alwd ='Y' then
                          case when event in (select distinct event_code
                             from fcbov.cstb_event
                             where upper(event_descr) like '%REVERSAL%')
                          then decode(DRCR_IND,'D','7-Cash Reversal (Dr)','8-Cash Reversal (Cr)')
                          else decode(DRCR_IND,'D','1-Cash(Dr)','2-Cash(Cr)') end --cash
else decode(DRCR_IND,'D','3-Journal (Dr)','4-Journal (Cr)') end trn_type_code
--,cash.*
--
,trnd."MODULE",trnd."TRN_REF_NO",trnd."EVENT_SR_NO",trnd."EVENT",trnd."AC_ENTRY_SR_NO",trnd."AC_BRANCH",trnd."AC_NO",trnd."AC_CCY",trnd."DRCR_IND",
trnd."TRN_CODE",trnd."AMOUNT_TAG",trnd."FCY_AMOUNT",trnd."EXCH_RATE",trnd."LCY_AMOUNT",trnd."RELATED_CUSTOMER",trnd."RELATED_ACCOUNT",
trnd."RELATED_REFERENCE",trnd."MIS_FLAG",trnd."MIS_HEAD",trnd."TRN_DT",trnd."VALUE_DT",trnd."TXN_INIT_DATE",trnd."FINANCIAL_CYCLE",trnd."PERIOD_CODE",
trnd."INSTRUMENT_CODE",trnd."BATCH_NO",trnd."CURR_NO",trnd."USER_ID",trnd."BANK_CODE",trnd."TYPE",trnd."AUTH_ID",
trnd."PRINT_STAT",trnd."CATEGORY",trnd."CUST_GL",
trnd."IB",trnd."FLG_POSITION_STATUS",trnd."GLMIS_UPDATE_FLAG",trnd."PRODUCT_ACCRUAL",trnd."PRODUCT",trnd."GLMIS_VAL_UPD_FLAG",trnd."EXTERNAL_REF_NO",
null,trnd."IC_BAL_INCLUSION",trnd."AML_EXCEPTION",trnd."ORIG_PNL_GL",trnd."STMT_DT",trnd."ENTRY_SEQ_NO",trnd."VIRTUAL_AC_NO",
trnd."CLAIM_AMOUNT",trnd."SAVE_TIMESTAMP",trnd."AUTH_TIMESTAMP",trnd."GRP_REF_NO",trnd."PRODUCT_PROCESSOR",trnd."RELATED_AC_ENTRY_SR_NO",null, null,
null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null
from bovasig.stg_actb_daily_log trnd
left join fcbov.sttb_account tipcont on (trnd.ac_no=tipcont.ac_gl_no)
Left join FCBOV.DETB_RTL_TELLER cash ON (trnd.TRN_REF_NO=cash.TRN_REF_NO)
Left join fcbov.detm_rt_preferences f on( cash.product_code=f.product_code)
where 1=1;
