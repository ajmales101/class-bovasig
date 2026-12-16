--------------------------------------------------------
--  DDL for Package Body ONLINE_DAILY_TRN
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."ONLINE_DAILY_TRN" is


--TODO DAILY_TRN_ONLINE TREBUIE STERS ZILNIC LA EOD ###############
--TODO DE INLOCUIT TABELE COMUNE CU EOD
--TODO IN OBPM_DET... PARTEA DE OBPM SA SE FACA TOT CU VIEW, SIMILAR CA IN JOB
--TODO DE TESTAT PE UAT O RULARE DE obpm_det_trn_as_tbl_online



procedure get_daily_trn_details_online is--ASTA O SA FIE APELATA DE JOB

  exceptie exception;
  wmesaj varchar2(4000);
  idproces number;
  bdate date;
  wsttm_dates fcbov.sttm_dates%rowtype;
  branch varchar2(3);
  wsystemparams bovsecurity.bv_system_parameters%rowtype;

  pidproces number;
  pdate date;
  puser varchar2(5);
  pbranch varchar2(3);

  isEodRunning varchar2(1);
BEGIN



  BEGIN
        select bv_processes_sq.nextval into idproces  from dual;
  END;



  begin
        select * into wsystemparams from bovsecurity.bv_system_parameters a;
  exception
         when no_data_found then
          wmesaj:='System parameters do not exist!';
         raise exceptie;
   end;

  begin
    select * into wsttm_dates from fcbov.sttm_dates a
     where (1=1)
     and 1= case when wsystemparams.system_type<>'TEST' and branch_code=wsystemparams.ho_branch_code then 1
              when wsystemparams.system_type='TEST' and branch_code=branch then 1
              else 0
              end;
     bdate:=wsttm_dates.PREV_WORKING_DAY;
  exception
    when no_data_found then
      wmesaj:='Banking date not found in fcbov.sttm_dates!';
      raise exceptie;
  end;

  --CHECK EOD
  isEodRunning:='Y';
  BEGIN
    SELECT 'N' INTO isEodRunning FROM BV_RUN_LOG WHERE LG_BANK_DATE=bdate and LG_PROGRAM='is_eod' and LG_DESC='End';
    isEodRunning:='N';
  exception
    when no_data_found then
    isEodRunning:='Y';
    when too_many_rows then
      isEodRunning:='N';
  END;

  if isEodRunning='Y' then
     wmesaj:='Ruleaza EOD';
     raise exceptie;

  end if;

  pidproces:=null;
  pdate:=null;
  puser:='admin';
  pbranch:=null;

  wmesaj:=ONLINE_DAILY_TRN.fcc_daily_trn_step1(pidproces,pdate,puser,pbranch);
  if wmesaj='OK' then
    commit;
  else
    raise exceptie;
  end if;



  pidproces:=null;
  pdate:=null;
  puser:='admin';
  pbranch:=null;

  wmesaj:=ONLINE_DAILY_TRN.fcc_daily_trn_step2(pidproces,pdate,puser,pbranch);
  if wmesaj='OK' then
    commit;
  else
    raise exceptie;
  end if;

  --GATA JOB

exception
  when exceptie then
  rollback;


   message_log
  (idproces
  ,2  --error
  ,'get_daily_trn_details_online'
  ,bdate
  ,wmesaj
  ,'admin'
  ,'ONLINE'
  ,null);

  --return wmesaj;
when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (idproces
  ,2  --error
  ,'get_daily_trn_details_online'
  ,bdate
  ,wmesaj
  ,'admin'
  ,'ONLINE'
  ,null);

end get_daily_trn_details_online;


function fcc_daily_trn_step1(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2 is

wmesaj varchar2(4000);
exceptie exception;

sqlstmt varchar2(4000);
wsystemparams bovsecurity.bv_system_parameters%rowtype;
wsttm_dates fcbov.sttm_dates%rowtype;
wmaxentrysr number;
wmintrndt date;

begin

EXECUTE IMMEDIATE 'ALTER SESSION DISABLE PARALLEL DML';

if pidproces is null then
 select bv_processes_sq.nextval into pidproces  from dual;
end if;

begin
  select * into wsystemparams from bovsecurity.bv_system_parameters a;
  exception
   when no_data_found then
        wmesaj:='System parameters do not exist!';
   raise exceptie;
end;

if wsystemparams.system_type<>'TEST' and wsystemparams.system_type<>'PROD' and wsystemparams.system_type<>'UAT' then
   wmesaj:='Error, system_type is not TEST, PROD or UAT!';
  raise exceptie;
end if;

if wsystemparams.system_type='TEST' then
   if pbranch is null then
     wmesaj:='Process cant have branch set to null on the TEST enviroment!';
     raise exceptie;
   end if;
else if wsystemparams.system_type='PROD' or wsystemparams.system_type='UAT' then
   if pbranch is not null then
       wmesaj:='Pbranch is not null on the PROD or UAT enviroment!';
       raise exceptie;
   end if;
end if;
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



  message_log
(pidproces
,1 --info
,'ONLINE_DAILY_TRN'
,pdate
,'Start'
,puser
,'ONLINE'
,'');


message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'Start'
,puser
,'ONLINE'
,'');


wmaxentrysr:=null;
SELECT MAX(ac_entry_sr_no) INTO wmaxentrysr FROM DAILY_TRN_ONLINE;--AM SCHIMBAT SA FIE TABELUL FINAL
if wmaxentrysr IS NULL then
  wmaxentrysr:=0;
end if;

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
where fcc.AC_ENTRY_SR_NO >= wmaxentrysr --## NEW DOAR TRANZACTIILE NOI DE LA ULTIMA RULARE
and nvl(fcc.delete_stat, 'N') <> 'D' --CPRD-10950 01.08.2024 Doru
and nvl(fcc.balance_upd, 'N') = 'U'  --CPRD-10950
and fcc.trn_code <> 'MGR'            --CPRD-10950
and 1=case when fcc.ac_ccy<>'EUR' and fcc.fcy_amount is null then 0--CPRD-10950 --adaugat pt excluderea tranzactiilor revaluation CPRD-1681
           else 1 end;
commit;

message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'END: Insert into STG_ACTB_DAILY_ONLINE_LOG'
,puser
,'ONLINE'
,'');

message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'START: Insert into STG_DAILY_TRN_ONLINE'
,puser
,'ONLINE'
,'');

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
, case
       when dl.TRN_CODE='N01'  then sitb_cm.dr_account
       else rtl.TXN_ACC end --TXN_ACC
, case
       when dl.TRN_CODE='N01'  then sitb_cm.dr_acc_ccy
       else rtl.TXN_CCY end --TXN_CCY
,rtl.TXN_AMOUNT --TXN_AMOUNT
, case
       when dl.TRN_CODE='N01'  then sitb_cm.cr_account
       else rtl.OFS_ACC end -- OFS_ACC
, case
       when dl.TRN_CODE='N01'  then sitb_cm.cr_acc_ccy
       else rtl.OFS_CCY end -- OFS_CCY
, case
       when dl.TRN_CODE='N01'  then sitb_cm.si_amt
       else rtl.OFS_AMOUNT end --OFS_AMOUNT
, case
       when dl.product in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE in ('SI') AND RECORD_STAT='O' AND AUTH_STAT ='A') and dl.trn_code='N01'
            then nvl(ISTBS_CONTRACTIS_ex.ex_rate, rtl.EXCH_RATE)
       when dl.product in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE in ('SI') AND RECORD_STAT='O' AND AUTH_STAT ='A')
            then nvl(ISTBS_CONTRACTIS.ex_rate, rtl.EXCH_RATE)
       else nvl(rtl.EXCH_RATE, dl.exch_rate) end --exch_rate
