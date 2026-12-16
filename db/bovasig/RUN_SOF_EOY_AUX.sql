--------------------------------------------------------
--  DDL for Procedure RUN_SOF_EOY_AUX
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "BOVASIG"."RUN_SOF_EOY_AUX" (pyear IN varchar2)
  is

  exceptie exception;
  wmesaj   varchar2(4000);
  wid      number;
  year_number number;

begin
  /*
   Date created: 05.01.2023
   Scop: Se insereaza proces pentru SOF EOY si se apeleaza pachetul de SOF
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

  wmesaj:=fee_statements_pkg_eoy.accounts_set(wid); --OK sau eroare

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
end run_sof_eoy_aux;

/
