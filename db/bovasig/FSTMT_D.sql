--------------------------------------------------------
--  DDL for Package Body FSTMT_D
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."FSTMT_D" is

function accounts_set(pidproces in out number)
RETURN varchar2 is

wmesaj varchar2(4000);
exceptie exception;

wproces bv_processes%rowtype;
wcnt number;
sqlstmt varchar2(4000);

prun_type varchar2(50);
pstart_date date;--1 ian
pend_date date; --31 dec pentru batch sau data introdusa pentru adhoc

wsystemparams bovsecurity.bv_system_parameters%rowtype;
wbranch varchar2(10);

wbranch_code varchar2(3);
wstmt_no number;
begin

if pidproces is null then
 wmesaj:='ID process not found!';
 raise exceptie;
end if;

begin
   select * into wproces from bv_processes a
   where a.pr_id=pidproces;
   exception
   when no_data_found then
        wmesaj:='Process does not exist:'||pidproces||'!';
   raise exceptie;
end;

begin
  select * into wsystemparams from bovsecurity.bv_system_parameters a;
  exception
   when no_data_found then
        wmesaj:='System parameters do not exist!';
   raise exceptie;
end;

if wsystemparams.system_type<>'TEST' and wsystemparams.system_type<>'PROD' and wsystemparams.system_type<>'UAT' then
   wmesaj:='System type is not TEST,PROD or UAT!';
   raise exceptie;
end if;

if wsystemparams.system_type='TEST' then
   wbranch:=wproces.pr_branch;
   if wbranch is null then
     wmesaj:='Process cant have branch set to null on the test enviroment!';
     raise exceptie;
   end if;
else if wsystemparams.system_type='PROD' or wsystemparams.system_type='UAT' then
   wbranch:=null;
end if;
end if;

if wsystemparams.fcc_start_date is null then 
  wmesaj:='bv_system_parameters.FCC_START_DATE is null!';
  raise exceptie;
end if;

update bv_processes set pr_started=sysdate,pr_status=2 where pr_id=pidproces;
commit;

if wproces.pr_cont_adhoc is null then
   prun_type:='batch';
else
     prun_type:='adhoc';
end if;

if prun_type='adhoc' then
   begin
   select data into pstart_date from ( select date_to+1 as data
   from bv_fees_statements
   where account_number=wproces.pr_cont_adhoc
   order by date_to desc) where rownum=1;
   exception
   when no_data_found then
     begin
     select case when ac_open_date> wsystemparams.fcc_start_date then ac_open_date-1
            else wsystemparams.fcc_start_date end into pstart_date
     from fcbov.sttm_cust_account@fcrptprd
     where (1=case when wbranch is null then 1
                   when wbranch is not null and BRANCH_CODE=wbranch then 1
                   else 0 end) and CUST_AC_NO=wproces.pr_cont_adhoc;
     exception
     when no_data_found then
     wmesaj:='Account number does not exist in table fcbov.sttm_cust_account@fcrptprd: '||wproces.pr_cont_adhoc||'!';
     raise exceptie;
     end;
   end;

   pend_date:=wproces.pr_bank_date; 

  if pend_date < pstart_date then 
    wmesaj:='Statement process already runned for '||to_char(pend_date,'dd/mm/yyyy');
    raise exceptie;
  end if;
else 
 if wproces.pr_reason='EOY' then
   pstart_date:=wproces.pr_eoy_start_dt;
   pend_date:=wproces.pr_eoy_end_dt;
  else 
     pend_date:=wproces.pr_bank_date;
  end if;
end if;

message_log
(pidproces
,1 
,'fee_statements'
,wproces.pr_bank_date
,'Start with parameters pidproces='||to_char(pidproces) ||' and pdate='||to_char(wproces.pr_bank_date,'dd/mm/yyyy') ||' and pbranch='||wproces.pr_branch ||' and prun_type='||wproces.pr_run_type||' and pcont='||wproces.pr_cont_adhoc ||' and pmotiv='||wproces.pr_reason
,wproces.pr_created_by
,wproces.pr_run_type
,wproces.pr_cont_adhoc);


if prun_type='batch' then
  sqlstmt:='truncate table stg_bv_fees_account_set';
  execute immediate sqlstmt;

  insert into stg_bv_fees_account_set(
  cust_ac_no
  ,past_closed_account
  ,closed_statement_date
  ,date_created
  ,process_id
  )
  (
  select
  cust_ac_no
  ,past_closed_account
  ,closed_statement_date
  ,sysdate
  ,pidproces
  from bv_fees_account_set a
  );
  commit;

  sqlstmt:='truncate table bv_fees_account_set';
  execute immediate sqlstmt;
end if; 

