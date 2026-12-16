--------------------------------------------------------
--  DDL for Package Body FEE_STATEMENTS_PKG_EOY
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."FEE_STATEMENTS_PKG_EOY" is
/*
2/3/2020: Modificari scos filtrare branch din bv_all_ac_entries
11:37: La linia 370 @@@Modificare1 @@@Modificare1 ( Am comentat and acc.branch_code=stm.branch_code)
11:38: La linia 378 @@@Modificare1.1 (Am comentat group by branch_code)
11:39: La linia 380 @@@Modificare1.2 (Am comentat conditia pe on de pe branch code)
11:42: La linia 370-380 @@@Modificare1.3 (Am scos branch code de peste tot din select)

11:43 La linia 399 @@@Modificare2 ( Am comentat and acc.branch_code=stm.branch_code)
11:45 La linia 407 @@@Modificare 2.1 (Am comentat group by branch_code)
11:50 La linia 408 @@@Modificare 2.2 (Am comentat conditia pe on de pe branch code)
11:50 La linia 394-407 @@@Modificare 2.3 (Am scos branch code de peste tot din select)

11:52: La linia 515 @@@Q1 ramane asa nu face join pe branch code


11:55 La linia 1017 @@@Modificare3 (Comentat branch din join)
11:57 La linia 1021 @@@Modificare3.1 (Comentat branch din group by)
11:58 La linia 1022 @@@Modificare3.2 (Comentat branch din join)
11:59 La linia 1005-1025 @@@Modificare3.3 (Comentat branch din select)
12:00 La linia 1025 @@@Modificare3.4 (Comentat branch code din join)

12:06 La linia 1085 @@@Modificare4 (Comentat branch din join)

12:09 La Linia 1106 @@@Modificare5 (Comentat branch din join)
2/19/2021: CPRD 3190 acc_stmt_cycle line 455

Doru 20.11.2024 - I added parallel to line 573
Doru 22.11.2024 - I put status 3 in the bv_fees_statements insert

*/


procedure run_sof_eoy(pyear IN varchar2)
  is

  exceptie exception;
  wmesaj   varchar2(4000);
  wid      number;
  year_number number;
  wnume_tabela varchar2(4000);
  sqlstmt varchar2(4000);
  wnr number;
  --wsts number;
  pidproces number;
pstart_date date;
pend_date date;
puser varchar2(10);
wproces bv_processes%rowtype;
wcnt number;

begin
  /*

   Date created: 05.01.2023
   Scop: Se insereaza proces pentru SOF EOY si se apeleaza pachetul de SOF

modificat 24.11.2023
pentru FCRC-1710 Doru - am adaugat verificari suplimentare si copie tabela bv_fees_account_set_eoy

pr_type=20 SOF EOY - poate rula in paralel cu EOD-ul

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
  where pr_status<>10 and pr_type = 20;
  if wnr>0 then
     wmesaj:='Processes already running!';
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
    20,
    1,
    to_date('01.01.'||to_char(to_number(pyear)+1),'dd.mm.yyyy'), --to_date('01/01/2022','dd/mm/yyyy'), --data bancara prima zi din anu urmator
    0,
    sysdate,
    sysdate,
    'admin',
    'EOY',
     null,
    to_date('01.01.'||pyear,'dd.mm.yyyy'), --to_date('01/01/2022','dd/mm/yyyy'),
    to_date('31.12.'||pyear,'dd.mm.yyyy') --to_date('31/12/2022','dd/mm/yyyy')
  );
  commit;


message_log(wid,1 ,'run_sof_eoy',to_date('01.01.'||to_char(to_number(pyear)+1),'dd.mm.yyyy'),'Start','admin','eoy',null);

begin
   select * into wproces from bv_processes a
   where a.pr_id=wid;
   exception
   when no_data_found then
        wmesaj:='Process does not exist:'||wid||'!';
   raise exceptie;
end;

--1. Apelez sof_ictb_icalc_int
pidproces:=wid;
pstart_date:=wproces.pr_eoy_start_dt;
pend_date:=wproces.pr_eoy_end_dt;
puser:='admin';
wmesaj:=bovasig.fee_statements_pkg_eoy.sof_ictb_icalc_int(pidproces,pstart_date,pend_date,puser);

IF wmesaj != 'OK' THEN
     RAISE exceptie;
END IF;


--copie tabela bv_fees_account_set_eoy
 wnume_tabela:='bv_fees_account_set_eoy' || to_char(wid); --FCRC-1710 Doru

 sqlstmt:='create table '|| wnume_tabela ||' as select * from bv_fees_account_set_eoy  where (1=1)'; --FCRC-1710 Doru
 execute immediate sqlstmt;


--2. Apelez accounts_set

  wmesaj:=null;
  wmesaj:=fee_statements_pkg_eoy.accounts_set(wid);

  IF wmesaj != 'OK' THEN
     RAISE exceptie;
   END IF;

  message_log(wid,1 ,'run_sof_eoy',wproces.pr_bank_date,'End','admin','eoy',null);

EXCEPTION
  when exceptie then 
    rollback;

message_log
(wid
,2  
,'run_sof_eoy'
,to_date('01.01.'||to_char(to_number(pyear)+1),'dd.mm.yyyy')
,wmesaj
,'admin'
,'eoy'
,null);


    begin
  select count(*) into wcnt from bv_run_log a
  where (1=1)
  and a.lg_proces=pidproces
  and a.lg_type=2;
exception
  when others then null;
end;

    update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
commit;

  WHEN OTHERS THEN
    rollback;
    wmesaj := substr(DBMS_UTILITY.format_error_backtrace || sqlerrm, 1, 255);
    message_log(wid,2 ,'run_sof_eoy',nvl(wproces.pr_bank_date,sysdate),wmesaj,'admin','eoy',null);

begin
  select count(*) into wcnt from bv_run_log a
  where (1=1)
  and a.lg_proces=pidproces
  and a.lg_type=2;
exception
  when others then null;
end;


update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
commit;

end run_sof_eoy;


function accounts_set(pidproces in out number)
RETURN varchar2 is

wmesaj varchar2(4000);
exceptie exception;

wproces bv_processes%rowtype;
wcnt number;
sqlstmt varchar2(4000);

pend_date date; --31 dec pentru batch sau data introdusa pentru adhoc

wsystemparams bovsecurity.bv_system_parameters%rowtype;
wbranch varchar2(10);

wcount number;
begin
/*
modificat: 17.04.2019
scop: se pregatesc datele pentru extrasele FEE
modificat: 21.06.2019 - start_date si end_date pentru EOY si EOD, adaugat flagul de EOY, modificat conditiile de la interest paid/earn

modificat 07.08.2019
am adaugat coloanele cr_interest_rt si dr_interest_rt populate ca pe statementgen

modificat 12.08.2019
pentru interest rate am scos conditiile rate<>0, amt<>0

modificat 26.08.2019
verificarea din pend_date <= pstart_date in pend_date < pstart_date

modificat 10.09.2019
am comentat inner join-ul bv_fees_account_classes, nu mai luam din ecranul nostru account_class-urile relevante
se va face extras fee daca account_class-ul are Y pe coloana fcbov.STTM_ACCOUNT_CLASS.STMT_OF_FEES_REQ

modificat 11.09.2019
conform CUAT-1176 -> am adaugat inca 3 coloane pentru cr_interest_rt
am adaugat si T2, T3, T4 la stg_fee_interest_prod_eoy

modificat 02.10.2019
pentru CUAT-1176 am modificat amount_tag=ILIQ cu -> and t.amount_tag in ('ILIQ','IACQUIRED')
+am modificat clasa java tot pt defectul acesta.

modificat 11.11.2019
pentru CUAT-1176 ->  am creat un tabel nou: bv_fees_mgr_accrued_eoy  in care pun dobanda acumulata inainte de migrare
-afisez in extras de fiecare data, va fi <> 0 doar la un singur extras. (primul/al 2-lea/ ....)
+ am adaugat  la tabelele din fcbov

modificat 14.11.2019
pentru CUAT-2545 -> suma din bv_all_ac_entries de pe fcy_amount (era lcy_amount)

modificat 21.11.2019
pentru CUAT-1822 -> numele xml-urilor

modificat 27.11.2019
pentru CUAT-2645 si CUAT-1176 -> + conditia and trn_desc like '%INTEREST%' (pentru total_interest_paid/earn)

modificat 07.02.2020
am creat copie la tabelul bv_fees_mgr_accrued_eoy
(bv_fees_mgr_accrued_eoy_20200207 -> tot tabelul inainte de modificare; duplic_acc_fees_mgr_20200207 -> contine doar conturile dublate)
am sters conturile duplicate (am lasat primul rand inserat pt un cont)
am modificat join-urile cu tabelul de bv_fees_mgr_accrued_eoy

modificat 03.06.2020 (pe dev)
pentru CPRD-1882 -> am adaugat conditia ac_no=related_account la calcularea coloanei: total_interest_earn/ total_interest_paid

modificat 3 2 2021 line 281 (tara) CPRD 3285

modificat 23.04.2021
pentru CPRD-3190 -> am adaugat o cond in plus

modificat 22.12.2021
pentru CPRD-4954 -> am inlocuit conditia customer_category='PERSONAL' cu customer_type='I'

modificat 04.01.2023
pentru CPRD-6952 - am comentat conditia rate<>0 or amt<>0 din mergeul pt coloanele CR_INTEREST_RT_t1,2,3,4
pentru CPRD-6954 - am adaugat conditia dont_showin_stmt = 'N' in popularea tabelei stg de tranzactii fee
am modificat insertul pe tabela stg_fees_transactions_eoy - l-am impartit in mai multi pasi
am adaugat parallel la merge-urile pe total_interest_paid si total_interest_earned
*/

