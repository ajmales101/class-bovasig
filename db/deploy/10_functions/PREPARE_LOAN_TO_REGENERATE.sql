--------------------------------------------------------
--  DDL for Function PREPARE_LOAN_TO_REGENERATE
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."PREPARE_LOAN_TO_REGENERATE" (pidproces in out number, puser in varchar2)
RETURN varchar2 is
/*
created by Carmen
date created: 13.04.2020
scop: pentru regenerarea extraselor loan (pregatesc tabelul temporar in care pun extrasele + tabelele de tranzactii temporare)

inainte de rulare: trebuie create tabelele temporare: stg_loan_regenerate, stg_cltb_trn, stg_loan_trn

create table bv_loan_regenerate_20200416 as select * from bv_loan_statements where 1=2;
comment on table bv_loan_regenerate_20200416 is 'tabelul contine extrasele loan regenerate'

create table stg_cltb_trn_20200416 as select * from stg_cltb_event_entries where 1=2;
comment on table stg_cltb_trn_20200416  is 'tabelul contine tranzactiile extraselor regenerate (toate componentele detaliate)'

create table stg_loan_trn_20200416 as select * from stg_loan_transactions where 1=2;
comment on table stg_loan_trn_20200416 is 'tabelul contine tranzactiile extraselor regenerate'

modificat 24.04.2020
pentru CPRD-751

modificat 07.05.2020
pentru CPRD-751 (am adaugat tabel cu tranzactii de migrare: stg_loan_trn_migration;
  am schimbat semnul pt REVV pt ca amount este negativ;
  am adaugat tranzactiile cu amount_tag=PRINCIPAL_WAVD indiferent de amount_settled, pe ca au null pe acea coloana)

modificat 08.05.2020
pentru CPRD-751 -> am adaugat tranzactiile main_int_wavd si pen_prin_wavd indiferent de amount_settled
                -> am pus pe rnog_trn_component_type WAVD/LIQD si pentru alte tranzactii (nu doar RNOG/REOP)

modificat 26.05.2020
pentru CPRD-751 (actualizat cu test)

modificat 27.05.2020
pentru CPRD-751 -> mail Wrong transactions in loan statements (CPRD-751) -> nu iau tranzactiile MLIQ si dr_acc='44.03.930'

modificat 12.06.2020
pentru CPRD-751 -> motivul generarii extrasului

modificata 24.06.2020
pentru CPRD-751 -> pe DEV sa refac extrasele originale

modificat 07.09.2022
pentru mail-ul: SME Invest Loan Statements
*/
wmesaj varchar2(4000);
exceptie exception;
w_mig_date bovsecurity.bv_system_parameters.fcc_start_date%type;
w_bank_date bv_sttm_dates.today%type;

-----------
begin

if pidproces is null then
 select bv_processes_sq.nextval into pidproces  from dual;
end if;

message_log
(pidproces
,1 --info
,'prepare_loan_to_regenerate'
,sysdate
,'Start'
,nvl(puser,'admin')
,''
,'');

begin
select fcc_start_date into w_mig_date --data migrarii
from bovsecurity.bv_system_parameters;
exception
   when no_data_found then
        wmesaj:='System parameters do not exist!';
   raise exceptie;
end;

begin
  select today-1 into w_bank_date
  from bv_sttm_dates
  where branch_code=301;
exception
   when no_data_found then
        wmesaj:='Banking date not found in bv_sttm_dates!';
   raise exceptie;
