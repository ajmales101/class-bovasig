--------------------------------------------------------
--  DDL for Function INSERT_STMT_CHARGES
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."INSERT_STMT_CHARGES" (puser in varchar2) return varchar2 is
  exceptie exception;
  wmesaj varchar2(4000);
  wstmt_charges bv_stmt_charges%rowtype;
  wbv_statements bv_statements%rowtype;
  cursor cstatements is select * from bv_statements
  where charge_flag='Y' and charge_status='U'; --bv_process=pproces and bv_branch=pbranch and
  wcr_gl bv_parametrii.pr_valoare2_en%type;
  wtrn_code bv_parametrii.pr_valoare2_en%type;
  wnarrative bv_parametrii.pr_valoare2_en%type;
  wcharge_value bv_parametrii.pr_valoare2_en%type;
  wccy bv_parametrii.pr_valoare2_en%type;
  wdata_bancara fcbov.sttm_dates.today%type;
  wsystemparams bovsecurity.bv_system_parameters%rowtype;
----
begin

begin
  select pr_valoare2_en into wcr_gl from bv_parametrii
  where pr_nume='STMT_CHARGES' and pr_id=3; --74.00.110 --cr_gl
exception
  when no_data_found then
  wmesaj:='Parameter statement charge not defined!';
  raise exceptie;
end;

begin
  select pr_valoare2_en into wtrn_code from bv_parametrii
  where pr_nume='STMT_CHARGES' and pr_id=4; --trn_code
exception
  when no_data_found then
  wmesaj:='Parameter statement charge, transaction code not defined!';
  raise exceptie;
end;

begin
  select pr_valoare2_en into wnarrative from bv_parametrii
  where pr_nume='STMT_CHARGES' and pr_id=5;--narrative
exception
  when no_data_found then
  wmesaj:='Parameter statement charge, narrative not defined!';
  raise exceptie;
end;

begin
  select pr_valoare2_en into wcharge_value from bv_parametrii
  where pr_nume='STMT_CHARGES' and pr_id=1;--valoare --- da-i un nume mai clar, wcharge_value
exception
  when no_data_found then
  wmesaj:='Parameter statement charge, charge value not defined!';
  raise exceptie;
end;

begin
  select pr_valoare2_en into wccy from bv_parametrii
  where pr_nume='STMT_CHARGES' and pr_id=2;--currency
exception
  when no_data_found then
  wmesaj:='Parameter statement charge, currency not defined!';
  raise exceptie;
end;

begin
  select * into wsystemparams from bovsecurity.bv_system_parameters a;
  exception
   when no_data_found then
        wmesaj:='System parameters do not exist!';
   raise exceptie;
end;

if wsystemparams.system_type<>'TEST' and wsystemparams.system_type<>'PROD' and wsystemparams.system_type<>'UAT' then
   wmesaj:='Error, system_type is not TEST, PROD or UAT!';
  raise exceptie;
end if;

  begin
  if wsystemparams.system_type<>'TEST' then --prod sau uat
     select today into wdata_bancara from fcbov.sttm_dates where branch_code=wsystemparams.ho_branch_code;
  end if;
  if wsystemparams.system_type='TEST' then
     select today into wdata_bancara from fcbov.sttm_dates
     where branch_code=nvl(( select distinct bv_branch from bv_statements
     where charge_flag='Y' and charge_status='U' and rownum=1),wsystemparams.ho_branch_code); --daca selectul nu returneaza nimic, pun ho_branch_code
     --pe test o sa am un singur branch
  end if;
  exception
    when no_data_found then
    wmesaj:='Banking date not found in fcbov.sttm_dates!';
    raise exceptie;
  end;


  open cstatements;
  loop
  fetch cstatements into wbv_statements;
  exit when cstatements%notfound;

  wstmt_charges.chg_id:=bv_stmt_charges_sq.nextval;
  wstmt_charges.chg_stmt_process:=wbv_statements.bv_process;
  wstmt_charges.stmt_id:=wbv_statements.bv_id;
  wstmt_charges.branch:=wbv_statements.bv_branch;
  wstmt_charges.account_number:=wbv_statements.bv_account_number;
  wstmt_charges.acc_ccy:=wbv_statements.ccy;
  wstmt_charges.acc_type:=wbv_statements.bv_account_type;
  wstmt_charges.stmt_number:=wbv_statements.bv_stmt_number;
  wstmt_charges.stmt_date:=wbv_statements.bv_date_to;
  wstmt_charges.chg_date:=wdata_bancara;--data bancara
  wstmt_charges.chg_ccy:=wccy;
  wstmt_charges.chg_amount:= wcharge_value;
  wstmt_charges.chg_cr_gl:=wcr_gl;
  wstmt_charges.chg_trn_code:=wtrn_code;
  wstmt_charges.chg_narrative:=wnarrative;
  wstmt_charges.chg_status:='U';
  wstmt_charges.chg_date_created:=sysdate;
  wstmt_charges.chg_created_by:=puser;
  wstmt_charges.stmt_reason:=wbv_statements.bv_stmt_reason;

  insert into bv_stmt_charges values wstmt_charges;

  --se trimite taxa la flex

  --update-ul pe bv statements cu s-a taxat!
  update bv_statements
  set charge_status='P'
  where bv_branch=wbv_statements.bv_branch
  and bv_process=wbv_statements.bv_process
  and bv_account_number=wbv_statements.bv_account_number;


  end loop;
  close cstatements;

  commit;
  wmesaj:='OK';
  return wmesaj;


exception
 when exceptie then
 rollback;
 return wmesaj;
when others then
 rollback;
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return wmesaj;
end insert_stmt_charges;

/
