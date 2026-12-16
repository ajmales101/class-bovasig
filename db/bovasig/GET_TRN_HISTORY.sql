--------------------------------------------------------
--  DDL for Function GET_TRN_HISTORY
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."GET_TRN_HISTORY" (pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2 is

wmesaj varchar2(4000);
exceptie exception;

sqlstmt varchar2(4000);
wsystemparams bovsecurity.bv_system_parameters%rowtype;
wsttm_dates bv_sttm_dates%rowtype; --fcbov.sttm_dates
--wcnt number;

begin
/*
ia tranzactiile din history care nu sunt in bv_all_ac_entries
creata 15.04.2020 (copy la get_daily_trn_test si actualizata cu get_daily_log)

creat de: carmen

15.04.2020
am creat functia asta, sa fie scoasa din pachet (statementgen_adhoc)
-actualizata cu get_daily_trn
-nu foloseste history din baza de raportare
-nu folosesc tabele din baza de raportare

--am comentat insertu in stg_trn_to_insert pt ca l-am facut de mana
*/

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
if pdate is null then --il dau eu sau ilia din tabel
  begin
    select * into wsttm_dates from bv_sttm_dates a
     where (1=1)
     and 1= case when wsystemparams.system_type<>'TEST' and branch_code=wsystemparams.ho_branch_code then 1
              when wsystemparams.system_type='TEST' and branch_code=pbranch then 1
              else 0
              end;
    --iau data bancara care s-a schimbat, sa fie la toate procesele la fel
    pdate:=wsttm_dates.prev_working_day; --.today;
  exception
    when no_data_found then
      wmesaj:='Banking date not found in fcbov.sttm_dates!';
      raise exceptie;
  end;
end if;

--pdate:=pdate-1; --doar se afiseaza in bv_run_log, nu se foloseste in alta parte, si este data bancara-1
--(sa fie aceeasi data bancara la toate procesele la o rulare)

message_log
(pidproces
,1 --info
,'get_trn_history'
,pdate
,'Start'
,puser
,''
,'');

--pasul 0, fac o copie a tabelului stg_actb_daily_log
--nu mai sterg, sa avem tranzactiile daca ruleaza cu eroare!!!
--sqlstmt:='truncate table STG_ACTB_DAILY_LOG_PREV_DAY';
--execute immediate sqlstmt;

insert into STG_ACTB_DAILY_LOG_PREV_DAY(module,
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
created_by,
id_proces
) select module,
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
        created_by,
        pidproces
 from STG_ACTB_DAILY_LOG;
commit;

/*
sqlstmt:='drop table stg_trn_to_insert';-- sterg tabela daca exista
begin
  execute immediate sqlstmt;
exception
  when others then
    null;
end;
--creez tabela temporara care contine tranzactiile care lipsesc din bv_all_ac_entries
sqlstmt:='create table stg_trn_to_insert
as (select * from fcbov.actb_history
  where ac_Entry_Sr_no in (
  select t.ac_entry_sr_no from fcbov.actb_history t
  inner join fcbov.sttm_cust_account s on (s.cust_ac_no = t.ac_no)

  minus

  select ac_entry_sr_no from bv_all_ac_entries
  )
)';--adaugata 03.02.2020
begin
  execute immediate sqlstmt;
exception
  when others then
    return 'Cant create table stg_trn_to_insert.';
end;

*/
--pas1: truncate STG_ACTB_DAILY_LOG
sqlstmt:='truncate table STG_ACTB_DAILY_LOG';
execute immediate sqlstmt;


--pas2: insert-ul in STG_ACTB_DAILY_LOG (iau tranzactiile conturilor curente din fcc_orion)
insert into STG_ACTB_DAILY_LOG(module,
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
null,--fcc.AVLDAYS,
'U',--fcc.BALANCE_UPD,
fcc.TYPE,
fcc.AUTH_ID,
fcc.PRINT_STAT,
null,--fcc.AUTH_STAT,
fcc.CATEGORY,
fcc.CUST_GL,
null,--fcc.DISTRIBUTED,
null,--fcc.NODE,
' ',--fcc.DELETE_STAT,
null,--fcc.ON_LINE,
null,--fcc.UPDACT,
null,--fcc.NODE_SR_NO,
null,--fcc.NETTING_IND,
fcc.IB,
fcc.FLG_POSITION_STATUS,
fcc.GLMIS_UPDATE_FLAG,
fcc.PRODUCT_ACCRUAL,
null,--fcc.GLMIS_UPDATE_STATUS,
null,--fcc.VDBAL_UPDATE_FLAG,
fcc.PRODUCT,
fcc.GLMIS_VAL_UPD_FLAG,
fcc.EXTERNAL_REF_NO,
null,--fcc.PROCESSED_FLAG,
null,--fcc.MIS_SPREAD,
null,--fcc.CUST_GL_UPDATE,
fcc.DONT_SHOWIN_STMT,
fcc.IC_BAL_INCLUSION,
fcc.AML_EXCEPTION,
fcc.ORIG_PNL_GL,
fcc.STMT_DT,
fcc.ENTRY_SEQ_NO,
null,--fcc.IL_BVT_PROCESSED,
fcc.VIRTUAL_AC_NO,
fcc.CLAIM_AMOUNT,
fcc.SAVE_TIMESTAMP,
fcc.AUTH_TIMESTAMP,
fcc.GRP_REF_NO,
null,--fcc.REL_EVENT_SR_NO,
fcc.PRODUCT_PROCESSOR,
fcc.RELATED_AC_ENTRY_SR_NO,
pdate,
sysdate,
nvl(puser,'admin')
/*from fcbov.actb_history fcc --fcbov.ACTB_DAILY_LOG@fcrptprd fcc
inner join fcbov.sttm_cust_account fcb --@fcrptprd
on (fcc.ac_no=fcb.cust_ac_no)
where trn_dt=pdate;*/
from stg_trn_to_insert fcc; --tabela temporara care contine toate tranzactiile care lipsesc din bv_all_Ac_entries
commit;


--pas3: truncate stg_trn_daily_log (structura ca stg_transactions, contine tranzactiile din ziua curenta)
sqlstmt:='truncate table stg_trn_daily_log';
execute immediate sqlstmt;

--pas4: insertul in stg_trn_daily_log
INSERT INTO STG_TRN_DAILY_LOG(ac_no,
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
--future_trn_flag, --am scos coloana din tabelul acesta!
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
FT_payment_details1, --adaugat 04.10.2019 -- pentru CORONA
addl_text --adaugat 12.03.2020 -- pentru CORONA
)
with udevals as (select nvl(rate,0)+nvl(amt,0) as suma,cond_key,ude_eff_dt,prod
  ,lead(ude_eff_dt,1,to_date('01.01.3000','dd.mm.yyyy')) over (partition by cond_key,prod order by ude_eff_dt asc ) as next_dt
  from fcbov.ictb_udevals
  where ude_id='INTEREST_RATE')  --adaugat 10.10.2019 pentru CUAT-608 si 1801
 --am creat o noua coloana cu urmatoare ude_eff_dt si cand iau linia din tabel, trebuie ca value_dt sa fie intre ude_eff_dt si urm valoare
 --dar strict mai mare decat ude_eff_dt (linia cu cea mai mare ude_eff_dt, dar ude_eff_dt < value_date!)

select dl.ac_no
, dl.ac_branch --casa.Branch_Code
, dl.module
, dl.TRN_REF_NO
, dl.AC_ENTRY_SR_NO
, dl.AC_CCY
, dl.TRN_CODE
, dl.TRN_DT
, dl.VALUE_DT ---modificat 01.11.2019 sa ia doar din daily_log
, case when dl.AC_CCY='EUR' then dl.LCY_AMOUNT
  else  dl.FCY_AMOUNT end
, dl.LCY_AMOUNT
, dl.DRCR_IND
, dl.EXTERNAL_REF_NO
, case when dl.TRN_CODE='F01'  then FTTBS_CONTRACT_MASTER.dr_account
       when dl.TRN_CODE='N01'  then sitb_cm.dr_account
       else rtl.TXN_ACC end --TXN_ACC
, case when dl.TRN_CODE='F01'  then FTTBS_CONTRACT_MASTER.dr_ccy
       when dl.TRN_CODE='N01'  then sitb_cm.dr_acc_ccy
       else rtl.TXN_CCY end --TXN_CCY
, case when dl.TRN_CODE='F01'  then FTTBS_CONTRACT_MASTER.dr_amount
       --when dl.TRN_CODE='N01'  then sitb_cm.dr_amt
       else rtl.TXN_AMOUNT end --TXN_AMOUNT
, case when dl.TRN_CODE='F01'  then FTTBS_CONTRACT_MASTER.cr_account
       when dl.TRN_CODE='N01'  then sitb_cm.cr_account
       else rtl.OFS_ACC end -- OFS_ACC
, case when dl.TRN_CODE='F01'  then FTTBS_CONTRACT_MASTER.cr_ccy
       when dl.TRN_CODE='N01'  then sitb_cm.cr_acc_ccy
       else rtl.OFS_CCY end -- OFS_CCY
, case when dl.TRN_CODE='F01' then FTTBS_CONTRACT_MASTER.cr_amount
       when dl.TRN_CODE='N01'  then sitb_cm.si_amt
       else rtl.OFS_AMOUNT end --OFS_AMOUNT
, case when dl.TRN_CODE='F01' then FTTBS_CONTRACT_MASTER.exchange_rate
       when dl.product in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE in ('SI') AND RECORD_STAT='O' AND AUTH_STAT ='A') and dl.trn_code='N01'
            then nvl(ISTBS_CONTRACTIS_ex.ex_rate, rtl.EXCH_RATE) --pentru CUAT-792
       when dl.product in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE in ('SI') AND RECORD_STAT='O' AND AUTH_STAT ='A')
            then nvl(ISTBS_CONTRACTIS.ex_rate, rtl.EXCH_RATE) --pentru CUAT-792
       else nvl(rtl.EXCH_RATE, dl.exch_rate) end --exch_rate