, case when dl.TRN_CODE='TDO'  then ''
    when dl.TRN_CODE='DDF' then ''
    when dl.TRN_CODE='CHC' then ''
    when dl.TRN_CODE='CHP' then ''
    when dl.TRN_CODE='F50' then  ''
    when dl.TRN_CODE='S01' then ''
    when dl.TRN_CODE='CQW' and dl.DRCR_IND='D' then ''
    when dl.TRN_CODE='EAC' then ''
    when dl.TRN_CODE='BCC' then ''
    when rtl.product_code='DDSA' then ''
    when dl.TRN_CODE='N01' then sitb_cm.internal_remarks
    when dl.product in (SELECT PRODUCT_CODE FROM fcbov.CSTM_PRODUCT
         WHERE MODULE = 'CG' AND PRODUCT_TYPE = 'OC' AND RECORD_STAT='O' AND AUTH_STAT ='A') and dl.drcr_ind='C'
         then cstb_cm.remarks
    when dl.product='LOCM' and dl.drcr_ind='C' then rt_m.remarks
    when dl.product='FTRQ' and dl.drcr_ind='C' then cstm_c_userdef.field_val_6
    when dl.product='PTSO' then nvl(rtl.NARRATIVE,cstb_additional_text.addl_text)
    when dl.trn_code='TAF' then nvl(rtl.NARRATIVE,cstb_additional_text.addl_text)
    when dl.module='DE' then nvl(rtl.NARRATIVE,cstb_additional_text.addl_text)
    when bv_template_details.tmpldet_template_id=11 and dl.TRN_CODE=bv_template_details.tmpldet_trn_code and dl.event='DSBR' then cltb.field_char_7
    when bv_template_details.tmpldet_template_id=12 and dl.TRN_CODE=bv_template_details.tmpldet_trn_code and dl.event='MLIQ' then cltb.field_char_7
    else rtl.NARRATIVE
  end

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
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case
      when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'
           then fcbov.ISTBS_CONTRACTIS.ORDERING_CUSTOMER2
      when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.ext_party_name else '' end
      when bv_template_details.tmpldet_template_id=4 then substr(to_char(t.cr_card_no),1,4)
          ||case when length(substr(to_char(t.cr_card_no),5,8))>0 then ' **** **** ' else '' end
                  ||substr(to_char(t.cr_card_no),13)
      when bv_template_details.tmpldet_template_id=5 and c.start_check_no is not null then  'CHEQUE(S) '||c.start_check_no|| case when c.start_check_no<>c.end_check_no then ' - '||c.end_check_no else '' end
      when bv_template_details.tmpldet_template_id=7 then 'Exchange Rate '||
           (case when substr(to_char(rtl.EXCH_RATE),1,1)='.' then '0'||to_char(rtl.EXCH_RATE) else to_char(rtl.EXCH_RATE) end)--sa afisez toate zecimalele
      when bv_template_details.tmpldet_template_id=10 then dl.related_account

  else ''
end
end --as details1 --as details1
--
,case
  when dl.trn_code='CQR' then 'Value date - '||to_char(dl.value_dt,'dd.mm.yyyy')
  when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case  when bv_template_details.tmpldet_template_id=3 then
             case when dl.trn_code='N03' and dl.module='SI' then
               ISTBS_CONTRACTIS.acc_ccy||' '||trim(to_char(ISTBS_CONTRACTIS.settlement_amt,'99,999,999,999,999,990.99'))||
               case when ISTBS_CONTRACTIS.ex_rate<>1 and ISTBS_CONTRACTIS.ex_rate is not null then ' Exchange Rate '||
               (case when substr(to_char(ISTBS_CONTRACTIS.ex_rate),1,1)='.' then '0'||to_char(ISTBS_CONTRACTIS.ex_rate) else to_char(ISTBS_CONTRACTIS.ex_rate) end)
               else '' end
             else ''
             end
    else ''
end
end
--as details2
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.PAYMENT_DETAILS1 else '' end
    else ''
   end
   else ''
end --as details3
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.PAYMENT_DETAILS2 else '' end
    else ''
   end
   else ''
end --as details4
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.PAYMENT_DETAILS3 else '' end
    else ''
   end
   else ''
end --as details5
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case
    when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.PAYMENT_DETAILS4 else '' end
    else ''
   end
   else ''
end --as details6
--
,
'' --as details7
--
,

'' --as details8
--
, puser
, sysdate
, pidproces
,case when dl.TRN_CODE='CQW' and rtl.product_code='LOCH' then rtl.dr_instrument_code
      when dl.TRN_CODE='CQW' and rtl.product_code='LOCM' then rtl.dr_instrument_code
      when dl.TRN_CODE='BCI' and rtl.product_code='BCSA' then ISTM_INSTR_TXN.instr_no
      when dl.TRN_CODE='BCQ' and rtl.product_code='BCSA' then ISTM_INSTR_TXN.instr_no
      when dl.TRN_CODE='DDI' and rtl.product_code='DDSA' then ISTM_INSTR_TXN.instr_no
      when dl.TRN_CODE='DDF' and rtl.product_code='DDSA' then ISTM_INSTR_TXN.instr_no
      when dl.TRN_CODE='BCI' and rtl.product_code='BCMI' then ''
      when dl.TRN_CODE='BCQ' and rtl.product_code='BCMI' then ''
      when dl.TRN_CODE='BCC' and rtl.product_code='BCMI' then ''
      when dl.TRN_CODE='CQW' and rtl.product_code='CQWL' then rtl.dr_instrument_code
      when dl.TRN_CODE='CQF' then rtl.dr_instrument_code
      when dl.TRN_CODE='BCC' then ISTM_INSTR_TXN.instr_no
      when dl.TRN_CODE='CQW' and rtl.product_code='CRCM' then rtl.dr_instrument_code
      else ISTM_INSTR_TXN.instr_no
      end --chq number
, Case when dl.TRN_CODE='TLQ' then dl.related_account
  when dl.TRN_CODE='N01' and drcr_ind='D' then sitb_cm.cr_account
  when dl.TRN_CODE='N01' and drcr_ind='C' then sitb_cm.dr_account
  when dl.TRN_CODE='N02' and drcr_ind='D' then sitb_cm.cr_account
  when dl.TRN_CODE='N02' and drcr_ind='C' then sitb_cm.dr_account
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
Left join (select * from (select c.*,row_number() over (partition by contract_ref_no order by version_no desc) rn
      from FCBOV.ISTM_INSTR_TXN  c) where rn=1
      )ISTM_INSTR_TXN on (ISTM_INSTR_TXN.contract_ref_no=dl.TRN_REF_NO)
Left join fcbov.CSTB_CC_PAYMENT_DTLS t ON (dl.TRN_REF_NO=t.trn_ref_no)
Left join fcbov.CATMS_STOP_PAYMENTS c on(dl.TRN_REF_NO=c.trn_ref_no
          and dl.ac_no=c.account
          and dl.ac_branch =c.branch)
Left join fcbov.ISTBS_CONTRACTIS on(ISTBS_CONTRACTIS.contract_ref_no=dl.TRN_REF_NO
          and ISTBS_CONTRACTIS.event_seq_no=dl.event_sr_no
          and ISTBS_CONTRACTIS.amount_tag= case when dl.trn_code='N03' and dl.module='SI' then 'AMT_EQV'
                                           else dl.amount_tag end)