if prun_type='adhoc' then 
  delete from bovasig.bv_fees_account_set where cust_ac_no=wproces.pr_cont_adhoc
                                         and (1=case when wbranch is null then 1
                                                     when wbranch is not null and branch_code=wbranch then 1
                                               else 0 end);
end if;

/* OPTIMIZATION: 01 - Added /*+ DRIVING_SITE(ac) PARALLEL(4) */ 
   --Forces the complex view join over the DB Link to happen efficiently. */
merge into bv_fees_account_set a
using
(select /*+ DRIVING_SITE(ac) PARALLEL(4) */
  ac.BRANCH_CODE
  ,ac.CUST_AC_NO
  ,ac.AC_DESC
  ,ac.CUST_NO
  ,ac.CCY
  ,ac.ACCOUNT_CLASS
  ,ac.RECORD_STAT
  ,ac.IBAN_AC_NO
  ,cl.description as  CLASS_DESCRIPTION
  ,cl.ac_class_type as CLASS_TYPE
  ,cl.acc_stmt_type as CLASS_STMT_TYPE
  ,cl.acc_stmt_cycle as CLASS_STMT_CYCLE
  ,cl.statement_day as CLASS_STMT_DAY
  ,cl.record_stat as CLASS_RECORD_STAT
  ,cl.overdraft_facility as overdraft_facility
  ,ac.ac_open_date
  ,cl.stmt_of_fees_req
  ,'N' as future_trn_flag
  ,ac.address1
  ,ac.address2
  ,ac.address3
  ,ac.address4
  ,cc.description as country_desc
  ,ac.pincode as postal_code
  ,ac.STMT_OF_FEES_DEL_CHANNEL
  ,ac.STMT_OF_FEES_CYCLE
  ,cu.stmt_del_method
  ,bv.past_closed_account 
  ,bv.closed_statement_date 
  from fcbov.sttm_cust_account@fcrptprd ac
  inner join fcbov.STTM_CUSTOMER@fcrptprd t on(t.CUSTOMER_NO=ac.cust_no and t.customer_type='I') 
  inner join fcbov.sttm_account_class@fcrptprd cl on (ac.account_class=cl.account_class)
  left join fcbov.sttm_country@fcrptprd cc on cc.country_code=ac.country_code
  left join fcbov.STTM_CUST_ACCOUNT_CUSTOM@fcrptprd cu on cu.cust_ac_no=ac.cust_ac_no and cu.branch_code=ac.branch_code
  left join stg_bv_fees_account_set bv on bv.cust_ac_no=ac.cust_ac_no  
  where nvl(cl.STMT_OF_FEES_REQ,'N')='Y'
  and (1= case when wproces.pr_cont_adhoc is null then 1
                 when (wproces.pr_cont_adhoc is not null and wproces.pr_cont_adhoc=ac.cust_ac_no) then 1
                 else 0 end)
  and (1= case when wbranch is null then 1
               when wbranch is not null and ac.branch_code=wbranch then 1
               else 0 end)
) baza
on (baza.cust_ac_no=a.cust_ac_no and baza.branch_code=a.branch_code)
when matched then update
set
AC_DESC=baza.ac_desc,
CUST_NO=baza.cust_no,
CCY=baza.ccy,
ACCOUNT_CLASS=baza.account_class,
RECORD_STAT=baza.record_stat,
IBAN_AC_NO=baza.iban_ac_no,
CLASS_DESCRIPTION=baza.class_description,
ACCSET_BANK_DATE=wproces.pr_bank_date,
ACCSET_FINAL_FLAG='N',
ACCSET_CLOSED_STMT_FLAG='N',
TRNNO_FROM_LAST_STMT= 0 ,
DATE_UPDATED=sysdate,
UPDATED_BY=wproces.pr_created_by,
current_status_flag='Y',
future_trn_flag='N',
adhoc_flag='N',
cust_address1=baza.address1,
cust_address2=baza.address2,
cust_address3=baza.address3,
cust_address4=baza.address4,
cust_address5=baza.postal_code,
cust_address6=baza.country_desc,
STMT_DEL_METHOD=baza.stmt_del_method, 
STMT_OF_FEES_CYCLE=baza.STMT_OF_FEES_CYCLE,
past_closed_account=baza.past_closed_account, 
closed_statement_date=baza.closed_statement_date 
when not matched then
insert (
BRANCH_CODE,
CUST_AC_NO,
AC_DESC,
CUST_NO,
CCY,
ACCOUNT_CLASS,
RECORD_STAT,
IBAN_AC_NO,
CLASS_DESCRIPTION,
ACCSET_LAST_STMT_NUMBER,
ACCSET_BANK_DATE,
DATE_CREATED,
CREATED_BY,
ACCSET_FINAL_FLAG,
ACCSET_CLOSED_STMT_FLAG,
current_status_flag,
future_trn_flag,
TRNNO_FROM_LAST_STMT,
adhoc_flag,
cust_address1,
cust_address2,
cust_address3,
cust_address4,
cust_address5,
cust_address6,
STMT_DEL_METHOD,
STMT_OF_FEES_CYCLE,
start_stmt_date,
accset_eoy_stmt_flag,
past_closed_account, 
closed_statement_date 
)
values
(baza.BRANCH_CODE,
baza.CUST_AC_NO,
baza.AC_DESC,
baza.CUST_NO,
baza.CCY,
baza.ACCOUNT_CLASS,
baza.RECORD_STAT,
baza.IBAN_AC_NO,
baza.CLASS_DESCRIPTION,
0,  
wproces.pr_bank_date, 
sysdate,
wproces.pr_created_by,
'N', 
'N', 
'Y', 
'N',  
0 ,
'N' 
,baza.address1
,baza.address2
,baza.address3
,baza.address4
,baza.postal_code
,baza.country_desc
,baza.stmt_del_method 
,baza.STMT_OF_FEES_CYCLE
,nvl(pstart_date,case when  baza.ac_open_date>wsystemparams.fcc_start_date then baza.ac_open_date
else wsystemparams.fcc_start_date end) 
,'N' 
,baza.past_closed_account 
,baza.closed_statement_date 
);
commit;


