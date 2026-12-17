--------------------------------------------------------
--  DDL for Function PREPARE_CASA_TO_REGENERATE
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."PREPARE_CASA_TO_REGENERATE" (pidproces in out number, puser in varchar2)
RETURN varchar2 is
/*
created by Andreea
date created: 22.09.2026
purpose: for regenerating casa statements

before running: truncate bv_regenerate_casa_stmt and insert into table
                status column should be marked with 1.
*/
wmesaj varchar2(4000);
exceptie exception;



begin

if pidproces is null then
 select bv_processes_sq.nextval into pidproces  from dual;
end if;

message_log
(pidproces
,1 --info
,'prepare_CASA_to_regenerate'
,sysdate
,'Start'
,nvl(puser,'admin')
,''
,'');

execute immediate 'alter session enable parallel dml' ; 
execute immediate 'truncate table BV_STMT_REGENERATE' ; 


--populare tabel
insert /*+ APPEND NOLOGGING */ into BV_STMT_REGENERATE
select /*+ PARALLEL(8)*/
s.bv_id,
s.bv_process,
s.bv_account_number,
s.bv_branch,
s.bv_account_type,
s.bv_stmt_reason,
s.bv_stmt_number ,
case when instr(s.bv_file_name,'/')>0 then substr(s.bv_file_name,instr(s.bv_file_name,'/')+1) else s.bv_file_name end, --file_name ---ori il redenumesc
1, --bv_status,
s.bv_date_from ,
s.bv_date_to,
s.bv_file_path,
s.bv_errors_number,
s.bv_initial_balance, ---> resetez (actualizez mai jos)
s.bv_final_balance, ---> asta e fff buna
s.bv_ac_desc,
s.bv_account_class,
s.direct_marketing_opt_out,
s.dep_sch_non_eligible,
s.deduct_final_witholding_tax,
s.dr_intrt_amt,
s.dr_intrt_rate,
s.dr_intrt_variance,
s.dr_intrt_rd,
s.dr_intrt_final,
s.dr_intrt_addxs_amt,
s.dr_intrt_addxs_rate,
s.dr_intrt_addxs_variance,
s.dr_intrt_addxs_rd,
s.dr_intrt_addxs_final,
s.product,
s.overdraft_facility,
s.tod_limit,
s.facility_limit,
s.dr_intrt_flag,
s.dr_intrt_addxs_flag,
s.stmt_del_method,
s.charges_incurred,
s.total_cr, --->resetez (actualizez mai jos)
s.total_dr,  --->resetez (actualizez mai jos)
s.td_start_date,
s.td_maturity_date,
s.td_term_period,
s.td_cr_interest_rate,
s.td_capital_disp_instr,
s.td_interest_disp_instr,
s.stmt_of_fees_req,
'N', --s.adhoc_flag, --sa nu mai modific in clasa, ca voi apela cu batch
s.iban_ac_no,
s.cust_no,
s.ccy,
s.customer_type,
s.address1,
s.address2,
s.address3,
s.address4,
s.country_desc,
s.postal_code,
s.branch_name,
s.interest_earned,
s.interest_incurred,
s.charge_flag,
s.charge_status,
s.first_stmt_of_month,
s.bank_date,
s.prevoius_working_date,
s.next_working_date,
nvl(puser,'admin'), -- bv_created_by,
sysdate --bv_date_created
from bv_statements s
inner join bv_regenerate_casa_stmt r on s.bv_account_number=r.cust_ac_no and s.bv_id=r.id_stmt
where r.status='1';
commit;


execute immediate 'truncate table STG_casa_TRN_REGENREATE' ;  


insert /*+ APPEND NOLOGGING */  into STG_casa_TRN_REGENREATE
select /*+ PARALLEL(8)*/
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
'N'  as future_trn_flag, --future_trn_flag,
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
nvl(puser,'admin'), --a.created_by,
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
from bv_all_ac_Entries a
inner join BV_STMT_REGENERATE r on a.ac_no=r.bv_account_number 
where r.bv_status=1
and (case when r.BV_ACCOUNT_TYPE='TD' then nvl(a.value_dt,a.trn_dt) else a.trn_dt end) between r.bv_date_from and r.bv_date_to
and not (a.ac_ccy<>'EUR' and nvl(a.fcy_amount,0)=0)
and a.TRN_CODE<>'MGR';
commit;



message_log
(pidproces
,1 --info
,'prepare_CASA_to_regenerate'
,sysdate
,'End'
,nvl(puser,'admin')
,''
,'');



update bv_regenerate_casa_stmt 
set status=3
where status=1;
commit;

return 'OK';


exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'prepare_CASA_to_regenerate'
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
  ,'prepare_CASA_to_regenerate'
  ,sysdate
  ,wmesaj
  ,nvl(puser,'admin')
  ,''
  ,'');

  return wmesaj;
end prepare_CASA_to_regenerate;

/
