--------------------------------------------------------
--  DDL for Function PREPARE_STMT_TO_REGENERATE
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."PREPARE_STMT_TO_REGENERATE" (pidproces in out number, puser in varchar2)
RETURN varchar2 is
/*
created by Carmen
date created: 05.03.2020 (pe test)
pusa pe PROD: 09.04.2020
scop: pentru regenerarea extraselor casa si td (pregatesc tabelul temporar in care pun extrasele)

inainte de rulare: trebuie facut importul in tabelul bv_incorrect_stmt_20200409.
 -------am creat o functie noua pentru a regenera extrasele CASA/ TD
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
,'prepare_stmt_to_regenerate'
,sysdate
,'Start'
,nvl(puser,'admin')
,''
,'');

--tabelul trebuie sa contina toate extrasele incorecte, care trebuiesc regenerate, structura tabelei: la fel ca bv_statements
execute immediate 'truncate table bv_stmt_regenerate_20200409' ; ---sa fiu sigura ca e gol


--populare tabel
insert into bv_stmt_regenerate_20200409
select
bv_statements_sq.nextval,  --bv_id,  --> nextval din secventa
pidproces, --bv_process,  -->nextval din procese
s.bv_account_number,
s.bv_branch,
s.bv_account_type,
s.bv_stmt_reason,
nvl(r.stmt_no,s.bv_stmt_number) ,  ---> nu am pus nimic pe stmt_no, dar nu trebuie sa fie null
---s.bv_file_name, --daca incepe cu XML/ -> sterg asta? sa las doar numele fis
case when instr(s.bv_file_name,'/')>0 then substr(s.bv_file_name,instr(s.bv_file_name,'/')+1) else s.bv_file_name end, --file_name ---ori il redenumesc
1, --bv_status,  --> va fi 1 ca le refac
nvl(r.date_from,s.bv_date_from) ,  --> nu trebuie sa am null pe date_from, se ia din excel unde trebuie sa fie actualizat
r.date_to,  ---este corect pe ambele tabele
s.bv_file_path,
s.bv_errors_number,
0, ---bv_initial_balance, ---> resetez (actualizez mai jos)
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
0, --total_cr, --->resetez (actualizez mai jos)
0, ---total_dr,  --->resetez (actualizez mai jos)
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
from bv_incorrect_stmt_20200409 r
inner join bv_statements s on (r.cust_ac_no = s.bv_account_number
                               and LPAD(r.branch_code,3,'0')=s.bv_branch --in fisier s-a salvat fara 0-urile din fata daca brn=002
                               and r.old_stmt_no = s.bv_stmt_number
                               and r.file_name = s.bv_file_name) --trebuie sa iau datele de pe bv_statements
where lower(r.correct_stmt_flag)='incorrect'
;
commit;


execute immediate 'truncate table stg_trn_regenreate_20200409' ;  ---golesc sa pun ce tranzactii imi trebuie (sa am grija sa nu se faca adhocuri cat rulez eu)

--inainte de insertul asta, sa am grija sa am toate tranzactiile aduse pe bv_all_ac_entries (adica sa fie rulata functia get_daily_trn_temp)
insert into stg_trn_regenreate_20200409
select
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
inner join bv_stmt_regenerate_20200409 r on (a.ac_no=r.bv_account_number and a.trn_dt between r.bv_date_from and r.bv_date_to)
where r.bv_status=1 --ar trebui sa fie 1 pe toate liniile din tabelul asta
--and a.TRN_CODE<>'RVL'
--and a.TRN_CODE<>'REV'
and not (a.ac_ccy<>'EUR' and nvl(a.fcy_amount,0)=0) --modificat 02.06.2020 --pentru CPRD-1681
and a.TRN_CODE<>'MGR';---sa nu fie tranzactie de migrare
commit;

--update pe sold initial, total_dr, total_cr
merge into bv_stmt_regenerate_20200409 bv
using(
  select
  sum(case when tr.drcr_ind='C' and tr.trn_dt between c.bv_date_from and c.bv_date_to then nvl(fcy_amount,lcy_amount) else 0 end) as totalCR
  , sum(case when tr.drcr_ind='D' and tr.trn_dt between c.bv_date_from and c.bv_date_to then nvl(fcy_amount,lcy_amount) else 0 end) as totalDR
  , c.bv_id --bv_account_number
  from bv_stmt_regenerate_20200409 c
  left join stg_trn_regenreate_20200409 tr  on (c.bv_account_number=tr.ac_no and tr.dont_showin_stmt='N')
  group by c.bv_id --bv_account_number

) baza
on (bv.bv_id = baza.bv_id) --(bv.bv_account_number=baza.bv_account_number)
when matched then update
set
bv.total_cr = nvl(baza.totalCR,0),
bv.total_dr = nvl(baza.totalDR,0),
bv.bv_initial_balance = nvl(bv.bv_final_balance,0) -
                            nvl(baza.totalCR,0) +
                            nvl(baza.totalDR,0) ;
commit;




message_log
(pidproces
,1 --info
,'prepare_stmt_to_regenerate'
,sysdate
,'End'
,nvl(puser,'admin')
,''
,'');


return 'OK';


exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'prepare_stmt_to_regenerate'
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
  ,'prepare_stmt_to_regenerate'
  ,sysdate
  ,wmesaj
  ,nvl(puser,'admin')
  ,''
  ,'');

  return wmesaj;
end prepare_stmt_to_regenerate;

/