if pidproces is null then
 --select bv_processes_sq.nextval into pidproces  from dual;
 wmesaj:='ID process not found!';
 raise exceptie;
end if;
begin
   select * into wproces from bv_processes a
   where a.pr_id=pidproces;
   exception
   when no_data_found then
        wmesaj:='Process does not exist:'||pidproces||'!';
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
   wmesaj:='System type is not TEST,PROD or UAT!';
   raise exceptie;
end if;


if wsystemparams.system_type='TEST' then
   wbranch:=wproces.pr_branch;
   if wbranch is null then
     wmesaj:='Process cant have branch set to null on the test enviroment!';
     raise exceptie;
   end if;
else if wsystemparams.system_type='PROD' or wsystemparams.system_type='UAT' then
   wbranch:=null;
end if;
end if;

if wsystemparams.fcc_start_date is null then --verific daca data la care incepe sa ruleze pe flex este null
  wmesaj:='bv_system_parameters.FCC_START_DATE is null!';
  raise exceptie;
end if;

update bv_processes set pr_started=sysdate,pr_status=2 where pr_id=pidproces;
commit;


pend_date:=wproces.pr_eoy_end_dt;

------------se va schimba valorile trimise catre message_log
message_log
(pidproces
,1  --info
,'fee_statements_eoy'
,wproces.pr_bank_date
,'Start with parameters pidproces='||to_char(pidproces) ||' and pdate='||to_char(wproces.pr_bank_date,'dd/mm/yyyy') ||' and pmotiv='||wproces.pr_reason
,wproces.pr_created_by
,'eoy'
,wproces.pr_cont_adhoc);


--pun date in tabelul bv_fees_mgr_accrued_eoy, doar la eod, ce s-a adaugat in plus fata de ce avem in tabel
--(la prima rulare se va pune tot, la urmatoarele rulari, se vor pune conturile deschise in zilele respective)
--if prun_type='eoy' then
  insert into bv_fees_mgr_accrued_eoy ( --modificat 07.02.2020
      cust_ac_no,
      branch_code,
      MGR_ACCRUED_DR_INTRT,
      MGR_ACCRUED_CR_INTRT,
      MGR_IN_STMT_FLAG,
      created_by,
      date_created
  )
    with a as (select cust_ac_no/*,branch_code*/ from fcbov.sttm_cust_account
         minus select cust_ac_no/*,branch_code*/ from bv_fees_mgr_accrued_eoy)
    select t.cust_ac_no,
          t.branch_code,
          ACY_ACCRUED_DR_IC,
          ACY_ACCRUED_CR_IC ,
          'N',
          nvl(wproces.pr_created_by,'admin'),
          sysdate
    from fcbov.sttm_cust_account t
    inner join a on (a.cust_ac_no=t.cust_ac_no /*and a.branch_code=t.branch_code*/)
 ;
 commit;

--end if;


wcount:=0;
--verific daca tabela bv_fees_account_set are date
BEGIN
  SELECT COUNT(*) INTO wcount FROM bovasig.bv_fees_account_set;
  IF wcount = 0 THEN
    wmesaj := 'The table bovasig.bv_fees_account_set is empty!';
    RAISE exceptie;
  END IF;
  END;