end;
--pasul 1: populare tabel temporar de extrase
insert into bv_loan_regenerate_20220907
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
--with t as (select distinct account_number from fcbov.cltb_event_entries where event_code in ('RNOG','REOP'))
select
bv_statements_sq.nextval,
pidproces,
b.branch_code,
b.account_number,
b.currency,
b.customer_id,
cust.customer_name1, --a.customer_name,
b.product_code,
b.product_category,
b.product_description,
'REQUESTED' , --a.lnst_stmt_reason,
1, --stmt_number ---am pus 1, ar fi primul extras
'loans_batch_'||b.account_number||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml', --file_name
1, --lnst_status
to_date('01.02.2022','dd.mm.yyyy'), --date_from
w_bank_date, --date_to --pana la data bancara curenta
null as lnstfile_path,
null as LNST_ERRORS_NUMBER
,0 as LNST_INITIAL_BALANCE
,0 as LNST_TOTAL_DR
,0 as LNST_TOTAL_CR
,0 as LNST_FINAL_BALANCE
,b.accrued_interest
,b.stmt_del_method
,b.statement_frequency
,'N' --adhoc_flag
,b.iban_ac_no
,'N' as CHARGE_FLAG --nu taxez
,'P' as CHARGE_STATUS
,'Y' --first_stmt_of_month --e primu extras pt toate conturile, le refac
,b.charge_account
,b.account_designation
,b.INTEREST_RATE
,b.ODPR_PNL_RATE
,b.ODIN_PNL_RATE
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
      when b.account_status='Y' then 'Y' --???
      when b.account_status='A' then 'Active'
      when b.account_status='C' then 'Closed'
      when b.account_status='L' then 'Liquidated'
      else b.account_status end --account_status

from
bv_loan_account_set b
inner join fcbov.sttm_customer@fcrptprd cust on (b.customer_id=cust.customer_no)
where (1=1)
--and b.product_category<>'COMMITMENT'
and b.account_number in (
'50013243930',
'50013309081',
'50009353591',
'40026251709',

'50014488930',
'40026201487',
'40026201490',
'40026201500',
'40025934632',
'40026086369',
'50003263771',
'50009382944',
'50010683894',
'50011594979',
'50007592998',
'50004148031',
'50004148057'

);


commit;


merge into bv_loan_regenerate_20220907 a --adaugat 24.04.2020
using(
  select  account_number
        ,sum(case when component_name='COVID_19' then  nvl(amount_due,0)-nvl(amount_settled,0)
                 else nvl(accrued_amount,0)-nvl(amount_settled,0)
            end ) as dobanda
  from fcbov.cltb_account_schedules@fcrptprd a
  where (1=1)
  and component_name in ('MAIN_INT','PEN_PRIN','COVID_19')
  and account_number in (
  '50013243930',
  '50013309081',
  '50009353591',
  '40026251709',

  '50014488930',
  '40026201487',
  '40026201490',
  '40026201500',
  '40025934632',
  '40026086369',
  '50003263771',
  '50009382944',
  '50010683894',
  '50011594979',
  '50007592998',
  '50004148031',
  '50004148057'

  )
  group by  account_number
) baza
on (a.account_number=baza.account_number)
when matched then update
set a.lnst_accrued_interest = case when a.account_status in ('Closed','Liquidated') and  abs(baza.dobanda)<=1 then 0
                                   else baza.dobanda end --modificat 02.06.2020 -- pentru CPRD-751
where a.lnst_status=1;

commit;


--pasul 2: populare tabel de tranzactii 1:
execute immediate 'truncate table stg_cltb_trn_20220907';


