--------------------------------------------------------
--  DDL for Function REISSUE_LOAN_STATEMENT
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."REISSUE_LOAN_STATEMENT" 
RETURN varchar2 is
/*
       --24/10/2023 Doru
    Functie pentru regenerare statements AD-HOC
    Inainte de a rula functia trebuie sa inseram extrasele pe care vrem sa le regeneram in tabelul reissue_loan_stmt_acc
insert into bovasig.stg_reissue_loan_stmt
(
account_number
,id_stmt
,status
,date_created
,created_by
)
select
account_number
, LNST_ID
, '1'
, sysdate,
 LNST_CREATED_BY
from bovasig.bv_loan_statements
where account_number ='40020491617' and LNST_STMT_NUMBER='20';
Nu se pot rula doua extrase pentru acelasi cont(account_number). Se ruleaza toti pasii pentru fiecare extras daca este acelasi cont.
Dupa ce se ruleaza functia trebuie sa se ceara un extras AD-HOC pe orice alt cont inafara de acesta pentru a fi regenerat

*/

--changed 02.03.2026 -Andreea
--for CPRD-14680 -> eliminate entries with PROV_12C for dr_acc_role from transaction list and balances

--changed 23.06.2026 -Andreea
--for NCHR-18351 and CREQ-1173 -> Added TC7 - Covid_19_PROV_12C component on BOVASIG statement regarding NCHR-18351

wmesaj varchar2(4000);
exceptie exception;
pidproces number;
puser varchar2(50);
-----------
begin
pidproces:=bv_processes_sq.nextval;
puser:='admin';

message_log
(pidproces
,1 --info
,'REISSUE_LOAN_STATEMENT'
,sysdate
,'Start'
,puser
,'manual'
,'');


--delete from stg_loan_transactions where account_number in (select account_number from bovasig.stg_reissue_loan_stmt where status='1'); commit;
--delete from stg_cltb_event_entries where account_number in (select account_number from bovasig.stg_reissue_loan_stmt where status='1'); commit;

execute immediate 'truncate table bv_loan_regenerate';
execute immediate 'truncate table stg_cltb_trn_reissue';
execute immediate 'truncate table stg_loan_trn_reissue';


--CPRD-14680
--pasul 1: populare tabel temporar de extrase
insert into bv_loan_regenerate
(
lnst_id,
lnst_process,
branch_code,
account_number,
ccy,
customer_id,
customer_name,
product_code,
product_category,
product_description,
lnst_stmt_reason,
lnst_stmt_number,
lnst_file_name,
lnst_status,
lnst_date_from,
lnst_date_to,
lnst_file_path,
lnst_errors_number,
lnst_initial_balance,
lnst_total_dr,
lnst_total_cr,
lnst_final_balance,
lnst_accrued_interest,
stmt_del_method,
statement_frequency,
adhoc_flag,
iban_ac_no,
charge_flag,
charge_status,
first_stmt_of_month,
charge_account,
account_designation,
interest_rate,
odpr_pnl_rate,
odin_pnl_rate,
address1,
address2,
address3,
address4,
country_desc,
postal_code,
branch_name,
ac_desc,
lnst_created_by,
lnst_date_created,
account_status
)
select
lnst_id,
pidproces,
BRANCH_CODE,
ACCOUNT_NUMBER,
CCY,
CUSTOMER_ID,
CUSTOMER_NAME,
PRODUCT_CODE,
PRODUCT_CATEGORY,
PRODUCT_DESCRIPTION,
LNST_STMT_REASON,
LNST_STMT_NUMBER,
LNST_FILE_NAME,
lnst_status, --lnst_status,
LNST_DATE_FROM,
LNST_DATE_TO,
LNST_FILE_PATH,
LNST_ERRORS_NUMBER,
LNST_INITIAL_BALANCE,
LNST_TOTAL_DR,
LNST_TOTAL_CR,
LNST_FINAL_BALANCE,
LNST_ACCRUED_INTEREST,
STMT_DEL_METHOD,
STATEMENT_FREQUENCY,
ADHOC_FLAG,
IBAN_AC_NO,
CHARGE_FLAG,
CHARGE_STATUS,
FIRST_STMT_OF_MONTH,
CHARGE_ACCOUNT,
ACCOUNT_DESIGNATION,
INTEREST_RATE,
ODPR_PNL_RATE,
ODIN_PNL_RATE,
ADDRESS1,
ADDRESS2,
ADDRESS3,
ADDRESS4,
COUNTRY_DESC,
POSTAL_CODE,
BRANCH_NAME,
AC_DESC,
LNST_CREATED_BY,
LNST_DATE_CREATED,
ACCOUNT_STATUS
from bv_loan_statements b
where exists (select s.account_number
              from stg_reissue_loan_stmt s
              where b.account_number=s.account_number
              and b.lnst_id=s.id_stmt
              and s.status = '1');

