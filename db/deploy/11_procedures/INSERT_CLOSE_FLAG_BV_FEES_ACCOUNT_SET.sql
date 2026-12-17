--------------------------------------------------------
--  DDL for Procedure INSERT_CLOSE_FLAG_BV_FEES_ACCOUNT_SET
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "BOVASIG"."INSERT_CLOSE_FLAG_BV_FEES_ACCOUNT_SET" is

wsystemparams bovsecurity.bv_system_parameters%rowtype;
sqlstmt varchar2(4000);
wmesaj varchar2(4000);
exceptie exception;
widproces number;
pdate date;
wsttmdate  bv_sttm_dates%rowtype;
-- workaround for daily batch SOF process to stop regeneration of statements for closed accounts
-- each day when an AD-HOC SOF is requested
-- 20240327, Doru & Victor

begin

   begin
  select * into wsystemparams from bovsecurity.bv_system_parameters a;
  exception
   when no_data_found then
        wmesaj:='System parameters do not exist!';
   raise exceptie;
end;


   begin
  select * into wsttmdate from bv_sttm_dates --fcbov.sttm_dates--@fcrptprd
  where branch_code =301;

  pdate:=wsttmdate.today;
exception
  when no_data_found then
    wmesaj:='Banking date not found in fcbov.sttm_dates!';
    raise exceptie;
end;

 widproces:=bv_processes_sq.nextval;

  message_log
  (widproces
  ,1  --info
  ,'INSERT_CLOSE_FLAG_BV_FEES_ACCOUNT_SET'
  , sysdate
  ,'Start'
  , 'admin'
  ,'batch'
  ,null);


--sterg bv_fees_account_set
sqlstmt:='truncate table bv_fees_account_set';
execute immediate sqlstmt;

--insert
insert into bv_fees_account_set(
BRANCH_CODE,
CUST_AC_NO,
AC_DESC,
CUST_NO,
CCY,
ACCOUNT_CLASS,
RECORD_STAT,
IBAN_AC_NO,
CLASS_DESCRIPTION,
ACCSET_LAST_STMT_NUMBER,
ACCSET_BANK_DATE,
DATE_CREATED,
CREATED_BY,
ACCSET_FINAL_FLAG,
ACCSET_CLOSED_STMT_FLAG,
current_status_flag,
future_trn_flag,
TRNNO_FROM_LAST_STMT,
adhoc_flag,
cust_address1,
cust_address2,
cust_address3,
cust_address4,
cust_address5,
cust_address6,
STMT_DEL_METHOD,
STMT_OF_FEES_CYCLE,
start_stmt_date,
accset_eoy_stmt_flag,
past_closed_account, --FCRC-1705 D.
closed_statement_date --FCRC-1705 D.
)
select
  ac.BRANCH_CODE
  ,ac.CUST_AC_NO
  ,ac.AC_DESC
  ,ac.CUST_NO
  ,ac.CCY
  ,ac.ACCOUNT_CLASS
  ,ac.RECORD_STAT
  ,ac.IBAN_AC_NO
  ,cl.description as  CLASS_DESCRIPTION
  ,0,  --LAST_STMT_NUMBER
  pdate, --accset_bank_date
  sysdate,--creat la
  'admin',--creat de
  'N', --ACCSET_FINAL_STMT_FLAG,
  'N', --ACCSET_CLOSED_STMT_FLAG,
  'Y', --as current_status_flag
  'N',  -- as future_trn_flag
  0 ,--TRNNO_FROM_LAST_STMT
  'N' --adhoc_flag
  ,ac.address1
  ,ac.address2
  ,ac.address3
  ,ac.address4
  ,ac.pincode as postal_code
  ,cc.description as country_desc
  ,cu.stmt_del_method
  ,ac.STMT_OF_FEES_CYCLE
  ,nvl(pdate,case when  ac.ac_open_date>wsystemparams.fcc_start_date then ac.ac_open_date
   else wsystemparams.fcc_start_date end) --start_stmt_date
  ,'N' --flagul eoy
  ,null as past_closed_account
  ,null as closed_statement_date
  from fcbov.sttm_cust_account@fcrptprd ac
  --inner join bv_fees_account_classes f on (f.account_class=ac.account_class and status=1) --sa iau doar conturile care au account_class din lista incarcata!
  inner join fcbov.STTM_CUSTOMER@fcrptprd t on(t.CUSTOMER_NO=ac.cust_no and t.customer_type='I') --modificat 22.12.2021 - CPRD-4954 ---t.customer_category='PERSONAL')--sa ia conturile care au categoria='PERSONAL' --CGST-1348
  inner join fcbov.sttm_account_class@fcrptprd cl on (ac.account_class=cl.account_class)
  --2.2.21--left join fcbov.CYTM_CCY_COUNTRY_MAP_MASTER@fcrptprd c on (c.country_code=ac.country_code and ac.ccy=c.currency_code and c.maintenance_country='MT')
  left join fcbov.sttm_country@fcrptprd cc on cc.country_code=ac.country_code--Modificat 3 2 2021
  left join fcbov.STTM_CUST_ACCOUNT_CUSTOM@fcrptprd cu on cu.cust_ac_no=ac.cust_ac_no and cu.branch_code=ac.branch_code
  --pentru country (addres_line5)
  where nvl(cl.STMT_OF_FEES_REQ,'N')='Y';
  commit;



update bovasig.bv_fees_account_set
set past_closed_account = 'Y', closed_statement_date = ACCSET_BANK_DATE
where record_stat = 'C';
commit;


  message_log
  (widproces
  ,1  --info
  ,'INSERT_CLOSE_FLAG_BV_FEES_ACCOUNT_SET'
  , sysdate
  ,'End'
  , 'admin'
  ,'batch'
  ,null);


exception
  when exceptie then
  rollback;

   message_log
  (widproces
  ,2  --error
  ,'INSERT_CLOSE_FLAG_BV_FEES_ACCOUNT_SET'
  ,sysdate
  ,wmesaj
  ,'admin'
  ,'batch'
  ,null);


when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

     message_log
  (widproces
  ,2  --error
  ,'INSERT_CLOSE_FLAG_BV_FEES_ACCOUNT_SET'
  ,sysdate
  ,wmesaj
  ,'admin'
  ,'batch'
  ,null);


end INSERT_CLOSE_FLAG_BV_FEES_ACCOUNT_SET;

/
