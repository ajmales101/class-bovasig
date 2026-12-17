--------------------------------------------------------
--  DDL for Package Body CHARGES_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."CHARGES_PKG" is

--------------------
function charges_files(pidproces in out number, puser in varchar2)
RETURN varchar2 is

wmesaj varchar2(4000);
wtotal_entries number;
exceptie exception;
wstmt_charges bv_stmt_charges%rowtype;
wcurrent_no number;
wamount number;

wvaloare_comision bv_stmt_charges.chg_amount%type;
wccy_comision varchar2(3);
wvaloare_comision_eur bv_stmt_charges.chg_amount%type;
wccy_comision_eur varchar2(3);
wrata number(24,12);

wsystemparams bovsecurity.bv_system_parameters%rowtype;
who_branch_code varchar2(3);

wamount_account number(24,12);

wdate date;
wprev_working_day date;


maxvalute integer;
wvalute1 v_arrc:=v_arrc();
wvalute2 v_arrc:=v_arrc();
wcursuri v_cursuri:=v_cursuri();


cursor ccursuri is select * from fcbov.cytm_rates a where a.rate_type='STANDARD' and a.branch_code='300';
wcurs fcbov.cytm_rates%rowtype;


cursor cstmt_charges is select * from bv_stmt_charges where chg_status='U';

begin


if pidproces is null then
 select bv_processes_sq.nextval into pidproces  from dual;
end if;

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
  select ho_branch_code into who_branch_code from bovsecurity.bv_system_parameters where type='FCUBE';
exception
  when no_data_found then
  wmesaj:='No data found - head office branch code!';
  raise exceptie;
end;

begin
  select today,prev_working_day into wdate,wprev_working_day from fcbov.sttm_dates where branch_code=who_branch_code; --301; --fcbov.sttm_dates@fcrptprd
exception
  when no_data_found then
    wmesaj:='Banking date not found in fcbov.sttm_dates!';
    raise exceptie;
end;
wdate:=wdate-1; --sa fie aceeasi data bancara ca la celelalte procese

  message_log --erorile se vad in bv_run_log, nu am inserat in procese
  (pidproces
  ,1  --info
  ,'charge_files'
  ,wprev_working_day --wdate --sa fie aceeasi data in procese
  ,'Start with process '||to_char(pidproces)
  ,puser
  ,'batch'
  ,null);

--select total entries
begin
  select count(*) into wtotal_entries from bv_stmt_charges where chg_status='U'; --stg_charges_file_dtl;
exception 
  when no_data_found then
       wtotal_entries:=0;
end;
--select total debit
begin
  select sum(chg_amount) into wamount from bv_stmt_charges where chg_status='U'; --stg_charges_file_dtl;
exception 
  when no_data_found then
       wamount:=0;
end;

--incarcare vectori valute1, valute2, cursuri
maxvalute:=0;
open ccursuri;
loop
  fetch ccursuri into wcurs;
  exit when ccursuri%notfound;
  maxvalute:=maxvalute+1;
  wvalute1.extend;
  wvalute1(maxvalute):=wcurs.ccy2;--ccy1
  wvalute2.extend;
  wvalute2(maxvalute):=wcurs.ccy1;--ccy2
  wcursuri.extend;
  wcursuri(maxvalute):=wcurs.mid_rate;
end loop;
close ccursuri;

begin
select pr_valoare2_en into wvaloare_comision from bv_parametrii where pr_id=1 and pr_nume='STMT_CHARGES';
exception 
  when no_data_found then
  wvaloare_comision:=1.16;
end;
begin
select pr_valoare2_en into wccy_comision from bv_parametrii where pr_id=2 and pr_nume='STMT_CHARGES';
exception 
  when no_data_found then
  wccy_comision:='EUR';
end;

wccy_comision_eur:='EUR';
--apelare schimba_suma pentru schimbarea sumei din pparametrii in euro
wmesaj:=schimba_suma(wvaloare_comision_eur, --sumaout
                     wrata, --exch_rate
                     wvaloare_comision, --sumain
                     wccy_comision, --valutain
                     wccy_comision_eur,  --valutaout
                     maxvalute,
                     wvalute1,
                     wvalute2,
                     wcursuri);
