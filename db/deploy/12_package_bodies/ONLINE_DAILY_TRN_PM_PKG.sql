--------------------------------------------------------
--  DDL for Package Body ONLINE_DAILY_TRN_PM_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."ONLINE_DAILY_TRN_PM_PKG" is


--TODO DAILY_TRN_ONLINE TREBUIE STERS ZILNIC LA EOD ###############
--TODO DE INLOCUIT TABELE COMUNE CU EOD
--TODO IN OBPM_DET... PARTEA DE OBPM SA SE FACA TOT CU VIEW, SIMILAR CA IN JOB
--TODO DE TESTAT PE UAT O RULARE DE obpm_det_trn_as_tbl_online

function fcc_daily_trn_step1(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2 is

wmesaj varchar2(4000);
exceptie exception;

sqlstmt varchar2(4000);
wsystemparams bovsecurity.bv_system_parameters%rowtype;
wsttm_dates fcbov.sttm_dates%rowtype;
wmintrndt date;

begin

EXECUTE IMMEDIATE 'ALTER SESSION DISABLE PARALLEL DML';

if pidproces is null then
 select BV_PROCESSES_ONLINE_SQ.nextval into pidproces  from dual;
end if;



if wsystemparams.fcc_start_date is null then
  wmesaj:='bv_system_parameters.FCC_START_DATE is null!';
  raise exceptie;
end if;

begin
  select * into wsttm_dates from fcbov.sttm_dates a
   where (1=1)
   and 1= case when wsystemparams.system_type<>'TEST' and branch_code=wsystemparams.ho_branch_code then 1
            when wsystemparams.system_type='TEST' and branch_code=pbranch then 1
            else 0
            end;

   pdate:=wsttm_dates.today;
exception
  when no_data_found then
    wmesaj:='Banking date not found in fcbov.sttm_dates!';
    raise exceptie;
end;



  message_online_log
(pidproces
,1 --info
,'ONLINE_DAILY_TRN_PM_PKG'
,pdate
,'Start'
,puser
,'ONLINE'
);


message_online_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'Start'
,puser
,'ONLINE'
);


/*wmaxentrysr:=null;
SELECT MAX(ac_entry_sr_no) INTO wmaxentrysr FROM DAILY_TRN_ONLINE;--AM SCHIMBAT SA FIE TABELUL FINAL
if wmaxentrysr IS NULL then
  wmaxentrysr:=0;
end if;*/

execute immediate 'truncate table STG_ACTB_DAILY_ONLINE_LOG';