left join ( select * from (select t.*,
                                  row_number() over (partition by t.contract_ref_no order by t.event_seq_no desc,nvl(t.ex_rate,0) desc) rn
                           from fcbov.ISTBS_CONTRACTIS t
                                    left join fcbov.cstb_contract tt on (t.contract_ref_no = tt.contract_ref_no and t.event_seq_no = tt.latest_event_seq_no)
                          )where rn=1
    )ISTBS_CONTRACTIS_ex
    on (ISTBS_CONTRACTIS_ex.contract_ref_no=dl.TRN_REF_NO
        and ISTBS_CONTRACTIS_ex.value_date=dl.value_dt
        )
Left join (select * from (select c.*,row_number() over (partition by contract_ref_no order by event_seq_no desc) rn --,event_seq_no
      from FCBOV.sitb_contract_master  c ) where rn=1 )  sitb_cm
      on (sitb_cm.contract_ref_no=dl.TRN_REF_NO)
Left join fcbov.cstb_clearing_master cstb_cm on (cstb_cm.REFERENCE_NO=dl.trn_ref_no)
Left join fcbov.DETB_RT_MIC_MASTER_EE_CU rt_m
      on (rt_m.ext_ref_no=rtl.xref and to_char(rt_m.cr_ac_no)=rtl.txn_acc and rt_m.cr_ac_brn=rtl.txn_branch)
Left join fcbov.ICTMS_ACC c on dl.AC_NO=c.acc
Left join (select * from (
      select field_val_6,contract_ref_no,row_number() over (partition by contract_ref_no order by version_no desc) as rn
       from fcbov.cstm_contract_userdef_fields
      ) where rn=1)cstm_c_userdef on (cstm_c_userdef.contract_ref_no=dl.trn_ref_no)

Left join fcbov.CSTBS_ADDL_TEXT cstb_additional_text on (dl.trn_ref_no=cstb_additional_text.reference_no
                                                              and dl.event_sr_no = cstb_additional_text.evnt_seq_no)
left join udevals on (dl.ac_branch||dl.ac_no=udevals.cond_key
           and dl.product=udevals.prod
           and dl.value_dt between udevals.ude_eff_dt
           and udevals.next_dt

           and 1 = (case when dl.value_dt=wsystemparams.fcc_start_date and dl.value_dt<udevals.next_dt then 1
                         when dl.value_dt<>wsystemparams.fcc_start_date and dl.value_dt>udevals.ude_eff_dt then 1
                    else 0 end )
           )
left join (select account_number,esn,field_char_7 from
            (select account_number,esn,field_char_7,row_number() over (partition by account_number,esn order by esn) rn
                from fcbov.cltb_account_event_userdef
            )where rn=1
           ) cltb on (cltb.account_number=dl.related_account and cltb.esn=dl.event_sr_no);

commit;



message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'END: Insert into STG_DAILY_TRN_ONLINE'
,puser
,'ONLINE'
,'');


message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'START: Insert into bovasig_phub.stg_actb_obpm_daily_log@phub'
,puser
,'ONLINE'
,'');

--pas 5 TRUNCATE tables  bovasig_phub.stg_actb_obpm_daily_log@phub  si bovasig.stg_obpm_trn_details


wmesaj:=bovasig_phub.TRUNCATE_stg_actb_obpm_daily_log@phub();
if wmesaj <> 'OK' then
    raise exceptie;
end if;


--pas 6 insert bovasig_phub.stg_actb_obpm_daily_log@phub
insert into bovasig_phub.stg_actb_obpm_daily_log@phub(
TRN_REF_NO
,AC_NO
,AC_ENTRY_SR_NO
,DATE_CREATED
,MODULE
,trn_ref_no_num
)
select
TRN_REF_NO
,AC_NO
,AC_ENTRY_SR_NO
,DATE_CREATED
,MODULE
,to_number(TRN_REF_NO)
from bovasig.STG_ACTB_DAILY_online_LOG
where (1=1)
and AC_ENTRY_SR_NO >= wmaxentrysr -- adaugam doar ce e nou
and module='PM'
and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$');
commit;

message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'END: Insert into bovasig_phub.stg_actb_obpm_daily_log@phub'
,puser
,'ONLINE'
,'');


--pas 7
message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'START: Insert into INSERT_OBPM_TRN_DETAILS@phub'
,puser
,'ONLINE'
,'');


wmesaj:=bovasig_phub.INSERT_OBPM_TRN_DETAILS@phub(pidproces,pdate);
if wmesaj <> 'OK' then
    raise exceptie;
end if;



message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'END: Insert into INSERT_OBPM_TRN_DETAILS@phub'
,puser
,'ONLINE'
,'');

---------------------------------------
--POPULARE DETALII OBPM

message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'START: INSERT_OBPM_utility_DETAILS'
,puser
,'ONLINE'
,'');

wmesaj:=bovasig_phub.INSERT_OBPM_utility_DETAILS@phub(pidproces,pdate);
if wmesaj <> 'OK' then
    raise exceptie;
end if;

message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'END: INSERT_OBPM_utility_DETAILS'
,puser
,'ONLINE'
,'');



---------------------------------------


message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'START: Insert into bovasig.stg_obpm_trn_details'
,puser
,'ONLINE'
,'');

execute immediate 'truncate table stg_obpm_trn_details';

--pas 8 --ADUCEM DATE DIN OPBM (VIEW)
insert into bovasig.stg_obpm_trn_details
(
txn_ref_no
,txn_arch_dt
,transfer_type
,tmpl_id
,screen
,db_cr
,cl_name
,brn
,ac_no
,join_ref_no
,txn_ccy
,txn_amount
,exch_rate
,ac_ccy
,unstr_info
,details1
,details2
,details3
,details4
,details5
,details6
,details7
,date_created
,txn_ref_no_char
)
select
txn_ref_no
,txn_arch_dt
,transfer_type
,tmpl_id
,screen
,db_cr
,cl_name
,brn
,ac_no
,join_ref_no
,txn_ccy
,txn_amount
,exch_rate
,ac_ccy
,unstr_info
,details1
,details2
,details3
,details4
,details5
,details6
,details7
,date_created
,to_char(txn_ref_no) as txn_ref_no_char
from bovasig_phub.stg_obpm_trn_details@phub;
commit;

message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'END: Insert into bovasig.stg_obpm_trn_details'
,puser
,'ONLINE'
,'');



message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'START: MERGE INTO STG_DAILY_TRN_ONLINE 1'
,puser
,'ONLINE'
,'');



MERGE INTO STG_DAILY_TRN_ONLINE a
using(select * from bovasig.stg_obpm_trn_details where tmpl_id IN (34,35,36,37,38,39)) baza
ON(a.trn_ref_no=baza.TXN_REF_NO_CHAR)
when matched then
     update set a.details1=baza.details1,
                a.details2=baza.details2,
                a.details3=baza.details3,
                a.details4=baza.details4,
                a.details5=baza.details5,
                a.details6=baza.details6,
                a.details7=baza.details7;
commit;
--------------------------------------------------
MERGE INTO STG_DAILY_TRN_ONLINE a
using(select * from bovasig.stg_obpm_trn_details  where tmpl_id not IN (34,35,36,37,38,39) )baza
ON(a.ac_no=baza.ac_no and a.branch_code=baza.brn and a.trn_ref_no=baza.TXN_REF_NO_CHAR)
when matched then
     update set a.details1=baza.details1,
                a.details2=baza.details2,
                a.details3=baza.details3,
                a.details4=baza.details4,
                a.details5=baza.details5,
                a.details6=baza.details6,
                a.details7=baza.details7,
                a.other_account=case when baza.tmpl_id in (26, 27) then baza.details7 else a.other_account end,
                a.account_designation=case when baza.tmpl_id in (26, 27) then baza.details1 else a.account_designation end;