commit;
--CPRD-14680


--pasul 2: insert in tabel de tranzactii

INSERT INTO stg_cltb_trn_reissue(
lnst_id
,BRANCH_CODE
,ACCOUNT_NUMBER
,EVENT_CODE
,EVENT_DESC
,VALUE_DATE
,AMOUNT
,AMOUNT_SETTLED
,AMOUNT_TAG
,CCY
,ENTRY_PASSED
,DRTRNREFNO
,CRTRNREFNO
,LCY_AMOUNT
,STTL_MODE
,STTL_PROD
,STTL_ACC
,STTL_CCY
,STTL_BRN
,STTL_DETAILS
,EVENT_SEQ_NO
,PROCESS_NO
,AMOUNT_EXP
,AMOUNT_ODUE
,INCR_DECR_FLAG
,LCY_UPDATED
,FROM_STATUS
,TO_STATUS
,SOURCE_CODE
,RELATED_CUSTOMER
,OLD_RELATED_CUSTOMER
,EXCH_RATE
,SCHEDULE_DUE_DATE
,COMPONENT_NAME
,DR_BRN
,DR_ACC
,DR_CCY
,DR_TRN_CODE
,DR_INSTRUMENT_CODE
,CR_BRN
,CR_ACC
,CR_CCY
,CR_TRN_CODE
,CR_INSTRUMENT_CODE
,STTL_REF_NO
,MODE_REF_NO
,ROUTING_NO
,END_POINT
,EXTERNAL_ACCOUNT_NO
,EXTERNAL_ACCOUNT_NAME
,CLEARING_BANK
,CLEARING_BRANCH
,INSTRUMENT_NO
,SECTOR_CODE
,INTERFACE_ID
,DR_ACC_ROLE
,CR_ACC_ROLE
,ENTRY_PAIR_NO
,REIM_STTL_MODE
,REIM_STTL_PROD
,REIM_STTL_ACC
,REIM_STTL_CCY
,REIM_STTL_BRN
,REIM_STTL_DETAILS
,REIM_AMOUNT_SETTLED
,DR_MIS_HEAD
,CR_MIS_HEAD
,DR_INTERNAL_GL_TYPE
,CR_INTERNAL_GL_TYPE
,CR_GAAP_INDICATOR
,DR_GAAP_INDICATOR
,DR_NETTING
,CR_NETTING
,DR_ROLE_TYPE
,CR_ROLE_TYPE
,DR_AMT_TAG_TYPE
,CR_AMT_TAG_TYPE
,PRODUCT_CODE
,DR_AMOUNT_TAG_TYPE
,CR_AMOUNT_TAG_TYPE
,EVENT_ENTRY_SR_NO
,REVERSED_ENTRY_NO
,PAYMENT_DETAILS_1
,PAYMENT_DETAILS_2
,PAYMENT_DETAILS_3
,PAYMENT_DETAILS_4
,STMT_PROCESS_NO
,FUTURE_TRN_FLAG
,PAST_TRN_FLAG
,DATE_CREATED
,CREATED_BY
,trn_desc
,execution_date
,component_desc
,reversal_flag
,rnog_trn_component_type
)
Select
acc.lnst_id
,EV.BRANCH_CODE
,EV.ACCOUNT_NUMBER
,EV.EVENT_CODE
,nvl(evdesc.event_descr, ev.event_code)
,EV.VALUE_DATE
,AMOUNT
,AMOUNT_SETTLED
,ev.AMOUNT_TAG
,ev.CCY
,ENTRY_PASSED
,DRTRNREFNO
,CRTRNREFNO
,LCY_AMOUNT
,STTL_MODE
,STTL_PROD
,STTL_ACC
,STTL_CCY
,STTL_BRN
,STTL_DETAILS
,ev.EVENT_SEQ_NO
,EV.PROCESS_NO
,AMOUNT_EXP
,AMOUNT_ODUE
,INCR_DECR_FLAG
,LCY_UPDATED
,FROM_STATUS
,TO_STATUS
,SOURCE_CODE
,RELATED_CUSTOMER
,OLD_RELATED_CUSTOMER
,EXCH_RATE
,SCHEDULE_DUE_DATE
,ev.COMPONENT_NAME
,DR_BRN
,DR_ACC
,DR_CCY
,DR_TRN_CODE
,DR_INSTRUMENT_CODE
,CR_BRN
,CR_ACC
,CR_CCY
,CR_TRN_CODE
,CR_INSTRUMENT_CODE
,STTL_REF_NO
,MODE_REF_NO
,ROUTING_NO
,END_POINT
,EXTERNAL_ACCOUNT_NO
,EXTERNAL_ACCOUNT_NAME
,CLEARING_BANK
,CLEARING_BRANCH
,INSTRUMENT_NO
,SECTOR_CODE
,ev.INTERFACE_ID
,DR_ACC_ROLE
,CR_ACC_ROLE
,ENTRY_PAIR_NO
,REIM_STTL_MODE
,REIM_STTL_PROD
,REIM_STTL_ACC
,REIM_STTL_CCY
,REIM_STTL_BRN
,REIM_STTL_DETAILS
,REIM_AMOUNT_SETTLED
,DR_MIS_HEAD
,CR_MIS_HEAD
,DR_INTERNAL_GL_TYPE
,CR_INTERNAL_GL_TYPE
,CR_GAAP_INDICATOR
,DR_GAAP_INDICATOR
,DR_NETTING
,CR_NETTING
,DR_ROLE_TYPE
,CR_ROLE_TYPE
,DR_AMT_TAG_TYPE
,CR_AMT_TAG_TYPE
,EV.PRODUCT_CODE
,DR_AMOUNT_TAG_TYPE
,CR_AMOUNT_TAG_TYPE
,EVENT_ENTRY_SR_NO
,REVERSED_ENTRY_NO
,PAYMENT_DETAILS_1
,PAYMENT_DETAILS_2
,PAYMENT_DETAILS_3
,PAYMENT_DETAILS_4
,pidproces
,CASE WHEN  coalesce(liq.execution_date,c.execution_date,ev.value_date)>acc.lnst_date_to then 'Y' else 'N' end as FTR_TRN_FLAG
,case when coalesce(liq.execution_date,c.execution_date,ev.value_date)<acc.lnst_date_from then 'Y'
  else 'N' end as PAST_TRN_FLAG