--pas2: insert-ul in STG_ACTB_DAILY_ONLINE_LOG (iau tranzactiile conturilor curente din fcc_orion)
insert into STG_ACTB_DAILY_ONLINE_LOG(module,
trn_ref_no,
event_sr_no,
event,
ac_entry_sr_no,
ac_branch,
ac_no,
ac_ccy,
drcr_ind,
trn_code,
amount_tag,
fcy_amount,
exch_rate,
lcy_amount,
related_customer,
related_account,
related_reference,
mis_flag,
mis_head,
trn_dt,
value_dt,
txn_init_date,
financial_cycle,
period_code,
instrument_code,
batch_no,
curr_no,
user_id,
bank_code,
avldays,
balance_upd,
type,
auth_id,
print_stat,
auth_stat,
category,
cust_gl,
distributed,
node,
delete_stat,
on_line,
updact,
node_sr_no,
netting_ind,
ib,
flg_position_status,
glmis_update_flag,
product_accrual,
glmis_update_status,
vdbal_update_flag,
product,
glmis_val_upd_flag,
external_ref_no,
processed_flag,
mis_spread,
cust_gl_update,
dont_showin_stmt,
ic_bal_inclusion,
aml_exception,
orig_pnl_gl,
stmt_dt,
entry_seq_no,
il_bvt_processed,
virtual_ac_no,
claim_amount,
save_timestamp,
auth_timestamp,
grp_ref_no,
rel_event_sr_no,
product_processor,
related_ac_entry_sr_no,
bank_date,
date_created,
created_by)
select --fcc.*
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
fcc.RELATED_REFERENCE,
fcc.MIS_FLAG,
fcc.MIS_HEAD,
fcc.TRN_DT,
fcc.VALUE_DT,
fcc.TXN_INIT_DATE,
fcc.FINANCIAL_CYCLE,
fcc.PERIOD_CODE,
fcc.INSTRUMENT_CODE,
fcc.BATCH_NO,
fcc.CURR_NO,
fcc.USER_ID,
fcc.BANK_CODE,
fcc.AVLDAYS,
fcc.BALANCE_UPD,
fcc.TYPE,
fcc.AUTH_ID,
fcc.PRINT_STAT,
fcc.AUTH_STAT,
fcc.CATEGORY,
fcc.CUST_GL,
fcc.DISTRIBUTED,
fcc.NODE,
fcc.DELETE_STAT,
fcc.ON_LINE,
fcc.UPDACT,
fcc.NODE_SR_NO,
fcc.NETTING_IND,
fcc.IB,
fcc.FLG_POSITION_STATUS,
fcc.GLMIS_UPDATE_FLAG,
fcc.PRODUCT_ACCRUAL,
fcc.GLMIS_UPDATE_STATUS,
fcc.VDBAL_UPDATE_FLAG,
fcc.PRODUCT,
fcc.GLMIS_VAL_UPD_FLAG,
fcc.EXTERNAL_REF_NO,
fcc.PROCESSED_FLAG,
fcc.MIS_SPREAD,
fcc.CUST_GL_UPDATE,
fcc.DONT_SHOWIN_STMT,
fcc.IC_BAL_INCLUSION,
fcc.AML_EXCEPTION,
fcc.ORIG_PNL_GL,
fcc.STMT_DT,
fcc.ENTRY_SEQ_NO,
fcc.IL_BVT_PROCESSED,
fcc.VIRTUAL_AC_NO,
fcc.CLAIM_AMOUNT,
fcc.SAVE_TIMESTAMP,
fcc.AUTH_TIMESTAMP,
fcc.GRP_REF_NO,
fcc.REL_EVENT_SR_NO,
fcc.PRODUCT_PROCESSOR,
fcc.RELATED_AC_ENTRY_SR_NO,
pdate,
sysdate,
nvl(puser,'admin')
from fcbov.ACTB_DAILY_LOG fcc
inner join fcbov.sttm_cust_account fcb
on (fcc.ac_no=fcb.cust_ac_no)
/*left join (select a.*, b.tmpldet_trn_code, b.tmpldet_template_id from bv_templates a, bv_template_details b where a.tmpl_id=b.TMPLDET_TEMPLATE_ID and b.tmpldet_status='1') bv_template_details
          on (fcc.TRN_CODE=bv_template_details.tmpldet_trn_code
              and fcc.module like bv_template_details.like_module
              and fcc.module not like bv_template_details.not_like_module
              and 1=
              case
               when TMPL_DB_CR is null then 1
               when TMPL_DB_CR is not null and fcc.drcr_ind=TMPL_DB_CR then 1 else 0
              end
             \* and 1=
              case
               when bv_template_details.transfer_type='%' then 1
               when bv_template_details.transfer_type=PSTB_OUT_TXN_C.transfer_type then 1
               when bv_template_details.transfer_type=PSTB_OUT_TXN_B.transfer_type then 1
               when bv_template_details.transfer_type=PSTB_IN_ISO_TXN_C.TRANSFER_TYPE then 1
               when bv_template_details.transfer_type=PSTB_IN_ISO_TXN_B.TRANSFER_TYPE then 1

               else 0
             end*\ ---asta trebuie aici
)*/
where fcc.AC_ENTRY_SR_NO not in (select ac_entry_sr_no from bovasig.DAILY_TRN_ONLINE) --## NEW DOAR TRANZACTIILE NOI DE LA ULTIMA RULARE
and nvl(fcc.delete_stat, 'N') <> 'D' --CPRD-10950 01.08.2024 Doru
and nvl(fcc.balance_upd, 'N') = 'U'  --CPRD-10950
and fcc.trn_code <> 'MGR'--CPRD-10950
and module='PM'                
and 1=case when fcc.ac_ccy<>'EUR' and fcc.fcy_amount is null then 0--CPRD-10950 --adaugat pt excluderea tranzactiilor revaluation CPRD-1681
           else 1 end;
commit;

message_online_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'END: Insert into STG_ACTB_DAILY_ONLINE_LOG'
,puser
,'ONLINE'
);

message_online_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'START: Insert into STG_DAILY_TRN_ONLINE'
,puser
,'ONLINE'
);

--pas3: truncate STG_DAILY_TRN_ONLINE (structura ca stg_transactions, contine tranzactiile din ziua curenta)

execute immediate 'truncate table STG_DAILY_TRN_ONLINE';

