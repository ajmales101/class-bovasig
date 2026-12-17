--------------------------------------------------------
--  DDL for Function INSERT_LOAN_IN_CHARGES
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."INSERT_LOAN_IN_CHARGES" (puser in varchar2) return varchar2 is
  exceptie exception;
  wmesaj varchar2(4000);
  wstmt_charges bv_stmt_charges%rowtype;
  --cursor cloan_statements is select * from bv_loan_statements where charge_flag='Y' and charge_status='U';  --lnst_process=pproces and branch_code=pbranch and
  --modificat 05.11.2020 cursorul pentru CPRD-2006 (se lua branch-ul de pe contul loan, nu de pe charge_account)
  cursor cloan_statements is select coalesce(c.branch_code,f.dr_acc_brn,l.branch_code) charge_branch_code, l.*
    from bv_loan_statements l
    left join bv_casa_account_set c on (l.charge_account=c.cust_ac_no)
    left join fcbov.cltb_account_apps_master@fcrptprd f on (l.account_number=f.account_number and l.branch_code=f.branch_code and l.charge_account=f.dr_prod_ac)
    where l.charge_flag='Y' and l.charge_status='U';
  wloan_statements cloan_statements%rowtype; -- bv_loan_statements%rowtype;
  wcr_gl bv_parametrii.pr_valoare2_en%type;
  wtrn_code bv_parametrii.pr_valoare2_en%type;
  wnarrative bv_parametrii.pr_valoare2_en%type;
  wcharge_value bv_parametrii.pr_valoare2_en%type;
  wccy bv_parametrii.pr_valoare2_en%type;
  wdata_bancara fcbov.sttm_dates.today%type;
  wsystemparams bovsecurity.bv_system_parameters%rowtype;
----
begin

-- sa tratezi erorile pe modelul asta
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
  where pr_nume='STMT_CHARGES' and pr_id=1;--valoare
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

begin --adaugat 05.11.2020 --nu era si se punea null pe coloana chg_date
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
     where branch_code=( select distinct branch_code from bv_loan_statements
     where charge_flag='Y' and charge_status='U' and rownum=1); --pe test o sa am un singur branch
  end if;
  exception
    when no_data_found then
    wmesaj:='Banking date not found in fcbov.sttm_dates!';
    raise exceptie;
  end;

  open cloan_statements;
  loop
  fetch cloan_statements into wloan_statements;
  exit when cloan_statements%notfound;

  wstmt_charges.chg_id:=bv_stmt_charges_sq.nextval;
  wstmt_charges.chg_stmt_process:=wloan_statements.lnst_process; --pproces;
  wstmt_charges.stmt_id:=wloan_statements.lnst_id;
  wstmt_charges.branch:=wloan_statements.charge_branch_code; --pbranch;
  wstmt_charges.account_number:=wloan_statements.charge_account;
  wstmt_charges.acc_ccy:=wloan_statements.ccy;
  wstmt_charges.acc_type:='Loan'; --wloan_statements.product_category;
  wstmt_charges.stmt_number:=wloan_statements.lnst_stmt_number;
  wstmt_charges.stmt_date:=wloan_statements.lnst_date_to;
  wstmt_charges.chg_date:=wdata_bancara;--data bancara
  wstmt_charges.chg_ccy:=wccy;
  wstmt_charges.chg_amount:= wcharge_value;
  wstmt_charges.chg_cr_gl:=wcr_gl;
  wstmt_charges.chg_trn_code:=wtrn_code;
  wstmt_charges.chg_narrative:=wnarrative;
  wstmt_charges.chg_status:='U';
  wstmt_charges.chg_date_created:=sysdate;
  wstmt_charges.chg_created_by:=puser;
  wstmt_charges.stmt_reason:=wloan_statements.lnst_stmt_reason;

  insert into bv_stmt_charges values wstmt_charges;

  --se trimite taxa la flex

  --update-ul pe bv_loan_statements cu s-a taxat!

  update bv_loan_statements
  set charge_status='P'
  where branch_code=wloan_statements.branch_code --pbranch
  and lnst_process=wloan_statements.lnst_process --pproces
  and account_number=wloan_statements.account_number;


  end loop;
  close cloan_statements;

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
end insert_loan_in_charges;

/