commit;


message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'END: MERGE INTO STG_DAILY_TRN_ONLINE 1'
,puser
,'ONLINE'
,'');


--pas 9. merge-uri pe STG_DAILY_TRN_ONLINE

message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'START: MERGE INTO STG_DAILY_TRN_ONLINE 2'
,puser
,'ONLINE'
,'');


wmintrndt:=pdate;
begin
  select min(trn_dt) into wmintrndt from STG_ACTB_DAILY_LOG;
exception
  when others then wmintrndt:=pdate;
end;

if wmintrndt is null then wmintrndt:=pdate; end if;

merge into STG_DAILY_TRN_ONLINE t
using(
 Select /*+ parallel(8) */ t.account_no,
  t.ent_dt,
  t.amt,
  rtrim(xmlagg(xmlelement(e, t.check_no || ';')).extract('//text()'),',') as cheque_no
  from (
Select distinct account_no, ent_dt, amt, check_no
from(
with s1 as (select * from fcbov.fbtb_ovd_cu a where a.brn_ovddate >= wmintrndt)
    ,s2 as (select * from fcbov.ICTB_ENTRIES_HISTORY b where (1=1) and b.ent_dt >= wmintrndt and b.prod = 'CRCH')
 --   ,s3 as (select * from STG_ACTB_DAILY_LOG trn)
    select /*+ parallel(8) */ s1.account_no, s2.ent_dt, s2.amt, s1.check_no
    from s1 inner join s2 on (s1.brn_ovddate=s2.ent_dt and s1.account_no = s2.acc)
          --  inner join s3 on (s2.acc=s3.ac_no and s2.ent_dt=s3.trn_dt)
)
) t group by account_no, ent_dt, amt
)baza
on(t.ac_no=baza.account_no
  and t.trn_dt=baza.ent_dt
  and t.fcy_amount=baza.amt )
when matched then update
set details1=substr('CHQ NUMBER/S: '||baza.cheque_no,1,255)
where trn_code='CQR'
and event_code='ILIQ'
and details1 is null;
commit;



message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'END: MERGE INTO STG_DAILY_TRN_ONLINE 2'
,puser
,'ONLINE'
,'');


--populare account_designation cu ac_desc
merge into STG_DAILY_TRN_ONLINE trn
USING(
  select cust_ac_no, ac_desc
  from fcbov.sttms_cust_account
)baza
ON (
   trn.other_account=baza.cust_ac_no)
when matched then update
set
account_designation=baza.ac_desc
where (1=1)
and trn.trn_code in (select tmpldet_trn_code from bv_template_details --iau trn_code din template-ul populare details1 cu ac_no sau ac_design
    where tmpldet_status=1 and tmpldet_template_id in (8,9, 26, 27)
    UNION
     select 'TLQ' from dual
    UNION
     select 'ITS' from dual)
and dont_showin_stmt='N';
commit;

message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'START: Merge3 into STG_DAILY_TRN_ONLINE'
,puser
,'ONLINE'
,'');


--populare account_designation cu other_account
merge into STG_DAILY_TRN_ONLINE trn
USING(
SELECT * FROM (
  SELECT STBRANCH_CODE, STCUST_AC_NO, drbranch_code , DRCUST_AC_NO, ROW_NUMBER()
  OVER (PARTITION BY STBRANCH_CODE, STCUST_AC_NO, DRCUST_AC_NO ORDER BY drbranch_code) RN
  FROM (
  select distinct --iau conturile din tabela de holderi care au aceeasi holderi
  stanga.branch_code stbranch_code
  ,stanga.cust_ac_no stcust_ac_no
  ,dreapta.branch_code drbranch_code
  ,dreapta.cust_ac_no drcust_ac_no
  from
  (
    select branch_code, cust_ac_no, joint_holder_code, joint_holder_description
    from fcbov.sttm_ac_linked_entities a
  ) stanga,
  (
    select branch_code, cust_ac_no, joint_holder_code, joint_holder_description
    from fcbov.sttm_ac_linked_entities a
  ) dreapta
  where stanga.cust_ac_no <> dreapta.cust_ac_no
  and stanga.joint_holder_code=dreapta.joint_holder_code

  UNION

  select distinct --iau conturile cu acelasi cust_no
  conturi_stanga.branch_code stbranch_code
  ,conturi_stanga.cust_ac_no stcust_ac_no
  ,conturi_dreapta.branch_code drbranch_code
  ,conturi_dreapta.cust_ac_no drcust_ac_no
  from
  (
    select branch_code, cust_ac_no, cust_no
    from fcbov.sttm_cust_account a
  ) conturi_stanga,
  (
    select branch_code, cust_ac_no, cust_no
    from fcbov.sttm_cust_account a
  ) conturi_dreapta
  where conturi_stanga.cust_ac_no <> conturi_dreapta.cust_ac_no
  and conturi_stanga.cust_no=conturi_dreapta.cust_no

  UNION

  select distinct --iau conturile din tabela de holderi care au ca detinator pe codul de client al contului ac_no
  conturi_stanga.branch_code stbranch_code
  ,conturi_stanga.cust_ac_no stcust_ac_no
  ,conturi_dreapta.branch_code drbranch_code
  ,conturi_dreapta.cust_ac_no drcust_ac_no
  from
  (
    select branch_code, cust_ac_no, cust_no
    from fcbov.sttm_cust_account a
  ) conturi_stanga,
  (
    select branch_code, cust_ac_no, joint_holder_code, joint_holder_description
    from fcbov.sttm_ac_linked_entities a
  ) conturi_dreapta
  where conturi_stanga.cust_ac_no <> conturi_dreapta.cust_ac_no
  and conturi_stanga.cust_no=conturi_dreapta.joint_holder_code

  UNION

  select distinct --unul din holderii lui ac_no sunt holderi pt other_acc
  conturi_stanga.branch_code stbranch_code
  ,conturi_stanga.cust_ac_no stcust_ac_no
  ,conturi_dreapta.branch_code drbranch_code
  ,conturi_dreapta.cust_ac_no drcust_ac_no
  from
  (
    select branch_code, cust_ac_no, joint_holder_code, joint_holder_description
    from fcbov.sttm_ac_linked_entities a
  ) conturi_stanga,
  (
    select branch_code, cust_ac_no, cust_no
    from fcbov.sttm_cust_account a
  ) conturi_dreapta
  where conturi_stanga.cust_ac_no <> conturi_dreapta.cust_ac_no
  and conturi_dreapta.cust_no=conturi_stanga.joint_holder_code
)
) WHERE RN=1
)baza
ON (
  trn.branch_code=baza.stbranch_code
  And trn.ac_no=baza.stcust_ac_no
  And trn.other_account=baza.drcust_ac_no
)
when matched then update
set
trn.account_designation= trn.other_account
where  trn.trn_code in (select tmpldet_trn_code from bv_template_details --iau trn_code din template-ul populare details1 cu ac_no sau ac_design
    where tmpldet_status=1 and tmpldet_template_id in (8,9, 26, 27)
    UNION
     select 'TLQ' from dual
    UNION
     select 'ITS' from dual)
and dont_showin_stmt='N';
commit;