--pas4: insertul in STG_DAILY_TRN_ONLINE
INSERT INTO STG_DAILY_TRN_ONLINE
(ac_no,
branch_code,
module,
trn_ref_no,
ac_entry_sr_no,
ac_ccy,
trn_code,
trn_dt,
value_dt,
fcy_amount,
lcy_amount,
drcr_ind,
external_ref_no,
txn_acc,
txn_ccy,
txn_amount,
ofs_acc,
ofs_ccy,
ofs_amount,
exch_rate,
narrative,
trn_desc,
details1,
details2,
details3,
details4,
details5,
details6,
details7,
details8,
created_by,
date_created,
process_number,
cheque_number,
other_account,
related_account,
related_customer,
event_code,
dont_showin_stmt,
bank_date,
IC_BAL_INCLUSION,
delete_stat,
BALANCE_UPD,
product_code,
user_id,
event_sr_no,
amount_tag,
FT_payment_details1,
addl_text,
save_timestamp,
auth_timestamp
)
with udevals as (select nvl(rate,0)+nvl(amt,0) as suma,cond_key,ude_eff_dt,prod
  ,lead(ude_eff_dt,1,to_date('01.01.3000','dd.mm.yyyy')) over (partition by cond_key,prod order by ude_eff_dt asc ) as next_dt
  from fcbov.ictb_udevals
  where ude_id='INTEREST_RATE')
select dl.ac_no
, dl.ac_branch
, dl.module
, dl.TRN_REF_NO
, dl.AC_ENTRY_SR_NO
, dl.AC_CCY
, dl.TRN_CODE
, dl.TRN_DT
, dl.VALUE_DT
, case when dl.AC_CCY='EUR' then dl.LCY_AMOUNT
  else  dl.FCY_AMOUNT end
, dl.LCY_AMOUNT
, dl.DRCR_IND
, dl.EXTERNAL_REF_NO
,'' --TXN_ACC
,''--TXN_CCY
,rtl.TXN_AMOUNT --TXN_AMOUNT
,'' -- OFS_ACC
,'' -- OFS_CCY
,'' --OFS_AMOUNT
,'' --exch_rate
,rtl.NARRATIVE
, case when dl.TRN_CODE='ITS' and dl.DRCR_IND='D'
and ictm.maturity_date is not null
and exists( select 1 from STG_ACTB_DAILY_ONLINE_LOG pp
    where dl.ac_no=pp.ac_no
    and pp.value_dt<>ictm.int_start_date
    AND TO_CHAR(pp.value_dt,'DD/MM/YYYY')=TO_CHAR(dl.value_dt,'DD/MM/YYYY')
    and pp.trn_code='ITS'
    and dl.lcy_amount=pp.lcy_amount
    and pp.drcr_ind='C')

and not exists (select 1 from STG_ACTB_DAILY_ONLINE_LOG pp
    where dl.trn_ref_no=pp.trn_ref_no
    AND TO_CHAR(pp.value_dt,'DD/MM/YYYY')=TO_CHAR(dl.value_dt,'DD/MM/YYYY')
    and pp.trn_code='ITS'
    and dl.lcy_amount=pp.lcy_amount
    and pp.drcr_ind='C'
    and pp.ac_no<>dl.ac_no
    and pp.CUST_GL='A')
        then 'REVERSAL OF INTEREST EARNED '||rtrim(to_char(udevals.suma,'FM99,999,999,999,999,990.99999'),'.')||'%'
when dl.TRN_CODE='ITS'
    and dl.DRCR_IND='D'
    and ictm.maturity_date is not null
    then 'INTEREST TRANSFERRED TO ACCOUNT'
when dl.TRN_CODE='ITS' and dl.DRCR_IND='C' and ictm.maturity_date is not null
    then 'INTEREST EARNED '||rtrim(to_char(udevals.suma,'FM99,999,999,999,999,990.99999'),'.')||'%'
when dl.TRN_CODE='TLQ'
    and dl.DRCR_IND='D'
    and ictm.maturity_date is not null
    AND   exists (SELECT a.ac_no FROM STG_ACTB_DAILY_ONLINE_LOG a
      where a.drcr_ind='C'
      and a.trn_dt=dl.trn_dt
      and a.lcy_amount=dl.lcy_amount
      and a.trn_ref_no=dl.trn_ref_no
      and a.ac_no=dl.ac_no)
         then 'TERM DEPOSIT PARTIAL REDEMPTION - TRANSFER TO ACCOUNT'