,SYSDATE
,puser
,nvl(m.transaction_desc,ev.amount_tag)
,nvl(liq.execution_date,c.execution_date)
,case
      when m.component_desc is not null then m.component_desc
      when ev.component_name='PRINCIPAL' then 'Capital'
      when ev.component_name='MAIN_INT' then 'Interest' --Interest Portion
      when ev.component_name='PEN_PRIN' then 'Interest' -- modificat 30.03.2020 pentru CPRD-1314 si CPRD-1329
      when ev.component_name='COVID_19' then 'Interest' --adaugta 24.06.2020 pentru CREQ-378
      else replace(initcap(comp.component_desc),' ','') end --elimin spatiile si las doar primele litere mari
,'N'
,case

      when ev.amount_tag like '%_WAVD' then 'WAVD'
      when ev.amount_tag like '%_LIQD' then 'LIQD'
      else 'N' end
FROM FCUBS.CLTB_EVENT_ENTRIES@fcrptprd EV
inner join bv_loan_regenerate ACC ON ( EV.ACCOUNT_NUMBER=ACC.ACCOUNT_NUMBER) -- modificat
inner join bovasig.stg_reissue_loan_stmt rs ON ( ACC.LNST_ID=rs.id_stmt and rs.status='1')
inner join bv_loan_events_mapping m on (ev.event_code=m.event_code and ev.amount_tag = m.amount_tag and nvl(m.showin_stmt_flag,'N')='Y')
inner join (select * from  BV_LOAN_COMPONENTS comp where
            1=case when component_name='PRINCIPAL' then 1
                   when rep_type='Interest' then 1
                   when component_name='COVID_19' then 1
                   else 0
            end) comp on (ev.component_name=comp.component_name)