message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'END: Merge3 into STG_DAILY_TRN_ONLINE'
,puser
,'ONLINE'
,'');


message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'START: Populare STG_ONLINE_STMT_UTILITY_DETAILS'
,puser
,'ONLINE'
,'');

sqlstmt:='truncate table STG_ONLINE_STMT_UTILITY_DETAILS';
execute immediate sqlstmt;


--EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML';
--EXECUTE IMMEDIATE 'alter session set optimizer_features_enable=''11.2.0.4''';


--pas 10 Insert in bovasig.STG_ONLINE_OBPM_UTILITY_DETAILS

insert into bovasig.STG_ONLINE_OBPM_UTILITY_DETAILS
(
  txn_arch_dt
  ,txn_ref_no
  ,field_val
  ,user_ref_no
  ,date_created
  ,process
  ,bank_date
)
select
   txn_arch_dt
  ,txn_ref_no
  ,field_val
  ,user_ref_no
  ,date_created
  ,process
  ,bank_date
 from bovasig_phub.STG_OBPM_UTILITY_DETAILS@phub
 commit;


--pas 11 insert STG_ONLINE_STMT_UTILITY_DETAILS
insert into STG_ONLINE_STMT_UTILITY_DETAILS
(cust_ac_no,
xref,
trn_dt,
txn_amount,
txn_branch,
field_val,
maker_id,
drcr_ind,
field_position,
trn_code,
field_name,
ac_entry_sr_no,
created_by,
date_created
)
select /*+ PARALLEL(8) */
account_number ,
TRN_ref,
trn_date,
amount,
txn_branch,
UTILITY_PAYMENT_FIELDS,--field_val
maker_id,
DRCR_IND,
field_position,--field_position
trn_code,--trn_code
field_name,--field_name
ac_entry_sr_no ,
'admin', --user
sysdate--creat_la


 from(

select distinct p3.cust_ac_no account_number ,
p3.txn_branch txn_branch,
decode(drcr,'D','-','+') DRCR_IND,
p3.trn_date trn_date,
trim(to_char(nvl(p3.txn_amount,0),999999999.99)) amount,
 ccy,
 p3.maker_id maker_id,
  p3.field_val UTILITY_PAYMENT_FIELDS,
   trnref trn_ref,
p3.xref contract ,field_position,field_name, ac_entry_sr_no  , trn_code

from
(
---PC data
select a.cust_ac_no,
b.trn_ref_no xref,
b.trn_dt trn_date,
a.txn_amount txn_amount,
a.branch_of_input txn_branch,
a.payment_details_1||a.payment_details_2||a.payment_details_3||a.payment_details_4||' '||a.cpty_name field_val,
1 field_position,
'' field_name,
a.maker_id,
'' cust_name,
'' fieldtype,
b.trn_ref_no trnref,
b.ac_ccy ccy,
drcr_ind drcr,
b.ac_entry_sr_no,
b.trn_code
from fcbov.pctb_contract_master a, STG_DAILY_TRN_ONLINE b
where b.trn_dt=pdate
and b.trn_ref_no=a.prod_ref_no
and a.cust_ac_no=b.ac_no
and b.delete_stat<>'D'

UNION ALL

select b.ac_no,
b.trn_ref_no xref,
b.trn_dt trn_date,
b.lcy_amount txn_amount,
b.branch_code txn_branch,
a.field_val,
1 field_position,
'' field_name,
a.user_ref_no,
'' cust_name,
'' fieldtype,
b.trn_ref_no trnref,
b.ac_ccy ccy,
b.drcr_ind drcr,
b.ac_entry_sr_no,
b.trn_code
from
STG_DAILY_TRN_ONLINE b
inner join STG_ONLINE_OBPM_UTILITY_DETAILS a on (b.trn_ref_no = a.txn_ref_no)
where b.trn_dt=pdate
and b.delete_stat<>'D'

UNION ALL

-- RT data
select  p1.cust_ac_no cust_ac_no,
p1.xref,
p1.trn_date,
casa.txn_amount txn_amount,
casa.branch_code txn_branch,
p1.field_val,
p1.field_position field_position,
field_name,
casa.maker_id,
cust.full_name  ,type_field
,casa.trn_ref_no trnref,casa.txn_ccy ccy, 'C' drcr, e.ac_entry_sr_no , e.trn_code trn_code
                 from
                 (
                 select a.cust_ac_no cust_ac_no,a.xref xref,a.trn_date trn_date,
                 a.num_field_name field_name,to_char(a.num_field_val) field_val,
                 b.template_name template_name,c.field_position field_position,'Num' type_field
                 from fcbov.sttm_template_num_rt_ee_cu a, fcbov.sttm_cust_account_custom b, fcbov.STTM_TEMPLATE_NUM_EE_CU c
                 where a.cust_ac_no=b.cust_ac_no
                 and b.template_name=c.template_name
                 and a.num_field_name=c.field_name
                 union all
                 select a.cust_ac_no cust_ac_no,a.xref xref,a.trn_date trn_date,
                 a.text_field_name field_name,a.text_field_val field_val,
                 b.template_name template_name,c.field_position field_position,'Text' type_field
                 from fcbov.STTM_TEMPLATE_TEXT_RT_EE_CU a, fcbov.sttm_cust_account_custom b, fcbov.STTM_TEMPLATE_text_EE_CU c
                 where a.cust_ac_no=b.cust_ac_no
                 and b.template_name=c.template_name
                 and a.text_field_name=c.field_name
                 union all
                 select a.cust_ac_no cust_ac_no,
                 a.xref xref,
                 a.trn_date trn_date,
                 a.date_field_name field_name,
                 to_char(a.date_field_val,'dd/mm/yyyy') field_val,
                 b.template_name template_name,
                 c.field_position field_position,
                 'Date' type_field
                 from fcbov.STTM_TEMPLATE_DATE_RT_EE_CU a, fcbov.sttm_cust_account_custom b,
                  fcbov.STTM_TEMPLATE_date_EE_CU c
                 where a.cust_ac_no=b.cust_ac_no
                 and b.template_name=c.template_name
                 and a.date_field_name=c.field_name
                 ) p1,
                 fcbov.detb_rtl_teller casa,fcbov.sttm_customer cust,
                 fcbov.sttm_cust_account custacc
                 ,STG_DAILY_TRN_ONLINE e
       where e.trn_dt=pdate
       and p1.xref=casa.xref
       and casa.record_stat='A'
       AND casa.auth_stat='A'
          and p1.cust_ac_no=custacc.cust_ac_no
          and cust.customer_no=custacc.cust_no
          and p1.xref=e.EXTERNAL_REF_NO
UNION ALL
--CLEARING DATA
select p1.cust_ac_no,
a.xref,
p1.trn_date,
a.instrument_amt txn_amount,
a.txn_branch txn_branch,
p1.field_val ,
p1.field_position,
p1.field_name,
a.maker_id maker_id,
cust.full_name,
type_field,
reference_no,
instrument_ccy,
DRCR_IND DRCR ,
ac_entry_sr_no,
trn_code
FROM
(
  select a.cust_ac_no cust_ac_no,
  a.xref xref,
  a.trn_date trn_date,
  a.num_field_name field_name,
  to_char(a.num_field_val) field_val,
  b.template_name template_name,
  c.field_position field_position,
  'Num' type_field
  from FCBOV.sttm_template_num_rt_ee_cu a, FCBOV.sttm_cust_account_custom b, FCBOV.STTM_TEMPLATE_NUM_EE_CU c
  where a.cust_ac_no=b.cust_ac_no
  and b.template_name=c.template_name
  and a.num_field_name=c.field_name

  union all

  select a.cust_ac_no cust_ac_no,
  a.xref xref,
  a.trn_date trn_date,
  a.text_field_name field_name,
  a.text_field_val field_val,
  b.template_name template_name,
  c.field_position field_position,
  'Text' type_field
  from FCBOV.STTM_TEMPLATE_TEXT_RT_EE_CU a, FCBOV.sttm_cust_account_custom b, FCBOV.STTM_TEMPLATE_text_EE_CU c
  where a.cust_ac_no=b.cust_ac_no
  and b.template_name=c.template_name
  and a.text_field_name=c.field_name

  union all

  select a.cust_ac_no cust_ac_no,
  a.xref xref,
  a.trn_date trn_date,
  a.date_field_name field_name,
  to_char(a.date_field_val,'dd/mm/yyyy') field_val,
  b.template_name template_name,
  c.field_position field_position,
  'Date' type_field
  from FCBOV.STTM_TEMPLATE_DATE_RT_EE_CU a, FCBOV.sttm_cust_account_custom b
  , FCBOV.STTM_TEMPLATE_date_EE_CU c
  where a.cust_ac_no=b.cust_ac_no
  and b.template_name=c.template_name
  and a.date_field_name=c.field_name
) p1, FCBOV.cstb_clearing_master a,
FCBOV.sttm_cust_account c,
STG_DAILY_TRN_ONLINE e,
fcbov.sttm_customer cust
where (1=1)
and e.trn_dt=pdate
and p1.xref=a.xref
and a.record_stat='O'
AND a.auth_stat='A'
and p1.cust_ac_no=c.cust_ac_no
and p1.xref=e.EXTERNAL_REF_NO
and cust.customer_no=c.cust_no


UNION ALL

-- SITB data
select p2.cust_ac_no cust_ac_no,p2.xref,dlog.trn_dt trn_date,
decode(dlog.ac_ccy,'EUR',dlog.lcy_amount,dlog.fcy_amount) txn_amount,
substr(p2.xref,1,3) txn_branch,
p2.field_val,
p2.field_position,
field_name,
dlog.user_id maker_id,
cl.full_name  ,type_field
,dlog.trn_ref_no trnref,dlog.ac_ccy ccy, dlog.drcr_ind drcr, dlog.ac_entry_sr_no  , dlog.trn_code trn_code
from
                 (select a.cust_ac_no cust_ac_no,
                    a.contract_ref_no xref,
                    a.text_field_name field_name,
                    a.text_field_val field_val,
                    b.template_name template_name,
                    c.field_position field_position,
                    'Text' type_field
                 from (select * from (select t.*,row_number() over(partition by contract_ref_no,text_field_name order by event_seq_no desc) rn --cust_ac_no
                 from fcbov.SITB_TEMPLATE_TEXT_EE_CU t) where rn=1) a,
                 fcbov.sttm_cust_account_custom b ,
                 fcbov.STTM_TEMPLATE_text_EE_CU c
                      where a.cust_ac_no=b.cust_ac_no
                      and b.template_name=c.template_name
                      and a.text_field_name=c.field_name

                      union all

                      select a.cust_ac_no cust_ac_no,a.contract_ref_no xref,a.num_field_name field_name,
                      to_char(a.num_field_val) field_val,b.template_name template_name,c.field_position field_position,'Num' type_field
                      from fcbov.SITB_TEMPLATE_NUM_EE_CU a, fcbov.sttm_cust_account_custom b, fcbov.STTM_TEMPLATE_NUM_EE_CU c
                      where a.cust_ac_no=b.cust_ac_no
                      and b.template_name=c.template_name
                      and a.num_field_name=c.field_name
                      and a.event_seq_no=(select max(event_seq_no) from fcbov.SITB_TEMPLATE_NUM_EE_CU where a.contract_ref_no=contract_ref_no and a.num_field_name=num_field_name)

                      union all

                      select a.cust_ac_no cust_ac_no,a.contract_ref_no xref,a.date_field_name field_name,
                      to_char(a.date_field_val,'dd/mm/yyyy') field_val,b.template_name template_name,c.field_position field_position,'Date' type_field
                      from fcbov.SITB_TEMPLATE_DATE_EE_CU a, fcbov.sttm_cust_account_custom b, fcbov.STTM_TEMPLATE_DATE_EE_CU c
                      where a.cust_ac_no=b.cust_ac_no
                      and b.template_name=c.template_name
                      and a.date_field_name=c.field_name
                      and a.event_seq_no=(select max(event_seq_no)
                      from fcbov.SITB_TEMPLATE_DATE_EE_CU where a.contract_ref_no=contract_ref_no and a.date_field_name=date_field_name)
 ) p2,
                      fcbov.sttm_customer cl,
                      fcbov.sttm_cust_account acc,
                      STG_DAILY_TRN_ONLINE dlog
                      where dlog.trn_dt=pdate
                      and p2.xref=dlog.trn_ref_no
                      and p2.cust_ac_no=acc.cust_ac_no
                      and cl.customer_no=acc.cust_no



) p3
);--- tranzactii utilitati
commit;

