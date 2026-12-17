--------------------------------------------------------
--  DDL for View BV_ALL_AC_ENTRIES_V
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "BOVASIG"."BV_ALL_AC_ENTRIES_V" ("TRN_REF_NO", "AC_ENTRY_SR_NO", "EVENT_SR_NO", "EVENT", "AC_BRANCH", "AC_NO", "AC_CCY", "CATEGORY", "DRCR_IND", "TRN_CODE", "FCY_AMOUNT", "EXCH_RATE", "LCY_AMOUNT", "TRN_DT", "VALUE_DT", "TXN_INIT_DATE", "AMOUNT_TAG", "RELATED_ACCOUNT", "RELATED_CUSTOMER", "RELATED_REFERENCE", "MIS_HEAD", "MIS_FLAG", "INSTRUMENT_CODE", "BANK_CODE", "BALANCE_UPD", "AUTH_STAT", "MODULE", "CUST_GL", "DLY_HIST", "FINANCIAL_CYCLE", "PERIOD_CODE", "BATCH_NO", "USER_ID", "CURR_NO", "PRINT_STAT", "AUTH_ID", "GLMIS_VAL_UPD_FLAG", "EXTERNAL_REF_NO", "DONT_SHOWIN_STMT", "IC_BAL_INCLUSION", "AML_EXCEPTION", "IB", "GLMIS_UPDATE_FLAG", "PRODUCT_ACCRUAL", "ORIG_PNL_GL", "STMT_DT", "ENTRY_SEQ_NO", "VIRTUAL_AC_NO", "CLAIM_AMOUNT", "GRP_REF_NO", "SAVE_TIMESTAMP", "AUTH_TIMESTAMP", "PRODUCT_PROCESSOR", "RELATED_AC_ENTRY_SR_NO", "DONT_SHOWIN_STMT_FEE", "PRODUCT") AS 
  SELECT  --fcc4.3 added external_ref_no  -- KERNEL 7.2 ENTRY_SEQ_NO ADDED EGL CHANGES  --FCUBS_122_23656566
	   ---FCC6.1 CCD-17 added stmt_dt
----FCC5.5 ITR1 SFR#220 ADDED A COLUMN ORIG_PNL_GL
-- added dont_showin_stmt for BOBNY
-- 10-Oct-2002	FCC5.1-IMF Changes 3.Added column ic_bal_inclusion
-- 04-FEB-2003	FCC5.2- US Reg Changes - Added column aml_exception
--17-MAR-2003 	FCC52ITR1 SFR 199 changes - Added column IB
--modificat 16.05.2022 - am adaugat @fcrptprd
       TRN_REF_NO
     , AC_ENTRY_SR_NO
     , EVENT_SR_NO
     , EVENT
     , AC_BRANCH
     , AC_NO
     , AC_CCY
