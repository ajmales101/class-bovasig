--------------------------------------------------------
--  DDL for Function GENERATE_LOAN_STMT_OD
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."GENERATE_LOAN_STMT_OD" (puser in varchar2)
RETURN varchar2 is
/*
    --6/2/2021
    --Functie pentru regenerare statements loan de la o data la alta data.
*/
wmesaj varchar2(4000);
exceptie exception;
pidproces number;

-----------
begin

if pidproces is null then
 select bv_processes_sq.nextval into pidproces  from dual;
end if;

message_log
(pidproces
,1 --info
,'GENERATE_LOAN_STMT_OD'
,sysdate
,'Start'
,puser
,'manual'
,'');

update LOAN_ACC_STMT_OD a
set a.date_from = nvl((select case when a.date_from < nvl(b.original_st_date, b.value_date) then nvl(b.original_st_date, b.value_date) else a.date_from end from fcbov.CLTB_ACCOUNT_APPS_MASTER@fcrptprd b where b.account_number=a.ac_no),a.date_from)
where status=1;
commit;

--pasul 1: insert in tabel de statements
insert into BV_LOAN_STMT_OD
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
bv_statements_sq.nextval,
pidproces,
b.branch_code,
b.account_number,
b.currency,
b.customer_id,
cust.customer_name1,
b.product_code,
b.product_category,
b.product_description,
'Internal',
1, --stnt no
'loans_batch_'||b.account_number||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml' ,
1, --status
laod.date_from, --date_from
laod.date_to, --date_to
0 as LNST_INITIAL_BALANCE
,0 as LNST_TOTAL_DR
,0 as LNST_TOTAL_CR
,0 as LNST_FINAL_BALANCE
,0--b.accrued_interest
,b.stmt_del_method
,b.statement_frequency
,'N' --adhoc_flag
,b.iban_ac_no
,'N' as CHARGE_FLAG --nu taxez
,'P' as CHARGE_STATUS
,'Y' --first_stmt_of_month --e primu extras pt toate conturile, le refac
,b.charge_account
,b.account_designation
,0--b.INTEREST_RATE
,0--b.ODPR_PNL_RATE
,0--b.ODIN_PNL_RATE
,b.address1
,b.address2
,b.address3
,b.address4
,b.country_desc
,b.postal_code
,b.branch_name
,b.ac_desc
,nvl(puser,'admin')
,sysdate
,case when b.account_status='V' then 'Reversed'
      when b.account_status='H' then 'Hold'
      when b.account_status='I' then 'Inactive'
      when b.account_status='Y' then 'Y'
      when b.account_status='A' then 'Active'
      when b.account_status='C' then 'Closed'
      when b.account_status='L' then 'Liquidated'
      else b.account_status end --account_status

from
bv_loan_account_set b
inner join LOAN_ACC_STMT_OD laod on ( b.account_number = laod.ac_no and laod.status=1)
inner join fcbov.sttm_customer@fcrptprd cust on (b.customer_id=cust.customer_no);
commit;


--merge pe accured interest
/*
merge into BV_LOAN_STMT_OD a
using(
  select  account_number
        ,sum(case when component_name='COVID_19' then  nvl(amount_due,0)-nvl(amount_settled,0)
                 else nvl(accrued_amount,0)-nvl(amount_settled,0)
            end ) as dobanda
  from fcbov.cltb_account_schedules@fcrptprd a--TODO: #### AICI NU SUNTEM SIGURI DACA SA FILTRAM SI DUPA O DATA #######################################################################################################################
  where (1=1)
  and component_name in ('MAIN_INT','PEN_PRIN','COVID_19')
  group by  account_number
) baza
on (a.account_number=baza.account_number)
when matched then update
set a.lnst_accrued_interest = case when a.account_status in ('Closed','Liquidated') and  abs(baza.dobanda)<=1 then 0
                                   else baza.dobanda end
where a.lnst_status=1;
commit;
*/