inner join (select event_code, max(event_descr) as event_descr
    from FCUBS.Cstb_event@fcrptprd
    where (1=1)
    and module='CL'--event_code='ACCR'
    group by event_code) evdesc on (ev.event_code=evdesc.event_code)
left join
  (select * from
    (select row_number() over (partition by  ACCOUNT_NUMBER/*, BRANCH_CODE*/, COMPONENT_NAME, EVENT_CODE, EVENT_SEQ_NO
                                         order by EXECUTION_DATE) as rn --desc modificat 03.12.2019 -- cuat-2616
        , t.*
        from FCUBS.CLTB_ACCOUNT_EVENTS_DIARY@fcrptprd t
        where exists (
                select 1
                from bv_loan_regenerate r
                where r.account_number = t.account_number
                      )
    )where rn=1
  ) c
     on (ev.account_number=c.account_number
          --and ev.branch_code=c.branch_code
          and ev.event_code=c.event_code
          and ev.event_seq_no=c.event_seq_no
          --and ev.component_name=c.component_name --modificat mai jos
          and ev.component_name = case when c.component_name='ALL' then ev.component_name else c.component_name end --modificat 08.04.2020 pentru CPRD-1314 --la REVV avem doar ALL pe col asta
          )
--left join FCUBS.cltm_product_components@fcrptprd comp on (ev.product_code=comp.product_code
          --and ev.component_name=comp.component_name)--pentru component_desc
left join FCUBS.cltbs_liq@fcrptprd liq on (liq.account_number=ev.account_number --adaugat 04.12.2019 --CUAT-2740
                                  and liq.event_seq_no=ev.event_seq_no
                                  and liq.branch_code=ev.branch_code)
WHERE  (1=1)

and ev.component_name not like '%FEE%'


and 1= case
            when ev.event_code='MLIQ' and ev.DR_ACC='44.03.930' then 0 --adaugat 27.05.2020 -mail: Wrong transactions in loan statements (CPRD-751) --nu iau tranzactia
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='Y' and substr(nvl(ev.STTL_ACC,'N'),1,3)<>'16.'  then 1
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='N' then 1 --modificat 26.05.2020 pentru CPRD-751
            when m.take_drcr_leg='CR' and trim(ev.crtrnrefno) is not null then 1
       else 0 end
and (1=case when ev.dr_acc_role like ('%PROV_12C%') 
                 and ev.dr_acc_role not like ('%COVID_19_PROV_12C%') then 0
       else 1 end);--added for CPRD-14680
commit;


update stg_cltb_trn_reissue ev
set PAST_TRN_FLAG='Y'
where exists(select 1 from stg_loan_trn_migration m
       where ev.account_number=m.related_account
       and m.event_sr_no=ev.event_seq_no
       and m.trn_code='MGR'
       and m.event=ev.event_code
       and exists (
                select 1
                from bv_loan_regenerate r
                where r.lnst_id = ev.lnst_id
)
);
commit;