merge into bv_fees_account_set_eoy a
using
(select
  ac.BRANCH_CODE
  ,ac.CUST_AC_NO
  ,ac.AC_DESC
  ,ac.CUST_NO
  ,ac.CCY
  ,ac.ACCOUNT_CLASS
  ,ac.RECORD_STAT
  ,ac.IBAN_AC_NO
  ,cl.description as  CLASS_DESCRIPTION
  ,cl.ac_class_type as CLASS_TYPE
  ,cl.acc_stmt_type as CLASS_STMT_TYPE
  ,cl.acc_stmt_cycle as CLASS_STMT_CYCLE
  ,cl.statement_day as CLASS_STMT_DAY
  ,cl.record_stat as CLASS_RECORD_STAT
  ,cl.overdraft_facility as overdraft_facility
  ,ac.ac_open_date
  ,cl.stmt_of_fees_req
  ,'N' as future_trn_flag
  ,ac.address1
  ,ac.address2
  ,ac.address3
  ,ac.address4
  ,cc.description as country_desc
  ,ac.pincode as postal_code
  ,ac.STMT_OF_FEES_DEL_CHANNEL
  ,ac.STMT_OF_FEES_CYCLE
  ,cu.stmt_del_method
  ,bv.past_closed_account --FCRC-1705 D.
  ,bv.closed_statement_date --FCRC-1705 D.
  ,bv.accset_closed_stmt_flag
  from fcbov.sttm_cust_account ac
  --inner join bv_fees_account_classes f on (f.account_class=ac.account_class and status=1) --sa iau doar conturile care au account_class din lista incarcata!
  inner join fcbov.STTM_CUSTOMER t on(t.CUSTOMER_NO=ac.cust_no and t.customer_type='I') --modificat 22.12.2021 - CPRD-4954 ---t.customer_category='PERSONAL')--sa ia conturile care au categoria='PERSONAL' --CGST-1348
  inner join fcbov.sttm_account_class cl on (ac.account_class=cl.account_class)
  --2.2.21--left join fcbov.CYTM_CCY_COUNTRY_MAP_MASTER c on (c.country_code=ac.country_code and ac.ccy=c.currency_code and c.maintenance_country='MT')
  left join fcbov.sttm_country cc on cc.country_code=ac.country_code--Modificat 3 2 2021
  left join fcbov.STTM_CUST_ACCOUNT_CUSTOM cu on cu.cust_ac_no=ac.cust_ac_no and cu.branch_code=ac.branch_code
  left join bv_fees_account_set bv on bv.cust_ac_no=ac.cust_ac_no   --FCRC-1705 D.
  --pentru country (addres_line5)
  where nvl(cl.STMT_OF_FEES_REQ,'N')='Y'
  and (1= case when wproces.pr_cont_adhoc is null then 1
                 when (wproces.pr_cont_adhoc is not null and wproces.pr_cont_adhoc=ac.cust_ac_no) then 1
                 else 0 end)
  and (1= case when wbranch is null then 1
               when wbranch is not null and ac.branch_code=wbranch then 1
               else 0 end)
) baza
on (baza.cust_ac_no=a.cust_ac_no and baza.branch_code=a.branch_code)
when matched then update
set
AC_DESC=baza.ac_desc,
CUST_NO=baza.cust_no,
CCY=baza.ccy,
ACCOUNT_CLASS=baza.account_class,
RECORD_STAT=baza.record_stat,
IBAN_AC_NO=baza.iban_ac_no,
CLASS_DESCRIPTION=baza.class_description,
ACCSET_BANK_DATE=wproces.pr_bank_date,
ACCSET_FINAL_FLAG='N',
ACCSET_CLOSED_STMT_FLAG=baza.accset_closed_stmt_flag, --ACCSET_CLOSED_STMT_FLAG='N',
TRNNO_FROM_LAST_STMT= 0 ,
DATE_UPDATED=sysdate,
UPDATED_BY=wproces.pr_created_by,
current_status_flag='Y',
future_trn_flag='N',
adhoc_flag='N',
cust_address1=baza.address1,
cust_address2=baza.address2,
cust_address3=baza.address3,
cust_address4=baza.address4,
cust_address5=baza.postal_code,
cust_address6=baza.country_desc,
STMT_DEL_METHOD=baza.stmt_del_method, --STMT_OF_FEES_DEL_CHANNEL,
STMT_OF_FEES_CYCLE=baza.STMT_OF_FEES_CYCLE,
past_closed_account=baza.past_closed_account, --FCRC-1705 D.
closed_statement_date=baza.closed_statement_date, --FCRC-1705 D.
ACCSET_LAST_STMT_NUMBER=0, --LAST_STMT_NUMBER --CPRD-9639-CRPD-9637
start_stmt_date=wproces.pr_eoy_start_dt, --CPRD-9639-CRPD-9637
accset_eoy_stmt_flag='Y'  --flagul eoy --CPRD-9639-CRPD-9637
when not matched then
insert (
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
values
(baza.BRANCH_CODE,
baza.CUST_AC_NO,
baza.AC_DESC,
baza.CUST_NO,
baza.CCY,
baza.ACCOUNT_CLASS,
baza.RECORD_STAT,
baza.IBAN_AC_NO,
baza.CLASS_DESCRIPTION,
0,  --LAST_STMT_NUMBER
wproces.pr_bank_date, --accset_bank_date
sysdate,--creat la
wproces.pr_created_by,--creat de
'N', --ACCSET_FINAL_STMT_FLAG,
baza.accset_closed_stmt_flag, --'N', --ACCSET_CLOSED_STMT_FLAG,
'Y', --as current_status_flag
'N',  -- as future_trn_flag
0 ,--TRNNO_FROM_LAST_STMT
'N' --adhoc_flag
,baza.address1
,baza.address2
,baza.address3
,baza.address4
,baza.postal_code
,baza.country_desc
,baza.stmt_del_method --STMT_OF_FEES_DEL_CHANNEL
,baza.STMT_OF_FEES_CYCLE
/*,nvl(pstart_date,case when  baza.ac_open_date>wsystemparams.fcc_start_date then baza.ac_open_date
else wsystemparams.fcc_start_date end) --start_stmt_date*/ --CPRD-9639-CRPD-9637
,wproces.pr_eoy_start_dt  --start_stmt_date --CPRD-9639-CRPD-9637
,'Y' --flagul eoy
,baza.past_closed_account --FCRC-1705 D.
,baza.closed_statement_date --FCRC-1705 D.
);
commit;

wcount:=0;
--verific daca tabela bv_fees_account_set are date
BEGIN
  SELECT COUNT(*) INTO wcount FROM bovasig.bv_fees_account_set;
  IF wcount = 0 THEN
    wmesaj := 'The table bovasig.bv_fees_account_set is overwritten due to the ongoing EOD process. Please try again after it completes.';
    RAISE exceptie;
  END IF;
  END;
-- tabela bv_fees_account_set se suprascrie, porniti dupa finalizarea eod-ului

---------------

--if prun_type='eoy' then   ------
    /*merge into bv_fees_account_set_eoy a
    using(
    select max(date_to) max_date_to,account_number from bv_fees_statements group by account_number  --de revizuit
    )baza
    on (baza.account_number=a.cust_ac_no)
    when matched then update
    set
    start_stmt_date= case when wproces.pr_reason = 'EOY' then pstart_date
    else baza.max_date_to+1 end ;
    commit;*/

EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML'; --Doru 20.11.2024

  merge into bv_fees_account_set_eoy a --populare trnno_from_last_stmt
  using (select /*+parallel(8)*/ ac_no, count(*) nrtrn/*, ac_branch*/--@@@Modificare1.3
         from (--@@@Modificare1.3
              select ac_no, trn_dt/*, ac_branch*/--@@@Modificare1.3
              from (select cust_ac_no, /*branch_code ,*/start_stmt_date from bv_fees_account_set_eoy) acc,--@@@Modificare1.3
                   (select ac_no,
                           /*branch_code ac_branch,*/ TRN_DT--@@@Modificare1.3
                    from bv_all_ac_entries a --FCBOV.ACVW_ALL_AC_ENTRIES a
                    where (1 = 1)
                      and dont_showin_stmt = 'N') stm
              where (1 = 1)
                and acc.cust_ac_no = stm.ac_no
                  --@@@Modificare1 and acc.branch_code=stm.ac_branch
                and stm.trn_dt >= acc.start_stmt_date  -->=pstart_date
                and stm.trn_dt <= pend_date)
         group by ac_no--@@@Modificare1.1, ac_branch
        ) baza
  on (a.cust_ac_no = baza.ac_no /*@@@Modificare1.2 and a.branch_code=baza.ac_branch*/)
  when matched then update
  set a.trnno_from_last_stmt = nrtrn
  where (1 = 1)
        and a.current_status_flag = 'Y'
        and (1 = case when wbranch is null
    then 1
                 when wbranch is not null and a.branch_code = wbranch
                   then 1
                 else 0 end);

  commit;
    ---------------------------------------------

  merge into bv_fees_account_set_eoy a --populare future_trn_flag
  using (select /*+parallel(8)*/ ac_no, count(*) nrtrn/*, ac_branch*/--@@@Modificare2.3
         from (select ac_no, trn_dt/*, ac_branch*/--@@@Modificare2.3
               from (select cust_ac_no/*, branch_code*/ from bv_fees_account_set_eoy) acc,--@@@Modificare2.3
                    (select ac_no, /*branch_code ac_branch,*/ TRN_DT--@@@Modificare 2.3
                     from bv_all_ac_entries a --FCBOV.ACVW_ALL_AC_ENTRIES a
                     where (1 = 1)
                       and dont_showin_stmt = 'N') stm
               where (1 = 1)
                 and acc.cust_ac_no = stm.ac_no
                 --and acc.branch_code = stm.ac_branch @@@Modificare2
                 and stm.trn_dt > pend_date --wproces.pr_bank_date
              )
         group by ac_no/*, ac_branch*/) baza --@@@Modificare2.1
  on (a.cust_ac_no = baza.ac_no /*and a.branch_code = baza.ac_branch*/ and a.current_status_flag = 'Y')--@@@Modificare2.2
  when matched then update
  set a.future_trn_flag = 'Y'
  where (1 = case when wbranch is null
    then 1
             when wbranch is not null and a.branch_code = wbranch
               then 1
             else 0 end);

    commit;
    --------------------------------------------------------

      --NEW 2192021
      merge into bv_fees_account_set_eoy a
      using(
      SELECT *  FROM fcbov.sttm_cust_account b WHERE b.AC_OPEN_DATE > pend_date
      ) baza
      on(a.cust_ac_no=baza.cust_ac_no)
      when matched then update
      set accset_eoy_stmt_flag='N';
      commit;

      --NEW 10252021
      --@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
      update bv_fees_account_set_eoy a
      set a.accset_eoy_stmt_flag='N'
      where (1=1)
      and a.record_stat='C';
      --and a.closed_statement_date <= pend_date;  --am adaugat linia asta CPRD-9637 02.OCT.2024
      commit;
      --@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@

-----------------------------------------------------
--if prun_type='eoy' then --setez flagul final cu Y --wproces.pr_cont_adhoc is null
  update bv_fees_account_set_eoy a
  set a.accset_final_flag='Y'
  where (1=1)
  and nvl(a.accset_eoy_stmt_flag,'N')='Y' --la EOY
  and a.current_status_flag='Y'
  and (1=case when wbranch is null then 1
              when wbranch is not null and a.branch_code=wbranch then 1
              else 0 end);
  commit;
--end if;

-------------------------------------------------------------------------------------------

execute immediate 'truncate table stg_fees_transactions_eoy';
EXECUTE IMMEDIATE 'ALTER SESSION DISABLE PARALLEL DML';
EXECUTE IMMEDIATE 'truncate table stg_fees_trn_ini_eoy';

--sterg index de pe stg temporar
FOR idx IN (select * from user_indexes
  where table_owner='BOVASIG' and table_name='STG_FEES_TRN_INI_EOY')
LOOP
  BEGIN
    EXECUTE IMMEDIATE 'DROP INDEX ' || idx.index_name;
  EXCEPTION
     WHEN OTHERS THEN
         null;
  END;
END LOOP;

--populare tabel stg
insert into stg_fees_trn_ini_eoy(ac_no,
branch_code,
trn_code,
trn_desc,
module,
puser,
date_created,
amount,
drcr_ind,
trn_ref_no,
fee_heading,
unit_fee,
product_code,
product_description)
select /*+ parallel */
a.ac_no
,a.branch_code --ac_branch
,a.trn_code
,a.trn_desc --s.TRN_DESC
,a.module
,wproces.pr_created_by puser
,sysdate date_created
,case when a.ac_ccy='EUR' then a.LCY_AMOUNT else a.fcy_amount end amount--amount
,a.drcr_ind
,a.trn_ref_no
,t.fee_heading
,'' unit_fee
,'' PRODUCT_CODE
,'' PRODUCT_DESCRIPTION
from bv_all_ac_entries a
inner join bv_fees_account_set_eoy f on (f.cust_ac_no=a.ac_no)
inner join fcbov.STTMS_TRN_CODE_CHG_DETAIL t on t.trn_code=a.trn_code
where (1=1)
and (a.trn_dt >= f.start_stmt_date)
and (a.trn_dt <= pend_date) --pana la end date
and a.dont_showin_stmt = 'N' --adaugat 04.01.2023 pentru CPRD-6954
and f.accset_final_flag='Y'
and f.current_status_flag='Y';
commit;


--creez index pe stg
DBMS_UTILITY.EXEC_DDL_STATEMENT('create index stg_fees_trn_ini_eoy_IDX1 on stg_fees_trn_ini_eoy (AC_NO, BRANCH_CODE, TRN_CODE)');
DBMS_UTILITY.EXEC_DDL_STATEMENT('create index stg_fees_trn_ini_eoy_IDX2 on stg_fees_trn_ini_eoy (TRN_REF_NO)');

--update pe unit_fee
merge into stg_fees_trn_ini_eoy t
using(select unit_fee,trn_code from fcbov.sttm_trn_code_feelog_cu) baza
on (baza.trn_code=t.trn_code)
when matched then update
  set t.unit_fee=baza.unit_fee;
commit;

--insertul pe tabela finala stg de tranzactii
INSERT /*+ APPEND NOLOGGING */ INTO stg_fees_transactions_eoy(
fees_process,
ac_no,
branch_code,
trn_code,
trn_desc,
unit_fee,
product_code,
product_description,
module,
fee_heading,
created_by,
date_created,
amount,
drcr_ind
)
(
select /*+ parallel */
pidproces
,a.ac_no
,a.branch_code --ac_branch
,a.trn_code
,a.trn_desc --s.TRN_DESC
,a.unit_fee --h.unit_fee
,b.product_code
,b.product_description
,a.module
,a.fee_heading --t.fee_heading
,wproces.pr_created_by
,sysdate
,a.amount
,a.drcr_ind
from stg_fees_trn_ini_eoy a
Left join FCBOV.DETB_RTL_TELLER d ON (a.TRN_REF_NO=d.TRN_REF_NO)
left join fcbov.CSTB_CONTRACT c on c.contract_ref_no= a.TRN_REF_NO
Left join fcbov.cstm_product b on b.product_code = nvl(c.product_code,d.product_code)
);
commit;


----------------------------------------------------------------------------------------------------------------------------
---update accset_last_stmt_number
/*merge into bv_fees_account_set_eoy t --modificat 07.02.2020
using(select nvl(max(fees_stmt_number),0) as stmt_no ,a.account_number/*,branch_code*//*
from bv_fees_statements_eoy a
group by a.account_number/*,branch_code*//*
)baza
on(baza.account_number=t.cust_ac_no /*and t.branch_code=baza.branch_code*//*)
when matched then update
set
accset_last_stmt_number=baza.stmt_no;
commit;*/


---update accset_last_stmt_number  --- NEW 03.10.2024 Doru
merge into bv_fees_account_set_eoy t
using(select nvl(max(fees_stmt_number),0) as stmt_no ,a.account_number/*,branch_code*/
from bv_fees_statements a
group by a.account_number/*,branch_code*/
)baza
on(baza.account_number=t.cust_ac_no /*and t.branch_code=baza.branch_code*/)
when matched then update
set
accset_last_stmt_number=baza.stmt_no;
commit;


--populare coloane dr_interest_rt si dr_interest_rt ca in pachetul statementgen

--pentru adhoc nu mai fac:
--if prun_type='eoy' then
  sqlstmt:='truncate table stg_fee_interest_prod_eoy';
  execute immediate sqlstmt;

  insert into stg_fee_interest_prod_eoy(prod, process, date_created, ude_id)
  select prod, pidproces, sysdate, ude_id
  from (
    SELECT DISTINCT PROD, ude_id
    FROM  FCBOV.ICTB_UDEVALS
    where (1=1)
    and ude_id IN ('CR_INT_RATE_T1','CR_INT_RATE_T2','CR_INT_RATE_T3','CR_INT_RATE_T4','DR_INT_RATE')
  );
  commit;

  --initial golesc tabelul temporar
  sqlstmt:='truncate table stg_fee_ictb_acc_pr_eoy';
  execute immediate sqlstmt;

  --populez tabelul temporar
  insert into stg_fee_ictb_acc_pr_eoy (
    brn,
    acc,
    prod,
    sc_map_dt,
    gc_map_dt,
    last_calc_dt,
    last_liq_dt,
    next_liq_dt,
    last_accr_dt,
    next_accr_dt,
    last_schd_liq_dt,
    inc_mth,
    next_schd_liq_dt,
    first_calc_dt,
    next_schd_accr_dt,
    prod_type,
    has_accr,
    next_calc_dt,
    prod_accr,
    has_problems,
    bkval_mincalc_date,
    bkval_recalc_flag,
    first_first_calc_date,
    imat_problems,
    deposit,
    next_event_dt,
    ccy,
    aclass,
    process,
    stop_ic,
    tax_product,
    defer_liq_dt,
    ac_class_type,
    billing_prod,
    bill_product_code,
    last_inv_gen_date,
    next_inv_gen_date,
    bill_acc_type,
    sys_ac_level,
    sublevel,
    account_type,
    system_account,
    recalc_accr_on_liqn,
    date_created,
    brn_acc,
    created_by
  )
  select
    brn,
    acc,
    prod,
    sc_map_dt,
    gc_map_dt,
    last_calc_dt,
    last_liq_dt,
    next_liq_dt,
    last_accr_dt,
    next_accr_dt,
    last_schd_liq_dt,
    inc_mth,
    next_schd_liq_dt,
    first_calc_dt,
    next_schd_accr_dt,
    prod_type,
    has_accr,
    next_calc_dt,
    prod_accr,
    has_problems,
    bkval_mincalc_date,
    bkval_recalc_flag,
    first_first_calc_date,
    imat_problems,
    deposit,
    next_event_dt,
    ccy,
    aclass,
    process,
    stop_ic,
    tax_product,
    defer_liq_dt,
    ac_class_type,
    billing_prod,
    bill_product_code,
    last_inv_gen_date,
    next_inv_gen_date,
    bill_acc_type,
    sys_ac_level,
    sublevel,
    account_type,
    system_account,
    recalc_accr_on_liqn,
    sysdate,
    brn||acc,
    nvl(wproces.pr_created_by,'admin')
  from FCBOV.ictb_acc_pr;
  commit;
--end if;




--- dr_interest_rate
merge into bv_fees_account_set_eoy a
using(
  select brn,acc,cont.prod, cond_key, ccy, ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance
  ,case when rate_code is null then 0 else 1 end as rate_code_check -- CREQ-828 D.
  from
  (
    SELECT brn, acc, a.prod, a.ccy
    FROM stg_fee_ictb_acc_pr_eoy a --FCBOV.ictb_acc_pr
         , stg_fee_interest_prod_eoy b
    where a.prod=b.prod
    and b.ude_id='DR_INT_RATE'
  ) cont,
  (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
    , ude_dt, rate_dt, ude_variance
    from
    (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
      , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
      FROM  FCBOV.ICTB_UDEVALS
      where (1=1)
      and ude_id= 'DR_INT_RATE'
      AND (1=case when NVL(RATE,0) <> 0 then 1
                  when NVL(AMT,0) <> 0 then 1
                  else 0 end)
      and ude_eff_dt <=pend_date--pdate
    ) where rn=1
  ) valori
  where (1=1)
  and cont.prod=valori.prod
  and valori.cond_key like 'ALL%'
) baza
on (a.branch_code=baza.brn
  and a.cust_ac_no=baza.acc
  and 'ALL'||a.account_class||a.ccy=baza.cond_key
)
when matched then update
set a.dr_product=baza.prod,
--a.dr_intrt_amt=baza.amt,
a.DR_INTEREST_RT=nvl(baza.amt,0) + nvl(baza.rate,0) +nvl(baza.ude_variance,0), --baza.rate--,
--a.dr_intrt_variance=baza.ude_variance,
--a.dr_intrt_rd=baza.ude_eff_dt,
--a.dr_intrt_final=nvl(baza.amt,0) + nvl(baza.rate,0) +nvl(baza.ude_variance,0)
a.dr_rate_code_flag = (case when baza.rate_code_check = 0 then 'N' else 'Y' end)  -- CREQ-828 D.
WHERE current_status_flag='Y'
and (1= case when /*(prun_type='eoy' and*/ accset_final_flag='Y' then 1
             else 0 end) --pentru adhoc
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end);
commit;
---------
-- pentru conditii speciale se schimba and a.branch_code||a.cust_ac_no=cond_key