--merge alte coloane care e posibil sa se fi schimbat in account set , account_set contine valori de la data curenta nu de la date_to
--lom  unele valori din account set current, gen adresa etc. dar mai facem merge pe alte valori pe care le avem din account set curent pentru ca in trecut la date_to stmt poate aveau alta valoare gen interest rate.
--######
merge into BV_LOAN_STMT_OD a
using (
    select account_number,ude_id,branch_code,effective_date,resolved_value from
    (select c.account_number,c.ude_id,c.branch_code,c.effective_date,c.resolved_value,
    row_number() over( partition by c.account_number,c.branch_code,c.ude_id order by c.effective_date desc) rn
    from fcbov.cltb_account_ude_values@fcrptprd c
    inner join loan_acc_stmt_od l on (c.account_number=l.ac_no and l.status='1')
    where c.effective_date<=l.date_to --pdate
    and c.ude_id in ('INTEREST_RATE')--,'ODPR_PNL_RATE','ODIN_PNL_RATE')
    ) where rn=1
)baza
on (a.account_number=baza.account_number)
when matched then update
set a.interest_rate=baza.resolved_value;
commit;
merge into BV_LOAN_STMT_OD a
using (
    select account_number,ude_id,branch_code,effective_date,resolved_value from
    (select c.account_number,c.ude_id,c.branch_code,c.effective_date,c.resolved_value,
    row_number() over( partition by c.account_number,c.branch_code,c.ude_id order by c.effective_date desc) rn
    from fcbov.cltb_account_ude_values@fcrptprd c
    inner join loan_acc_stmt_od l on (c.account_number=l.ac_no and l.status='1')
    where c.effective_date<=l.date_to --pdate
    and c.ude_id in (/*'INTEREST_RATE',*/'ODPR_PNL_RATE'/*,'ODIN_PNL_RATE'*/)
    ) where rn=1
)baza
on (a.account_number=baza.account_number)
when matched then update
set a.ODPR_PNL_RATE=round(baza.resolved_value,4);
commit;
merge into BV_LOAN_STMT_OD a
using (
    select account_number,ude_id,branch_code,effective_date,resolved_value from
    (select c.account_number,c.ude_id,c.branch_code,c.effective_date,c.resolved_value,
    row_number() over( partition by c.account_number,c.branch_code,c.ude_id order by c.effective_date desc) rn
    from fcbov.cltb_account_ude_values@fcrptprd c
    inner join loan_acc_stmt_od l on (c.account_number=l.ac_no and l.status='1')
    where c.effective_date<=l.date_to --pdate
    and c.ude_id in ('ODIN_PNL_RATE')--,'ODPR_PNL_RATE','ODIN_PNL_RATE')
    ) where rn=1
)baza
on (a.account_number=baza.account_number)
when matched then update
set a.ODIN_PNL_RATE=round(baza.resolved_value,4);
commit;
--#####

--pasul 2: populare tabel de tranzactii 1:
execute immediate 'truncate table stg_cltb_trn_od';