if prun_type='batch' then
    merge into bv_fees_account_set a
    using(
    select max(date_to) max_date_to,account_number from bv_fees_statements group by account_number
    )baza
    on (baza.account_number=a.cust_ac_no)
    when matched then update
    set
    start_stmt_date= case when wproces.pr_reason = 'EOY' then pstart_date
    else baza.max_date_to+1 end ;
    commit;

  /* OPTIMIZATION: 02 - COMBINED trnno_from_last_stmt and future_trn_flag into ONE SCAN. 
     Previously `bv_all_ac_entries` was hit twice for identical date boundaries. */
  merge /*+ PARALLEL(8) */ into bv_fees_account_set a 
  using (
         select acc.cust_ac_no as ac_no,
                sum(case when stm.trn_dt <= pend_date then 1 else 0 end) as nrtrn,
                max(case when stm.trn_dt > pend_date then 'Y' else 'N' end) as future_flag
         from bv_fees_account_set acc
         inner join bv_all_ac_entries stm on acc.cust_ac_no = stm.ac_no
         where stm.dont_showin_stmt = 'N'
           and stm.trn_dt >= acc.start_stmt_date
         group by acc.cust_ac_no
        ) baza
  on (a.cust_ac_no = baza.ac_no)
  when matched then update
  set a.trnno_from_last_stmt = baza.nrtrn,
      a.future_trn_flag = case when baza.future_flag = 'Y' then 'Y' else 'N' end
  where a.current_status_flag = 'Y'
        and (1 = case when wbranch is null then 1
                      when wbranch is not null and a.branch_code = wbranch then 1
                      else 0 end);
  commit;
  
    if wproces.pr_reason='EOY' then
      update bv_fees_account_set a set accset_eoy_stmt_flag='Y'
      where (1=1)
      and a.current_status_flag='Y'
      and (1=case when wbranch is null then 1
                  when wbranch is not null and a.branch_code=wbranch then 1
                  else 0 end);
      commit;

      merge into bv_fees_account_set a
      using(
      SELECT *  FROM fcbov.sttm_cust_account b WHERE b.AC_OPEN_DATE > pend_date
      ) baza
      on(a.cust_ac_no=baza.cust_ac_no)
      when matched then update
      set accset_eoy_stmt_flag='N';
      commit;

      update bv_fees_account_set a
      set a.accset_eoy_stmt_flag='N'
      where (1=1)
      and a.record_stat='C';
      commit;

    else
      update bv_fees_account_set a 
      set a.accset_closed_stmt_flag='Y'
         ,a.past_closed_account='Y' 
         ,a.closed_statement_date=wproces.pr_bank_date 
      where (1=1)
      and a.record_stat='C'
      and nvl(a.future_trn_flag,'N') <> 'Y'
      and a.current_status_flag='Y'
      and nvl(a.past_closed_account,'N') <>'Y' 
      and (1=case when wbranch is null then 1
                  when wbranch is not null and a.branch_code=wbranch then 1
                  else 0 end);
      commit;
    end if;
end if;

if prun_type='batch' then 
  update bv_fees_account_set a
  set a.accset_final_flag='Y'
  where (1=1)
  and (nvl(a.accset_closed_stmt_flag,'N')='Y'  
  or nvl(a.accset_eoy_stmt_flag,'N')='Y' ) 
  and a.current_status_flag='Y'
  and (1=case when wbranch is null then 1
              when wbranch is not null and a.branch_code=wbranch then 1
              else 0 end);
  commit;