message_log
(pidproces
,1
,'fcc_daily_trn_step1'
,pdate
,'END: Insert into STG_ONLINE_STMT_UTILITY_DETAILS'
,puser
,'ONLINE'
,'');


EXECUTE IMMEDIATE 'ALTER SESSION DISABLE PARALLEL DML';





--populare coloane detalii

message_log
(pidproces
,1
,'fcc_daily_trn_step1'
,pdate
,'START: merge into STG_DAILY_TRN_ONLINE'
,puser
,'ONLINE'
,'');

merge into STG_DAILY_TRN_ONLINE t
using (
select distinct cust_ac_no,
xref,
trn_dt,
txn_amount,
txn_branch,
t1.field_val as det1,
t2.field_val as det2,
t3.field_val as det3,
t4.field_val as det4,
t5.field_val as det5,
maker_id,
drcr_ind,
trn_code,
t.ac_entry_sr_no
from STG_ONLINE_STMT_UTILITY_DETAILS t
left join (select field_val,ac_entry_sr_no from STG_ONLINE_STMT_UTILITY_DETAILS where field_position=1 )t1 on (t.ac_entry_sr_no=t1.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from STG_ONLINE_STMT_UTILITY_DETAILS where field_position=2 )t2 on (t.ac_entry_sr_no=t2.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from STG_ONLINE_STMT_UTILITY_DETAILS where field_position=3 )t3 on (t.ac_entry_sr_no=t3.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from STG_ONLINE_STMT_UTILITY_DETAILS where field_position=4 )t4 on (t.ac_entry_sr_no=t4.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from STG_ONLINE_STMT_UTILITY_DETAILS where field_position=5 )t5 on (t.ac_entry_sr_no=t5.ac_entry_sr_no)

order by cust_ac_no,t.ac_entry_sr_no
) baza
on(t.ac_no=baza.cust_ac_no
   and t.ac_entry_sr_no=baza.ac_entry_sr_no
   )
when matched then update
set util_details1=baza.det1,
util_details2=baza.det2,
util_details3=baza.det3,
util_details4=baza.det4,
util_details5=baza.det5,
utility_account_flag='Y';
commit;

message_log
(pidproces
,1
,'fcc_daily_trn_step1'
,pdate
,'END: merge into STG_DAILY_TRN_ONLINE'
,puser
,'ONLINE'
,'');


message_log
(pidproces
,1 --info
,'fcc_daily_trn_step1'
,pdate
,'End'
,puser
,'ONLINE'
,'');