-- USDFBME 27/9 added category
     , CATEGORY
     , DRCR_IND
     , TRN_CODE
     , FCY_AMOUNT
     , EXCH_RATE
     , LCY_AMOUNT
     , TRN_DT
     , VALUE_DT
    ,TXN_INIT_DATE
    ,AMOUNT_TAG
	 ,RELATED_ACCOUNT
     ,RELATED_CUSTOMER
	  ,RELATED_REFERENCE
	  ,MIS_HEAD
	  ,MIS_FLAG
     ,INSTRUMENT_CODE
     ,BANK_CODE
     ,BALANCE_UPD
    , AUTH_STAT
     ,MODULE
	  ,CUST_GL
	  ,'D' DLY_HIST
	-- USDFBME 29/9
	, FINANCIAL_CYCLE
	, PERIOD_CODE
      , BATCH_NO
      , USER_ID
      , CURR_NO
      , PRINT_STAT
	, AUTH_ID
      , GLMIS_VAL_UPD_FLAG 	--FCC 4.3
      ,EXTERNAL_REF_NO		--added  FCC4.3
      ,dont_showin_stmt		-- added for bobny
	,ic_bal_inclusion		-- 10-Oct-2002	FCC5.1-IMF Changes 3.Added column ic_bal_inclusion
	,aml_exception		-- 04-FEB-2003    FCC5.2- US Reg Changes - Added column aml_exception
	,IB				--17-MAR-2003 	FCC52ITR1 SFR 199 changes - Added column IB
	,GLMIS_UPDATE_FLAG	--31-Aug-2003 	FCC5.4 Acc Bank GL-MIS transfer
	,PRODUCT_ACCRUAL		--31-Aug-2003 	FCC5.4 Acc Bank GL-MIS transfer
	,ORIG_PNL_GL		---FCC5.5 ITR1 SFR#220 ADDED A COLUMN ORIG_PNL_GL
	,STMT_DT                ---FCC6.1 CCD-17 Changes
    ,ENTRY_SEQ_NO           -- 06-APR-2005  KERNEL 7.2 Oracle GL integration - Entry seqence number added
    --12.0.3_VIRTUAL_ACCOUNT
    ,VIRTUAL_AC_NO
   --12.0.3_VIRTUAL_ACCOUNT
   ,claim_amount -- 08-Jan-2105 FCUBS12.1_Retro_CASA_Partial_Check
   --,TXN_DT_TIME  --FCUBS_122_23656566 Added --FA-DA - Replaced with save_timestamp
   ,grp_ref_no     --FA-DA-Dependency Changes
   ,save_timestamp --FA-DA-Dependency Changes
   ,auth_timestamp --FA-DA-Dependency Changes
   ,product_processor --9NT1606_12_4_TrnCodeChanges start
   ,related_ac_entry_sr_no --9NT1606_12_4_TrnCodeChanges start
   ,dont_showin_stmt_fee--28088261_FCUBS14.1_TO_12.3_PAD_Changes ADDED
   ,product --product_code
 FROM FCBOV.ACTBS_DAILY_LOG@FCRPTPRD
            WHERE DELETE_STAT <> 'D'
                       UNION ALL
       SELECT TRN_REF_NO, AC_ENTRY_SR_NO,EVENT_SR_NO,EVENT, AC_BRANCH, AC_NO, AC_CCY,
-- USDFBME 27/9 added category
      CATEGORY,
DRCR_IND, TRN_CODE, FCY_AMOUNT,EXCH_RATE, LCY_AMOUNT, TRN_DT, VALUE_DT,
TXN_INIT_DATE,amount_tag,related_account,related_customer, related_reference
,MIS_HEAD ,MIS_FLAG,instrument_code, bank_code, 'U', 'A', module,CUST_GL,'H'
-- USDFBME 29/9 ADDED FC AND PER CODE
, FINANCIAL_CYCLE, PERIOD_CODE,BATCH_NO,USER_ID,CURR_NO,PRINT_STAT, Auth_id
,GLMIS_VAL_UPD_FLAG --added for FCC4.3
,EXTERNAL_REF_NO --added for FCC4.3
,dont_showin_stmt		-- added for bobny
,ic_bal_inclusion		-- 10-Oct-2002	FCC5.1-IMF Changes 3.Added column ic_bal_inclusion
,aml_exception		-- 04-FEB-2003    FCC5.2- US Reg Changes - Added column aml_exception
,IB				--17-MAR-2003 	FCC52ITR1 SFR 199 changes - Added column IB
,GLMIS_UPDATE_FLAG	--31-Aug-2003 	FCC5.4 Acc Bank GL-MIS transfer
,PRODUCT_ACCRUAL		--31-Aug-2003 	FCC5.4 Acc Bank GL-MIS transfer
,ORIG_PNL_GL		---FCC5.5 ITR1 SFR#220 ADDED A COLUMN ORIG_PNL_GL
,STMT_DT 		---FCC6.1 CCD-17 Changes
,ENTRY_SEQ_NO   -- 06-APR-2005  KERNEL 7.2 Oracle GL integration - Entry seqence number added
--12.0.3_VIRTUAL_ACCOUNT
,VIRTUAL_AC_NO
   --12.0.3_VIRTUAL_ACCOUNT
  ,claim_amount -- 08-Jan-2105 FCUBS12.1_Retro_CASA_Partial_Check
  --,TXN_DT_TIME --FCUBS_122_23656566 Added --FA-DA - Replaced with save_timestamp
,grp_ref_no     --FA-DA-Dependency Changes
   ,save_timestamp --FA-DA-Dependency Changes
   ,auth_timestamp --FA-DA-Dependency Changes
   ,product_processor --9NT1606_12_4_TrnCodeChanges start
   ,related_ac_entry_sr_no --9NT1606_12_4_TrnCodeChanges start
   ,dont_showin_stmt_fee--28088261_FCUBS14.1_TO_12.3_PAD_Changes ADDED
   ,product --product_code
 FROM
 FCBOV.ACTBS_HISTORY@FCRPTPRD
;