merge into bv_fees_account_set_eoy a
using(
  select brn,acc,cont.prod, cond_key, ccy, ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance
  from
  (
    SELECT brn, acc, a.prod, a.ccy , a.brn_acc
    FROM stg_fee_ictb_acc_pr_eoy a --FCBOV.ictb_acc_pr
         , stg_fee_interest_prod_eoy b
    where a.prod=b.prod
    and b.ude_id='DR_INT_RATE'
  ) cont,
  (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
    , ude_dt, rate_dt, ude_variance
    from
    (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
      , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
      FROM  FCBOV.ICTB_UDEVALS
      where (1=1)
      and ude_id= 'DR_INT_RATE'
      /*AND (1=case when NVL(RATE,0) <> 0 then 1
                  when NVL(AMT,0) <> 0 then 1
                  else 0 end)*/
      and ude_eff_dt <=pend_date--pdate
    ) where rn=1
  ) valori
  where (1=1)
  and cont.prod=valori.prod
  and cont.brn_acc=valori.cond_key
) baza
on (a.branch_code=baza.brn
  and a.cust_ac_no=baza.acc
  and a.branch_code||a.cust_ac_no=cond_key
)
when matched then update
set a.dr_product=baza.prod,
--a.dr_intrt_amt=baza.amt,
a.DR_INTEREST_RT=nvl(baza.amt,0) + nvl(baza.rate,0) +nvl(baza.ude_variance,0) --baza.rate--,
--a.dr_intrt_variance=baza.ude_variance,
--a.dr_intrt_rd=baza.ude_eff_dt,
--a.dr_intrt_final=nvl(baza.amt,0) + nvl(baza.rate,0) +nvl(baza.ude_variance,0)
WHERE current_status_flag='Y'
and (1= case when /*(prun_type='eoy' and*/ accset_final_flag='Y' then 1
             else 0 end) --pentru adhoc
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end);
commit;
---------