end if;

if prun_type='adhoc' then
   update bv_fees_account_set t
   set t.adhoc_flag='Y'
   where t.cust_ac_no=wproces.pr_cont_adhoc
   and (1=case when wbranch is null then 1
               when wbranch is not null and t.branch_code=wbranch then 1
               else 0 end);
   commit;
end if;


if prun_type='batch' then
   execute immediate 'truncate table stg_fees_transactions';
else
   delete  from stg_fees_transactions where ac_no=wproces.pr_cont_adhoc
   and (1=case when wbranch is null then 1
               when wbranch is not null and branch_code=wbranch then 1
               else 0 end);
   commit;
end if;

EXECUTE IMMEDIATE 'ALTER SESSION DISABLE PARALLEL DML';
EXECUTE IMMEDIATE 'truncate table stg_fees_trn_ini';

FOR idx IN (select * from user_indexes
  where table_owner='BOVASIG' and table_name='STG_FEES_TRN_INI')
LOOP
  BEGIN
    EXECUTE IMMEDIATE 'DROP INDEX ' || idx.index_name;
  EXCEPTION
     WHEN OTHERS THEN
         null;
  END;
END LOOP;

insert into stg_fees_trn_ini(ac_no,
branch_code,
trn_code,
trn_desc,
module,
puser,
date_created,
amount,
drcr_ind,
trn_ref_no,
fee_heading,
unit_fee,
product_code,
product_description)
select /*+ parallel(8) */
a.ac_no
,a.branch_code 
,a.trn_code
,a.trn_desc 
,a.module
,wproces.pr_created_by puser
,sysdate date_created
,case when a.ac_ccy='EUR' then a.LCY_AMOUNT else a.fcy_amount end amount
,a.drcr_ind
,a.trn_ref_no
,t.fee_heading
,'' unit_fee
,'' PRODUCT_CODE
,'' PRODUCT_DESCRIPTION
from bv_all_ac_entries a
inner join bv_fees_account_set f on (f.cust_ac_no=a.ac_no)
inner join fcbov.STTMS_TRN_CODE_CHG_DETAIL@fcrptprd t on t.trn_code=a.trn_code
where (1=1)
and (a.trn_dt >= f.start_stmt_date)
and (a.trn_dt <= pend_date) 
and a.dont_showin_stmt = 'N' 
and (1= case when (prun_type='batch' and f.accset_final_flag='Y') then 1 
             when (prun_type='adhoc' and f.adhoc_flag='Y' and a.ac_no=wproces.pr_cont_adhoc) then 1 
             else 0 end)
and f.current_status_flag='Y'
and (1=case when wbranch is null then 1
            when wbranch is not null and f.branch_code=wbranch then 1
            else 0 end);
commit;


DBMS_UTILITY.EXEC_DDL_STATEMENT('create index stg_fees_trn_ini_IDX1 on stg_fees_trn_ini (AC_NO, BRANCH_CODE, TRN_CODE)');
DBMS_UTILITY.EXEC_DDL_STATEMENT('create index stg_fees_trn_ini_IDX2 on stg_fees_trn_ini (TRN_REF_NO)');

merge into stg_fees_trn_ini t
using(select unit_fee,trn_code from fcbov.sttm_trn_code_feelog_cu@fcrptprd) baza
on (baza.trn_code=t.trn_code)
when matched then update
  set t.unit_fee=baza.unit_fee;
commit;

INSERT /*+ APPEND NOLOGGING */ INTO stg_fees_transactions(
fees_process,
ac_no,
branch_code,
trn_code,
trn_desc,
unit_fee,
product_code,
product_description,
module,
fee_heading,
created_by,
date_created,
amount,
drcr_ind
)
(
select /*+ parallel(8) */
pidproces
,a.ac_no
,a.branch_code 
,a.trn_code
,a.trn_desc 
,a.unit_fee 
,b.product_code
,b.product_description
,a.module
,a.fee_heading 
,wproces.pr_created_by
,sysdate
,a.amount
,a.drcr_ind
from stg_fees_trn_ini a
Left join FCBOV.DETB_RTL_TELLER@fcrptprd d ON (a.TRN_REF_NO=d.TRN_REF_NO)
left join fcbov.CSTB_CONTRACT@fcrptprd c on c.contract_ref_no= a.TRN_REF_NO
Left join fcbov.cstm_product@fcrptprd b on b.product_code = nvl(c.product_code,d.product_code)
);
commit;


merge into bv_fees_account_set t 
using(select nvl(max(fees_stmt_number),0) as stmt_no ,a.account_number
from bv_fees_statements a
group by a.account_number
)baza
on(baza.account_number=t.cust_ac_no)
when matched then update
set
accset_last_stmt_number=baza.stmt_no;
commit;