, case when dl.TRN_CODE='TDO'  then ''
    when dl.TRN_CODE='DDF' then ''
    when dl.TRN_CODE='CHC' then ''
    when dl.TRN_CODE='CHP' then ''
    when dl.TRN_CODE='F50' then  ''
    when dl.TRN_CODE='S01' then ''
    when dl.TRN_CODE='CQW' and dl.DRCR_IND='D' then '' --pentru CSIT-3810
    when dl.TRN_CODE='EAC' then '' --pentru CSIT-4011
    when dl.TRN_CODE='BCC' then '' --pentru CSIT-3665
    when rtl.product_code='DDSA' then '' -- pentru CSIT-3665, pentru toate trn_code din ecranul 1014 sa nu se completeze narrative
    when dl.TRN_CODE='N01' then sitb_cm.internal_remarks --pentru CSIT-4538
    when dl.product in (SELECT PRODUCT_CODE FROM fcbov.CSTM_PRODUCT
         WHERE MODULE = 'CG' AND PRODUCT_TYPE = 'OC' AND RECORD_STAT='O' AND AUTH_STAT ='A') and dl.drcr_ind='C'
         then cstb_cm.remarks --pentru CUAT-481 si CUAT-482
    when dl.product='LOCM' and dl.drcr_ind='C' then rt_m.remarks --pentru CUAT-426
    when dl.product='FTRQ' and dl.drcr_ind='C' then cstm_c_userdef.field_val_6 --pentru CUAT-356
    when dl.product='PTSO' then nvl(rtl.NARRATIVE,cstb_additional_text.addl_text) --addl_text pentru CUAT-756
    when dl.trn_code='TAF' then nvl(rtl.NARRATIVE,cstb_additional_text.addl_text) --pentru CUAT-1763 --pentru ecranul DEDJNLON sa puna Additional Text daca exista --dl.product='0000'
    when dl.module='DE' then nvl(rtl.NARRATIVE,cstb_additional_text.addl_text) --pentru CPRD-260 --additional text daca module=DE
    else rtl.NARRATIVE --modificat pentru CUAT-1231
  end --Narrative
, case when dl.TRN_CODE='ITS' and dl.DRCR_IND='D'
and ictm.maturity_date is not null --adaugat pentru CUAT-746 --doar pt TD trebuie sa se faca case-ul, pentru CASA trebuie sa intre pe else
and exists( select 1 from fcbov.actb_history pp --stg_actb_daily_log pp -- fcbov.actb_daily_log@fcrptprd pp --cred ca trebuie sa iau din history
    where dl.ac_no=pp.ac_no
    and pp.value_dt<>ictm.int_start_date
    AND TO_CHAR(pp.value_dt,'DD/MM/YYYY')=TO_CHAR(dl.value_dt,'DD/MM/YYYY')
    and pp.trn_code='ITS'
    and dl.lcy_amount=pp.lcy_amount
    and pp.drcr_ind='C')
    /* Anna-Maria*/
and not exists (select 1 from fcbov.actb_history pp --stg_actb_daily_log pp -- fcbov.actb_daily_log@fcrptprd pp
    where dl.trn_ref_no=pp.trn_ref_no
    AND TO_CHAR(pp.value_dt,'DD/MM/YYYY')=TO_CHAR(dl.value_dt,'DD/MM/YYYY')
    and pp.trn_code='ITS'
    and dl.lcy_amount=pp.lcy_amount
    and pp.drcr_ind='C'
    and pp.ac_no<>dl.ac_no
    and pp.CUST_GL='A')
        then 'REVERSAL OF INTEREST EARNED '||rtrim(to_char(udevals.suma,'FM99,999,999,999,999,990.99999'),'.')||'%' --modificat 31.10.2019 pt CUAT-608
when dl.TRN_CODE='ITS'
    and dl.DRCR_IND='D'
    and ictm.maturity_date is not null --adaugat pentru CUAT-746
    then 'INTEREST TRANSFERRED TO ACCOUNT'
when dl.TRN_CODE='ITS' and dl.DRCR_IND='C' and ictm.maturity_date is not null --adaugat pentru CUAT-746
    then 'INTEREST EARNED '||rtrim(to_char(udevals.suma,'FM99,999,999,999,999,990.99999'),'.')||'%'