--populare coloane: CR_INTEREST_RT_t1, t2, t3, t4
-------------------------------------------------------------------------------------------------------------
merge into bv_fees_account_set_eoy a
using(
  select brn,acc, cond_key,prod
  ,sum(case when ude_id='CR_INT_RATE_T1' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma1
  ,sum(case when ude_id='CR_INT_RATE_T2' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma2
  ,sum(case when ude_id='CR_INT_RATE_T3' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma3
  ,sum(case when ude_id='CR_INT_RATE_T4' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma4
  ,sum(case when rate_code is null then 0 else 1 end)                                                    as suma_rate_code -- CREQ-828 D.
  from (
      select brn,acc,cont.prod, cond_key, ccy, valori.ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance
      from
      (
        SELECT brn, acc, a.prod, a.ccy ,b.ude_id
        FROM stg_fee_ictb_acc_pr_eoy a --FCBOV.ictb_acc_pr
             , stg_fee_interest_prod_eoy b
        where a.prod=b.prod
        and b.ude_id in ('CR_INT_RATE_T1','CR_INT_RATE_T2','CR_INT_RATE_T3','CR_INT_RATE_T4') --='CR_INT_RATE_T1'
      ) cont,
      (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
        , ude_dt, rate_dt, ude_variance
        from
        (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
          , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
          FROM  FCBOV.ICTB_UDEVALS
          where (1=1)
          and ude_id in ('CR_INT_RATE_T1','CR_INT_RATE_T2','CR_INT_RATE_T3','CR_INT_RATE_T4') --= 'CR_INT_RATE_T1'
          /*AND (1=case when NVL(RATE,0) <> 0 then 1
                      when NVL(AMT,0) <> 0 then 1
                      else 0 end)*/ --comentat 04.01.2023 pentru CPRD-6952
          and ude_eff_dt <=pend_date--pdate
        ) where rn=1
      ) valori
      where (1=1)
      and cont.prod=valori.prod
      and cont.ude_id=valori.ude_id
      and valori.cond_key like 'ALL%'
    )
  group by brn,acc, cond_key,prod
) baza
on (a.branch_code=baza.brn
  and a.cust_ac_no=baza.acc
  and 'ALL'||a.account_class||a.ccy=baza.cond_key
)
when matched then update
set a.cr_product=baza.prod,
a.CR_INTEREST_RT_t1 = suma1,
a.CR_INTEREST_RT_t2 = suma2,
a.CR_INTEREST_RT_t3 = suma3,
a.CR_INTEREST_RT_t4 = suma4,
a.cr_rate_code_flag = (case when suma_rate_code = 0 then 'N' else 'Y' end) -- CREQ-828 D.
WHERE current_status_flag='Y'
and (1= case when /*(prun_type='eoy' and*/ accset_final_flag='Y' then 1
             else 0 end) --pentru adhoc
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end);
commit;


-- pentru conditii speciale se schimba and a.branch_code||a.cust_ac_no=cond_key
merge into bv_fees_account_set_eoy a
using(
  select brn,acc, cond_key,prod
  ,sum(case when ude_id='CR_INT_RATE_T1' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma1
  ,sum(case when ude_id='CR_INT_RATE_T2' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma2
  ,sum(case when ude_id='CR_INT_RATE_T3' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma3
  ,sum(case when ude_id='CR_INT_RATE_T4' then nvl(amt,0) + nvl(rate,0) +nvl(ude_variance,0)  else 0 end) as suma4
  from (
      select brn,acc,cont.prod, cond_key, ccy, valori.ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance
      from
      (
        SELECT brn, acc, a.prod, a.ccy , a.brn_acc ,b.ude_id
        FROM stg_fee_ictb_acc_pr_eoy a --FCBOV.ictb_acc_pr
             , stg_fee_interest_prod_eoy b
        where a.prod=b.prod
        and b.ude_id in ('CR_INT_RATE_T1','CR_INT_RATE_T2','CR_INT_RATE_T3','CR_INT_RATE_T4') --='CR_INT_RATE_T1'
      ) cont,
      (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
        , ude_dt, rate_dt, ude_variance
        from
        (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
          , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
          FROM  FCBOV.ICTB_UDEVALS
          where (1=1)
          and ude_id in ('CR_INT_RATE_T1','CR_INT_RATE_T2','CR_INT_RATE_T3','CR_INT_RATE_T4') --= 'CR_INT_RATE_T1'
          /*AND (1=case when NVL(RATE,0) <> 0 then 1
                      when NVL(AMT,0) <> 0 then 1
                      else 0 end)*/
          and ude_eff_dt <=pend_date
        ) where rn=1
      ) valori
      where (1=1)
      and cont.prod=valori.prod
      and cont.ude_id=valori.ude_id
      and cont.brn_acc=valori.cond_key
    )
  group by brn,acc, cond_key,prod
) baza
on (a.branch_code=baza.brn
  and a.cust_ac_no=baza.acc
  and a.branch_code||a.cust_ac_no=cond_key
)
when matched then update
set a.cr_product=baza.prod,
a.CR_INTEREST_RT_t1 = suma1,
a.CR_INTEREST_RT_t2 = suma2,
a.CR_INTEREST_RT_t3 = suma3,
a.CR_INTEREST_RT_t4 = suma4
WHERE current_status_flag='Y'
and (1= case when /*(prun_type='eoy' and */accset_final_flag='Y' then 1
             else 0 end) --pentru adhoc
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end);
commit;
-------------------------------------------------------------------------------------------------------------

execute immediate 'truncate table bovasig.bv_fees_statements_eoy';

insert into bv_fees_statements_eoy(
fees_id,
fees_process,
account_number,
branch_code,
status,
fees_file_name,
fees_stmt_number,
cust_no,
ac_desc,
ccy,
cust_address1,
cust_address2,
cust_address3,
cust_address4,
cust_address5,
cust_address6,
iban_ac_no,
date_from,
date_to,
stmt_date,
total_fees_paid,
total_interest_paid,
total_interest_earned,
stmt_del_method,
created_by,
date_created,
account_name,
int_paid_not_applicable_flag,
int_earn_not_applicable_flag,
dr_interest_rt,
cr_interest_rt_t1,
cr_interest_rt_t2,
cr_interest_rt_t3,
cr_interest_rt_t4,
dr_product,
cr_product,
dr_prod_desc,
cr_prod_desc,
MGR_ACCRUED_DR_INTRT,
MGR_ACCRUED_CR_INTRT,
mgr_in_stmt_flag,
cr_rate_code_flag, --CREQ-828 D.
dr_rate_code_flag  --CREQ-828 D.
)
(
select
bv_fee_statements_sq.nextval--fees_id
, pidproces --fees_process
, s.cust_ac_no
, s.branch_code
, 1 --status
--, 'Fees_'||s.cust_ac_no||'_'||to_char(nvl(s.accset_last_stmt_number,0) + 1)||'.xml' --fees_file_name
--, 'SOFF_'||prun_type||'_'||s.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml' --file name
, 'SOFF_batch_'||s.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml' --file name  07.10.2024 Doru
, nvl(s.accset_last_stmt_number,0) + 1 --fees_stmt_number
, s.cust_no
, s.ac_desc
, s.ccy
, s.cust_address1
, s.cust_address2
, s.cust_address3
, s.cust_address4
, s.cust_address5
, s.cust_address6
, s.iban_ac_no
, s.start_stmt_date --pstart_date --date_from
, pend_date --date_to
, s.accset_bank_date --stmt_date
, 0 --total_fees_paid
, 0 --total_interest_paid
, 0 --total_interest_earned
, s.stmt_del_method
, wproces.pr_created_by --created_by
, sysdate --date_created
, s.class_description --account_name
, 'Y'--int_paid_not_applicable_flag ---pun initial Y, sa afisez Interest not applicable, si daca gaseste date in ictb_icalc_stmt_ee_cu setez cu N
, 'Y'--int_earn_not_applicable_flag
, s.dr_interest_rt
, s.cr_interest_rt_t1
, s.cr_interest_rt_t2
, s.cr_interest_rt_t3
, s.cr_interest_rt_t4
, s.dr_product
, s.cr_product
, a.product_description
, b.product_description
, 0 --MGR_ACCRUED_DR_INTRT
, 0 --MGR_ACCRUED_CR_INTRT
, 'N' --mgr_in_stmt_flag
,s.cr_rate_code_flag --CREQ-828 D.
,s.dr_rate_code_flag  --CREQ-828 D.
from bv_fees_account_set_eoy s
left join fcbov.cstm_product a on (dr_product=a.product_code)
left join fcbov.cstm_product b on (cr_product=b.product_code)
where  current_status_flag='Y'
and (1= case when /*(prun_type='eoy' and */accset_final_flag='Y' then 1
             else 0 end)
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end)
);
commit;





merge into bv_fees_statements_eoy s --modificat 07.02.2020
using (
 select total_dr - total_cr as total_fees_paid, ac_no/*, branch_code*/
 from (
        select sum(case when DRCR_IND = 'D' then AMOUNT else 0 end) total_dr
             , sum(case when DRCR_IND = 'C' then AMOUNT else 0 end) total_cr
             , ac_no
             /*, branch_code*/
        from stg_fees_transactions_eoy t
        where t.fee_heading is not null
        group by AC_NO/*, branch_code*/)
) baza
on ( baza.ac_no=s.account_number /*and baza.branch_code=s.branch_code*/)
when matched then update
set s.TOTAL_FEES_PAID=nvl(baza.total_fees_paid,0)
where s.FEES_PROCESS = pidproces;
commit;

  --populare coloana total_interest_paid
  merge /*+ PARALLEL */ into bv_fees_statements_eoy b
  using (select sum(t.fcy_amount)as suma1, --lcy_amount
                a.account_number, a.fees_id
         from bv_fees_statements_eoy a
                inner join bv_all_ac_entries t on (t.ac_no = a.account_number
                                                     and fees_process = pidproces
                                                     /*and t.branch_code = a.branch_code*/)--@@@Modificare4
         where t.event_code = 'ILIQ'
           and t.amount_tag in ('ILIQ', 'IACQUIRED')  --modificat 02.10.2019 pentru CUAT-1176
           and t.drcr_ind = 'D'
           and t.trn_dt between a.date_from and a.date_to
           and t.trn_desc like '%INTEREST%' --adaugata 27.11.2019 pentru CUAT-2645 si CUAT-1176
           and t.ac_no=t.related_account --adaugata 03.06.2020 pentru CPRD-1882
         group by a.account_number, a.fees_id) baza
  on (b.fees_id = baza.fees_id)
  when matched then update
  set b.total_interest_paid        = baza.suma1,
    b.int_paid_not_applicable_flag = 'N'
  where b.fees_process = pidproces;
  commit;

  --populare coloana total_interest_earned
  merge /*+ PARALLEL */ into bv_fees_statements_eoy b
  using (select sum(t.fcy_amount)as suma2, --lcy_amount
                a.account_number, a.fees_id
         from bv_fees_statements_eoy a
                inner join bv_all_ac_entries t on (t.ac_no = a.account_number
                                                     and fees_process = pidproces
                                                     /*and t.branch_code = a.branch_code*/)--@@@Modificare5
         where t.event_code = 'ILIQ'
           and t.amount_tag in ('ILIQ', 'IACQUIRED')  --modificat 02.10.2019 pentru CUAT-1176
           and t.drcr_ind = 'C'
           and t.trn_dt between a.date_from and a.date_to
           and t.trn_desc like '%INTEREST%' --adaugata 27.11.2019 pentru CUAT-2645 si CUAT-1176
           and t.ac_no=t.related_account --adaugata 03.06.2020 pentru CPRD-1882
         group by a.account_number, a.fees_id) baza
  on (b.fees_id = baza.fees_id)
  when matched then update
  set b.total_interest_earned      = baza.suma2,
    b.int_earn_not_applicable_flag = 'N'
  where b.fees_process = pidproces;
  commit;


--schimb flagul interest not applicable daca este Y si col dr_int_rt sau cr_int_rt sunt not null

update bv_fees_statements_eoy t
set int_earn_not_applicable_flag='N'
where t.fees_process=pidproces
and int_earn_not_applicable_flag='Y'
--and nvl(cr_interest_rt,0)<>0;-- is not null;
and (1=case when nvl(cr_interest_rt_t1,0)<>0 then 1
           when nvl(cr_interest_rt_t2,0)<>0 then 1
           when nvl(cr_interest_rt_t3,0)<>0 then 1
           when nvl(cr_interest_rt_t4,0)<>0 then 1
           else 0 end);
commit;

update bv_fees_statements_eoy t
set int_paid_not_applicable_flag='N'
where t.fees_process=pidproces
and int_paid_not_applicable_flag='Y'
and nvl(dr_interest_rt,0)<>0;-- is not null;
commit;


update bv_fees_statements_eoy t --CREQ-828 D.
set int_earn_not_applicable_flag='N'
where t.fees_process=pidproces
and int_earn_not_applicable_flag='Y'
and cr_rate_code_flag='Y';
commit;

update bv_fees_statements_eoy t --CREQ-828 D.
set int_paid_not_applicable_flag='N'
where t.fees_process=pidproces
and int_paid_not_applicable_flag='Y'
and dr_rate_code_flag='Y';
commit;




-----am scos asta
/*
merge into bv_fees_statements_eoy s
using (
  select sum(result) suma,acc ,brn
  from fcbov.ictb_icalc_stmt_ee_cu i
  inner join bv_fees_statements_eoy t on (i.acc=t.account_number and i.brn=t.branch_code)
  where  i.ude_id like 'CR%' --in ('CR_INT_RATE_T1')
  and i.to_dt between t.date_from and t.date_to --value_date
  --and t.date_from <=i.value_date
  --and t.date_to >= i.value_date
  and t.fees_process=pidproces
  group by acc,brn
)baza
on (s.account_number=baza.acc and s.branch_code=baza.brn)
when matched then update
set total_interest_earned=nvl(baza.suma,0)
where  s.fees_process=pidproces;
commit;
*/


insert into bv_fees_statements(
fees_id,
fees_process,
account_number,
branch_code,
status,
fees_file_name,
fees_stmt_number,
cust_no,
ac_desc,
ccy,
cust_address1,
cust_address2,
cust_address3,
cust_address4,
cust_address5,
cust_address6,
iban_ac_no,
date_from,
date_to,
stmt_date,
total_fees_paid,
total_interest_paid,
total_interest_earned,
stmt_del_method,
created_by,
date_created,
account_name,
int_paid_not_applicable_flag,
int_earn_not_applicable_flag,
dr_interest_rt,
cr_interest_rt_t1,
cr_interest_rt_t2,
cr_interest_rt_t3,
cr_interest_rt_t4,
dr_product,
cr_product,
dr_prod_desc,
cr_prod_desc,
MGR_ACCRUED_DR_INTRT,
MGR_ACCRUED_CR_INTRT,
mgr_in_stmt_flag,
cr_rate_code_flag, --CREQ-828 D.
dr_rate_code_flag  --CREQ-828 D.
)
select
fees_id,
fees_process,
account_number,
branch_code,
'3',
fees_file_name,
fees_stmt_number,
cust_no,
ac_desc,
ccy,
cust_address1,
cust_address2,
cust_address3,
cust_address4,
cust_address5,
cust_address6,
iban_ac_no,
date_from,
date_to,
stmt_date,
total_fees_paid,
total_interest_paid,
total_interest_earned,
stmt_del_method,
created_by,
sysdate,
account_name,
int_paid_not_applicable_flag,
int_earn_not_applicable_flag,
dr_interest_rt,
cr_interest_rt_t1,
cr_interest_rt_t2,
cr_interest_rt_t3,
cr_interest_rt_t4,
dr_product,
cr_product,
dr_prod_desc,
cr_prod_desc,
MGR_ACCRUED_DR_INTRT,
MGR_ACCRUED_CR_INTRT,
mgr_in_stmt_flag,
cr_rate_code_flag,
dr_rate_code_flag
from bv_fees_statements_eoy
where fees_process=wproces.pr_id;
commit;

update bv_processes a set a.pr_status=3
where a.pr_id=pidproces and a.pr_bank_date=wproces.pr_bank_date;

commit;


message_log
(pidproces
,1  --info
,'fee_statements_eoy'
,wproces.pr_bank_date
,'End'
,wproces.pr_created_by
,'eoy'
,wproces.pr_cont_adhoc);

------------------------------------------------------------------------------------------

wmesaj:='OK';
return wmesaj;

exception
 when exceptie then
 rollback;
 message_log
 (pidproces
 ,2  --error
 ,'fee_statements_eoy'
 ,nvl(wproces.pr_bank_date,sysdate)
 ,wmesaj
 ,wproces.pr_created_by
 ,'eoy'
 ,wproces.pr_cont_adhoc);
 begin
  select count(*) into wcnt from bv_run_log a
  where (1=1)
  and a.lg_proces=pidproces
  and a.lg_type=2;
exception
  when others then null;
end;

update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
commit;
return wmesaj;

when others then
 rollback;
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 message_log
 (pidproces
 ,2  --error
 ,'fee_statements_eoy'
  ,nvl(wproces.pr_bank_date,sysdate) --,wproces.pr_bank_date
 ,wmesaj
 ,wproces.pr_created_by
 ,'eoy'
 ,wproces.pr_cont_adhoc);

 begin
  select count(*) into wcnt from bv_run_log a
  where (1=1)
  and a.lg_proces=pidproces
  and a.lg_type=2;
exception
  when others then null;
end;

wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
commit;
return wmesaj;


end accounts_set;

------------------------------------------------------------------------

function sof_ictb_icalc_int(pidproces in out number, pstart_date in date, pend_date in date, puser in varchar2)
RETURN varchar2 is
-- pidproces si pstart_date si pend_date ca parametri
wmesaj varchar2(4000);
exceptie exception;
wproces  bv_processes%rowtype;
wcnt number;
-------------
-----------
-----------


begin

  if pidproces is null then
     select bv_processes_sq.nextval into pidproces  from dual;
  end if;


begin
   select * into wproces from bv_processes a
   where a.pr_id=pidproces;
   exception
   when no_data_found then
        wmesaj:='Process does not exist:'||pidproces||'!';
   raise exceptie;
end;

  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,wproces.pr_bank_date
  ,'Started function sof_ictb_icalc_int'
  ,puser
  ,'eoy'
  ,'');

/* commented for CPRD-12063 - 12.03.2025
 message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,wproces.pr_bank_date
  ,'Inserting into stg_sof_ictb_icalc_brn_cr'
  ,puser
  ,'eoy'
  ,'');


 --CPRD-12063 
  EXECUTE IMMEDIATE 'TRUNCATE TABLE stg_sof_ictb_icalc_brn_cr';  
  INSERT INTO stg_sof_ictb_icalc_brn_cr(SOF_ACC, SOF_PROD, SOF_TO_DT, NO_OF_BRNS, PID, Creation_Date)
  select ACC, PROD, TO_DT, count(DISTINCT BRN) as NO_OF_BRNS, pidproces, sysdate
  from fcbov.ictb_icalc_stmt_ee_cu
  where
  to_dt between pstart_date and
  pend_date
  group by acc, PROD, TO_DT;
  wcnt := SQL%ROWCOUNT;
  commit;


  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,wproces.pr_bank_date
  ,'Finished inserting into stg_sof_ictb_icalc_brn_cr lines ' || wcnt
  ,puser
  ,'eoy'
  ,'');


  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,wproces.pr_bank_date
  ,'Inserting into STG_sof_brndif'
  ,puser
  ,'eoy'
  ,'');


  EXECUTE IMMEDIATE 'TRUNCATE TABLE STG_sof_brndif';

  INSERT INTO STG_sof_brndif(BRANCH_code, VALUE_DT, SOF_PROD, SOF_AC_NO, CREA_DATE, PID)
  SELECT distinct ace.BRANCH_code,ace.VALUE_DT ,SUBSTR(ace.TRN_rEF_NO, 4, 4) sof_prod,ace.AC_NO sof_ac_no,sysdate crea_date, pidproces
  FROM bv_all_ac_entries ace
  ,stg_sof_ictb_icalc_brn_cr Br_sch
  WHERE 1=1
  --and value_dt between pstart_date and pend_date   -- CPRD-12063 17.02.2025 Doru
  and value_dt between pstart_date+1 and pend_date+1 -- CPRD-12063 17.02.2025 Doru
  and br_sch.no_of_brns>1
  and ace.AC_NO = Br_sch.sof_ACC
  AND ace.MODULE = 'IC'
  AND ace.EVENT_code = 'ILIQ';
  wcnt := SQL%ROWCOUNT;
  commit;


  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,wproces.pr_bank_date
  ,'Finished inserting into STG_sof_brndif lines ' || wcnt
  ,puser
  ,'eoy'
  ,'');



  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,wproces.pr_bank_date
  ,'Inserting into sof_int_all_cr'
  ,puser
  ,'eoy'
  ,'');


  EXECUTE IMMEDIATE 'TRUNCATE TABLE sof_int_all_cr';
  INSERT INTO sof_int_all_cr(TO_DT, BRN, ACC, UDE_ID, PRODUCT_DESCRIPTION, UDE_VALUE, RATE, SUMA, PID, CREATION_DATE)
  select to_dt,
i.brn,
i.acc,
i.ude_id,
t.product_description,
ude_value,
trim(rtrim(to_char(i.ude_value, 'FM999999999999990.9999999999'), '.')) as rate,
trim(to_char(i.suma_round, '99999999999999990.9999')) as suma,
pidproces,
sysdate
from (select *
from (select row_number() over(partition by acc, to_dt, ude_id, ude_value order by ude_value desc) rn,
round(t.suma, 4) as suma_round,
t.*
from (select sum(to_number(case
when substr(result, 1, 1) = '.' then
'0'
else
''
end ||
SUBSTR(result,
1,
INSTR(result, '.')) ||
SUBSTR(result,
INSTR(result, '.') + 1,
10)))
over(partition by acc, to_dt, ude_id, ude_value order by to_dt) as suma,
t.*
from fcbov.ictb_icalc_stmt_ee_cu t, stg_sof_ictb_icalc_brn_cr BRANCH
where ude_id like 'CR%'
AND ACC = T.ACC
AND PROD = t.PROD
AND TO_DT = t.TO_DT
AND BRANCH.sof_ACC = T.ACC
AND T.PROD = BRANCH.sof_PROD
AND T.TO_DT = BRANCH.sof_TO_DT
AND t.brn = decode( BRANCH.NO_OF_BRNS , 1,  t.brn,--- NU SI A SCHIMBTAT SUCURSALA

              (SELECT distinct branch_code
FROM STG_sof_brndif
WHERE (1=1)
and sof_AC_NO = ACC
AND sof_prod = T.PROD
AND VALUE_DT = TO_DT + 1)))
t)
where rn = 1) i
inner join fcbov.cstm_product t on i.prod = t.product_code
where (1=1)
and to_dt between pstart_date and pend_date;
wcnt := SQL%ROWCOUNT;
  commit;
*/ --CPRD-12063 12.03.2025


  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,wproces.pr_bank_date
  ,'Inserting into sof_int_all_cr'
  ,puser
  ,'eoy'
  ,'');
  
  EXECUTE IMMEDIATE 'TRUNCATE TABLE sof_int_all_cr';  --CPRD-12063 12.03.2025
  INSERT INTO sof_int_all_cr(BRN, ACC, PRODUCT_DESCRIPTION, RATE, SUMA, PID, CREATION_DATE)
  select i.brn,
       i.acc,
       t.product_description,
       trim(rtrim(to_char(i.ude_value, 'FM999999999999990.9999999999'), '.')) as rate,
       trim(to_char(i.suma_result, '99999999999999990.9999')) as suma,
       pidproces,
       sysdate
  from (select round(sum(to_number(case
                                     when substr(result, 1, 1) = '.' then
                                      '0'
                                     else
                                      ''
                                   end ||
                                   SUBSTR(result, 1, INSTR(result, '.')) ||
                                   SUBSTR(result, INSTR(result, '.') + 1, 10))),
                     4) as suma_result,
               acc,
               brn,
               prod,
               ude_value
          from (select row_number() over(partition by acc, value_date order by ude_value desc, to_dt) rn,--22.05.2025 CPRD-12063 --added to_dt
                       t.*
                  from fcbov.ictb_icalc_stmt_ee_cu t
                 where UDE_ID like 'CR%'
                   and t.brn = decode((select count(DISTINCT BRN)
                                        from fcbov.ictb_icalc_stmt_ee_cu
                                       where acc = t.acc
                                         AND PROD = T.PROD
                                         AND TO_DT = T.TO_DT
                                       group by acc, PROD, TO_DT),
                                      1,
                                      T.brn,
                                      (SELECT DISTINCT AC_BRANCH
                                         FROM fcbov.ACVW_ALL_aC_ENTRIES
                                        WHERE AC_NO = ACC
                                          AND MODULE = 'IC'
                                          AND EVENT = 'ILIQ'
                                          AND SUBSTR(TRN_rEF_NO, 4, 4) = T.PROD
                                          AND VALUE_DT = TO_DT + 1)) ---stmt_brn_code_prec
                )
         where rn = 1
           and to_dt between pstart_date and pend_date --STATEMENT PERIOD  
         group by acc, brn, prod, ude_value) i
 inner join fcbov.cstm_product t on i.prod = t.product_code
 order by i.ude_value desc;
  wcnt := SQL%ROWCOUNT;
  commit;

  
  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,wproces.pr_bank_date
  ,'Finished inserting into sof_int_all_cr lines ' || wcnt
  ,puser
  ,'eoy'
  ,'');




  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,wproces.pr_bank_date
  ,'Inserting into sof_int_all_dr'
  ,puser
  ,'eoy'
  ,'');

  EXECUTE IMMEDIATE 'truncate table sof_int_all_dr';
  insert into sof_int_all_dr(BRN, ACC, PRODUCT_DESCRIPTION, RATE, Suma, PID, CREATION_DATE)
  select i.brn,
  i.acc,
  t.product_description,
  trim(rtrim(to_char(i.ude_value, 'FM999999999999990.9999999999'), '.')) as rate,
  trim(to_char(i.suma_result,'99999999999999990.9999')) as suma,
  pidproces,
  sysdate
  from (
    select round(sum(to_number(case when substr(result,1,1)='.' then '0' else '' end
    || SUBSTR(result,1,INSTR(result,'.'))|| SUBSTR(result,INSTR(result,'.')+1, 10))),4) as suma_result
    , acc, brn, prod, ude_value
    from (
      select row_number() over (partition by acc, value_date order by ude_value desc) rn,t.*
      from   fcbov.ictb_icalc_stmt_ee_cu t
      where UDE_ID like 'DR%'
      and t.brn = decode ((select count(DISTINCT BRN)
      from   fcbov.ictb_icalc_stmt_ee_cu
              where acc =t.acc AND PROD = T.PROD AND TO_DT=T.TO_DT
              group by acc,PROD,TO_DT)
              ,1,T.brn, (SELECT DISTINCT AC_BRANCH
                                         FROM fcbov.ACVW_ALL_aC_ENTRIES
                                        WHERE AC_NO = ACC
                                          AND MODULE = 'IC'
                                          AND EVENT = 'ILIQ'
                                          AND SUBSTR(TRN_rEF_NO, 4, 4) = T.PROD
                                          AND VALUE_DT = TO_DT + 1) )  ---stmt_brn_code_prec
    )where rn=1
    and to_dt between pstart_date and pend_date --STATEMENT PERIOD
    group by acc,brn,prod ,ude_value
  )i
  inner join   fcbov.cstm_product t on i.prod=t.product_code
  where (1=1)
  order by i.ude_value desc;
  wcnt := SQL%ROWCOUNT;
  commit;


  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,wproces.pr_bank_date
  ,'Finished inserting into sof_int_all_dr lines ' || wcnt
  ,puser
  ,'eoy'
  ,'');



  wmesaj:='All tables were successfully populated!';


  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,wproces.pr_bank_date
  ,wmesaj
  ,puser
  ,'eoy'
  ,'');



  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,wproces.pr_bank_date
  ,'Finished function sof_ictb_icalc_int'
  ,puser
  ,'eoy'
  ,'');


  wmesaj:='OK';
  return wmesaj;


exception
  when exceptie then
  rollback;


   message_log
  (pidproces
  ,2  --error
  ,'sof_ictb_icalc_int'
  ,wproces.pr_bank_date
  ,wmesaj
  ,'admin'
  ,'eoy'
  ,null);

  return wmesaj;
when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);


  message_log
  (pidproces
  ,2  --error
  ,'sof_ictb_icalc_int'
  ,wproces.pr_bank_date
  ,wmesaj
  ,'admin'
  ,'eoy'
  ,null);


 return wmesaj;

end sof_ictb_icalc_int;


end fee_statements_pkg_eoy;

/