return 'OK';


exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'fcc_daily_trn_step1'
  ,pdate
  ,wmesaj
  ,puser
  ,'ONLINE'
  ,'');


  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'fcc_daily_trn_step1'
  ,pdate
  ,wmesaj
  ,puser
  ,'ONLINE'
  ,'');


  return wmesaj;

end fcc_daily_trn_step1;
----------------------------------------------------

function fcc_daily_trn_step2(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2 is

wmesaj varchar2(4000);
exceptie exception;
vrowcount number;

--sqlstmt varchar2(4000);
wsystemparams bovsecurity.bv_system_parameters%rowtype;
wsttm_dates fcbov.sttm_dates%rowtype;

begin


EXECUTE IMMEDIATE 'ALTER SESSION DISABLE PARALLEL DML';
if pidproces is null then
 select bv_processes_sq.nextval into pidproces  from dual;
end if;

--verific parametrii de sistem
begin
  select * into wsystemparams from bovsecurity.bv_system_parameters a;
  exception
   when no_data_found then
        wmesaj:='System parameters do not exist!';
   raise exceptie;
end;

if wsystemparams.system_type<>'TEST' and wsystemparams.system_type<>'PROD' and wsystemparams.system_type<>'UAT' then
   wmesaj:='Error, system_type is not TEST, PROD or UAT!';
  raise exceptie;
end if;

if wsystemparams.system_type='TEST' then
   if pbranch is null then
     wmesaj:='Process cant have branch set to null on the TEST enviroment!';
     raise exceptie;
   end if;
else if wsystemparams.system_type='PROD' or wsystemparams.system_type='UAT' then
   if pbranch is not null then
       wmesaj:='Pbranch is not null on the PROD or UAT enviroment!';
       raise exceptie;
   end if;
end if;
end if;

if wsystemparams.fcc_start_date is null then --verific daca data la care incepe sa ruleze pe flex este null
  wmesaj:='bv_system_parameters.FCC_START_DATE is null!';
  raise exceptie;
end if;

--iau data bancara pentru branch-ul specificat sau 301
begin
  select * into wsttm_dates from fcbov.sttm_dates a
   where (1=1)
   and 1= case when wsystemparams.system_type<>'TEST' and branch_code=wsystemparams.ho_branch_code then 1
            when wsystemparams.system_type='TEST' and branch_code=pbranch then 1
            else 0
            end;
  --iau data bancara care s-a schimbat, sa fie la toate procesele la fel
  pdate:=wsttm_dates.today; --.today;
exception
  when no_data_found then
    wmesaj:='Banking date not found in fcbov.sttm_dates!';
    raise exceptie;
end;


message_log
(pidproces
,1 --info
,'fcc_daily_trn_step2'
,pdate
,'Start'
,puser
,'ONLINE'
,'');



--update STG_DAILY_TRN_ONLINE final_details cu details
update STG_DAILY_TRN_ONLINE
set
final_details1=details1,
final_details2=details2,
final_details3=details3,
final_details4=details4,
final_details5=details5,
final_details6=details6,
final_details7=details7,
final_details8=details8;
commit;

--FT = FTDTRONL - funds transafer
--SI = STANDING INSTRUCTION
--populare pe details1 si 2 cu ac_no sau ac_desig daca este aat,n01 sau f01, sa se populeze pentru toate cazurile, chiar daca nu e utility


update STG_DAILY_TRN_ONLINE t
set final_details1= trim(substr(account_designation,1,35))
,final_details2 = case when drcr_ind='D' and nvl(exch_rate,1)<>1 and trn_code<>'N02'
    then 'Exchange Rate: '||
      case when substr(to_char(exch_rate),1,1)='.' then '0'||to_char(exch_rate) else to_char(exch_rate) end
      ||' '||ofs_ccy||' '||trim(to_char(ofs_amount,'99,999,999,999,999,990.99'))
    else final_details2
    end
where (1=1)
and 1= case when product_code in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE in ('SI','FT') AND RECORD_STAT='O' AND AUTH_STAT ='A'/*pentru SIDTRONL si FTDTRONL*/) then 1
    when product_code='FTRQ' then 1
    when product_code ='24TA' then 1
    when product_code ='24PB' then 1
    when product_code ='24TP' then 1
    when module ='PM' then 1
    else 0
    end
and trn_code in (select tmpldet_trn_code from bv_template_details --iau trn_code din template-ul populare details1 cu ac_no sau ac_design
    where tmpldet_status=1 and tmpldet_template_id in (8,9, 26, 27))
;
commit;


update STG_DAILY_TRN_ONLINE t
set final_details1= case when account_designation is not null then 'From Term Account '||trim(substr(account_designation,1,35)) else final_details1 end
where trn_code='TLQ'
and drcr_ind='C';
commit;


--update final_details1
update STG_DAILY_TRN_ONLINE t
set t.final_details1='From Account '||trim(substr(t.account_designation,1,35))
where t.trn_code='ITS'
and t.drcr_ind='C'
and t.account_designation is not null;
commit;


--populare restul detaliile pentru AAT, N01 si drcr_ind='D'
merge into STG_DAILY_TRN_ONLINE t
using(
  select * from STG_DAILY_TRN_ONLINE
  where drcr_ind='C'
  and trn_code in ('AAT','N01','24A','24B','24T')
)baza
ON (baza.trn_ref_no=t.trn_ref_no
  and t.module=baza.module
  and t.trn_code=baza.trn_code
  and t.trn_dt=baza.trn_dt
  and t.product_code=baza.product_code
  and t.event_code=baza.event_code
  and t.event_sr_no=baza.event_sr_no
  )
when matched then update
set
t.final_details3=case
  when nvl(t.utility_account_flag,'N')='N' and nvl(baza.utility_account_flag,'N')='Y' then baza.util_details1
  when nvl(t.utility_account_flag,'N')='Y' and nvl(baza.utility_account_flag,'N')='N' then t.util_details1
  else final_details3
  end
,t.final_details4=case
  when nvl(t.utility_account_flag,'N')='N' and nvl(baza.utility_account_flag,'N')='Y' then baza.util_details2
  when nvl(t.utility_account_flag,'N')='Y' and nvl(baza.utility_account_flag,'N')='N' then t.util_details2
  else final_details4
  end
,t.final_details5=case
  when nvl(t.utility_account_flag,'N')='N' and nvl(baza.utility_account_flag,'N')='Y' then baza.util_details3
  when nvl(t.utility_account_flag,'N')='Y' and nvl(baza.utility_account_flag,'N')='N' then t.util_details3
  else final_details5
  end
,t.final_details6=case
  when nvl(t.utility_account_flag,'N')='N' and nvl(baza.utility_account_flag,'N')='Y' then baza.util_details4
  when nvl(t.utility_account_flag,'N')='Y' and nvl(baza.utility_account_flag,'N')='N' then t.util_details4
  else final_details6
  end
,t.final_details7=case
  when nvl(t.utility_account_flag,'N')='N' and nvl(baza.utility_account_flag,'N')='Y' then baza.util_details5
  when nvl(t.utility_account_flag,'N')='Y' and nvl(baza.utility_account_flag,'N')='N' then t.util_details5
  else final_details7
  end

where t.trn_code in ('AAT','N01','24A','24B','24T')
and drcr_ind='D'
and 1= case when product_code in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE = 'SI' AND RECORD_STAT='O' AND AUTH_STAT ='A') then 1
    when product_code='FTRQ' then 1
    when product_code ='24TA' then 1
    when product_code ='24PB' then 1
    when product_code ='24TP' then 1
    else 0
    end