if prun_type='batch' then
  sqlstmt:='truncate table STG_FEE_INTEREST_PROD';
  execute immediate sqlstmt;

  insert into stg_fee_interest_prod(prod, process, date_created, ude_id)
  select prod, pidproces, sysdate, ude_id
  from (
    SELECT DISTINCT PROD, ude_id
    FROM  FCBOV.ICTB_UDEVALS@fcrptprd
    where (1=1)
    and ude_id IN ('CR_INT_RATE_T1','CR_INT_RATE_T2','CR_INT_RATE_T3','CR_INT_RATE_T4','DR_INT_RATE')
  );
  commit;

  sqlstmt:='truncate table stg_fee_ictb_acc_pr';
  execute immediate sqlstmt;

  insert /*+ APPEND PARALLEL(8) */ into stg_fee_ictb_acc_pr (
    brn, acc, prod, sc_map_dt, gc_map_dt, last_calc_dt, last_liq_dt, next_liq_dt,
    last_accr_dt, next_accr_dt, last_schd_liq_dt, inc_mth, next_schd_liq_dt, first_calc_dt,
    next_schd_accr_dt, prod_type, has_accr, next_calc_dt, prod_accr, has_problems, bkval_mincalc_date,
    bkval_recalc_flag, first_first_calc_date, imat_problems, deposit, next_event_dt, ccy, aclass,
    process, stop_ic, tax_product, defer_liq_dt, ac_class_type, billing_prod, bill_product_code,
    last_inv_gen_date, next_inv_gen_date, bill_acc_type, sys_ac_level, sublevel, account_type,
    system_account, recalc_accr_on_liqn, date_created, brn_acc, created_by
  )
  select /*+ PARALLEL(8) */
    brn, acc, prod, sc_map_dt, gc_map_dt, last_calc_dt, last_liq_dt, next_liq_dt,
    last_accr_dt, next_accr_dt, last_schd_liq_dt, inc_mth, next_schd_liq_dt, first_calc_dt,
    next_schd_accr_dt, prod_type, has_accr, next_calc_dt, prod_accr, has_problems, bkval_mincalc_date,
    bkval_recalc_flag, first_first_calc_date, imat_problems, deposit, next_event_dt, ccy, aclass,
    process, stop_ic, tax_product, defer_liq_dt, ac_class_type, billing_prod, bill_product_code,
    last_inv_gen_date, next_inv_gen_date, bill_acc_type, sys_ac_level, sublevel, account_type,
    system_account, recalc_accr_on_liqn, sysdate, brn||acc, nvl(wproces.pr_created_by,'admin')
  from FCBOV.ictb_acc_pr@fcrptprd;
  commit;
end if;

/* OPTIMIZATION: 03 - Added PARALLEL hint for DB Link join performance */
merge /*+ PARALLEL(8) */ into bv_fees_account_set a
using(
  select brn,acc,cont.prod, cond_key, ccy, ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance
  ,case when rate_code is null then 0 else 1 end as rate_code_check 
  from
  (
    SELECT brn, acc, a.prod, a.ccy
    FROM stg_fee_ictb_acc_pr a 
         , STG_FEE_INTEREST_PROD b
    where a.prod=b.prod
    and b.ude_id='DR_INT_RATE'
  ) cont,
  (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
    , ude_dt, rate_dt, ude_variance
    from
    (SELECT /*+ DRIVING_SITE(a) */ prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
      , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
      FROM  FCBOV.ICTB_UDEVALS@fcrptprd a
      where ude_id= 'DR_INT_RATE'
      AND (1=case when NVL(RATE,0) <> 0 then 1
                  when NVL(AMT,0) <> 0 then 1
                  else 0 end)
      and ude_eff_dt <=pend_date
    ) where rn=1
  ) valori
  where (1=1)
  and cont.prod=valori.prod
  and valori.cond_key like 'ALL%'
) baza
on (a.branch_code=baza.brn
  and a.cust_ac_no=baza.acc
  and 'ALL'||a.account_class||a.ccy=baza.cond_key
)
when matched then update
set a.dr_product=baza.prod,
a.DR_INTEREST_RT=nvl(baza.amt,0) + nvl(baza.rate,0) +nvl(baza.ude_variance,0),
a.dr_rate_code_flag = (case when baza.rate_code_check = 0 then 'N' else 'Y' end)  
WHERE current_status_flag='Y'
and (1= case when (prun_type='batch' and accset_final_flag='Y') then 1
             when (prun_type='adhoc' and adhoc_flag='Y' and cust_ac_no=wproces.pr_cont_adhoc)then 1
             else 0 end) 
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end);
commit;


