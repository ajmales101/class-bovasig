--------------------------------------------------------
--  DDL for Procedure RUN_SOF_EOY_OLD
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "BOVASIG"."RUN_SOF_EOY_OLD" (pyear IN varchar2)
  is

  exceptie exception;
  wmesaj   varchar2(4000);
  wid      number;
  year_number number;
  wnume_tabela varchar2(4000);
  sqlstmt varchar2(4000);
  wnr number;
  wsts number;
begin

  /*
   Date created: 05.01.2023
   Scop: Se insereaza proces pentru SOF EOY si se apeleaza pachetul de SOF

modificat 24.11.2023
pentru FCRC-1710 Doru - am adaugat verificari suplimentare si copie tabela bv_fees_account_set

  */

  wid:=bv_processes_sq.nextval;

  --verific pyear sa fie not null
  if pyear IS NULL then
    wmesaj := 'Parameter pyear not defined!';
    raise exceptie;
  end if;
  --verific daca pyear este number si sub forma yyyy
  if length(pyear)<>4  then
    wmesaj := 'Parameter pyear is not a valid year (yyyy)!';
    raise exceptie;
  end if;

  begin
    select to_number(pyear) into year_number from dual;
  exception
    when others then
      wmesaj := 'Parameter pyear is not a valid year (yyyy)!';
      raise exceptie;
  end;


--Verific daca ruleaza alt process --FCRC-1710 Doru 24.11.2023
begin
  select count(*) into wnr
  from bv_processes
  where pr_status<>10 and pr_type in (1,2,3,4,5,6,7,8,9,10,11,12,14);
  if wnr>0 then
     wmesaj:='Processes already running!';
     raise exceptie;
  end if;
exception
  when no_data_found then
  null;
end;

--Verific daca exista extrase cu status=1 --FCRC-1710 Doru 24.11.2023
begin
select count(*) into wsts from bv_fees_statements where status='1';
if nvl(wsts,0)>0 then wmesaj:='There are statements with status=1 in bv_fees_statements!';
     raise exceptie;
end if;
exception
  when no_data_found then
  null;
end;

  --insert pe proces

  insert into bv_processes(pr_id,
    pr_type,
    pr_status,
    pr_bank_date,
    pr_errors,
    pr_started,
    pr_date_created,
    pr_created_by,
    pr_reason,
    pr_run_type,
    pr_eoy_start_dt,
    pr_eoy_end_dt
  )
  values(wid,
    10,
    1,
    to_date('01.01.'||to_char(to_number(pyear)+1),'dd.mm.yyyy'), --to_date('01/01/2022','dd/mm/yyyy'), --data bancara prima zi din anu urmator
    0,
    sysdate,
    sysdate,
    'admin',
    'EOY',
    'batch',
    to_date('01.01.'||pyear,'dd.mm.yyyy'), --to_date('01/01/2022','dd/mm/yyyy'),
    to_date('31.12.'||pyear,'dd.mm.yyyy') --to_date('31/12/2022','dd/mm/yyyy')
  );
  commit;


wnume_tabela:='bv_fees_account_set_' || to_char(wid); --FCRC-1710 Doru 24.11.2023

sqlstmt:='create table '|| wnume_tabela ||' as select * from bv_fees_account_set  where (1=1)'; --FCRC-1710 Doru 24.11.2023
execute immediate sqlstmt;

  wmesaj:=fee_statements_pkg.accounts_set(wid); --OK sau eroare

  message_log(wid,1 ,'run_sof_eoy',sysdate,'End','admin','batch',null);

EXCEPTION
  when exceptie then
    rollback;
    message_log(wid,2 ,'run_sof_eoy',sysdate,wmesaj,'admin','batch',null);
    --return wmesaj;
  WHEN OTHERS THEN
    rollback;
    wmesaj := substr(DBMS_UTILITY.format_error_backtrace || sqlerrm, 1, 255);
    message_log(wid,2 ,'run_sof_eoy',sysdate,wmesaj,'admin','batch',null);
    --return wmesaj;
end run_sof_eoy_OLD;

/