merge into stg_cltb_trn_reissue c
using (
  with bb as (select  acc.id_stmt as lnst_id, ev.*
  from FCUBS.cltb_event_entries@fcrptprd ev
  inner join bovasig.stg_reissue_loan_stmt ACC ON (EV.ACCOUNT_NUMBER=ACC.account_number and status='1')
  inner join bv_loan_events_mapping m on (ev.event_code=m.event_code and ev.amount_tag = m.amount_tag and nvl(m.showin_stmt_flag,'N')='Y')
  where  0= case when ev.event_code='MLIQ' and ev.DR_ACC='44.03.930' then 0
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='Y' and substr(nvl(ev.STTL_ACC,'N'),1,3)<>'16.'  then 1
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='N' then 1
            when m.take_drcr_leg='CR' and trim(ev.crtrnrefno) is not null then 1
       else 0 end
         ) --adaugat 02.07.2020 pentru CREQ-378



  select a.* --iau tranzactia cu REVP sau REVD
  from stg_cltb_trn_reissue a
  inner join stg_cltb_trn_reissue b
  on (a.account_number=b.account_number
      and a.lnst_id=b.lnst_id
      and a.branch_code=b.branch_code
      and a.execution_date=b.execution_date
      and -a.amount=b.amount
      --and substr(a.drtrnrefno,1,length(a.drtrnrefno)-1)=substr(b.drtrnrefno,1,length(b.drtrnrefno)-1) --comentat 23.03.2020
      and a.reversed_entry_no=b.event_seq_no
  )
  where (1=1)
  and ((a.event_code='REVP' and b.event_code<>'REVP') or (a.event_code='REVD' and b.event_code<>'REVD'))
  --and a.lnst_id in (select id_stmt from bovasig.stg_reissue_loan_stmt where status='1')
  union all

  select b.* --iau celalalta tranzactie
  from stg_cltb_trn_reissue a
  inner join stg_cltb_trn_reissue b
  on (a.account_number=b.account_number
      and a.lnst_id=b.lnst_id
      and a.branch_code=b.branch_code
      and a.execution_date=b.execution_date
      and -a.amount=b.amount
      --and substr(a.drtrnrefno,1,length(a.drtrnrefno)-1)=substr(b.drtrnrefno,1,length(b.drtrnrefno)-1) --comentat 23.03.2020
      and a.reversed_entry_no=b.event_seq_no
  )
  where (1=1)
  and ((a.event_code='REVP' and b.event_code<>'REVP') or (a.event_code='REVD' and b.event_code<>'REVD'))
   --and a.lnst_id in (select id_stmt from bovasig.stg_reissue_loan_stmt where status='1')

--adaugat 02.07.2020 pentru CREQ-378
--changed at 20201009 froom union all to simple union  union all
union
  select a.* --iau trazatia REVD/REVP care este pe o tranzactie care nu se afiseaza pe extras
  from stg_cltb_trn_reissue a
  inner join bb
  on (a.account_number=bb.account_number
      and a.lnst_id=bb.lnst_id
      and a.branch_code=bb.branch_code
     -- and a.execution_date=b.execution_date --nu e nevoie pt ca
      and -a.amount=bb.amount
      and a.reversed_entry_no=bb.event_seq_no
  )
  where (1=1)
  and ((a.event_code='REVP' and bb.event_code<>'REVP') or (a.event_code='REVD' and bb.event_code<>'REVD'))
)baza
on( c.lnst_id=baza.lnst_id --modificat
  and c.event_code=baza.event_code
  and c.ACCOUNT_NUMBER=baza.ACCOUNT_NUMBER--cheia unica in jos
  and c.BRANCH_CODE=baza.BRANCH_CODE
  and c.EVENT_SEQ_NO=baza.EVENT_SEQ_NO
  and nvl(c.CRTRNREFNO,'null')=nvl(baza.CRTRNREFNO,'null') --modificat 23.03.2020 -> am adaugat nvl sa mearga on
  and nvl(c.DRTRNREFNO,'null')=nvl(baza.DRTRNREFNO,'null')
  and nvl(c.AMOUNT_TAG,'null')=nvl(baza.AMOUNT_TAG,'null'))
when matched then update
  set c.reversal_flag='Y';
commit;

--added for CPRD-14680

merge into bv_loan_regenerate a
using(
  select /*branch_code,*/
    account_number
    ,lnst_id
    ,sum(case when crdr_flag='DR' and PAST_TRN_FLAG='Y' then amount else 0 end) past_dr --value_date < pdate
    ,sum(case when crdr_flag='CR' and PAST_TRN_FLAG='Y' then amount else 0 end) past_cr --value_date < pdate
    ,sum(case when crdr_flag='DR' and FUTURE_TRN_FLAG='N' and PAST_TRN_FLAG='N' then amount else 0 end) total_dr --value_date >= pdate
    ,sum(case when crdr_flag='CR' and FUTURE_TRN_FLAG='N' and PAST_TRN_FLAG='N' then amount else 0 end) total_cr --value_date >= pdate
    ,sum(case when crdr_flag='DR' and FUTURE_TRN_FLAG='Y' then amount else 0 end) ftr_dr
    ,sum(case when crdr_flag='CR' and FUTURE_TRN_FLAG='Y' then amount else 0 end) ftr_cr
  from(
    select /*branch_code,*/ tr.account_number
      ,case when tr.CCY='EUR' then tr.LCY_AMOUNT else tr.AMOUNT end as amount
      ,case when m.balance_impact_sign='+' then 'CR'
            when m.balance_impact_sign='-' then 'DR'
            else null end as CRDR_FLAG
      ,tr.FUTURE_TRN_FLAG
      ,tr.PAST_TRN_FLAG
      ,tr.value_date
      ,tr.lnst_id as lnst_id
    from stg_cltb_trn_reissue tr
    left join bv_loan_events_mapping m on (tr.event_code=m.event_code and tr.amount_tag = m.amount_tag and nvl(m.showin_stmt_flag,'N')='Y')
    where  nvl(reversal_flag,'N')='N'  --fara tranzactiile cu reversal_flag=Y, sa nu imi strice total_cr si total_dr
  )
  group by
  /*branch_code,*/ account_number,lnst_id
) baza
on (/*a.branch_code=baza.branch_code and */a.account_number=baza.account_number and a.lnst_id=baza.lnst_id)
when matched then update
set a.LNST_INITIAL_BALANCE=nvl(past_cr,0) - nvl(past_dr,0),
    a.LNST_TOTAL_DR=baza.total_dr,
    a.LNST_total_cr=baza.total_cr,
    a.LNST_FINAL_BALANCE=nvl(past_cr,0) - nvl(past_dr,0) -baza.total_dr + baza.total_cr;