merge /*+ PARALLEL(8) */ into bv_fees_account_set a
using(
  select brn,acc,cont.prod, cond_key, ccy, ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance
  from
  (
    SELECT brn, acc, a.prod, a.ccy , a.brn_acc
    FROM stg_fee_ictb_acc_pr a 
         , STG_FEE_INTEREST_PROD b
    where a.prod=b.prod
    and b.ude_id='DR_INT_RATE'
  ) cont,
  (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
    , ude_dt, rate_dt, ude_variance
    from
    (SELECT /*+ DRIVING_SITE(a) */ prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
      , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
      FROM  FCBOV.ICTB_UDEVALS@fcrptprd a
      where ude_id= 'DR_INT_RATE'
      and ude_eff_dt <=pend_date
    ) where rn=1
  ) valori
  where (1=1)
  and cont.prod=valori.prod
  and cont.brn_acc=valori.cond_key
) baza
on (a.branch_code=baza.brn
  and a.cust_ac_no=baza.acc
  and a.branch_code||a.cust_ac_no=cond_key
)
when matched then update
set a.dr_product=baza.prod,
a.DR_INTEREST_RT=nvl(baza.amt,0) + nvl(baza.rate,0) +nvl(baza.ude_variance,0) 
WHERE current_status_flag='Y'
and (1= case when (prun_type='batch' and accset_final_flag='Y') then 1
             when (prun_type='adhoc' and adhoc_flag='Y' and cust_ac_no=wproces.pr_cont_adhoc)then 1
             else 0 end) 
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end);
commit;


