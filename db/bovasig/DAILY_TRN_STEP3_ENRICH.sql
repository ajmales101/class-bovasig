--------------------------------------------------------
--  DDL for Function DAILY_TRN_STEP3_ENRICH
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."DAILY_TRN_STEP3_ENRICH" (pidproces in out number, pdate in date, puser in varchar2, pbranch in varchar2)
RETURN varchar2 is

wmesaj varchar2(4000);
exceptie exception;

sqlstmt varchar2(4000);
wsystemparams bovsecurity.bv_system_parameters%rowtype;
wsttm_dates fcbov.sttm_dates%rowtype;
--wcnt number;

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



--pdate:=pdate-1; --doar se afiseaza in bv_run_log, nu se foloseste in alta parte, si este data bancara-1
--(sa fie aceeasi data bancara la toate procesele la o rulare)

message_log
(pidproces
,1 --info
,'daily_trn_step3_enrich'
,pdate
,'Start'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');



---------------------
--update stg_trn_daily_log final_details cu details
update STG_TRN_DAILY_LOG_enrich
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
-- modificari si pe OBPM

update STG_TRN_DAILY_LOG_enrich t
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
    when module ='PM' then 1
    else 0
    end
and trn_code in (select tmpldet_trn_code from bv_template_details --iau trn_code din template-ul populare details1 cu ac_no sau ac_design
    where tmpldet_status=1 and tmpldet_template_id in (8,9, 26, 27))--='AAT','N01' --pentru CSIT-4543 --adaugat 9 pentru CUAT-333 (sa imi completeze pe det1/2 pt F09) si FCRC- 1354
--and not exists (select account_number from bv_stmt_utility_except s where status='1' and t.ac_no=s.account_number) --nu este in lista de conturi pentur CSIT-2942
;--am comentat pentru CSIT-4538
commit;

--update pentru CSIT-3845 trn_code=TLQ
update STG_TRN_DAILY_LOG_enrich t
set final_details1= case when account_designation is not null then 'From Term Account '||trim(substr(account_designation,1,35)) else final_details1 end
where trn_code='TLQ'
and drcr_ind='C';
commit;

--update final_details1 pentru CSIT-3844 trn_code=ITS
update STG_TRN_DAILY_LOG_enrich t
set t.final_details1='From Account '||trim(substr(t.account_designation,1,35))
where t.trn_code='ITS'
and t.drcr_ind='C'
and t.account_designation is not null;
commit;



--populare restul detaliile pentru AAT, N01 si drcr_ind='D'
merge into STG_TRN_DAILY_LOG_enrich t
using(
  select * from STG_TRN_DAILY_LOG_enrich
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
merge into STG_TRN_DAILY_LOG_enrich t
using(
select  ac_entry_sr_no from STG_TRN_DAILY_LOG_enrich t1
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
merge into STG_TRN_DAILY_LOG_enrich t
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
merge into STG_TRN_DAILY_LOG_enrich t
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
    event_sr_no, --adaugat 17.03.2020
    save_timestamp, auth_timestamp --adaugat 10.04.2020
  from STG_TRN_DAILY_LOG_enrich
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
b.event_sr_no = baza.event_sr_no,
b.save_timestamp = baza.save_timestamp,
b.auth_timestamp = baza.auth_timestamp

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
b.event_sr_no,
b.save_timestamp,
b.auth_timestamp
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
    baza.event_sr_no,
    baza.save_timestamp,
    baza.auth_timestamp
);
commit;


message_log
(pidproces
,1 --info
,'daily_trn_step3_enrich'
,pdate
,'End'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');


return 'OK';


exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'daily_trn_step3_enrich'
  ,pdate
  ,wmesaj
  ,puser
  ,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
  ,'');

  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'daily_trn_step3_enrich'
  ,pdate
  ,wmesaj
  ,puser
  ,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
  ,'');

  return wmesaj;

end daily_trn_step3_enrich;
-----------------------------

/