--added for CPRD-14680

commit;

delete from stg_cltb_trn_reissue  -- where past_trn_flag='Y' or future_trn_flag='Y';
where (1 = case when nvl(past_trn_flag,'N')='Y' then 1
                when nvl(future_trn_flag,'N')='Y' then 1
                when nvl(reversal_flag,'N')='Y' then 1 --adaug asta, sterg tranzactiile cu reversal, sa nu le afisez pe extras
                else 0 end);
commit;



--insert in tabelul de tranzactii
insert into stg_loan_trn_reissue(
  lnst_id,
  branch_code,
  account_number,
  event_code,
  event_desc,
  trn_ref_no,
  transaction_date,
  value_date,
  trn_desc,
  transaction_amt,
  exch_rate,
  incr_decr_flag,
  event_seq_no,
  date_created,
  created_by,
  rnog_trn_component_type
)
select
   t1.lnst_id
  ,nvl(t2.branch_code,t3.branch_code)
  ,t1.ac_no --account_number
  ,t1.ev_code --event_code
  ,t1.ev_desc --event_desc
  ,nvl(t2.trn_ref_no,t3.trn_ref_no) --trn_ref_no
  ,nvl(t1.exec_date,t1.dt) --COALESCE(t2.execution_date,t3.execution_date,t1.dt)
  ,t1.dt --value_date
  ,nvl(t2.trn_desc,t3.trn_desc)  --trn_desc
  ,t1.suma  --transaction_amt
  ,nvl(t2.exch_rate,t3.exch_rate)  --exch_rate
  ,nvl(t2.incr_decr_flag,t3.incr_decr_flag)  --incr_decr_flag
  ,t1.ev_seq  --event_seq_no
  ,sysdate --date_created
  ,puser --created by
  ,t1.rnog_trn_component_type --iau din primul select (este la fel peste tot)