if wmesaj <> 'OK' then
 raise exceptie;
end if;


--truncate tables
execute immediate 'truncate table stg_charges_file_header';
execute immediate 'truncate table stg_charges_file_dtl';
execute immediate 'truncate table stg_charges_file_ctl';

--insert in stg_charges_file_header
insert into stg_charges_file_header(
id,
line,
date_created,
created_by
)
values(
pidproces,
--line
rpad('301',3, ' ')|| --BRANCH_CODE
rpad('BOVASIG',15, ' ')|| --SOURCE_CODE --Statements
rpad(' ',4 ,' ')|| --BATCH_NO
lpad(nvl(wtotal_entries,0),22, '0')||--TOTAL_ENTRIES
rpad('0000000000000000000000',22, ' ')|| --UPLOADED_ENTRIES
rpad('Y',1 ,' ')|| --BALANCING
rpad('Statement Charges for process number '||pidproces||' and bank date '||to_char(wdate,'dd/mm/yyyy'),105 ,'  ')|| --BATCH_DESC
rpad(' ',1 ,' ')|| --MIS_REQUIRED
rpad('Y',1, ' ')|| --AUTO_AUTH
rpad('N',1, ' ')|| --GL_OFFSET_ENTRY_REQD
rpad(' ',1 ,' ')|| --UDF_UPLOAD_REQD
rpad(' ',20, ' ')|| --OFFSET_GL
rpad('ST1',3 ,' ')|| --TXN_CODE
lpad(nvl(wamount,0),22 ,'0')|| --DR_ENT_TOTAL --total debit 
lpad(nvl(wamount,0),22 ,'0')|| --CR_ENT_TOTAL --total credit --aceeasi suma ca in total_debit
rpad('BOVASIG',12 ,' ')|| --USER_ID
rpad('U',1, ' ')|| --UPLOAD_STAT
rpad(' ',22, ' ')|| --JOBNO
rpad(' ',1, ' ')|| --SYSTEM_BATCH
rpad(' ',1, ' ')|| --POSITION_REQD
rpad('BOVASIG',12, ' ')|| --POSITION_REQD
rpad(to_char(sysdate,'yyyymmdd'),8, ' ')|| --MAKER_DT_STAMP 
rpad(' ',12 ,' ')|| --CHECKER_ID
rpad(' ',8 ,' ')|| --CHECKER_DT_STAMP
rpad(' ',22, ' ')|| --MOD_NO
rpad('U',1, ' ')|| --AUTH_STAT
rpad('O',1, ' ')|| --RECORD_STAT
rpad('Y',1, ' ')|| --ONCE_AUTH
rpad(to_char(sysdate,'yyyymmdd'),8, ' ')|| --UPLOAD_DATE 
rpad('SettlementFile_HDR.txt',255, ' ') --UPLOAD_FILE_NAME
--
,
sysdate,
puser
);
commit;