when dl.TRN_CODE='TLQ'
    and dl.DRCR_IND='D'
    and ictm.maturity_date is not null --adaugat pentru CUAT-746
    AND   exists (SELECT a.ac_no FROM fcbov.actb_history a --stg_actb_daily_log a --fcbov.actb_daily_log@ a
      where a.drcr_ind='C'
      and a.trn_dt=dl.trn_dt
      and a.lcy_amount=dl.lcy_amount
      and a.trn_ref_no=dl.trn_ref_no
      and a.ac_no=dl.ac_no)
         then 'TERM DEPOSIT PARTIAL REDEMPTION - TRANSFER TO ACCOUNT'
when dl.TRN_CODE='TLQ' and dl.DRCR_IND='D' and ictm.maturity_date is not null then 'TERM DEPOSIT LIQUIDATION' ----adaugat pentru CUAT-746
when dl.TRN_CODE='TLQ' and dl.DRCR_IND='C' and dl.external_ref_no is null and ictm.maturity_date is not null then 'TERM DEPOSIT RENEWAL'
when dl.TRN_CODE='TLQ' and dl.DRCR_IND='C' and dl.external_ref_no is NOT null and ictm.maturity_date is not null then 'DEPOSIT TOP UP'
when dl.EVENT='DEBK' and dl.DRCR_IND='C' and ictm.maturity_date is not null  then 'INITIAL DEPOSIT'
when dl.EVENT='DTOP' and dl.DRCR_IND='C'  and ictm.maturity_date is not null then 'DEPOSIT TOP UP'
when dl.EVENT='INIT' and dl.DRCR_IND='D' and dl.TRN_CODE='CLA' and s.record_stat<>'C' and ictm.maturity_date is not null  then 'TERM DEPOSIT PARTIAL REDEMPTION - TRANSFER TO ACCOUNT'

else STTM_TRN_CODE.TRN_DESC end --trn_desc --modificat cf. mailul de la Teo Macovei: 13.08.2019 (Term deposit)
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=1 and dl.DRCR_IND='D' then cm.txn_ccy||' '||trim(to_char(cm.actual_amount,'99,999,999,999,999,990.99'))||
          case when cm.exch_rate<>1 and cm.exch_rate is not null then 'Exchange Rate '||--trim(to_char(cm.exch_rate,'99,999,999,999,999,990.9999'))
               (case when substr(to_char(cm.exch_rate),1,1)='.' then '0'||to_char(cm.exch_rate) else to_char(cm.exch_rate) end)--sa afisez toate zecimalele
            else ''
          end
      when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
           then fcbov.ISTBS_CONTRACTIS.ORDERING_CUSTOMER2
      when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.ext_party_name else cm.cpty_name end
      when bv_template_details.tmpldet_template_id=4 then substr(to_char(t.cr_card_no),1,4)
          ||case when length(substr(to_char(t.cr_card_no),5,8))>0 then ' **** **** ' else '' end
                  ||substr(to_char(t.cr_card_no),13)
      when bv_template_details.tmpldet_template_id=5 and c.start_check_no is not null then  'CHEQUE(S) '||c.start_check_no|| case when c.start_check_no<>c.end_check_no then ' - '||c.end_check_no else '' end
      when bv_template_details.tmpldet_template_id=6 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.ULT_BENEFICIARY2
      when bv_template_details.tmpldet_template_id=7 then 'Exchange Rate '||--trim(to_char(rtl.EXCH_RATE,'99,999,999,999,999,990.9999'))
           (case when substr(to_char(rtl.EXCH_RATE),1,1)='.' then '0'||to_char(rtl.EXCH_RATE) else to_char(rtl.EXCH_RATE) end)--sa afisez toate zecimalele
      when bv_template_details.tmpldet_template_id=10 then dl.related_account --pentru pct 3 din mail --modificat 14.01.2020
  else ''
  end
else ''
end --as details1
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=1 and dl.DRCR_IND='D' then cm.PAYMENT_DETAILS_1
       when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
             then 'Original Amt: '||FTTBS_CONTRACT_MASTER.dr_ccy||' '||trim(to_char(FTTBS_CONTRACT_MASTER.dr_amount,'99,999,999,999,999,990.99'))
       when bv_template_details.tmpldet_template_id=3 then
             case when dl.trn_code='N03' and dl.module='SI' then
               ISTBS_CONTRACTIS.acc_ccy||' '||trim(to_char(ISTBS_CONTRACTIS.settlement_amt,'99,999,999,999,999,990.99'))||
               case when ISTBS_CONTRACTIS.ex_rate<>1 and ISTBS_CONTRACTIS.ex_rate is not null then ' Exchange Rate '||
               (case when substr(to_char(ISTBS_CONTRACTIS.ex_rate),1,1)='.' then '0'||to_char(ISTBS_CONTRACTIS.ex_rate) else to_char(ISTBS_CONTRACTIS.ex_rate) end)
               else '' end
             else
               cm.txn_ccy||' '||trim(to_char(cm.actual_amount,'99,999,999,999,999,990.99'))||
               case when cm.exch_rate<>1 and cm.exch_rate is not null then ' Exchange Rate '||--trim(to_char(cm.exch_rate,'99,999,999,999,999,990.9999'))
               (case when substr(to_char(cm.exch_rate),1,1)='.' then '0'||to_char(cm.exch_rate) else to_char(cm.exch_rate) end)--sa afisez toate zecimalele
               else '' end
             end
       when bv_template_details.tmpldet_template_id=6 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.cr_ccy||' '||trim(to_char(FTTBS_CONTRACT_MASTER.cr_amount,'99,999,999,999,999,990.99'))||
        case when FTTBS_CONTRACT_MASTER.exchange_rate<>1 and FTTBS_CONTRACT_MASTER.exchange_rate is not null then ' Exchange Rate '||--trim(to_char(FTTBS_CONTRACT_MASTER.exchange_rate,'99,999,999,999,999,990.9999'))
             (case when substr(to_char(FTTBS_CONTRACT_MASTER.exchange_rate),1,1)='.' then '0'||to_char(FTTBS_CONTRACT_MASTER.exchange_rate) else to_char(FTTBS_CONTRACT_MASTER.exchange_rate) end)--sa afisez toate zecimalele
             else '' end
       when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='C' then FTTBS_CONTRACT_MASTER.payment_details1 --adaugat pentru CUAT-333
       else ''
   end
   else ''
end --as details2
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=1 and dl.DRCR_IND='D' then cm.PAYMENT_DETAILS_2
    when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
         then 'Received Amt: '||FTTBS_CONTRACT_MASTER.cr_ccy||' '||trim(to_char(FTTBS_CONTRACT_MASTER.cr_amount,'99,999,999,999,999,990.99'))
    when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.PAYMENT_DETAILS1 else cm.PAYMENT_DETAILS_1 end
    when bv_template_details.tmpldet_template_id=6 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details1
    when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='C' then FTTBS_CONTRACT_MASTER.payment_details2 --adaugat pentru CUAT-333
    when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details1 --adaugat pentru CUAT-333
    else ''
   end
   else ''
