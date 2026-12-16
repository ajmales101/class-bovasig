--------------------------------------------------------
--  DDL for Procedure INSERT_TRN_268325
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "BOVASIG"."INSERT_TRN_268325" as


begin

 EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML' ;
 --select count(*) from bovasig.stg_transactions where process_number=268325 -- 277375

 --create table bovasig.stg_transactions_268325_bck as select * from bovasig.stg_transactions;

-- create table bovasig.stg_transactions_268325 as select * from bovasig.stg_transactions  where (1=2);

insert into stg_transactions_268325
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
  future_trn_flag,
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
  created_by,
  date_created,
  final_details1,
  final_details2,
  final_details3,
  final_details4,
  final_details5,
  final_details6,
  final_details7,
  final_details8,
  product_code)
with st as (select * from bovasig.bv_statements st where st.bv_process=268325  and st.bank_date=to_date('09/11/2024','dd/mm/yyyy'))
  select /*+ parallel */
  st.bv_process, --a.process_number,
  a.ac_no,
  a.branch_code,
  a.module,
  a.trn_ref_no,
  a.ac_entry_sr_no,
  a.ac_ccy,
  a.trn_code,
  a.trn_dt,
  a.value_dt,
  a.fcy_amount,
  a.lcy_amount,
  a.drcr_ind,
  a.external_ref_no,
  a.txn_acc,
  a.txn_ccy,
  a.txn_amount,
  a.ofs_acc,
  a.ofs_ccy,
  a.ofs_amount,
  a.exch_rate,
  a.narrative,
  a.trn_desc,
  a.cheque_number,
  --case when a.trn_dt> c.accset_bank_date then 'Y' else 'N' end as future_trn_flag, --nu o sa mai fie bank_date,
  case when (case when nvl(c.account_type,'N')<>'Y' then a.trn_dt else nvl(a.value_dt,a.trn_dt) end) >
  (case when nvl(c.account_type,'N')<>'Y' then to_date('10/11/2024','dd/mm/yyyy') --pt CASA
        --when nvl(c.account_type,'N')='Y' and nvl(c.accset_closed_stmt_flag,'N')='Y' and nvl(c.td_close_on_maturity,'N')='Y' then nvl(c.td_maturity_date, c.accset_bank_date) --TD+ AccountClosed --comentat 04.05.2020
        when nvl(c.account_type,'N')='Y' and nvl(c.accset_closed_stmt_flag,'N')='Y' then st.bank_date --c.accset_bank_date -- modificat 30.04.2020, CPRD-1666: inseamna ca motivul este Account Closed, dar nu s-a inchis la maturity_date --> iau tranzactiile pana la data bancara curenta
        when nvl(c.account_type,'N')='Y' and nvl(c.td_renewed_flag,'N')='Y' then nvl(c.last_rollover_date, st.bank_date) --TD+ Renewed
        else st.bank_date --TD+EOY
   end) then 'Y' else 'N'  end as future_trn_flag, --future_trn_flag,
  a.other_account,
  a.account_designation,
  a.related_account,
  a.related_customer,
  a.event_code,
  a.details1,
  a.details2,
  a.details3,
  a.details4,
  a.details5,
  a.details6,
  a.details7,
  a.details8,
  a.dont_showin_stmt,
  'admin', --a.created_by,
  sysdate,--a.date_created
  final_details1,
  final_details2,
  final_details3,
  final_details4,
  final_details5,
  final_details6,
  final_details7,
  final_details8,
  a.product_code
   from st --
  inner join bovasig.bv_casa_account_set c on (st.bv_account_number=c.cust_ac_no /*and a.branch_code=c.branch_code*/) --modificat 05.02.2020
  inner join bovasig.bv_all_ac_entries a on (a.ac_no=st.bv_account_number)
  WHERE  (1=1)
  --and  c.accset_final_stmt_flag='Y'
  --and a.IC_BAL_INCLUSION='Y' --comentat 18.04.2019 --CSIT-4392
  --and (a.trn_dt > c.accset_last_stmt_date) -inlocuita cu:
  and (case when nvl(c.account_type,'N')<>'Y' then a.trn_dt
            else nvl(a.value_dt,a.trn_dt)
       end) >= st.bv_date_from --asta pun daca verific cu value_date pt TD

 -- and nvl(c.current_status_flag,'N')='Y'
 -- and (1=case when pbranch is null then 1
 --             when pbranch is not null and a.branch_code=pbranch then 1
  --            else 0 end)
  --and a.TRN_CODE<>'RVL'
  --and a.TRN_CODE<>'REV' --adaugata 03.06.2019 --CSIT-4697
  --and 1=case when a.ac_ccy<>'EUR' and nvl(a.fcy_amount,0)=0 then 0 --modificat 19.05.2020 a.fcy_amount is null pentru CPRD-1681 --modificat 07.05.2020 pt excluderea tranzactiilor revaluation CPRD-1681
         --    else 1 end
  and not (a.ac_ccy<>'EUR' and nvl(a.fcy_amount,0)=0) --modificat 28.05.2020 conditia de mai sus era inceata
  and a.TRN_CODE<>'MGR'; --adaugata pe 16.09.2019
commit;

end;

/