wcurrent_no:=0;
open cstmt_charges;
loop
fetch cstmt_charges into wstmt_charges;
exit when cstmt_charges%notfound;

  --apelare schimba_suma pentru schimbarea sumei din euro in moneda contului
  wmesaj:=schimba_suma(wamount_account, --sumaout --Amount in transaction currency
                       wrata, --exch_rate
                       wvaloare_comision_eur, --sumain
                       wccy_comision_eur, --valutain
                       wstmt_charges.acc_ccy,  --valutaout
                       maxvalute,
                       wvalute1,
                       wvalute2,
                       wcursuri);
  if wmesaj <> 'OK' then
   raise exceptie;
  end if;

  wcurrent_no:=wcurrent_no+1;
  --insertul in stg_charges_file_dtl
  insert into stg_charges_file_dtl(
  id,
  line,
  date_created,
  created_by
  )
  values(
  pidproces,
  --line
  rpad(' ',16,' ')|| --INSTRUMENT_NO
  rpad(' ',9,' ')|| --FIN_CYCLE
  rpad(' ',3,' ')|| --PERIOD_CODE
  rpad(' ',4,' ')|| --MIS_CODE
  rpad(' ',9,' ')|| --REL_CUST
  rpad(' ',255,' ')|| --ADDL_TEXT
  rpad(' ',10,' ')|| --MIS_GROUP
  rpad(' ',255,' ')|| --DW_AC_NO
  rpad(' ',10,' ')|| --ACCOUNT_NEW
  rpad(' ',9,' ')|| --TXN_MIS_1
  rpad(' ',9,' ')|| --TXN_MIS_2
  rpad(' ',9,' ')|| --TXN_MIS_3
  rpad(' ',9,' ')|| --TXN_MIS_4
  rpad(' ',9,' ')|| --TXN_MIS_5
  rpad(' ',9,' ')|| --TXN_MIS_6
  rpad(' ',9,' ')|| --TXN_MIS_7
  rpad(' ',9,' ')|| --TXN_MIS_8
  rpad(' ',9,' ')|| --TXN_MIS_9
  rpad(' ',9,' ')|| --TXN_MIS_10
  rpad(' ',9,' ')|| --COMP_MIS_1
  rpad(' ',9,' ')|| --COMP_MIS_2
  rpad(' ',9,' ')|| --COMP_MIS_3
  rpad(' ',9,' ')|| --COMP_MIS_4
  rpad(' ',9,' ')|| --COMP_MIS_5
  rpad(' ',9,' ')|| --COMP_MIS_6
  rpad(' ',9,' ')|| --COMP_MIS_7
  rpad(' ',9,' ')|| --COMP_MIS_8
  rpad(' ',9,' ')|| --COMP_MIS_9
  rpad(' ',9,' ')|| --COMP_MIS_10
  rpad(' ',9,' ')|| --COST_CODE1
  rpad(' ',9,' ')|| --COST_CODE2
  rpad(' ',9,' ')|| --COST_CODE3
  rpad(' ',9,' ')|| --COST_CODE4
  rpad(' ',9,' ')|| --COST_CODE5
  rpad(' ',9,' ')|| --MIS_HEAD
  rpad(' ',20,' ')|| --RELATED_ACCOUNT
  rpad(' ',16,' ')|| --RELATED_REF
  rpad(' ',9,' ')|| --POOL_CODE
  rpad(' ',11,' ')|| --REF_RATE
  rpad(' ',1,' ')|| --CALC_METHOD
  rpad(' ',4,' ')|| --BATCH_NO
  rpad(' ',1,' ')|| --MIS_FLAG
  rpad(' ',1,' ')|| --MIS_GROUP_TXN
  rpad('301',3,' ')|| --BRANCH_CODE
  rpad('BOVASIG',15,' ')|| --SOURCE_CODE --Statements
  lpad(wcurrent_no,6,'0')|| --CURR_NO
  rpad('U',1,' ')|| --UPLOAD_STAT
  rpad(wstmt_charges.acc_ccy,3,' ')|| --CCY_CD --moneda contului
  rpad(' ',19,' ')|| --INITIATION_DATE 
  lpad(nvl(wamount_account,0),22,'0')|| --AMOUNT --Amount in transaction currency 
  lpad(wstmt_charges.account_number,20,'0')|| --ACCOUNT
  rpad(wstmt_charges.branch,3,' ')|| --ACCOUNT_BRANCH
  rpad(wstmt_charges.chg_trn_code,3,' ')|| --TXN_CODE
  rpad('D',1,' ')|| --DR_CR
  lpad(wvaloare_comision_eur,22,'0')|| --LCY_EQUIVALENT --suma in euro --wstmt_charges.chg_amount
  lpad(nvl(wrata,0),24,'0')|| --EXCH_RATE --case when wstmt_charges.acc_ccy='EUR' then 1 else wrata
  rpad(to_char(wstmt_charges.stmt_date,'dd-mm-yyyy'),10,' ')|| --VALUE_DATE
  lpad(wstmt_charges.account_number,35,'0')|| --EXTERNAL_REF_NO
  rpad(' ',35,' ')|| --RESERVED_FUNDS_REF
  rpad(' ',1,' ')|| --DELETE_STAT
  rpad(to_char(sysdate,'dd-mm-yyyy hh24:mi:ss'),19,' ')|| --UPLOAD_DATE
  rpad('SettlementFile_DTL.txt',255,' ')|| --TXT_FILE_NAME
  rpad(' ',9,' ')|| --FUND_MIS_1
  rpad(' ',9,' ')|| --FUND_MIS_2
  rpad(' ',9,' ')|| --FUND_MIS_3
  rpad(' ',9,' ')|| --FUND_MIS_4
  rpad(' ',9,' ')|| --FUND_MIS_5
  rpad(' ',9,' ')|| --FUND_MIS_6
  rpad(' ',9,' ')|| --FUND_MIS_7
  rpad(' ',9,' ')|| --FUND_MIS_8
  rpad(' ',9,' ')|| --FUND_MIS_9
  rpad(' ',9,' ') --FUND_MIS_10
  ,
  sysdate,
  puser
  );
  commit;
  
  
  wcurrent_no:=wcurrent_no+1;
  --insertul in stg_charges_file_dtl --inserez un rand nou cu dr_cr=C, cu aceleasi valori
  insert into stg_charges_file_dtl(
  id,
  line,
  date_created,
  created_by
  )
  values(
  pidproces,
  --line
  rpad(' ',16,' ')|| --INSTRUMENT_NO
  rpad(' ',9,' ')|| --FIN_CYCLE
  rpad(' ',3,' ')|| --PERIOD_CODE
  rpad(' ',4,' ')|| --MIS_CODE
  rpad(' ',9,' ')|| --REL_CUST
  rpad(' ',255,' ')|| --ADDL_TEXT
  rpad(' ',10,' ')|| --MIS_GROUP
  rpad(' ',255,' ')|| --DW_AC_NO
  rpad(' ',10,' ')|| --ACCOUNT_NEW
  rpad(' ',9,' ')|| --TXN_MIS_1
  rpad(' ',9,' ')|| --TXN_MIS_2
  rpad(' ',9,' ')|| --TXN_MIS_3
  rpad(' ',9,' ')|| --TXN_MIS_4
  rpad(' ',9,' ')|| --TXN_MIS_5
  rpad(' ',9,' ')|| --TXN_MIS_6
  rpad(' ',9,' ')|| --TXN_MIS_7
  rpad(' ',9,' ')|| --TXN_MIS_8
  rpad(' ',9,' ')|| --TXN_MIS_9
  rpad(' ',9,' ')|| --TXN_MIS_10
  rpad(' ',9,' ')|| --COMP_MIS_1
  rpad(' ',9,' ')|| --COMP_MIS_2
  rpad(' ',9,' ')|| --COMP_MIS_3
  rpad(' ',9,' ')|| --COMP_MIS_4
  rpad(' ',9,' ')|| --COMP_MIS_5
  rpad(' ',9,' ')|| --COMP_MIS_6
  rpad(' ',9,' ')|| --COMP_MIS_7
  rpad(' ',9,' ')|| --COMP_MIS_8
  rpad(' ',9,' ')|| --COMP_MIS_9
  rpad(' ',9,' ')|| --COMP_MIS_10
  rpad(' ',9,' ')|| --COST_CODE1
  rpad(' ',9,' ')|| --COST_CODE2
  rpad(' ',9,' ')|| --COST_CODE3
  rpad(' ',9,' ')|| --COST_CODE4
  rpad(' ',9,' ')|| --COST_CODE5
  rpad(' ',9,' ')|| --MIS_HEAD
  rpad(' ',20,' ')|| --RELATED_ACCOUNT
  rpad(' ',16,' ')|| --RELATED_REF
  rpad(' ',9,' ')|| --POOL_CODE
  rpad(' ',11,' ')|| --REF_RATE
  rpad(' ',1,' ')|| --CALC_METHOD
  rpad(' ',4,' ')|| --BATCH_NO
  rpad(' ',1,' ')|| --MIS_FLAG
  rpad(' ',1,' ')|| --MIS_GROUP_TXN
  rpad('301',3,' ')|| --BRANCH_CODE
  rpad('BOVASIG',15,' ')|| --SOURCE_CODE --Statements
  lpad(wcurrent_no,6,'0')|| --CURR_NO
  rpad('U',1,' ')|| --UPLOAD_STAT
  rpad(wstmt_charges.acc_ccy,3,' ')|| --CCY_CD --moneda contului
  rpad(' ',19,' ')|| --INITIATION_DATE 
  lpad(nvl(wamount_account,0),22,'0')|| --AMOUNT --Amount in transaction currency 
  lpad(wstmt_charges.chg_cr_gl,20,'0')|| --ACCOUNT --wstmt_charges.account_number
  rpad(wstmt_charges.branch,3,' ')|| --ACCOUNT_BRANCH
  rpad(wstmt_charges.chg_trn_code,3,' ')|| --TXN_CODE
  rpad('C',1,' ')|| --DR_CR
  lpad(wvaloare_comision_eur,22,'0')|| --LCY_EQUIVALENT --suma in euro --wstmt_charges.chg_amount
  lpad(nvl(wrata,0),24,'0')|| --EXCH_RATE --case when wstmt_charges.acc_ccy='EUR' then 1 else wrata
  rpad(to_char(wstmt_charges.stmt_date,'dd-mm-yyyy'),10,' ')|| --VALUE_DATE
  lpad(wstmt_charges.chg_cr_gl,35,'0')|| --EXTERNAL_REF_NO --wstmt_charges.account_number
  rpad(' ',35,' ')|| --RESERVED_FUNDS_REF
  rpad(' ',1,' ')|| --DELETE_STAT
  rpad(to_char(sysdate,'dd-mm-yyyy hh24:mi:ss'),19,' ')|| --UPLOAD_DATE
  rpad('SettlementFile_DTL.txt',255,' ')|| --TXT_FILE_NAME
  rpad(' ',9,' ')|| --FUND_MIS_1
  rpad(' ',9,' ')|| --FUND_MIS_2
  rpad(' ',9,' ')|| --FUND_MIS_3
  rpad(' ',9,' ')|| --FUND_MIS_4
  rpad(' ',9,' ')|| --FUND_MIS_5
  rpad(' ',9,' ')|| --FUND_MIS_6
  rpad(' ',9,' ')|| --FUND_MIS_7
  rpad(' ',9,' ')|| --FUND_MIS_8
  rpad(' ',9,' ')|| --FUND_MIS_9
  rpad(' ',9,' ') --FUND_MIS_10
  ,
  sysdate,
  puser
  );
  commit;
  
  
  --dupa ce generez txt, in clasa java, de facut statusul=P
  