end --as details3
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=1 and dl.DRCR_IND='D' then cm.PAYMENT_DETAILS_3
    when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
         then case when FTTBS_CONTRACT_MASTER.exchange_rate<>1 and FTTBS_CONTRACT_MASTER.exchange_rate is not null then  'Rate: '||--trim(to_char(FTTBS_CONTRACT_MASTER.exchange_rate,'99,999,999,999,999,990.9999'))
         (case when substr(to_char(FTTBS_CONTRACT_MASTER.exchange_rate),1,1)='.' then '0'||to_char(FTTBS_CONTRACT_MASTER.exchange_rate) else to_char(FTTBS_CONTRACT_MASTER.exchange_rate) end)--sa afisez toate zecimalele
         else '' end
    when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.PAYMENT_DETAILS2 else cm.PAYMENT_DETAILS_2 end
    when bv_template_details.tmpldet_template_id=6 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details2
    when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='C' then FTTBS_CONTRACT_MASTER.payment_details3 --adaugat pentru CUAT-333
    when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details2 --adaugat pentru CUAT-333
    else ''
   end
   else ''
end --as details4
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=1 and dl.DRCR_IND='D' then cm.PAYMENT_DETAILS_4
    when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
         then FTTBS_CONTRACT_MASTER.payment_details1
    when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.PAYMENT_DETAILS3 else cm.PAYMENT_DETAILS_3 end
    when bv_template_details.tmpldet_template_id=6 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details3
    when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='C' then FTTBS_CONTRACT_MASTER.payment_details4 --adaugat pentru CUAT-333
    when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details3 --adaugat pentru CUAT-333
    else ''
   end
   else ''
end --as details5
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
            then FTTBS_CONTRACT_MASTER.payment_details2
    when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.PAYMENT_DETAILS4 else cm.PAYMENT_DETAILS_4 end
    when bv_template_details.tmpldet_template_id=6 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details4
    when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details4 --adaugat pentru CUAT-333
    else ''
   end
   else ''
end --as details6
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code
      and bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
            then FTTBS_CONTRACT_MASTER.payment_details3
   else ''
end --as details7
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code
      and bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
             then FTTBS_CONTRACT_MASTER.payment_details4
   else ''
end --as details8
, puser
, sysdate
, pidproces
,case when dl.TRN_CODE='CQW' and rtl.product_code='LOCH' then rtl.dr_instrument_code --pentru CSIT-3380
      when dl.TRN_CODE='CQW' and rtl.product_code='LOCM' then rtl.dr_instrument_code --pentru CSIT-3810
      when dl.TRN_CODE='BCI' and rtl.product_code='BCSA' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3660
      when dl.TRN_CODE='BCQ' and rtl.product_code='BCSA' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3660
      when dl.TRN_CODE='DDI' and rtl.product_code='DDSA' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3665
      when dl.TRN_CODE='DDF' and rtl.product_code='DDSA' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3665
      when dl.TRN_CODE='BCI' and rtl.product_code='BCMI' then '' --cred --pentru CSIT 3786 nu trebuie sa pun nimic
      when dl.TRN_CODE='BCQ' and rtl.product_code='BCMI' then '' --cred
      when dl.TRN_CODE='BCC' and rtl.product_code='BCMI' then '' --cred
      when dl.TRN_CODE='CQW' and rtl.product_code='CQWL' then rtl.dr_instrument_code--pentru CSIT-3778
      when dl.TRN_CODE='CQF' /*and rtl.product_code='CQWL'*/ then rtl.dr_instrument_code--pentru CSIT-3778 --pentru mail Statement Issues noted pct 2 -> am comentat cond cu product
      when dl.TRN_CODE='BCC' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3665
      when dl.TRN_CODE='CQW' and rtl.product_code='CRCM' then rtl.dr_instrument_code --pentru CSIT-4597
      else ISTM_INSTR_TXN.instr_no
      end --chq number
, Case when dl.TRN_CODE='TLQ' then dl.related_account --modificat pentru CSIT-3845
  When dl.TRN_CODE='F01' and drcr_ind='D' then FTTBS_CONTRACT_MASTER.cr_account --pentru CSIT-4543
  When dl.TRN_CODE='F01' and drcr_ind='C' then FTTBS_CONTRACT_MASTER.dr_account --pentru CSIT-4543
  when dl.product in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE in ('FT') AND RECORD_STAT='O' AND AUTH_STAT ='A')
       and  drcr_ind='D' then FTTBS_CONTRACT_MASTER.cr_account --pentru CUAT-333
  when dl.product in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE in ('FT') AND RECORD_STAT='O' AND AUTH_STAT ='A')
       and  drcr_ind='C' then FTTBS_CONTRACT_MASTER.dr_account --pentru CUAT-333
  when dl.TRN_CODE='N01' and drcr_ind='D' then sitb_cm.cr_account --pentru CSIT-4538/4539
  when dl.TRN_CODE='N01' and drcr_ind='C' then sitb_cm.dr_account --pentru CSIT-4538/4539
  when dl.TRN_CODE='N02' and drcr_ind='D' then sitb_cm.cr_account --pentru CUAT-790
  when dl.TRN_CODE='N02' and drcr_ind='C' then sitb_cm.dr_account --pentru CUAT-790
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
,FTTBS_CONTRACT_MASTER.payment_details1 --adaugat 04.10.2019 --pentru CORONA
,cstb_additional_text.addl_text --adaugat 12.03.2020 -- pentru CORONA
FROM stg_actb_daily_log dl
inner join fcbov.sttm_cust_account s on(dl.ac_no=s.cust_ac_no) --- and s.branch_code=dl.ac_branch) --MODIFICAT
Left join FCBOV.STTM_TRN_CODE  ON (STTM_TRN_CODE.TRN_CODE=dl.TRN_CODE)
Left join FCBOV.DETB_RTL_TELLER rtl ON (dl.TRN_REF_NO=rtl.TRN_REF_NO)
Left join (select * from (select c.*,row_number() over (partition by contract_ref_no order by event_seq_no desc) rn
      from FCBOV.FTTBS_CONTRACT_MASTER  c) where rn=1
      )FTTBS_CONTRACT_MASTER on (FTTBS_CONTRACT_MASTER.contract_ref_no=dl.TRN_REF_NO and dl.module='FT')
left join fcbov.ICTMS_ACC ictm on (dl.ac_no=ictm.acc and dl.ac_branch=ictm.brn)
Left join (select * from (select c.*,row_number() over (partition by contract_ref_no order by version_no desc) rn
      from FCBOV.ISTM_INSTR_TXN  c) where rn=1
      )ISTM_INSTR_TXN on (ISTM_INSTR_TXN.contract_ref_no=dl.TRN_REF_NO)
left join (select * from(select row_number() over(partition by AC_ENTRY_REF_NO,cust_ac_no,cust_ac_brn order by cust_ac_no ) rn,t.*
     from fcbov.PCTB_CONTRACT_MASTER   t ) where rn=1)cm
          ON (dl.TRN_REF_NO=cm.AC_ENTRY_REF_NO
          and dl.ac_no=cm.cust_ac_no
          and dl.ac_branch =cm.cust_ac_brn)
Left join fcbov.CSTB_CC_PAYMENT_DTLS t ON (dl.TRN_REF_NO=t.trn_ref_no)
Left join fcbov.CATMS_STOP_PAYMENTS c on(dl.TRN_REF_NO=c.trn_ref_no
          and dl.ac_no=c.account
          and dl.ac_branch =c.branch)