INSERT INTO stg_cltb_trn_od(
BRANCH_CODE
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
EV.BRANCH_CODE
,EV.ACCOUNT_NUMBER
,EV.EVENT_CODE
,nvl(evdesc.event_descr, ev.event_code)
,EV.VALUE_DATE
,AMOUNT
,AMOUNT_SETTLED
,ev.AMOUNT_TAG
,acc.CCY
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
,PIDPROCES
,CASE WHEN  coalesce(liq.execution_date,c.execution_date,ev.value_date)>acc.lnst_date_to then 'Y' else 'N' end as FTR_TRN_FLAG
,case when coalesce(liq.execution_date,c.execution_date,ev.value_date)<=acc.lnst_date_from -1 then 'Y'
  else 'N' end as PAST_TRN_FLAG
,SYSDATE --DATE_CREATED
,PUSER
, nvl(m.transaction_desc,ev.amount_tag)--trn_desc
,nvl(liq.execution_date,c.execution_date)
,case
      when m.component_desc is not null then m.component_desc
      when ev.component_name='PRINCIPAL' then 'Capital'
      when ev.component_name='MAIN_INT' then 'Interest'
      when ev.component_name='PEN_PRIN' then 'Interest'
      when ev.component_name='COVID_19' then 'Interest'
      else replace(initcap(comp.component_desc),' ','') end
,'N' --reversal_flag
,case
      when ev.amount_tag like '%_WAVD' then 'WAVD'
      when ev.amount_tag like '%_LIQD' then 'LIQD'
      else 'N' end

FROM fcbov.CLTB_EVENT_ENTRIES@fcrptprd EV
inner join BV_LOAN_STMT_OD ACC ON (EV.ACCOUNT_NUMBER=ACC.ACCOUNT_NUMBER)
inner join bv_loan_events_mapping m on (ev.event_code=m.event_code and ev.amount_tag = m.amount_tag and nvl(m.showin_stmt_flag,'N')='Y')
inner join (select * from  BV_LOAN_COMPONENTS comp where
            1=case when component_name='PRINCIPAL' then 1
                   when rep_type='Interest' then 1
                   when component_name='COVID_19' then 1 --adaugat 24.06.2020 pentru CREQ-378
                   else 0
            end) comp on (ev.component_name=comp.component_name)
inner join (select event_code, max(event_descr) as event_descr
    from fcbov.Cstb_event@fcrptprd
    where (1=1) and module='CL'
    group by event_code) evdesc on (ev.event_code=evdesc.event_code)
left join (select * from
    (select row_number() over (partition by  ACCOUNT_NUMBER, COMPONENT_NAME, EVENT_CODE, EVENT_SEQ_NO
                                         order by EXECUTION_DATE) as rn , t.*
        from FCBOV.CLTB_ACCOUNT_EVENTS_DIARY@fcrptprd t
    )where rn=1
  ) c
     on (ev.account_number=c.account_number
          and ev.event_code=c.event_code
          and ev.event_seq_no=c.event_seq_no
          and ev.component_name = case when c.component_name='ALL' then ev.component_name else c.component_name end
          )
left join fcbov.cltbs_liq@fcrptprd liq on (liq.account_number=ev.account_number
                                  and liq.event_seq_no=ev.event_seq_no
                                  and liq.branch_code=ev.branch_code)
WHERE  (1=1)
and ev.component_name not like '%FEE%'
and 1= case
            when ev.event_code='MLIQ' and ev.DR_ACC='44.03.930' then 0
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='Y' and substr(nvl(ev.STTL_ACC,'N'),1,3)<>'16.'  then 1
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='N' then 1
            when m.take_drcr_leg='CR' and trim(ev.crtrnrefno) is not null then 1
       else 0 end
and acc.lnst_status=1
;
commit;


update stg_cltb_trn_od ev
set PAST_TRN_FLAG='Y'
where exists(select 1 from stg_loan_trn_migration m
       where ev.account_number=m.related_account
       and m.event_sr_no=ev.event_seq_no
       and m.trn_code='MGR'
       and m.event=ev.event_code);
commit;


--update pe flag-ul reversal_flag
merge into stg_cltb_trn_od c
using (
  with bb as (select  ev.*
  from fcbov.cltb_event_entries@fcrptprd ev
  inner join BV_LOAN_STMT_OD ACC ON (EV.ACCOUNT_NUMBER=ACC.ACCOUNT_NUMBER and acc.lnst_status=1)
  inner join bv_loan_events_mapping m on (ev.event_code=m.event_code and ev.amount_tag = m.amount_tag and nvl(m.showin_stmt_flag,'N')='Y')
  where  0= case when ev.event_code='MLIQ' and ev.DR_ACC='44.03.930' then 0
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='Y' and substr(nvl(ev.STTL_ACC,'N'),1,3)<>'16.'  then 1
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='N' then 1
            when m.take_drcr_leg='CR' and trim(ev.crtrnrefno) is not null then 1
       else 0 end
  )

  select a.*
  from stg_cltb_trn_od a
  inner join stg_cltb_trn_od b
  on (a.account_number=b.account_number
      and a.branch_code=b.branch_code
      and a.execution_date=b.execution_date
      and -a.amount=b.amount
      and a.reversed_entry_no=b.event_seq_no
  )
  where (1=1)
  and ((a.event_code='REVP' and b.event_code<>'REVP') or (a.event_code='REVD' and b.event_code<>'REVD'))

  union all

  select b.*
  from stg_cltb_trn_od a
  inner join stg_cltb_trn_od b
  on (a.account_number=b.account_number
      and a.branch_code=b.branch_code
      and a.execution_date=b.execution_date
      and -a.amount=b.amount
      and a.reversed_entry_no=b.event_seq_no
  )
  where (1=1)
  and ((a.event_code='REVP' and b.event_code<>'REVP') or (a.event_code='REVD' and b.event_code<>'REVD'))


  union
  select a.*
  from stg_cltb_trn_od a
  inner join bb
  on (a.account_number=bb.account_number
      and a.branch_code=bb.branch_code
      and -a.amount=bb.amount
      and a.reversed_entry_no=bb.event_seq_no
  )
  where (1=1)
  and ((a.event_code='REVP' and bb.event_code<>'REVP') or (a.event_code='REVD' and bb.event_code<>'REVD'))


)baza
on(c.event_code=baza.event_code
  and c.ACCOUNT_NUMBER=baza.ACCOUNT_NUMBER
  and c.BRANCH_CODE=baza.BRANCH_CODE
  and c.EVENT_SEQ_NO=baza.EVENT_SEQ_NO
  and nvl(c.CRTRNREFNO,'null')=nvl(baza.CRTRNREFNO,'null')
  and nvl(c.DRTRNREFNO,'null')=nvl(baza.DRTRNREFNO,'null')
  and nvl(c.AMOUNT_TAG,'null')=nvl(baza.AMOUNT_TAG,'null'))
when matched then update
  set c.reversal_flag='Y';
commit;


merge into BV_LOAN_STMT_OD  a
using(
  select
    account_number
    ,sum(case when crdr_flag='DR' and PAST_TRN_FLAG='Y' then amount else 0 end) past_dr
    ,sum(case when crdr_flag='CR' and PAST_TRN_FLAG='Y' then amount else 0 end) past_cr
    ,sum(case when crdr_flag='DR' and FUTURE_TRN_FLAG='N' and PAST_TRN_FLAG='N' then amount else 0 end) total_dr
    ,sum(case when crdr_flag='CR' and FUTURE_TRN_FLAG='N' and PAST_TRN_FLAG='N' then amount else 0 end) total_cr
    ,sum(case when crdr_flag='DR' and FUTURE_TRN_FLAG='Y' then amount else 0 end) ftr_dr
    ,sum(case when crdr_flag='CR' and FUTURE_TRN_FLAG='Y' then amount else 0 end) ftr_cr
  from(
    select account_number
      ,case when CCY='EUR' then LCY_AMOUNT else AMOUNT end as amount
      ,case
            when m.balance_impact_sign='+' then 'CR'
            when m.balance_impact_sign='-' then 'DR'
            else null end as CRDR_FLAG
      ,FUTURE_TRN_FLAG
      ,PAST_TRN_FLAG
      ,value_date
    from stg_cltb_trn_od tr
    left join bv_loan_events_mapping m on (tr.event_code=m.event_code and tr.amount_tag = m.amount_tag and nvl(m.showin_stmt_flag,'N')='Y')
    where  nvl(reversal_flag,'N')='N'
  )
  group by account_number
) baza
on (a.account_number=baza.account_number)
when matched then update
set a.lnst_initial_balance=nvl(past_cr,0) - nvl(past_dr,0),
    a.lnst_total_dr=baza.total_dr,
    a.lnst_total_cr=baza.total_cr,
    a.LNST_FINAL_BALANCE=nvl(past_cr,0) - nvl(past_dr,0) -baza.total_dr + baza.total_cr
where lnst_status=1
;
commit;

--sterg tranzactiile din trecut si pe cele din viitor
delete from stg_cltb_trn_od
where (1 = case when nvl(past_trn_flag,'N')='Y' then 1
                when nvl(future_trn_flag,'N')='Y' then 1
                when nvl(reversal_flag,'N')='Y' then 1
                else 0 end);
commit;

--pasul 3: populare tabel 2 de tranzactii:
execute immediate 'truncate table stg_loan_trn_od';

--insert in tabelul stg_loan_trn
insert into stg_loan_trn_od(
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

select nvl(t2.branch_code,t3.branch_code)
  ,t1.ac_no --account_number
  ,t1.ev_code --event_code
  ,t1.ev_desc --event_desc
  ,nvl(t2.trn_ref_no,t3.trn_ref_no) --trn_ref_no
  ,nvl(t1.exec_date,t1.dt)
  ,t1.dt --value_date
  ,nvl(t2.trn_desc,t3.trn_desc)  --trn_desc
  ,t1.suma  --transaction_amt
  ,nvl(t2.exch_rate,t3.exch_rate)  --exch_rate
  ,nvl(t2.incr_decr_flag,t3.incr_decr_flag)  --incr_decr_flag
  ,t1.ev_seq  --event_seq_no
  ,sysdate --date_created
  ,puser --created by
  ,t1.rnog_trn_component_type
from (select sum(amount) suma,
            max(execution_date) exec_date ,
            account_number ac_no,
            event_code ev_code,
            event_desc ev_desc,
            event_seq_no ev_seq,
            value_date dt,
            rnog_trn_component_type
       from stg_cltb_trn_od
       group by account_number, event_seq_no, event_code, value_date,event_desc
       ,rnog_trn_component_type
  )t1 --suma pe fiecare tranzactie
  left join (select case when incr_decr_flag='D' then  nvl(drtrnrefno,crtrnrefno)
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
                row_number() over (partition by  account_number, branch_code, event_seq_no, event_code, value_date,rnog_trn_component_type order by event_entry_sr_no desc)rn
              from stg_cltb_trn_od where component_name='PRINCIPAL'
) t2 on (t1.ac_no=t2.account_number
        and t1.ev_seq=t2.event_seq_no
        and t1.ev_code=t2.event_code
        and t1.dt=t2.value_date and t2.rn=1
        and t1.rnog_trn_component_type=t2.rnog_trn_component_type)
  left join (select row_number() over (partition by  account_number, branch_code, event_seq_no, event_code, value_date,rnog_trn_component_type order by value_date )rn,
                case when incr_decr_flag='D' then  nvl(drtrnrefno,crtrnrefno)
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
              from stg_cltb_trn_od
) t3 on (t1.ac_no=t3.account_number
        and t1.ev_seq=t3.event_seq_no
        and t1.ev_code=t3.event_code
        and t1.dt=t3.value_date and t3.rn=1
        and t1.rnog_trn_component_type=t3.rnog_trn_component_type)
where (1=1);
commit;


merge into stg_loan_trn_od l
using (
  select account_number ,balanta_curenta,event_seq_no,event_code,rnog_trn_component_type ,lnst_initial_balance,lnst_final_balance,value_date
  from (
  select s.account_number ac_no,s.lnst_initial_balance,lnst_final_balance
  ,s.lnst_initial_balance +
  sum (case when m.balance_impact_sign='-' then -trn.amount
                                when m.balance_impact_sign='+' then trn.amount else 0 end )
                      over (partition by trn.account_number order by trn.event_seq_no,trn.value_date,trn.rnog_trn_component_type) as balanta_curenta
  ,trn.*
  ,row_number() over (partition by trn.account_number, trn.event_seq_no, trn.event_code, trn.value_date , trn.rnog_trn_component_type order by trn.event_seq_no) rn
  from BV_LOAN_STMT_OD s
  inner join stg_cltb_trn_od trn on (s.account_number=trn.account_number)
  left join bv_loan_events_mapping m on (trn.event_code=m.event_code and trn.amount_tag=m.amount_tag)
  where lnst_process=pidproces
  ) where rn =1
  --order by account_number,event_seq_no
) baza
on (l.account_number=baza.account_number and l.event_seq_no=baza.event_seq_no and l.event_code=baza.event_code and l.rnog_trn_component_type=baza.rnog_trn_component_type
and l.value_date=baza.value_date)
when matched then update
  set balanta_curenta=baza.balanta_curenta;
commit;


update LOAN_ACC_STMT_OD
set status='3'
where status='1';
commit;


message_log
(pidproces
,1 --info
,'GENERATE_LOAN_STMT_OD'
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
  ,'GENERATE_LOAN_STMT_OD'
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
  ,'GENERATE_LOAN_STMT_OD'
  ,sysdate
  ,wmesaj
  ,puser
  ,'manual'
  ,'');
  return wmesaj;
end GENERATE_LOAN_STMT_OD;

/
