--------------------------------------------------------
--  DDL for Function PREPARE_CASA_TO_REG_ADHOC
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."PREPARE_CASA_TO_REG_ADHOC" (pidproces in out number,pacno in VARCHAR2, pstmtno in NUMBER)
RETURN varchar2 is
/*
created by Doru
date created: 16.04.2024
scop: regenerez extrase adhoc casa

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
,'prepare_CASA_to_reg_adhoc'
,sysdate
,'Start'
,'admin'
,''
,'');


execute immediate 'truncate table bv_CASA_regenerate_adhoc' ; ---sa fiu sigur ca e gol

--populare tabel
insert into bv_CASA_regenerate_adhoc
select
bv_id
  ,bv_process
  ,bv_account_number
  ,bv_branch
  ,bv_account_type
  ,bv_stmt_reason
  ,bv_stmt_number
  ,bv_file_name
  ,'1' as bv_status
  ,bv_date_from
  ,bv_date_to
  ,bv_file_path
  ,bv_errors_number
  ,bv_initial_balance
  ,bv_final_balance
  ,bv_ac_desc
  ,bv_account_class
  ,direct_marketing_opt_out
  ,dep_sch_non_eligible
  ,deduct_final_witholding_tax
  ,dr_intrt_amt
  ,dr_intrt_rate
  ,dr_intrt_variance
  ,dr_intrt_rd
  ,dr_intrt_final
  ,dr_intrt_addxs_amt
  ,dr_intrt_addxs_rate
  ,dr_intrt_addxs_variance
  ,dr_intrt_addxs_rd
  ,dr_intrt_addxs_final
  ,product
  ,overdraft_facility
  ,tod_limit
  ,facility_limit
  ,dr_intrt_flag
  ,dr_intrt_addxs_flag
  ,stmt_del_method
  ,charges_incurred
  ,total_cr
  ,total_dr
  ,td_start_date
  ,td_maturity_date
  ,td_term_period
  ,td_cr_interest_rate
  ,td_capital_disp_instr
  ,td_interest_disp_instr
  ,stmt_of_fees_req
  ,adhoc_flag
  ,iban_ac_no
  ,cust_no
  ,ccy
  ,customer_type
  ,address1
  ,address2
  ,address3
  ,address4
  ,country_desc
  ,postal_code
  ,branch_name
  ,interest_earned
  ,interest_incurred
  ,charge_flag
  ,charge_status
  ,first_stmt_of_month
  ,bank_date
  ,prevoius_working_date
  ,next_working_date
  ,'admin' as bv_created_by---bv_created_by,
  ,sysdate as bv_date_created--bv_date_created
  ,nr_trn_from_stmt
from bv_statements s
where adhoc_flag='Y'
and bv_account_number=pacno
and bv_stmt_number=pstmtno
;
commit;


execute immediate 'truncate table stg_trn_regenerate_adhoc' ;  ---golesc sa pun ce tranzactii imi trebuie

insert into stg_trn_regenerate_adhoc
select
pidproces
 , ac_no
 , branch_code
 , module
 , trn_ref_no
 , ac_entry_sr_no
 , ac_ccy
 , trn_code
 , trn_dt
 , value_dt
 , fcy_amount
 , lcy_amount
 , drcr_ind
 , external_ref_no
 , txn_acc
 , txn_ccy
 , txn_amount
 , ofs_acc
 , ofs_ccy
 , ofs_amount
 , exch_rate
 , narrative
 , trn_desc
 , cheque_number
 ,'N'  as future_trn_flag --future_trn_flag,
 , other_account
 , account_designation
 , related_account
 , related_customer
 , event_code
 , details1
 , details2
 , details3
 , details4
 , details5
 , details6
 , details7
 , details8
 , dont_showin_stmt
 , 'admin' as created_by
 , sysdate as date_created
 , final_details1
 , final_details2
 , final_details3
 , final_details4
 , final_details5
 , final_details6
 , final_details7
 , final_details8
 , product_code
from bv_all_ac_Entries a
inner join bv_CASA_regenerate_adhoc r on (a.ac_no=r.bv_account_number and a.trn_dt between r.bv_date_from and r.bv_date_to)
where r.bv_status=1 --ar trebui sa fie 1 pe toate liniile din tabelul asta
and not (a.ac_ccy<>'EUR' and nvl(a.fcy_amount,0)=0) --modificat 02.06.2020 --pentru CPRD-1681
and a.TRN_CODE<>'MGR';---sa nu fie tranzactie de migrare
commit;



message_log
(pidproces
,1 --info
,'prepare_CASA_to_reg_adhoc'
,sysdate
,'End'
,'admin'
,''
,'');


return 'OK';


exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'prepare_CASA_to_reg_adhoc'
  ,sysdate
  ,wmesaj
  ,'admin'
  ,''
  ,'');

  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'prepare_CASA_to_reg_adhoc'
  ,sysdate
  ,wmesaj
  ,'admin'
  ,''
  ,'');

  return wmesaj;
end prepare_CASA_to_reg_adhoc;


/