Left join bv_template_details on (dl.TRN_CODE=bv_template_details.tmpldet_trn_code and bv_template_details.tmpldet_status='1')
Left join fcbov.ISTBS_CONTRACTIS on(ISTBS_CONTRACTIS.contract_ref_no=dl.TRN_REF_NO
          and ISTBS_CONTRACTIS.event_seq_no=dl.event_sr_no
          and ISTBS_CONTRACTIS.amount_tag= case when dl.trn_code='N03' and dl.module='SI' then 'AMT_EQV' else dl.amount_tag end)
--am adaugat in plus --pentru CUAT-792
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
      from FCBOV.sitb_contract_master  c ) where rn=1 )  sitb_cm  --where event_code='OPEN' --modificat pentru CUAT-793
      on (sitb_cm.contract_ref_no=dl.TRN_REF_NO)--pentru CSIT-4538
Left join fcbov.cstb_clearing_master cstb_cm on (cstb_cm.REFERENCE_NO=dl.trn_ref_no)--pentru CUAT-481
Left join fcbov.DETB_RT_MIC_MASTER_EE_CU rt_m
      on (rt_m.ext_ref_no=rtl.xref and to_char(rt_m.cr_ac_no)=rtl.txn_acc and rt_m.cr_ac_brn=rtl.txn_branch) --pentru CUAT-426
Left join fcbov.ICTMS_ACC c on dl.AC_NO=c.acc
Left join (select * from (
      select field_val_6,contract_ref_no,row_number() over (partition by contract_ref_no order by version_no desc) as rn
       from fcbov.cstm_contract_userdef_fields
      ) where rn=1)cstm_c_userdef on (cstm_c_userdef.contract_ref_no=dl.trn_ref_no)
/*Left join (select addl_text, reference_no, evnt_seq_no
              from (select addl_text, reference_no, evnt_seq_no, row_number() over (partition by reference_no order by evnt_seq_no desc) as rn
                   from fcbov.CSTBS_ADDL_TEXT
              ) where rn=1
          ) cstb_additional_text on (dl.trn_ref_no=cstb_additional_text.reference_no) --pentru CUAT-756*/
Left join fcbov.CSTBS_ADDL_TEXT cstb_additional_text on (dl.trn_ref_no=cstb_additional_text.reference_no
                                                              and dl.event_sr_no = cstb_additional_text.evnt_seq_no)--pentru CPRD-260
left join udevals on (dl.ac_branch||dl.ac_no=udevals.cond_key
           and dl.product=udevals.prod
           and dl.value_dt between udevals.ude_eff_dt and udevals.next_dt
           --and dl.value_dt>udevals.ude_eff_dt --inlocuita cu conditia de mai jos --04.02.2020
           and 1 = (case when dl.value_dt=wsystemparams.fcc_start_date and dl.value_dt<udevals.next_dt then 1---> pt value_dt=data migrarii, pentru CUAT-2663
                         when dl.value_dt<>wsystemparams.fcc_start_date and dl.value_dt>udevals.ude_eff_dt then 1 ---> altfel cum este acum.
                    else 0 end )
           )---adaugata 10.10.2019 --pt TD -CUAT-608 si 1801
;
commit;

---pas 4.1 populare alte coloane
--populare cheque_number pentru trn_code=CQR, CSIT-4009
merge into STG_TRN_DAILY_LOG t
using(
  Select t.account_no,
  t.ent_dt,
  t.amt,
  rtrim(xmlagg(xmlelement(e, t.check_no || ';')).extract('//text()'),',') as cheque_no
  from (
    Select distinct a.account_no, b.ent_dt, b.amt, a.check_no
    from fcbov.fbtb_ovd_cu a
         , fcbov.ICTB_ENTRIES_HISTORY b
    where (1=1)--a.account_no = '50000099676'--
    and a.account_no = b.acc
    and b.prod = 'CRCH'
    and b.ent_dt = a.brn_ovddate
  ) t
  group by account_no, ent_dt, amt
)baza
on(t.ac_no=baza.account_no
  and t.trn_dt=baza.ent_dt
  and t.fcy_amount=baza.amt )
when matched then update
set details1=substr('CHQ NUMBER/S: '||baza.cheque_no,1,255) --modificat, maxim 255 caractere
where trn_code='CQR'
and event_code='ILIQ'
and details1 is null;
commit;

--populare account_designation cu ac_desc
merge into STG_TRN_DAILY_LOG trn
USING(
  select cust_ac_no, ac_desc
  from fcbov.sttms_cust_account
)baza
ON (--trn.trn_code='AAT' and
   trn.other_account=baza.cust_ac_no)
when matched then update
set
account_designation=baza.ac_desc
where (1=1)
and trn.trn_code in (select tmpldet_trn_code from bv_template_details --iau trn_code din template-ul populare details1 cu ac_no sau ac_design
    where tmpldet_status=1 and tmpldet_template_id in (8,9) --adaugat 9 pentru CUAT-333
    UNION
     select 'TLQ' from dual --pentru CSIT-3845
    UNION
     select 'ITS' from dual) --pentru CSIT-3844
and dont_showin_stmt='N';
commit;


--populare account_designation cu other_account
merge into STG_TRN_DAILY_LOG trn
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
ON (--trn.trn_code='AAT' And
  trn.branch_code=baza.stbranch_code
  And trn.ac_no=baza.stcust_ac_no
  And trn.other_account=baza.drcust_ac_no
)
when matched then update
set
trn.account_designation= trn.other_account
where  trn.trn_code in (select tmpldet_trn_code from bv_template_details --iau trn_code din template-ul populare details1 cu ac_no sau ac_design
    where tmpldet_status=1 and tmpldet_template_id in (8,9)--='AAT' si N01 si F01 --adaugat 9 pentru CUAT-333
    UNION
     select 'TLQ' from dual --pentru CSIT-3845
    UNION
     select 'ITS' from dual) --pentru CSIT-3844
and dont_showin_stmt='N';
commit;


--pas 4.2 truncate si populare tabel stg_stmt_utility_details (detalii conturi utility)
sqlstmt:='truncate table STG_STMT_UTILITY_DETAILS';
execute immediate sqlstmt;

insert into STG_STMT_UTILITY_DETAILS ---am modificat, am sters conditia cu trn_dt=pbranch, acum avem mai multe date bancare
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
select
account_number ,
TRN_ref,--xref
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
-- txn_amount
trim(to_char(nvl(p3.txn_amount,0),999999999.99)) amount,
 ccy,
 p3.maker_id maker_id,
  substr(nvl(p3.field_val,' '),1,30) UTILITY_PAYMENT_FIELDS,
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
b.ac_entry_sr_no,                --13
b.trn_code
from fcbov.pctb_contract_master a, stg_trn_daily_log b
where (1=1) --b.trn_dt=pdate--to_date('10/12/2020','dd/mm/yyyy') --AM SCOS AICI 03.02.2020
and b.trn_ref_no=a.prod_ref_no
and a.cust_ac_no=b.ac_no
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
                 fcbov.sttm_cust_account custacc/*,fcbov.sttm_dates dates*/
                 ,stg_trn_daily_log e --bv_all_ac_entries e
       where (1=1) -- e.trn_dt=pdate --AM SCOS AICI PDATE 03.02.2020
       and p1.xref=casa.xref
       and casa.record_stat='A'
       AND casa.auth_stat='A'
          and p1.cust_ac_no=custacc.cust_ac_no
          and cust.customer_no=custacc.cust_no
          --and p1.trn_date=pdate --to_date('24.12.2019','dd.mm.yyyy')--wproces.pr_bank_date---dates.today
          --and casa.branch_code=dates.branch_code
          and p1.xref=e.EXTERNAL_REF_NO
          --and p1.cust_ac_no=e.ac_no --comentat pentru CSIT-4538