when dl.TRN_CODE='TLQ' and dl.DRCR_IND='D' and ictm.maturity_date is not null then 'TERM DEPOSIT LIQUIDATION'
when dl.TRN_CODE='TLQ' and dl.DRCR_IND='C' and dl.external_ref_no is null and ictm.maturity_date is not null then 'TERM DEPOSIT RENEWAL'
when dl.TRN_CODE='TLQ' and dl.DRCR_IND='C' and dl.external_ref_no is NOT null and ictm.maturity_date is not null then 'DEPOSIT TOP UP'
when dl.EVENT='DEBK' and dl.DRCR_IND='C' and ictm.maturity_date is not null  then 'INITIAL DEPOSIT'
when dl.EVENT='DTOP' and dl.DRCR_IND='C'  and ictm.maturity_date is not null then 'DEPOSIT TOP UP'
when dl.EVENT='INIT' and dl.DRCR_IND='D' and dl.TRN_CODE='CLA' and s.record_stat<>'C' and ictm.maturity_date is not null  then 'TERM DEPOSIT PARTIAL REDEMPTION - TRANSFER TO ACCOUNT'

else STTM_TRN_CODE.TRN_DESC end
,'' as details1 
--
,'' as details2
--
,'' as details3
--
,'' as details4
--
,'' as details5
--
, '' as details6
--
,'' as details7
--
,'' as details8
--
, puser
, sysdate
, pidproces
,''--chq number
, Case 
  When drcr_ind='D' then nvl(rtl.ofs_acc, dl.related_account)
  When drcr_ind='C' then nvl(rtl.txn_acc, dl.related_account)
  Else null
  End as other_account --other account
,dl.related_account
,dl.related_customer
,dl.event --event_code
,dont_showin_stmt
,pdate --bank_date
,dl.IC_BAL_INCLUSION
,dl.delete_stat
,dl.BALANCE_UPD
,dl.product
,dl.user_id
,dl.event_sr_no
,dl.amount_tag
,''
,cstb_additional_text.addl_text
,dl.save_timestamp
,dl.auth_timestamp
FROM STG_ACTB_DAILY_ONLINE_LOG dl
inner join fcbov.sttm_cust_account s on(dl.ac_no=s.cust_ac_no )
Left join FCBOV.STTM_TRN_CODE  ON (STTM_TRN_CODE.TRN_CODE=dl.TRN_CODE)
left join (select a.*, b.tmpldet_trn_code, b.tmpldet_template_id from bv_templates a, bv_template_details b where a.tmpl_id=b.TMPLDET_TEMPLATE_ID and b.tmpldet_status='1' and b.not_like_module like 'PM' ) bv_template_details
          on (dl.TRN_CODE=bv_template_details.tmpldet_trn_code
              and dl.module like bv_template_details.like_module
              --and dl.module not like 'PM' --CPRD-8257
              and dl.module not like bv_template_details.not_like_module
              and 1=
              case
               when TMPL_DB_CR is null then 1
               when TMPL_DB_CR is not null and dl.drcr_ind=TMPL_DB_CR then 1 else 0
              end

)
Left join FCBOV.DETB_RTL_TELLER rtl ON (dl.TRN_REF_NO=rtl.TRN_REF_NO)
left join fcbov.ICTMS_ACC ictm on (dl.ac_no=ictm.acc and dl.ac_branch=ictm.brn)
Left join fcbov.CATMS_STOP_PAYMENTS c on(dl.TRN_REF_NO=c.trn_ref_no
          and dl.ac_no=c.account
          and dl.ac_branch =c.branch)
Left join fcbov.ICTMS_ACC c on dl.AC_NO=c.acc
Left join fcbov.CSTBS_ADDL_TEXT cstb_additional_text on (dl.trn_ref_no=cstb_additional_text.reference_no
                                                              and dl.event_sr_no = cstb_additional_text.evnt_seq_no)
left join udevals on (dl.ac_branch||dl.ac_no=udevals.cond_key
           and dl.product=udevals.prod
           and dl.value_dt between udevals.ude_eff_dt
           and udevals.next_dt

           and 1 = (case when dl.value_dt=wsystemparams.fcc_start_date and dl.value_dt<udevals.next_dt then 1
                         when dl.value_dt<>wsystemparams.fcc_start_date and dl.value_dt>udevals.ude_eff_dt then 1
                    else 0 end )
           );

commit;



message_online_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'END: Insert into STG_DAILY_TRN_ONLINE'
,puser
,'ONLINE'
);

  return wmesaj;

end fcc_daily_trn_step1;

end ONLINE_DAILY_TRN_PM_PKG;

/
