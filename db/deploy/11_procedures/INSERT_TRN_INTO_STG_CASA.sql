--------------------------------------------------------
--  DDL for Procedure INSERT_TRN_INTO_STG_CASA
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "BOVASIG"."INSERT_TRN_INTO_STG_CASA" (pidproces in number)
  is

/*
created by Carmen
date created: 16.04.2024
scop: pun tranzactiile casa intr-o tabela noua sa pot regenera extrasele de la ultimul eoy / orice proces

*/
wmesaj varchar2(4000);
exceptie exception;



begin

if pidproces is null then
 --select bv_processes_sq.nextval into pidproces  from dual;
 wmesaj:='pidprocess cannot be null';
 raise exceptie;
end if;


EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML' ;

execute immediate 'truncate table stg_trn_casa_dev';

insert /*+ APPEND NOLOGGING */ into stg_trn_casa_dev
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
select /*+ parallel(8) */
  pidproces, --a.process_number,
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
  /*case when (case when nvl(c.account_type,'N')<>'Y' then a.trn_dt else nvl(a.value_dt,a.trn_dt) end) >
  (case when nvl(c.account_type,'N')<>'Y' then pdate_to_casa --pt CASA
        --when nvl(c.account_type,'N')='Y' and nvl(c.accset_closed_stmt_flag,'N')='Y' and nvl(c.td_close_on_maturity,'N')='Y' then nvl(c.td_maturity_date, c.accset_bank_date) --TD+ AccountClosed --comentat 04.05.2020
        when nvl(c.account_type,'N')='Y' and nvl(c.accset_closed_stmt_flag,'N')='Y' then c.accset_bank_date -- modificat 30.04.2020, CPRD-1666: inseamna ca motivul este Account Closed, dar nu s-a inchis la maturity_date --> iau tranzactiile pana la data bancara curenta
        when nvl(c.account_type,'N')='Y' and nvl(c.td_renewed_flag,'N')='Y' then nvl(c.last_rollover_date, c.accset_bank_date) --TD+ Renewed
        else c.accset_bank_date --TD+EOY
   end) then 'Y' else 'N'  end
   */
   'N' as future_trn_flag, --future_trn_flag,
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

 from bv_all_ac_entries a
inner join bv_statements c
on a.ac_no = c.bv_account_number
and c.bv_process=pidproces --202336
and (case when c.bv_account_type='Casa' then a.trn_dt ---nvl(c.account_type,'N')<>'Y' then a.trn_dt --asta pt casa
            else nvl(a.value_dt,a.trn_dt) --pt TD
       end) between c.bv_date_from and c.bv_date_to
where not (a.ac_ccy<>'EUR' and nvl(a.fcy_amount,0)=0)
and a.TRN_CODE<>'MGR';


commit;




--return 'OK';


exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'insert_trn_into_stg_casa'
  ,sysdate
  ,wmesaj
  ,'admin'
  ,''
  ,'');

  --return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'insert_trn_into_stg_casa'
  ,sysdate
  ,wmesaj
  ,'admin'
  ,''
  ,'');

  --return wmesaj;
end insert_trn_into_stg_casa;

/