UNION ALL
--CLEARING DATA
select p1.cust_ac_no,       --1
a.xref,
--e.drcr_ind drcr_ind,         --3
p1.trn_date,                 --4
a.instrument_amt txn_amount,  --5
a.txn_branch txn_branch,    --2
p1.field_val ,                  --8
p1.field_position,             --12
p1.field_name,                 --11
a.maker_id maker_id,           --7
cust.full_name,
type_field,
reference_no,
instrument_ccy,
DRCR_IND DRCR ,
ac_entry_sr_no,                --13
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
stg_trn_daily_log e,
fcbov.sttm_customer cust
where (1=1)
--and e.trn_dt=pdate --AM SCOS AICI PDATE 03.02.2020
--and p1.trn_date=pdate
and p1.xref=a.xref
and a.record_stat='O'
AND a.auth_stat='A'
and p1.cust_ac_no=c.cust_ac_no
and p1.xref=e.EXTERNAL_REF_NO
--and p1.cust_ac_no=e.ac_no ----comentat pentru CSIT-4538
and cust.customer_no=c.cust_no


UNION ALL

-- SITB data
select p2.cust_ac_no cust_ac_no,p2.xref,dlog.trn_dt trn_date,
decode(dlog.ac_ccy,'EUR',dlog.lcy_amount,dlog.fcy_amount) txn_amount,
substr(p2.xref,1,3) txn_branch,--p1.field_name,
p2.field_val,--p1.template_name,
p2.field_position,--p1.type_field,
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
                      and a.event_seq_no=(select max(event_seq_no) from fcbov.SITB_TEMPLATE_NUM_EE_CU where a.contract_ref_no=contract_ref_no and a.num_field_name=num_field_name) -- a.cust_ac_no=cust_ac_no

                      union all

                      select a.cust_ac_no cust_ac_no,a.contract_ref_no xref,a.date_field_name field_name,
                      to_char(a.date_field_val,'dd/mm/yyyy') field_val,b.template_name template_name,c.field_position field_position,'Date' type_field
                      from fcbov.SITB_TEMPLATE_DATE_EE_CU a, fcbov.sttm_cust_account_custom b, fcbov.STTM_TEMPLATE_DATE_EE_CU c
                      where a.cust_ac_no=b.cust_ac_no
                      and b.template_name=c.template_name
                      and a.date_field_name=c.field_name
                      and a.event_seq_no=(select max(event_seq_no)
                      from fcbov.SITB_TEMPLATE_DATE_EE_CU where a.contract_ref_no=contract_ref_no and a.date_field_name=date_field_name) --a.cust_ac_no=cust_ac_no
 ) p2,
                      fcbov.sttm_customer cl,
                      fcbov.sttm_cust_account acc,
                      --bv_all_ac_entries
                      --bv_all_ac_entries
                      stg_trn_daily_log dlog
                      where (1=1) --dlog.trn_dt=pdate --AM SCOS AICI PDATE --03.02.2020
                      and p2.xref=dlog.trn_ref_no
                      --and p2.cust_ac_no=dlog.ac_no --comentat pentru CSIT-4538
                      and p2.cust_ac_no=acc.cust_ac_no
                      and cl.customer_no=acc.cust_no
                      --and trn.auth_stat='A'  -- for actb_daily_log



) p3 --- trn util Teo
--where cust_ac_no in (select account_number from  stg_utility_header) --comentat 20.06.2019
--and field_position<=4 --am comentat
)--- tranzactii utilitati

commit;



--populare coloane detalii
merge into stg_trn_daily_log t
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
--field_position,
trn_code,
--field_name,
t.ac_entry_sr_no
from stg_stmt_utility_details t
left join (select field_val,ac_entry_sr_no from stg_stmt_utility_details where field_position=1 )t1 on (t.ac_entry_sr_no=t1.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from stg_stmt_utility_details where field_position=2 )t2 on (t.ac_entry_sr_no=t2.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from stg_stmt_utility_details where field_position=3 )t3 on (t.ac_entry_sr_no=t3.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from stg_stmt_utility_details where field_position=4 )t4 on (t.ac_entry_sr_no=t4.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from stg_stmt_utility_details where field_position=5 )t5 on (t.ac_entry_sr_no=t5.ac_entry_sr_no)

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

---------------------
--update stg_trn_daily_log final_details cu details
update stg_trn_daily_log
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
update stg_trn_daily_log t
set final_details1= trim(substr(account_designation,1,35)) --pentru CSIT-3621 si 3622
,final_details2 = case when drcr_ind='D' and nvl(exch_rate,1)<>1 and trn_code<>'N02'
    then 'Exchange Rate: '||
      case when substr(to_char(exch_rate),1,1)='.' then '0'||to_char(exch_rate) else to_char(exch_rate) end
      ||' '||ofs_ccy||' '||trim(to_char(ofs_amount,'99,999,999,999,999,990.99')) --pentru CSIT-3621
    else final_details2
    end
where (1=1)
and 1= case when product_code in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE in ('SI','FT') AND RECORD_STAT='O' AND AUTH_STAT ='A'/*pentru SIDTRONL si FTDTRONL*/) then 1
    when product_code='FTRQ' then 1 --pentru AAT ecranul 1006
    when product_code ='24TA' then 1 --pentru CUAT-2296, trn_code=24T
    when product_code ='24PB' then 1 --pentru CUAT-2296, trn_code=24B
    when product_code ='24TP' then 1 --pentru CUAT-2296, trn_code=24A
    else 0
    end
and trn_code in (select tmpldet_trn_code from bv_template_details --iau trn_code din template-ul populare details1 cu ac_no sau ac_design
    where tmpldet_status=1 and tmpldet_template_id in (8,9))--='AAT','N01' --pentru CSIT-4543 --adaugat 9 pentru CUAT-333 (sa imi completeze pe det1/2 pt F09)
--and not exists (select account_number from bv_stmt_utility_except s where status='1' and t.ac_no=s.account_number) --nu este in lista de conturi pentur CSIT-2942
;--am comentat pentru CSIT-4538
commit;

--update pentru CSIT-3845 trn_code=TLQ
update stg_trn_daily_log t
set final_details1= case when account_designation is not null then 'From Term Account '||trim(substr(account_designation,1,35)) else final_details1 end
where trn_code='TLQ'
and drcr_ind='C';
commit;

--update final_details1 pentru CSIT-3844 trn_code=ITS
update stg_trn_daily_log t
set t.final_details1='From Account '||trim(substr(t.account_designation,1,35))
where t.trn_code='ITS'
and t.drcr_ind='C'
and t.account_designation is not null;
commit;