from (select lnst_id,
            sum(amount) suma,
            max(execution_date) exec_date ,
            --branch_code br,
            account_number ac_no,
            event_code ev_code,
            event_desc ev_desc,
            event_seq_no ev_seq,
            value_date dt,
            rnog_trn_component_type --adaugat 08.04.2020 pt cprd-1314
       from stg_cltb_trn_reissue
       group by lnst_id, account_number/*, branch_code*/, event_seq_no, event_code, value_date,event_desc --modificat 07.02.2020
       ,rnog_trn_component_type
  )t1 --suma pe fiecare tranzactie
  left join (select lnst_id,
                case when incr_decr_flag='D' then  nvl(drtrnrefno,crtrnrefno) --am adaugat nvl, sa nu imi puna null pe extras
                         else nvl(crtrnrefno,drtrnrefno) end as trn_ref_no ,
                trn_desc,exch_rate, incr_decr_flag,
                branch_code,
                account_number,
                event_code,
                event_seq_no,
                event_desc,
                execution_date,
                value_date,
                rnog_trn_component_type,
                row_number() over (partition by  lnst_id, account_number, branch_code, event_seq_no, event_code, value_date,rnog_trn_component_type order by event_entry_sr_no desc)rn
              from stg_cltb_trn_reissue where component_name='PRINCIPAL' --tranzactia cu principal
        --and lnst_id in (select id_stmt from bovasig.stg_reissue_loan_stmt where status='1')
) t2 on (t1.lnst_id=t2.lnst_id
        and t1.ac_no=t2.account_number
        --and t1.br=t2.branch_code --modificat 07.02.2020
        and t1.ev_seq=t2.event_seq_no
        and t1.ev_code=t2.event_code
        and t1.dt=t2.value_date and t2.rn=1
        and t1.rnog_trn_component_type=t2.rnog_trn_component_type) --adaugat 08.04.2020 pt cprd-1314
  left join (select lnst_id,
                row_number() over (partition by  lnst_id, account_number, branch_code, event_seq_no, event_code, value_date,rnog_trn_component_type order by value_date )rn,
                case when incr_decr_flag='D' then  nvl(drtrnrefno,crtrnrefno) --am adaugat nvl, sa nu imi puna null pe extras
                     else nvl(crtrnrefno,drtrnrefno) end as trn_ref_no ,
                trn_desc,exch_rate, incr_decr_flag,
                branch_code,
                account_number,
                event_code,
                event_seq_no,
                event_desc,
                execution_date,
                value_date,
                rnog_trn_component_type
              from stg_cltb_trn_reissue
        --where lnst_id in (select id_stmt from bovasig.stg_reissue_loan_stmt where status='1')
) t3 on (t1.lnst_id=t3.lnst_id
        and t1.ac_no=t3.account_number
        --and t1.br=t3.branch_code --modificat 07.02.2020
        and t1.ev_seq=t3.event_seq_no
        and t1.ev_code=t3.event_code
        and t1.dt=t3.value_date and t3.rn=1
        and t1.rnog_trn_component_type=t3.rnog_trn_component_type);--o tranzactie, se ia cu nvl, ori cea cu principal, ori una de aici
commit;


merge into stg_loan_trn_reissue l
using (
  select lnst_id, account_number ,balanta_curenta,event_seq_no,event_code,rnog_trn_component_type ,lnst_initial_balance,lnst_final_balance,value_date
  from (
  select s.account_number ac_no,s.lnst_initial_balance,lnst_final_balance
  ,s.lnst_initial_balance +
  sum (case when m.balance_impact_sign='-' then -trn.amount
                                when m.balance_impact_sign='+' then trn.amount else 0 end )
                      over (partition by trn.lnst_id, trn.account_number order by trn.lnst_id, trn.event_seq_no,trn.value_date,trn.rnog_trn_component_type) as balanta_curenta
  ,trn.*
  ,row_number() over (partition by trn.lnst_id, trn.account_number, trn.event_seq_no, trn.event_code, trn.value_date , trn.rnog_trn_component_type order by trn.event_seq_no) rn
  from bv_loan_regenerate s --bv_loan_regenerate_20200416 s
  inner join stg_cltb_trn_reissue trn on (s.lnst_id = trn.lnst_id and s.account_number=trn.account_number)
  --inner join bovasig.stg_reissue_loan_stmt acc on (acc.id_stmt=s.lnst_id and acc.status = '1')
  left join bv_loan_events_mapping m on (trn.event_code=m.event_code and trn.amount_tag=m.amount_tag)
  ) where rn =1
) baza
on (l.lnst_id=baza.lnst_id and l.account_number=baza.account_number and l.event_seq_no=baza.event_seq_no and l.event_code=baza.event_code and l.rnog_trn_component_type=baza.rnog_trn_component_type
and l.value_date=baza.value_date)
when matched then update
  set balanta_curenta=baza.balanta_curenta;

commit;

update bv_loan_regenerate set lnst_status='1' where lnst_id
in (select id_stmt from  bovasig.stg_reissue_loan_stmt where status='1');
commit;

update bovasig.stg_reissue_loan_stmt
set status='3'
where status='1';
commit;


message_log
(pidproces
,1 --info
,'REISSUE_LOAN_STATEMENT'
,sysdate
,'End'
,puser
,'manual'
,'');


return 'OK';

--------------------------------
exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'REISSUE_LOAN_STATEMENT'
  ,sysdate
  ,wmesaj
  ,puser
  ,'manual'
  ,'');

  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'REISSUE_LOAN_STATEMENT'
  ,sysdate
  ,wmesaj
  ,puser
  ,'manual'
  ,'');
  return wmesaj;
end reissue_loan_statement;

/