INSERT INTO stg_cltb_trn_20220907(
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
,/*case when ev.event_code='REVP' then 'Reversal Loan Repayment'
when ev.event_code='REVD' then 'Reversal Loan Disbursement'
else nvl(evdesc.event_descr, ev.event_code) end */
 nvl(evdesc.event_descr, ev.event_code)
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
,CASE WHEN  coalesce(liq.execution_date,c.execution_date,ev.value_date)>w_bank_date/*pdate*/ then 'Y' else 'N' end as FTR_TRN_FLAG
,case when coalesce(liq.execution_date,c.execution_date,ev.value_date)<=acc.lnst_date_from -1/*last_stmt_date*/ then 'Y'
  else 'N' end as PAST_TRN_FLAG
,SYSDATE --DATE_CREATED
,PUSER
,nvl(m.transaction_desc,ev.amount_tag)--trn_desc
,nvl(liq.execution_date,c.execution_date)
,case when m.component_desc is not null then m.component_desc
      when ev.component_name='PRINCIPAL' then 'Capital'
      when ev.component_name='MAIN_INT' then 'Interest'
      when ev.component_name='PEN_PRIN' then 'Interest'
      when ev.component_name='COVID_19' then 'Interest'
      else replace(initcap(comp.component_desc),' ','') end
,'N' --reversal_flag
,case --when ev.event_code in ('RNOG','REVV') and ev.amount_tag in ('PRINCIPAL_WAVD','PRINCIPAL_LIQD') then ev.amount_tag
      --when ev.event_code in ('RNOG','REVV') then substr(ev.amount_tag,-4)
      when ev.amount_tag like '%_WAVD' then 'WAVD' --adaugat 08.05.2020 pt CPRD-751
      when ev.amount_tag like '%_LIQD' then 'LIQD' --adaugat 08.05.2020 pt CPRD-751
      else 'N' end --rnog_trn_component_type
FROM fcbov.CLTB_EVENT_ENTRIES@fcrptprd EV
inner join bv_loan_regenerate_20220907 ACC ON (EV.ACCOUNT_NUMBER=ACC.ACCOUNT_NUMBER)
inner join bv_loan_events_mapping m on (ev.event_code=m.event_code and ev.amount_tag = m.amount_tag and nvl(m.showin_stmt_flag,'N')='Y') --adaugat 26.05.2020
inner join (select * from  BV_LOAN_COMPONENTS comp where
            1=case when component_name='PRINCIPAL' then 1
                   when rep_type='Interest' then 1
                   when component_name='COVID_19' then 1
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
and 1= case when ev.event_code='MLIQ' and ev.DR_ACC='44.03.930' then 0 --adaugat 27.05.2020 -mail: Wrong transactions in loan statements (CPRD-751) --nu iau tranzactia
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='Y' and substr(nvl(ev.STTL_ACC,'N'),1,3)<>'16.'  then 1
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='N' then 1 --modificat 26.05.2020 pentru CPRD-751
            when m.take_drcr_leg='CR' and trim(ev.crtrnrefno) is not null then 1
       else 0 end

and acc.lnst_status=1 --sa nu imi dubleze in caz ca au ramas extrasele vechi in tabel
;
commit;


update stg_cltb_trn_20220907 ev
set PAST_TRN_FLAG='Y'
where exists(select 1 from stg_loan_trn_migration m --in pachet trebuie pusa si la numararea tranzactiilor
       where ev.account_number=m.related_account
       and m.event_sr_no=ev.event_seq_no
       and m.trn_code='MGR'
       and m.event=ev.event_code);--adaugat 07.05.2020 --nu mai trebuie cond trn_code=MGR
commit;


--update pe flag-ul reversal_flag
merge into stg_cltb_trn_20220907 c
using (
  with bb as (select  ev.*
  from fcbov.cltb_event_entries@fcrptprd ev
  inner join BV_LOAN_ACCOUNT_SET ACC ON (EV.ACCOUNT_NUMBER=ACC.ACCOUNT_NUMBER)
  inner join bv_loan_events_mapping m on (ev.event_code=m.event_code and ev.amount_tag = m.amount_tag and nvl(m.showin_stmt_flag,'N')='Y')
  where  0= case when ev.event_code='MLIQ' and ev.DR_ACC='44.03.930' then 0
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='Y' and substr(nvl(ev.STTL_ACC,'N'),1,3)<>'16.'  then 1
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='N' then 1
            when m.take_drcr_leg='CR' and trim(ev.crtrnrefno) is not null then 1
       else 0 end
  and acc.account_number in (
  '50013243930',
  '50013309081',
  '50009353591',
  '40026251709',

  '50014488930',
  '40026201487',
  '40026201490',
  '40026201500',
  '40025934632',
  '40026086369',
  '50003263771',
  '50009382944',
  '50010683894',
  '50011594979',
  '50007592998',
  '50004148031',
  '50004148057'

  )
  )

  select a.*
  from stg_cltb_trn_20220907 a
  inner join stg_cltb_trn_20220907 b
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
  from stg_cltb_trn_20220907 a
  inner join stg_cltb_trn_20220907 b
  on (a.account_number=b.account_number
      and a.branch_code=b.branch_code
      and a.execution_date=b.execution_date
      and -a.amount=b.amount
      and a.reversed_entry_no=b.event_seq_no
  )
  where (1=1)
  and ((a.event_code='REVP' and b.event_code<>'REVP') or (a.event_code='REVD' and b.event_code<>'REVD'))

  union
  select a.* --iau trazatia REVD/REVP care este pe o tranzactie care nu se afiseaza pe extras
  from stg_cltb_trn_20220907 a
  inner join bb
  on (a.account_number=bb.account_number
      and a.branch_code=bb.branch_code
     -- and a.execution_date=b.execution_date --nu e nevoie pt ca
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


merge into bv_loan_regenerate_20220907  a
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
      ,case when m.balance_impact_sign='+' then 'CR'
            when m.balance_impact_sign='-' then 'DR'
            else null end as CRDR_FLAG
      ,FUTURE_TRN_FLAG
      ,PAST_TRN_FLAG
      ,value_date
    from stg_cltb_trn_20220907 tr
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
    a.LNST_FINAL_BALANCE=nvl(past_cr,0) - nvl(past_dr,0) -baza.total_dr + baza.total_cr--,
   -- a.total_ftr_dr=baza.ftr_dr,
   -- a.total_ftr_cr=baza.ftr_cr
where lnst_status=1 --sa nu se faca update pe toate liniile din tabel
;
commit;

--sterg tranzactiile din trecut si pe cele din viitor
delete from stg_cltb_trn_20220907
where (1 = case when nvl(past_trn_flag,'N')='Y' then 1
                when nvl(future_trn_flag,'N')='Y' then 1
                when nvl(reversal_flag,'N')='Y' then 1
                else 0 end);
commit;

--pasul 3: populare tabel 2 de tranzactii:
execute immediate 'truncate table stg_loan_trn_20220907';

--insert in tabelul stg_loan_trn
insert into stg_loan_trn_20220907(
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
       from stg_cltb_trn_20220907
       group by account_number, event_seq_no, event_code, value_date,event_desc, rnog_trn_component_type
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
              from stg_cltb_trn_20220907 where component_name='PRINCIPAL'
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
              from stg_cltb_trn_20220907
) t3 on (t1.ac_no=t3.account_number
        and t1.ev_seq=t3.event_seq_no
        and t1.ev_code=t3.event_code
        and t1.dt=t3.value_date and t3.rn=1
        and t1.rnog_trn_component_type=t3.rnog_trn_component_type)
where (1=1);
commit;


--adaugat 26.05.2020 -> soldul final dupa fiecare tranzactie
merge into stg_loan_trn_20220907 l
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
  from bv_loan_regenerate_20220907 s
  inner join stg_cltb_trn_20220907 trn on (s.account_number=trn.account_number)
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


message_log
(pidproces
,1 --info
,'prepare_loan_to_regenerate'
,sysdate
,'End'
,nvl(puser,'admin')
,''
,'');


return 'OK';

--------------------------------
exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'prepare_loan_to_regenerate'
  ,sysdate
  ,wmesaj
  ,nvl(puser,'admin')
  ,''
  ,'');

  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'prepare_loan_to_regenerate'
  ,sysdate
  ,wmesaj
  ,nvl(puser,'admin')
  ,''
  ,'');

  return wmesaj;
end prepare_loan_to_regenerate;

/