--update final_details1 pentru CSIT-3844 trn_code=ITS
/*
merge into stg_trn_daily_log t
using (
    select a.ac_entry_sr_no, b.cust_no, a.related_account
    from stg_trn_daily_log a inner join bv_casa_account_set b -- left join fcbov.ICTM_ACC  b --poate
    on (a.ac_no=b.cust_ac_no and a.branch_code=b.branch_code)
    where nvl(b.accset_final_stmt_flag,'N')='Y' --categoric gresit!
    and nvl(b.current_status_flag,'N')='Y' --categoric gresit!
    and b.td_maturity_date is null --b.maturity_date is null
    and a.trn_code='ITS'
)baza
on (t.ac_entry_sr_no=baza.ac_entry_sr_no)
when matched then update
set t.final_details1='From Account '||trim(substr(t.account_designation,1,35))
where t.trn_code='ITS'
and t.drcr_ind='C'
and t.account_designation is not null;
commit;
*/


--populare restul detaliile pentru AAT, N01 si drcr_ind='D'
merge into stg_trn_daily_log t
using(
  select * from stg_trn_daily_log
  where drcr_ind='C'
  and trn_code in ('AAT','N01','24A','24B','24T') --adaugat 24A,24B,24T pt cuat-2296
)baza
ON (baza.trn_ref_no=t.trn_ref_no
  and t.module=baza.module
  and t.trn_code=baza.trn_code
  and t.trn_dt=baza.trn_dt
  and t.product_code=baza.product_code
  and t.event_code=baza.event_code
  --and t.fcy_amount=baza.fcy_amount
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

where t.trn_code in ('AAT','N01','24A','24B','24T') --adaugat 24A,24B,24T pt cuat-2296
and drcr_ind='D'
and 1= case when product_code in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE = 'SI' AND RECORD_STAT='O' AND AUTH_STAT ='A'/*pentru SIDTRONL*/) then 1
    when product_code='FTRQ' then 1 --pentru AAT ecranul 1006
    when product_code ='24TA' then 1 --pentru CUAT-2296, trn_code=24T
    when product_code ='24PB' then 1 --pentru CUAT-2296, trn_code=24B
    when product_code ='24TP' then 1 --pentru CUAT-2296, trn_code=24A
    else 0
    end
and not exists (select account_number from bv_stmt_utility_except s where status='1' and t.ac_no=s.account_number) --nu este in lista de conturi pentur CSIT-2942
;
commit;


--populare detalii finale cu detaliile de pe utility
merge into stg_trn_daily_log t
using(
select  ac_entry_sr_no from stg_trn_daily_log t1
where  not exists (select account_number from bv_stmt_utility_except s where status='1' and t1.ac_no=s.account_number) --nu este in lista de conturi pentur CSIT-2942
--and  exists (select cust_ac_no from stg_stmt_utility_details s where t1.ac_no=s.cust_ac_no) --este cont utility, are detalii
and nvl(t1.utility_account_flag,'N')='Y'
) baza
ON (t.ac_entry_sr_no=baza.ac_entry_sr_no)
when matched then update
set ---fac update cu detaliile pe utility
final_details1=case when product_code='LOCH' and drcr_ind='C' then util_details1 --pentru CSIT-4507 --ecranul LOCH
  when product_code='CHDP' then util_details1--CSIT-3806 --ecranul 1401
  when product_code='CHWL' then util_details1--CSIT-3609 --ecranul 1001
  when product_code='MSCD' then util_details1--CSIT-3662 --ecranul 1008
  when product_code='MSCC' then util_details1--CSIT-4506 --ecranul 1408
  else final_details1
end ,--as det1
final_details2=case when product_code='LOCH' and drcr_ind='C' then util_details2 --pentru CSIT-4507 --ecranul LOCH
  when product_code='CHDP' then util_details2--CSIT-3806 --ecranul 1401
  when product_code='CHWL' then util_details2--CSIT-3609 --ecranul 1001
  when product_code='MSCD' then util_details2--CSIT-3662 --ecranul 1008
  when product_code='MSCC' then util_details2--CSIT-4506 --ecranul 1408
  when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details1 --pentru CSIT-3622
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details1 --pentru CSIT-2296
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details1 --pentru CSIT-2296
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details1 --pentru CSIT-2296
  else final_details2
end ,--as det2
final_details3=case when product_code='LOCH' and drcr_ind='C' then util_details3 --pentru CSIT-4507 --ecranul LOCH
  when product_code='CHDP' then util_details3--CSIT-3806 --ecranul 1401
  when product_code='CHWL' then util_details3--CSIT-3609 --ecranul 1001
  when product_code='MSCD' then util_details3--CSIT-3662 --ecranul 1008
  when product_code='MSCC' then util_details3--CSIT-4506 --ecranul 1408
  when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details2 --pentru CSIT-3622
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details2 --pentru CSIT-2296
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details2 --pentru CSIT-2296
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details2 --pentru CSIT-2296
  else final_details3
end ,--as det3
final_details4=case when product_code='LOCH' and drcr_ind='C' then util_details4 --pentru CSIT-4507 --ecranul LOCH
  when product_code='CHDP' then util_details4--CSIT-3806 --ecranul 1401
  when product_code='CHWL' then util_details4--CSIT-3609 --ecranul 1001
  when product_code='MSCD' then util_details4--CSIT-3662 --ecranul 1008
  when product_code='MSCC' then util_details4--CSIT-4506 --ecranul 1408
  when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details3 --pentru CSIT-3622
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details3 --pentru CSIT-2296
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details3 --pentru CSIT-2296
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details3 --pentru CSIT-2296
  else final_details4
end ,--as det4
final_details5=case when product_code='LOCH' and drcr_ind='C' then util_details5 --pentru CSIT-4507 --ecranul LOCH
  when product_code='CHDP' then util_details5--CSIT-3806 --ecranul 1401
  when product_code='CHWL' then util_details5--CSIT-3609 --ecranul 1001
  when product_code='MSCD' then util_details5--CSIT-3662 --ecranul 1008
  when product_code='MSCC' then util_details5--CSIT-4506 --ecranul 1408
  when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details4 --pentru CSIT-3622
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details4 --pentru CSIT-2296
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details4 --pentru CSIT-2296
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details4 --pentru CSIT-2296
  else final_details5
end, -- as det5
final_details6 = case when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details5 --pentru CSIT-3622
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details5 --pentru CSIT-2296
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details5 --pentru CSIT-2296
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details5 --pentru CSIT-2296
  else final_details6
end --as det6
;
commit;

--populare detalii utility pentru CSIT-3853 , ecran 6501
merge into stg_trn_daily_log t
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
and not exists (select account_number from bv_stmt_utility_except s where status='1' and t.ac_no=s.account_number)--nu este in tabela din CSIT-2942
;
commit;

--populare detalii pt N01, SIDTRONL si drcr_ind=C ?? --CSIT-4539
merge into stg_trn_daily_log t
using (SELECT PRODUCT_CODE FROM fcbov.CSTM_PRODUCT WHERE MODULE = 'SI' AND RECORD_STAT='O' AND AUTH_STAT ='A')baza --????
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


--pas5: insertul in bv_all_ac_entries