merge /*+ PARALLEL(8) */ into bv_fees_account_set a
using(
  select brn,acc, cond_key,prod
  ,sum(case when ude_id='CR_INT_RATE_T1' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma1
  ,sum(case when ude_id='CR_INT_RATE_T2' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma2
  ,sum(case when ude_id='CR_INT_RATE_T3' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma3
  ,sum(case when ude_id='CR_INT_RATE_T4' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma4
  ,sum(case when rate_code is null then 0 else 1 end) as suma_rate_code 
  from (
      select brn,acc,cont.prod, cond_key, ccy, valori.ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance
      from
      (
        SELECT brn, acc, a.prod, a.ccy ,b.ude_id
        FROM stg_fee_ictb_acc_pr a 
             , STG_FEE_INTEREST_PROD b
        where a.prod=b.prod
        and b.ude_id in ('CR_INT_RATE_T1','CR_INT_RATE_T2','CR_INT_RATE_T3','CR_INT_RATE_T4') 
      ) cont,
      (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
        , ude_dt, rate_dt, ude_variance
        from
        (SELECT /*+ DRIVING_SITE(a) */ prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
          , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
          FROM  FCBOV.ICTB_UDEVALS@fcrptprd a
          where ude_id in ('CR_INT_RATE_T1','CR_INT_RATE_T2','CR_INT_RATE_T3','CR_INT_RATE_T4') 
          and ude_eff_dt <=pend_date
        ) where rn=1
      ) valori
      where (1=1)
      and cont.prod=valori.prod
      and cont.ude_id=valori.ude_id
      and valori.cond_key like 'ALL%'
    )
  group by brn,acc, cond_key,prod
) baza
on (a.branch_code=baza.brn
  and a.cust_ac_no=baza.acc
  and 'ALL'||a.account_class||a.ccy=baza.cond_key
)
when matched then update
set a.cr_product=baza.prod,
a.CR_INTEREST_RT_t1 = suma1,
a.CR_INTEREST_RT_t2 = suma2,
a.CR_INTEREST_RT_t3 = suma3,
a.CR_INTEREST_RT_t4 = suma4,
a.cr_rate_code_flag = (case when suma_rate_code = 0 then 'N' else 'Y' end) 
WHERE current_status_flag='Y'
and (1= case when (prun_type='batch' and accset_final_flag='Y') then 1
             when (prun_type='adhoc' and adhoc_flag='Y' and cust_ac_no=wproces.pr_cont_adhoc)then 1
             else 0 end) 
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end);
commit;


merge /*+ PARALLEL(8) */ into bv_fees_account_set a
using(
  select brn,acc, cond_key,prod
  ,sum(case when ude_id='CR_INT_RATE_T1' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma1
  ,sum(case when ude_id='CR_INT_RATE_T2' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma2
  ,sum(case when ude_id='CR_INT_RATE_T3' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma3
  ,sum(case when ude_id='CR_INT_RATE_T4' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma4
  from (
      select brn,acc,cont.prod, cond_key, ccy, valori.ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance
      from
      (
        SELECT brn, acc, a.prod, a.ccy , a.brn_acc ,b.ude_id
        FROM stg_fee_ictb_acc_pr a 
             , STG_FEE_INTEREST_PROD b
        where a.prod=b.prod
        and b.ude_id in ('CR_INT_RATE_T1','CR_INT_RATE_T2','CR_INT_RATE_T3','CR_INT_RATE_T4') 
      ) cont,
      (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
        , ude_dt, rate_dt, ude_variance
        from
        (SELECT /*+ DRIVING_SITE(a) */ prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
          , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
          FROM  FCBOV.ICTB_UDEVALS@fcrptprd a
          where ude_id in ('CR_INT_RATE_T1','CR_INT_RATE_T2','CR_INT_RATE_T3','CR_INT_RATE_T4') 
          and ude_eff_dt <=pend_date
        ) where rn=1
      ) valori
      where (1=1)
      and cont.prod=valori.prod
      and cont.ude_id=valori.ude_id
      and cont.brn_acc=valori.cond_key
    )
  group by brn,acc, cond_key,prod
) baza
on (a.branch_code=baza.brn
  and a.cust_ac_no=baza.acc
  and a.branch_code||a.cust_ac_no=cond_key
)
when matched then update
set a.cr_product=baza.prod,
a.CR_INTEREST_RT_t1 = suma1,
a.CR_INTEREST_RT_t2 = suma2,
a.CR_INTEREST_RT_t3 = suma3,
a.CR_INTEREST_RT_t4 = suma4
WHERE current_status_flag='Y'
and (1= case when (prun_type='batch' and accset_final_flag='Y') then 1
             when (prun_type='adhoc' and adhoc_flag='Y' and cust_ac_no=wproces.pr_cont_adhoc)then 1
             else 0 end) 
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end);
commit;


insert into bv_fees_statements(
fees_id, fees_process, account_number, branch_code, status, fees_file_name, fees_stmt_number, cust_no, ac_desc,
ccy, cust_address1, cust_address2, cust_address3, cust_address4, cust_address5, cust_address6, iban_ac_no,
date_from, date_to, stmt_date, total_fees_paid, total_interest_paid, total_interest_earned, stmt_del_method,
created_by, date_created, account_name, int_paid_not_applicable_flag, int_earn_not_applicable_flag,
dr_interest_rt, cr_interest_rt_t1, cr_interest_rt_t2, cr_interest_rt_t3, cr_interest_rt_t4, dr_product, cr_product,
dr_prod_desc, cr_prod_desc, MGR_ACCRUED_DR_INTRT, MGR_ACCRUED_CR_INTRT, mgr_in_stmt_flag, cr_rate_code_flag, dr_rate_code_flag 
)
(
select /*+ PARALLEL(8) */
bv_fee_statements_sq.nextval
, pidproces 
, s.cust_ac_no
, s.branch_code
, 1 
, 'SOFF_'||prun_type||'_'||s.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml' 
, nvl(s.accset_last_stmt_number,0) + 1 
, s.cust_no
, s.ac_desc
, s.ccy
, s.cust_address1
, s.cust_address2
, s.cust_address3
, s.cust_address4
, s.cust_address5
, s.cust_address6
, s.iban_ac_no
, s.start_stmt_date 
, pend_date 
, s.accset_bank_date 
, 0 
, 0 
, 0 
, s.stmt_del_method
, wproces.pr_created_by 
, sysdate 
, s.class_description 
, 'Y'
, 'Y'
, s.dr_interest_rt
, s.cr_interest_rt_t1
, s.cr_interest_rt_t2
, s.cr_interest_rt_t3
, s.cr_interest_rt_t4
, s.dr_product
, s.cr_product
, a.product_description
, b.product_description
, 0 
, 0 
, 'N' 
,s.cr_rate_code_flag 
,s.dr_rate_code_flag  
from bv_fees_account_set s
left join fcbov.cstm_product@fcrptprd a on (dr_product=a.product_code)
left join fcbov.cstm_product@fcrptprd b on (cr_product=b.product_code)
where  current_status_flag='Y'
and (1= case when (prun_type='batch' and accset_final_flag='Y') then 1
             when (prun_type='adhoc' and adhoc_flag='Y' and cust_ac_no=wproces.pr_cont_adhoc)then 1
             else 0 end)
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end)
);
commit;


merge /*+ PARALLEL(8) */ into BV_FEES_STATEMENTS s 
using (
 select total_dr - total_cr as total_fees_paid, ac_no
 from (
        select sum(case when DRCR_IND = 'D' then AMOUNT else 0 end) total_dr
             , sum(case when DRCR_IND = 'C' then AMOUNT else 0 end) total_cr
             , ac_no
        from stg_fees_transactions t
        where t.fee_heading is not null
        group by AC_NO)
) baza
on ( baza.ac_no=s.account_number )
when matched then update
set s.TOTAL_FEES_PAID=nvl(baza.total_fees_paid,0)
where s.FEES_PROCESS = pidproces;
commit;

/* OPTIMIZATION: 04 - CONSOLIDATED Interest Paid and Earned into a SINGLE MERGE block. 
   Cut execution time massively by reading `bv_all_ac_entries` only once for both metrics. */
merge /*+ PARALLEL(8) */ into bv_fees_statements b
using (
    select a.fees_id,
           sum(case when t.drcr_ind = 'D' then t.fcy_amount else 0 end) as int_paid,
           sum(case when t.drcr_ind = 'C' then t.fcy_amount else 0 end) as int_earned
    from bv_fees_statements a
    inner join bv_all_ac_entries t on (t.ac_no = a.account_number)
    where a.fees_process = pidproces
      and t.event_code = 'ILIQ'
      and t.amount_tag in ('ILIQ', 'IACQUIRED')
      and t.trn_dt between a.date_from and a.date_to
      and t.trn_desc like '%INTEREST%'
      and t.ac_no = t.related_account
    group by a.fees_id
) baza
on (b.fees_id = baza.fees_id)
when matched then update
set b.total_interest_paid = baza.int_paid,
    b.total_interest_earned = baza.int_earned,
    b.int_paid_not_applicable_flag = case when baza.int_paid > 0 then 'N' else b.int_paid_not_applicable_flag end,
    b.int_earn_not_applicable_flag = case when baza.int_earned > 0 then 'N' else b.int_earn_not_applicable_flag end
where b.fees_process = pidproces;
commit;


/* OPTIMIZATION: 05 - CONSOLIDATED 4 SEQUENTIAL UPDATES on bv_fees_statements into a SINGLE SCAN. */
update /*+ PARALLEL(8) */ bv_fees_statements t
set int_earn_not_applicable_flag = 
        case when (int_earn_not_applicable_flag = 'Y' and 
                  (nvl(cr_interest_rt_t1,0)<>0 or nvl(cr_interest_rt_t2,0)<>0 or 
                   nvl(cr_interest_rt_t3,0)<>0 or nvl(cr_interest_rt_t4,0)<>0 or cr_rate_code_flag='Y'))
             then 'N' else int_earn_not_applicable_flag end,
    int_paid_not_applicable_flag = 
        case when (int_paid_not_applicable_flag = 'Y' and 
                  (nvl(dr_interest_rt,0)<>0 or dr_rate_code_flag='Y'))
             then 'N' else int_paid_not_applicable_flag end
where t.fees_process = pidproces;
commit;

if prun_type='adhoc' then
  begin
    select branch_code,fees_stmt_number into wbranch_code,wstmt_no
    from bv_fees_statements
    where account_number=wproces.pr_cont_adhoc  and fees_process=pidproces; 
  exception
    when no_data_found then
    wmesaj:='Was not found branch code from account '||wproces.pr_cont_adhoc||'!';
    raise exceptie;
  end;

  fcbov.Global.PR_INIT(wbranch_code, 'SYSTEM');

  update fcbov.STTM_CUST_ACCOUNT
  set last_statement_no=wstmt_no,
  last_generation_date=wproces.pr_bank_date
  where cust_ac_no=wproces.pr_cont_adhoc;
  commit;
end if;

update bv_processes a set a.pr_status=3
where a.pr_id=pidproces and a.pr_bank_date=wproces.pr_bank_date;

commit;

message_log
(pidproces
,1 
,'fee_statements'
,wproces.pr_bank_date
,'End'
,wproces.pr_created_by
,prun_type
,wproces.pr_cont_adhoc);

return 'OK';

exception
 when exceptie then
 rollback;
 message_log
 (pidproces
 ,2  
 ,'fee_statements'
 ,nvl(wproces.pr_bank_date,sysdate)
 ,wmesaj
 ,wproces.pr_created_by
 ,prun_type
 ,wproces.pr_cont_adhoc);
 begin
  select count(*) into wcnt from bv_run_log a
  where (1=1)
  and a.lg_proces=pidproces
  and a.lg_type=2;
exception
  when others then null;
end;

update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
where a.pr_id=pidproces;
commit;
return wmesaj;

when others then
 rollback;
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 message_log
 (pidproces
 ,2  
 ,'fee_statements'
  ,nvl(wproces.pr_bank_date,sysdate) 
 ,wmesaj
 ,wproces.pr_created_by
 ,prun_type
 ,wproces.pr_cont_adhoc);

 begin
  select count(*) into wcnt from bv_run_log a
  where (1=1)
  and a.lg_proces=pidproces
  and a.lg_type=2;
exception
  when others then null;
end;

wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
where a.pr_id=pidproces;
commit;
return wmesaj;

end accounts_set;

end fstmt_d;

/