end loop;
close cstmt_charges;

--insertul in stg_charges_file_ctl
insert into stg_charges_file_ctl(
id,
line,
date_created,
created_by
)
values(
pidproces,
--line
lpad(nvl(wtotal_entries,0),6,'0')|| --Total_Records
lpad(nvl(wamount,0),22,'0')--Total_Amount
,
sysdate,
puser
);
commit;

  message_log
  (pidproces
  ,1  --info
  ,'charge_files'
  ,wprev_working_day --wdate
  ,'End'
  ,puser
  ,'batch'
  ,null);
  
wmesaj:='OK';
return wmesaj;

exception
 when exceptie then
 rollback;
 
   message_log
  (pidproces
  ,2  --info
  ,'charge_files'
  ,nvl(wprev_working_day,sysdate) --daca nu s-a setat data bancara
  ,wmesaj
  ,puser
  ,'batch'
  ,null);
 
 return wmesaj;
when others then
 rollback;
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 
 message_log
  (pidproces
  ,2  --info
  ,'charge_files'
  ,nvl(wprev_working_day,sysdate) --daca nu s-a setat data bancara
  ,wmesaj
  ,puser
  ,'batch'
  ,null);
 
 return wmesaj;
 
end charges_files;
----------------
end charges_pkg;

/