merge into bv_all_ac_entries b
using (
 select process_number,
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
    IC_BAL_INCLUSION,
    --pdate,--bank_date,
    --sysdate,--date_created,
    --nvl(puser,'admin'),--created_by
    delete_stat,
    balance_upd,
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
    product_code,
    utility_account_flag,
    amount_tag,
    FT_PAYMENT_DETAILS1,
    addl_text,
    event_sr_no --adaugat 17.03.2020
  from stg_trn_daily_log
  where nvl(delete_stat,'N')<>'D'
  and nvl(balance_upd,'N')='U'
  --and balance_upd<>'T'
  --and balance_upd<>'Q'
  --and branch_code<>341--ignoram tranzactiile din branch-ul 341 ---trebuie eliminata conditia aceasta pe productie!.
  --and branch_code<>008--ignoram si 008
)baza
on (b.ac_entry_sr_no=baza.ac_entry_sr_no)
when matched then update
set
b.process_number = baza.process_number,
b.ac_no = baza.ac_no,
b.branch_code = baza.branch_code,
b.module = baza.module,
b.trn_ref_no = baza.trn_ref_no,
--b.ac_entry_sr_no = baza.ac_entry_sr_no,
b.ac_ccy = baza.ac_ccy,
b.trn_code = baza.trn_code,
b.trn_dt = baza.trn_dt,
b.value_dt = baza.value_dt,
b.fcy_amount = baza.fcy_amount,
b.lcy_amount = baza.lcy_amount,
b.drcr_ind = baza.drcr_ind,
b.external_ref_no = baza.external_ref_no,
b.txn_acc = baza.txn_acc,
b.txn_ccy = baza.txn_ccy,
b.txn_amount = baza.txn_amount,
b.ofs_acc = baza.ofs_acc,
b.ofs_ccy = baza.ofs_ccy,
b.ofs_amount = baza.ofs_amount,
b.exch_rate = baza.exch_rate,
b.narrative = baza.narrative,
b.trn_desc = baza.trn_desc,
b.cheque_number = baza.cheque_number,
b.other_account = baza.other_account,
b.account_designation = baza.account_designation,
b.related_account = baza.related_account,
b.related_customer = baza.related_customer,
b.event_code = baza.event_code,
b.details1 = baza.details1,
b.details2 = baza.details2,
b.details3 = baza.details3,
b.details4 = baza.details4,
b.details5 = baza.details5,
b.details6 = baza.details6,
b.details7 = baza.details7,
b.details8 = baza.details8,
b.dont_showin_stmt = baza.dont_showin_stmt,
b.IC_BAL_INCLUSION = baza.IC_BAL_INCLUSION,
b.bank_date = pdate,
b.date_created = sysdate,
b.created_by = nvl(puser,'admin'),
b.delete_stat = baza.delete_stat,
b.balance_upd = baza.balance_upd,
b.util_details1 = baza.util_details1,
b.util_details2 = baza.util_details2,
b.util_details3 = baza.util_details3,
b.util_details4 = baza.util_details4,
b.util_details5 = baza.util_details5,
b.final_details1 = baza.final_details1,
b.final_details2 = baza.final_details2,
b.final_details3 = baza.final_details3,
b.final_details4 = baza.final_details4,
b.final_details5 = baza.final_details5,
b.final_details6 = baza.final_details6,
b.final_details7 = baza.final_details7,
b.final_details8 = baza.final_details8,
b.user_id = baza.user_id,
b.product_code = baza.product_code,
b.utility_account_flag = baza.utility_account_flag,
b.amount_tag = baza.amount_tag,
b.FT_PAYMENT_DETAILS1 = baza.FT_PAYMENT_DETAILS1,
b.addl_text = baza.addl_text,
b.event_sr_no = baza.event_sr_no

when not matched then
insert (

b.process_number,
b.ac_no,
b.branch_code,
b.module,
b.trn_ref_no,
b.ac_entry_sr_no,
b.ac_ccy,
b.trn_code,
b.trn_dt,
b.value_dt,
b.fcy_amount,
b.lcy_amount,
b.drcr_ind,
b.external_ref_no,
b.txn_acc,
b.txn_ccy,
b.txn_amount,
b.ofs_acc,
b.ofs_ccy,
b.ofs_amount,
b.exch_rate,
b.narrative,
b.trn_desc,
b.cheque_number,
b.other_account,
b.account_designation,
b.related_account,
b.related_customer,
b.event_code,
b.details1,
b.details2,
b.details3,
b.details4,
b.details5,
b.details6,
b.details7,
b.details8,
b.dont_showin_stmt,
b.IC_BAL_INCLUSION,
b.bank_date,
b.date_created,
b.created_by,
b.delete_stat,
b.balance_upd,
b.util_details1,
b.util_details2,
b.util_details3,
b.util_details4,
b.util_details5,
b.final_details1,
b.final_details2,
b.final_details3,
b.final_details4,
b.final_details5,
b.final_details6,
b.final_details7,
b.final_details8,
b.user_id,
b.product_code,
b.utility_account_flag,
b.amount_tag,
b.FT_PAYMENT_DETAILS1,
b.addl_text,
b.event_sr_no
)
values
(
    baza.process_number,
    baza.ac_no,
    baza.branch_code,
    baza.module,
    baza.trn_ref_no,
    baza.ac_entry_sr_no,
    baza.ac_ccy,
    baza.trn_code,
    baza.trn_dt,
    baza.value_dt,
    baza.fcy_amount,
    baza.lcy_amount,
    baza.drcr_ind,
    baza.external_ref_no,
    baza.txn_acc,
    baza.txn_ccy,
    baza.txn_amount,
    baza.ofs_acc,
    baza.ofs_ccy,
    baza.ofs_amount,
    baza.exch_rate,
    baza.narrative,
    baza.trn_desc,
    baza.cheque_number,
    baza.other_account,
    baza.account_designation,
    baza.related_account,
    baza.related_customer,
    baza.event_code,
    baza.details1,
    baza.details2,
    baza.details3,
    baza.details4,
    baza.details5,
    baza.details6,
    baza.details7,
    baza.details8,
    baza.dont_showin_stmt,
    baza.IC_BAL_INCLUSION,
    pdate,--bank_date,
    sysdate,--date_created,
    nvl(puser,'admin'),--created_by
    baza.delete_stat,
    baza.balance_upd,
    baza.util_details1,
    baza.util_details2,
    baza.util_details3,
    baza.util_details4,
    baza.util_details5,
    baza.final_details1,
    baza.final_details2,
    baza.final_details3,
    baza.final_details4,
    baza.final_details5,
    baza.final_details6,
    baza.final_details7,
    baza.final_details8,
    baza.user_id,
    baza.product_code,
    baza.utility_account_flag,
    baza.amount_tag,
    baza.FT_PAYMENT_DETAILS1,
    baza.addl_text,
    baza.event_sr_no
);
commit;


message_log
(pidproces
,1 --info
,'get_trn_history'
,pdate
,'End'
,puser
,''
,'');


return 'OK';


exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'get_trn_history'
  ,pdate
  ,wmesaj
  ,puser
  ,''
  ,'');


  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'get_trn_history'
  ,pdate
  ,wmesaj
  ,puser
  ,''
  ,'');

  return wmesaj;

end get_trn_history;

/