and not exists (select account_number from bv_stmt_utility_except s where status='1' and t.ac_no=s.account_number)
;
commit;


--populare detalii finale cu detaliile de pe utility
merge into STG_DAILY_TRN_ONLINE t
using(
select  ac_entry_sr_no from STG_DAILY_TRN_ONLINE t1
where  not exists (select account_number from bv_stmt_utility_except s where status='1' and t1.ac_no=s.account_number)

and nvl(t1.utility_account_flag,'N')='Y'
) baza
ON (t.ac_entry_sr_no=baza.ac_entry_sr_no)
when matched then update
set ---fac update cu detaliile pe utility
final_details1=case when product_code='LOCH' and drcr_ind='C' then util_details1
  when product_code='CHDP' then util_details1
  when product_code='CHWL' then util_details1
  when product_code='MSCD' then util_details1
  when product_code='MSCC' then util_details1
  else final_details1
end ,--as det1
final_details2=case when product_code='LOCH' and drcr_ind='C' then util_details2
  when product_code='CHDP' then util_details2
  when product_code='CHWL' then util_details2
  when product_code='MSCD' then util_details2
  when product_code='MSCC' then util_details2
  when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details1
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details1
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details1
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details1
  else final_details2
end ,--as det2
final_details3=case when product_code='LOCH' and drcr_ind='C' then util_details3
  when product_code='CHDP' then util_details3
  when product_code='CHWL' then util_details3
  when product_code='MSCD' then util_details3
  when product_code='MSCC' then util_details3
  when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details2
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details2
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details2
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details2
  else final_details3
end ,--as det3
final_details4=case when product_code='LOCH' and drcr_ind='C' then util_details4
  when product_code='CHDP' then util_details4
  when product_code='CHWL' then util_details4
  when product_code='MSCD' then util_details4
  when product_code='MSCC' then util_details4
  when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details3
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details3
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details3
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details3
  else final_details4
end ,--as det4
final_details5=case when product_code='LOCH' and drcr_ind='C' then util_details5
  when product_code='CHDP' then util_details5
  when product_code='CHWL' then util_details5
  when product_code='MSCD' then util_details5
  when product_code='MSCC' then util_details5
  when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details4
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details4
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details4
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details4
  else final_details5
end, -- as det5
final_details6 = case when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details5
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details5
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details5
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details5
  else final_details6
end --as det6
;
commit;


--populare detalii utility
merge into STG_DAILY_TRN_ONLINE t
using (SELECT PRODUCT_CODE FROM fcbov.CSTM_PRODUCT WHERE MODULE = 'CG' AND PRODUCT_TYPE = 'OC' AND RECORD_STAT='O' AND AUTH_STAT ='A')baza
on (t.product_code=baza.product_code)
when matched then update
set
t.final_details1=t.util_details1,
t.final_details2=t.util_details2,
t.final_details3=t.util_details3,
t.final_details4=t.util_details4,
t.final_details5=t.util_details5
where nvl(t.utility_account_flag,'N')='Y' --este cont utility
and not exists (select account_number from bv_stmt_utility_except s where status='1' and t.ac_no=s.account_number)
;
commit;


--populare detalii
merge into STG_DAILY_TRN_ONLINE t
using (SELECT PRODUCT_CODE FROM fcbov.CSTM_PRODUCT WHERE MODULE = 'SI' AND RECORD_STAT='O' AND AUTH_STAT ='A')baza
on (t.product_code=baza.product_code)
when matched then update
set
t.final_details2=t.util_details1,
t.final_details3=t.util_details2,
t.final_details4=t.util_details3,
t.final_details5=t.util_details4,
t.final_details6=t.util_details5
where nvl(t.utility_account_flag,'N')='Y' --este cont utility
and t.drcr_ind='C'
and t.trn_code='N01'
and not exists (select account_number from bv_stmt_utility_except s where status='1' and t.ac_no=s.account_number)--nu este in tabela din CSIT-2942
;
commit;


execute immediate 'truncate table ac_entry_online';


message_log
(pidproces
,1 --info
,'fcc_daily_trn_step2'
,pdate
,'START: Insert into DAILY_TRN_ONLINE'
,puser
,'ONLINE'
,'');


--##TODO DE STERS LA EOD#########
INSERT INTO DAILY_TRN_ONLINE
(process_number,
ac_no,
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
cheque_number,
other_account,
account_designation,
related_account,
related_customer,
event_code,
details1,
details2,
details3,
details4,
details5,
details6,
details7,
details8,
dont_showin_stmt,
ic_bal_inclusion,
bank_date,
date_created,
created_by,
delete_stat,
balance_upd,
product_code,
util_details1,
util_details2,
util_details3,
util_details4,
util_details5,
final_details1,
final_details2,
final_details3,
final_details4,
final_details5,
final_details6,
final_details7,
final_details8,
user_id,
utility_account_flag,
event_sr_no,
amount_tag,
ft_payment_details1,
addl_text,
save_timestamp,
auth_timestamp)

SELECT
process_number,
ac_no,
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
cheque_number,
other_account,
account_designation,
related_account,
related_customer,
event_code,
details1,
details2,
details3,
details4,
details5,
details6,
details7,
details8,
dont_showin_stmt,
ic_bal_inclusion,
bank_date,
date_created,
created_by,
delete_stat,
balance_upd,
product_code,
util_details1,
util_details2,
util_details3,
util_details4,
util_details5,
final_details1,
final_details2,
final_details3,
final_details4,
final_details5,
final_details6,
final_details7,
final_details8,
user_id,
utility_account_flag,
event_sr_no,
amount_tag,
ft_payment_details1,
addl_text,
save_timestamp,
auth_timestamp
FROM
STG_DAILY_TRN_ONLINE;


vrowcount := SQL%ROWCOUNT;

COMMIT;

execute immediate 'truncate table bovasig.stg_delete_stat_d';

--CPRD-10950 sterg tranzactiile cu status='D'
insert into bovasig.stg_delete_stat_D (
AC_ENTRY_SR_NO
)
select
AC_ENTRY_SR_NO
from fcbov.ACTB_DAILY_LOG
where nvl(delete_stat, 'N') = 'D';
commit;

delete from bovasig.daily_trn_online trn
where trn.AC_ENTRY_SR_NO in (select AC_ENTRY_SR_NO from bovasig.stg_delete_stat_D);
commit;

insert into ac_entry_online(ac_entry_sr_no)
select
max(ac_entry_sr_no)
from STG_DAILY_TRN_ONLINE;
commit;


message_log
(pidproces
,1 --info
,'fcc_daily_trn_step2'
,pdate
,'END: Rows inserted into DAILY_TRN_ONLINE: ' || vrowcount
,puser
,'ONLINE'
,'');



message_log
(pidproces
,1 --info
,'fcc_daily_trn_step2'
,pdate
,'End'
,puser
,'ONLINE'
,'');


  message_log
(pidproces
,1 --info
,'ONLINE_DAILY_TRN'
,pdate
,'End'
,puser
,'ONLINE'
,'');

return 'OK';


exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'fcc_daily_trn_step2'
  ,pdate
  ,wmesaj
  ,puser
  ,'ONLINE'
  ,'');

  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'fcc_daily_trn_step2'
  ,pdate
  ,wmesaj
  ,puser
  ,'ONLINE'
  ,'');

  return wmesaj;
end fcc_daily_trn_step2;


end ONLINE_DAILY_TRN;

/
