--------------------------------------------------------
--  DDL for Package Body FEE_STATEMENTS_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."FEE_STATEMENTS_PKG" is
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
*/
function accounts_set(pidproces in out number)

RETURN varchar2 is

wmesaj varchar2(4000);
exceptie exception;

wproces bv_processes%rowtype;
wcnt number;
sqlstmt varchar2(4000);

prun_type varchar2(50);
pstart_date date;--1 ian
pend_date date; --31 dec pentru batch sau data introdusa pentru adhoc

wsystemparams bovsecurity.bv_system_parameters%rowtype;
wbranch varchar2(10);

wbranch_code varchar2(3);
wstmt_no number;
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
am adaugat si T2, T3, T4 la stg_fee_interest_prod

modificat 02.10.2019
pentru CUAT-1176 am modificat amount_tag=ILIQ cu -> and t.amount_tag in ('ILIQ','IACQUIRED')
+am modificat clasa java tot pt defectul acesta.

modificat 11.11.2019
pentru CUAT-1176 ->  am creat un tabel nou: bv_fees_mgr_accrued  in care pun dobanda acumulata inainte de migrare
-afisez in extras de fiecare data, va fi <> 0 doar la un singur extras. (primul/al 2-lea/ ....)
+ am adaugat @fcrptprd la tabelele din fcbov

modificat 14.11.2019
pentru CUAT-2545 -> suma din bv_all_ac_entries de pe fcy_amount (era lcy_amount)

modificat 21.11.2019
pentru CUAT-1822 -> numele xml-urilor

modificat 27.11.2019
pentru CUAT-2645 si CUAT-1176 -> + conditia and trn_desc like '%INTEREST%' (pentru total_interest_paid/earn)

modificat 07.02.2020
am creat copie la tabelul bv_fees_mgr_accrued
(bv_fees_mgr_accrued_20200207 -> tot tabelul inainte de modificare; duplic_acc_fees_mgr_20200207 -> contine doar conturile dublate)
am sters conturile duplicate (am lasat primul rand inserat pt un cont)
am modificat join-urile cu tabelul de bv_fees_mgr_accrued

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
am modificat insertul pe tabela stg_fees_transactions - l-am impartit in mai multi pasi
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



if wproces.pr_cont_adhoc is null then
   prun_type:='batch';
else
     prun_type:='adhoc';
end if;


--pun pstart_date si pend_date in functie de prun_type
if prun_type='adhoc' then
   --pstart_date:=to_date('01/01/'||to_char(wproces.pr_bank_date,'yyyy'),'dd/mm/yyyy'); --1 ian din data introdusa
   begin
   select data into pstart_date from ( select date_to+1 as data
   from bv_fees_statements
   where account_number=wproces.pr_cont_adhoc
   order by date_to desc) where rownum=1;
   --iau date_to+1 pentru contul selectat din bv_fees_statements, daca exista
   exception
   when no_data_found then
   --daca nu exista, compar ac_open_date cu bv_system_parameters si iau data mai mare
     begin
     select case when ac_open_date> wsystemparams.fcc_start_date then ac_open_date-1
            else wsystemparams.fcc_start_date end into pstart_date
     from fcbov.sttm_cust_account@fcrptprd
     where (1=case when wbranch is null then 1
                   when wbranch is not null and BRANCH_CODE=wbranch then 1
                   else 0 end) and CUST_AC_NO=wproces.pr_cont_adhoc;
     exception
     when no_data_found then
     wmesaj:='Account number does not exist in table fcbov.sttm_cust_account@fcrptprd: '||wproces.pr_cont_adhoc||'!';
     raise exceptie;
     end;
   end;

   pend_date:=wproces.pr_bank_date; --pend_date

  if pend_date < pstart_date then --???trebuie si la batch?
    wmesaj:='Statement process already runned for '||to_char(pend_date,'dd/mm/yyyy');
    raise exceptie;
  end if;
else --prun_type='batch'
 if wproces.pr_reason='EOY' then
   pstart_date:=wproces.pr_eoy_start_dt;--to_date('01/01/'||to_char(to_number(to_char(wproces.pr_bank_date,'yyyy'))-1),'dd/mm/yyyy'); --1 ian anterior data introdusa
   pend_date:=wproces.pr_eoy_end_dt;
     --pstart_date:=to_date('01/01/'||to_char(to_number(to_char(wproces.pr_bank_date,'yyyy'))-1),'dd/mm/yyyy'); --1 ian anterior data introdusa
     --pend_date:=to_date('31/12/'||to_char(to_number(to_char(wproces.pr_bank_date,'yyyy'))-1),'dd/mm/yyyy'); --31 dec anterior data introdusa
  else --pentru EOD
     pend_date:=wproces.pr_bank_date;
  end if;
end if;


------------se va schimba valorile trimise catre message_log
message_log
(pidproces
,1  --info
,'fee_statements'
,wproces.pr_bank_date
,'Start with parameters pidproces='||to_char(pidproces) ||' and pdate='||to_char(wproces.pr_bank_date,'dd/mm/yyyy') ||' and pbranch='||wproces.pr_branch ||' and prun_type='||wproces.pr_run_type||' and pcont='||wproces.pr_cont_adhoc ||' and pmotiv='||wproces.pr_reason
,wproces.pr_created_by
,wproces.pr_run_type
,wproces.pr_cont_adhoc);


--pun date in tabelul bv_fees_mgr_accrued, doar la eod, ce s-a adaugat in plus fata de ce avem in tabel
--(la prima rulare se va pune tot, la urmatoarele rulari, se vor pune conturile deschise in zilele respective)
if prun_type='batch' then

  /*
  insert into bv_fees_mgr_accrued ( --modificat 07.02.2020
      cust_ac_no,
      branch_code,
      MGR_ACCRUED_DR_INTRT,
      MGR_ACCRUED_CR_INTRT,
      MGR_IN_STMT_FLAG,
      created_by,
      date_created
  )
    with a as (select cust_ac_no/*,branch_code*//* from fcbov.sttm_cust_account@fcrptprd
         minus select cust_ac_no/*,branch_code*//* from bv_fees_mgr_accrued)
    select t.cust_ac_no,
          t.branch_code,
          ACY_ACCRUED_DR_IC,
          ACY_ACCRUED_CR_IC ,
          'N',
          nvl(wproces.pr_created_by,'admin'),
          sysdate
    from fcbov.sttm_cust_account@fcrptprd t
    inner join a on (a.cust_ac_no=t.cust_ac_no /*and a.branch_code=t.branch_code*//*)
 ;
 commit;*/



--sterg stg_bv_fees_account_set FCRC-1705 D.
sqlstmt:='truncate table stg_bv_fees_account_set';
execute immediate sqlstmt;

--insert stg_bv_fees_account_set FCRC-1705 D.
insert into stg_bv_fees_account_set(
cust_ac_no
,past_closed_account
,closed_statement_date
,date_created
,process_id
)
(
select
cust_ac_no
,past_closed_account
,closed_statement_date
,sysdate
,pidproces
from bv_fees_account_set a
);

commit;

--sterg bv_fees_account_set
sqlstmt:='truncate table bv_fees_account_set';
execute immediate sqlstmt;

end if; --CPRD-9697 26.02.2024 Doru


if prun_type='adhoc' then --CPRD-9697 26.02.2024 Doru

delete from bovasig.bv_fees_account_set where cust_ac_no=wproces.pr_cont_adhoc
                                         and (1=case when wbranch is null then 1
                                                    when wbranch is not null and branch_code=wbranch then 1
                                               else 0 end);
end if;

merge into bv_fees_account_set a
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
  from fcbov.sttm_cust_account@fcrptprd ac
  --inner join bv_fees_account_classes f on (f.account_class=ac.account_class and status=1) --sa iau doar conturile care au account_class din lista incarcata!
  inner join fcbov.STTM_CUSTOMER@fcrptprd t on(t.CUSTOMER_NO=ac.cust_no and t.customer_type='I') --modificat 22.12.2021 - CPRD-4954 ---t.customer_category='PERSONAL')--sa ia conturile care au categoria='PERSONAL' --CGST-1348
  inner join fcbov.sttm_account_class@fcrptprd cl on (ac.account_class=cl.account_class)
  --2.2.21--left join fcbov.CYTM_CCY_COUNTRY_MAP_MASTER@fcrptprd c on (c.country_code=ac.country_code and ac.ccy=c.currency_code and c.maintenance_country='MT')
  left join fcbov.sttm_country@fcrptprd cc on cc.country_code=ac.country_code--Modificat 3 2 2021
  left join fcbov.STTM_CUST_ACCOUNT_CUSTOM@fcrptprd cu on cu.cust_ac_no=ac.cust_ac_no and cu.branch_code=ac.branch_code
  left join stg_bv_fees_account_set bv on bv.cust_ac_no=ac.cust_ac_no   --FCRC-1705 D.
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
ACCSET_CLOSED_STMT_FLAG='N',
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
closed_statement_date=baza.closed_statement_date --FCRC-1705 D.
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
'N', --ACCSET_CLOSED_STMT_FLAG,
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
,nvl(pstart_date,case when  baza.ac_open_date>wsystemparams.fcc_start_date then baza.ac_open_date
else wsystemparams.fcc_start_date end) --start_stmt_date
,'N' --flagul eoy
,baza.past_closed_account --FCRC-1705 D.
,baza.closed_statement_date --FCRC-1705 D.
);
commit;
---------------

if prun_type='batch' then
    merge into bv_fees_account_set a
    using(
    select max(date_to) max_date_to,account_number from bv_fees_statements group by account_number
    )baza
    on (baza.account_number=a.cust_ac_no)
    when matched then update
    set
    start_stmt_date= case when wproces.pr_reason = 'EOY' then pstart_date
    else baza.max_date_to+1 end ;
    commit;

  merge into bv_fees_account_set a --populare trnno_from_last_stmt
  using (select ac_no, count(*) nrtrn/*, ac_branch*/--@@@Modificare1.3
         from (--@@@Modificare1.3
              select ac_no, trn_dt/*, ac_branch*/--@@@Modificare1.3
              from (select cust_ac_no, /*branch_code ,*/start_stmt_date from bv_fees_account_set) acc,--@@@Modificare1.3
                   (select ac_no,
                           /*branch_code ac_branch,*/ TRN_DT--@@@Modificare1.3
                    from bv_all_ac_entries a --FCBOV.ACVW_ALL_AC_ENTRIES@fcrptprd a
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

  merge into bv_fees_account_set a --populare future_trn_flag
  using (select ac_no, count(*) nrtrn/*, ac_branch*/--@@@Modificare2.3
         from (select ac_no, trn_dt/*, ac_branch*/--@@@Modificare2.3
               from (select cust_ac_no/*, branch_code*/ from bv_fees_account_set) acc,--@@@Modificare2.3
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
    if wproces.pr_reason='EOY' then
      /*merge into bv_fees_account_set a  --populare flag EOY
      using ( select account_class from fcbov.sttm_account_class@fcrptprd where nvl(acc_stmt_cycle,'N')<>'A'-- nvl(acc_stmt_cycle,'N')='A'
      )baza
      on (a.account_class=baza.account_class)
      when matched then update
      set accset_eoy_stmt_flag='Y'
      where (1=1)
      and a.current_status_flag='Y'
      and (1=case when wbranch is null then 1
                  when wbranch is not null and a.branch_code=wbranch then 1
                  else 0 end);
      commit;*/

      --NEW 2192021
      update bv_fees_account_set a set accset_eoy_stmt_flag='Y'
      where (1=1)
      and a.current_status_flag='Y'
      and (1=case when wbranch is null then 1
                  when wbranch is not null and a.branch_code=wbranch then 1
                  else 0 end);
      commit;

      --NEW 2192021
      merge into bv_fees_account_set a
      using(
      SELECT *  FROM fcbov.sttm_cust_account b WHERE b.AC_OPEN_DATE > pend_date
      ) baza
      on(a.cust_ac_no=baza.cust_ac_no)
      when matched then update
      set accset_eoy_stmt_flag='N';
      commit;

      --NEW 10252021
      --@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
      update bv_fees_account_set a
      set a.accset_eoy_stmt_flag='N'
      where (1=1)
      and a.record_stat='C';
      commit;
      --@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@

    else
      update bv_fees_account_set a --populare flagul accset_closed_stmt_flag
      set a.accset_closed_stmt_flag='Y'
         ,a.past_closed_account='Y' --FCRC-1705 D.
         ,a.closed_statement_date=wproces.pr_bank_date --FCRC-1705 D.
      where (1=1)
      and a.record_stat='C'
      --and nvl(a.trnno_from_last_stmt,0) <> 0 --CPRD-5677 D.
      and nvl(a.future_trn_flag,'N') <> 'Y'
      and a.current_status_flag='Y'
      and nvl(a.past_closed_account,'N') <>'Y' --FCRC-1705 D.
      and (1=case when wbranch is null then 1
                  when wbranch is not null and a.branch_code=wbranch then 1
                  else 0 end);
      commit;
    end if;
end if;
-----------------------------------------------------
if prun_type='batch' then --setez flagul final cu Y --wproces.pr_cont_adhoc is null
  update bv_fees_account_set a
  set a.accset_final_flag='Y'
  where (1=1)
  and (nvl(a.accset_closed_stmt_flag,'N')='Y'  --la data inchiderii contului
  or nvl(a.accset_eoy_stmt_flag,'N')='Y' ) --la EOY
  and a.current_status_flag='Y'
  and (1=case when wbranch is null then 1
              when wbranch is not null and a.branch_code=wbranch then 1
              else 0 end);
  commit;
end if;
if prun_type='adhoc' then--setez fagul de adhoc cu Y --wproces.pr_cont_adhoc is not null
   update bv_fees_account_set t
   set t.adhoc_flag='Y'
   where t.cust_ac_no=wproces.pr_cont_adhoc
   and (1=case when wbranch is null then 1
               when wbranch is not null and t.branch_code=wbranch then 1
               else 0 end);
   commit;
end if;


-------------------------------------------------------------------------------------------

if prun_type='batch' then
   execute immediate 'truncate table stg_fees_transactions';
else
   delete  from stg_fees_transactions where ac_no=wproces.pr_cont_adhoc
   and (1=case when wbranch is null then 1
               when wbranch is not null and branch_code=wbranch then 1
               else 0 end);
   commit;
end if;
----------------------------------------------------------------------------------------------------------------------------
--am comentat insertul si l-am impartit in mai multi pasi -- 04.01.2023
/*
INSERT INTO stg_fees_transactions(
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
select
pidproces
,a.ac_no
,a.branch_code --ac_branch
,a.trn_code
,s.TRN_DESC
,h.unit_fee
,b.product_code
,b.product_description
,a.module
,t.fee_heading
,wproces.pr_created_by
,sysdate
,case when a.ac_ccy='EUR' then a.LCY_AMOUNT else a.fcy_amount end --amount
,a.drcr_ind
from bv_all_ac_entries a --FCBOV.ACVW_ALL_AC_ENTRIES a --@@@Q1
inner join bv_fees_account_set f on (f.cust_ac_no=a.ac_no) --sa treaca toate tranzactiile pt conturile din bv_fee_account_set
left join fcbov.sttm_trn_code_feelog_cu@fcrptprd h on h.trn_code=a.trn_code --sa iau unit_fee din aceasta tabela sttm_trn_code_feelog_cu
Left join FCBOV.DETB_RTL_TELLER@fcrptprd d ON (a.TRN_REF_NO=d.TRN_REF_NO)
--Left join fcbov.cstm_product_event_acct_entry ap on (ap.transaction_code=a.trn_code)
left join fcbov.CSTB_CONTRACT@fcrptprd c on c.contract_ref_no= a.TRN_REF_NO
Left join fcbov.cstm_product@fcrptprd b on b.product_code = nvl(c.product_code,d.product_code)
Left join FCBOV.STTM_TRN_CODE@fcrptprd s ON (s.TRN_CODE=a.TRN_CODE)
inner join fcbov.STTMS_TRN_CODE_CHG_DETAIL@fcrptprd t on t.trn_code=a.trn_code --Left
where (1=1)
--and dont_showin_stmt='N'
--and ACVW_ALL_AC_ENTRIES.IC_BAL_INCLUSION='Y'
and (a.trn_dt >=f.start_stmt_date)--pstart_date) -- f.accset_last_stmt_date) --iau toate tranzactiile de la start date
and (a.trn_dt <= pend_date) --pana la end date
and (1= case when (prun_type='batch' and f.accset_final_flag='Y') then 1 --pentru batch
             when (prun_type='adhoc' and f.adhoc_flag='Y' and a.ac_no=wproces.pr_cont_adhoc) then 1 --pentru adhoc
             else 0 end)
and f.current_status_flag='Y'
and (1=case when wbranch is null then 1
            when wbranch is not null and f.branch_code=wbranch then 1
            else 0 end)
--and ACVW_ALL_AC_ENTRIES.TRN_CODE<>'RVL'
);
commit;
*/

EXECUTE IMMEDIATE 'ALTER SESSION DISABLE PARALLEL DML';
EXECUTE IMMEDIATE 'truncate table stg_fees_trn_ini';

--sterg index de pe stg temporar
FOR idx IN (select * from user_indexes
  where table_owner='BOVASIG' and table_name='STG_FEES_TRN_INI')
LOOP
  BEGIN
    EXECUTE IMMEDIATE 'DROP INDEX ' || idx.index_name;
  EXCEPTION
     WHEN OTHERS THEN
         null;
  END;
END LOOP;

--populare tabel stg
insert into stg_fees_trn_ini(ac_no,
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
inner join bv_fees_account_set f on (f.cust_ac_no=a.ac_no)
inner join fcbov.STTMS_TRN_CODE_CHG_DETAIL@fcrptprd t on t.trn_code=a.trn_code
where (1=1)
and (a.trn_dt >= f.start_stmt_date)
and (a.trn_dt <= pend_date) --pana la end date
and a.dont_showin_stmt = 'N' --adaugat 04.01.2023 pentru CPRD-6954
and (1= case when (prun_type='batch' and f.accset_final_flag='Y') then 1 --pentru batch
             when (prun_type='adhoc' and f.adhoc_flag='Y' and a.ac_no=wproces.pr_cont_adhoc) then 1 --pentru adhoc
             else 0 end)
and f.current_status_flag='Y'
and (1=case when wbranch is null then 1
            when wbranch is not null and f.branch_code=wbranch then 1
            else 0 end);
commit;


--creez index pe stg
DBMS_UTILITY.EXEC_DDL_STATEMENT('create index stg_fees_trn_ini_IDX1 on stg_fees_trn_ini (AC_NO, BRANCH_CODE, TRN_CODE)');
DBMS_UTILITY.EXEC_DDL_STATEMENT('create index stg_fees_trn_ini_IDX2 on stg_fees_trn_ini (TRN_REF_NO)');

--update pe unit_fee
merge into stg_fees_trn_ini t
using(select unit_fee,trn_code from fcbov.sttm_trn_code_feelog_cu@fcrptprd) baza
on (baza.trn_code=t.trn_code)
when matched then update
  set t.unit_fee=baza.unit_fee;
commit;

--insertul pe tabela finala stg de tranzactii
INSERT /*+ APPEND NOLOGGING */ INTO stg_fees_transactions(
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
from stg_fees_trn_ini a
Left join FCBOV.DETB_RTL_TELLER@fcrptprd d ON (a.TRN_REF_NO=d.TRN_REF_NO)
left join fcbov.CSTB_CONTRACT@fcrptprd c on c.contract_ref_no= a.TRN_REF_NO
Left join fcbov.cstm_product@fcrptprd b on b.product_code = nvl(c.product_code,d.product_code)
);
commit;


----------------------------------------------------------------------------------------------------------------------------
---update accset_last_stmt_number
merge into bv_fees_account_set t --modificat 07.02.2020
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
if prun_type='batch' then
  sqlstmt:='truncate table STG_FEE_INTEREST_PROD';
  execute immediate sqlstmt;

  insert into stg_fee_interest_prod(prod, process, date_created, ude_id)
  select prod, pidproces, sysdate, ude_id
  from (
    SELECT DISTINCT PROD, ude_id
    FROM  FCBOV.ICTB_UDEVALS@fcrptprd
    where (1=1)
    and ude_id IN ('CR_INT_RATE_T1','CR_INT_RATE_T2','CR_INT_RATE_T3','CR_INT_RATE_T4','DR_INT_RATE')
  );
  commit;

  --initial golesc tabelul temporar
  sqlstmt:='truncate table stg_fee_ictb_acc_pr';
  execute immediate sqlstmt;

  --populez tabelul temporar
  insert into stg_fee_ictb_acc_pr (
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
  from FCBOV.ictb_acc_pr@fcrptprd;
  commit;
end if;




--- dr_interest_rate
merge into bv_fees_account_set a
using(
  select brn,acc,cont.prod, cond_key, ccy, ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance
  ,case when rate_code is null then 0 else 1 end as rate_code_check -- CREQ-828 D.
  from
  (
    SELECT brn, acc, a.prod, a.ccy
    FROM stg_fee_ictb_acc_pr a --FCBOV.ictb_acc_pr@fcrptprd
         , STG_FEE_INTEREST_PROD b
    where a.prod=b.prod
    and b.ude_id='DR_INT_RATE'
  ) cont,
  (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
    , ude_dt, rate_dt, ude_variance
    from
    (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
      , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
      FROM  FCBOV.ICTB_UDEVALS@fcrptprd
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
and (1= case when (prun_type='batch' and accset_final_flag='Y') then 1
             when (prun_type='adhoc' and adhoc_flag='Y' and cust_ac_no=wproces.pr_cont_adhoc)then 1
             else 0 end) --pentru adhoc
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end);
commit;
---------
-- pentru conditii speciale se schimba and a.branch_code||a.cust_ac_no=cond_key

merge into bv_fees_account_set a
using(
  select brn,acc,cont.prod, cond_key, ccy, ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance
  from
  (
    SELECT brn, acc, a.prod, a.ccy , a.brn_acc
    FROM stg_fee_ictb_acc_pr a --FCBOV.ictb_acc_pr@fcrptprd
         , STG_FEE_INTEREST_PROD b
    where a.prod=b.prod
    and b.ude_id='DR_INT_RATE'
  ) cont,
  (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
    , ude_dt, rate_dt, ude_variance
    from
    (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
      , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
      FROM  FCBOV.ICTB_UDEVALS@fcrptprd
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
and (1= case when (prun_type='batch' and accset_final_flag='Y') then 1
             when (prun_type='adhoc' and adhoc_flag='Y' and cust_ac_no=wproces.pr_cont_adhoc)then 1
             else 0 end) --pentru adhoc
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end);
commit;
---------

--populare coloane: CR_INTEREST_RT_t1, t2, t3, t4
-------------------------------------------------------------------------------------------------------------
merge into bv_fees_account_set a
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
        FROM stg_fee_ictb_acc_pr a --FCBOV.ictb_acc_pr@fcrptprd
             , STG_FEE_INTEREST_PROD b
        where a.prod=b.prod
        and b.ude_id in ('CR_INT_RATE_T1','CR_INT_RATE_T2','CR_INT_RATE_T3','CR_INT_RATE_T4') --='CR_INT_RATE_T1'
      ) cont,
      (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
        , ude_dt, rate_dt, ude_variance
        from
        (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
          , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
          FROM  FCBOV.ICTB_UDEVALS@fcrptprd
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
and (1= case when (prun_type='batch' and accset_final_flag='Y') then 1
             when (prun_type='adhoc' and adhoc_flag='Y' and cust_ac_no=wproces.pr_cont_adhoc)then 1
             else 0 end) --pentru adhoc
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end);
commit;


-- pentru conditii speciale se schimba and a.branch_code||a.cust_ac_no=cond_key
merge into bv_fees_account_set a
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
        FROM stg_fee_ictb_acc_pr a --FCBOV.ictb_acc_pr@fcrptprd
             , STG_FEE_INTEREST_PROD b
        where a.prod=b.prod
        and b.ude_id in ('CR_INT_RATE_T1','CR_INT_RATE_T2','CR_INT_RATE_T3','CR_INT_RATE_T4') --='CR_INT_RATE_T1'
      ) cont,
      (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
        , ude_dt, rate_dt, ude_variance
        from
        (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
          , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
          FROM  FCBOV.ICTB_UDEVALS@fcrptprd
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
and (1= case when (prun_type='batch' and accset_final_flag='Y') then 1
             when (prun_type='adhoc' and adhoc_flag='Y' and cust_ac_no=wproces.pr_cont_adhoc)then 1
             else 0 end) --pentru adhoc
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end);
commit;
-------------------------------------------------------------------------------------------------------------

-------------------------------------------------------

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
(
select
bv_fee_statements_sq.nextval--fees_id
, pidproces --fees_process
, s.cust_ac_no
, s.branch_code
, 1 --status
--, 'Fees_'||s.cust_ac_no||'_'||to_char(nvl(s.accset_last_stmt_number,0) + 1)||'.xml' --fees_file_name
, 'SOFF_'||prun_type||'_'||s.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml' --file name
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
from bv_fees_account_set s
left join fcbov.cstm_product@fcrptprd a on (dr_product=a.product_code)
left join fcbov.cstm_product@fcrptprd b on (cr_product=b.product_code)
where  current_status_flag='Y'
and (1= case when (prun_type='batch' and accset_final_flag='Y') then 1
             when (prun_type='adhoc' and adhoc_flag='Y' and cust_ac_no=wproces.pr_cont_adhoc)then 1
             else 0 end)
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end)
);
commit;

/* CPRD-9352 Doru - comentat pentru ca nu mai este folosit
--setez pe coloanele mgr_accrued_dr_intrt si mgr_accrued_cr_intrt valorile din tabelul nou, daca nu s-au afisat inca in extras si = suma de pe tranzactii
EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML';
merge into bv_fees_statements s
using (select /*+ PARALLEL(8) *//* m.cust_ac_no,
              m.branch_code,
              m.mgr_accrued_dr_intrt,
              m.mgr_accrued_cr_intrt,
              m.mgr_in_stmt_flag,
              m.stmt_number,
              m.stmt_date
       from bv_fees_mgr_accrued m
              inner join (select sum(nvl(fcy_amount, lcy_amount)) suma, trn.ac_no/*, trn.branch_code*/--@@@Modificare3.3
                          /*from bv_all_ac_entries trn
                                 inner join bv_fees_statements f
                                   on (trn.ac_no = f.account_number /*and trn.branch_code = f.branch_code*//*)--@@@Modificare3
                          where trn.amount_tag = 'IACQUIRED'
                            and trn.trn_dt between f.date_from and f.date_to
                            and f.fees_process = pidproces
                            and trn.ac_no=trn.related_account--adaugat 23.04.2021 pt CPRD-3190
                          group by trn.ac_no/*, trn.branch_code*//*) t--@@@Modificare3.1
                on (m.cust_ac_no = t.ac_no /*and m.branch_code = t.branch_code*//*)--@@@Modificare3.2
       where nvl(MGR_IN_STMT_FLAG, 'N') = 'N' --nu s-a afisat inca in extras
         and m.MGR_ACCRUED_DR_INTRT + m.MGR_ACCRUED_CR_INTRT = t.suma) baza
on (s.account_number = baza.cust_ac_no /*and s.branch_code = baza.branch_code*//*)--@@@Modificare3.4
when matched then update
set s.MGR_ACCRUED_DR_INTRT = baza.MGR_ACCRUED_DR_INTRT
  , s.MGR_ACCRUED_CR_INTRT = baza.MGR_ACCRUED_CR_INTRT
  , s.mgr_in_stmt_flag     = 'Y'
where fees_process = pidproces;
commit;
EXECUTE IMMEDIATE 'ALTER SESSION DISABLE PARALLEL DML';

 
if wproces.pr_reason='EOY' then --adaugat 23.04.2021 -> pt CPRD-3190 ->la eoy sa iau dobanda acumultata chiar daca s-a pus pe vreun extras
  EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML';
  merge into bv_fees_statements s
  using (select /*+ PARALLEL(8) *//* m.cust_ac_no,
                m.branch_code,
                m.mgr_accrued_dr_intrt,
                m.mgr_accrued_cr_intrt,
                m.mgr_in_stmt_flag,
                m.stmt_number,
                m.stmt_date
         from bv_fees_mgr_accrued m
                inner join (select sum(nvl(fcy_amount, lcy_amount)) suma, trn.ac_no
                            from bv_all_ac_entries trn
                                   inner join bv_fees_statements f
                                     on (trn.ac_no = f.account_number)
                            where trn.amount_tag = 'IACQUIRED'
                              and trn.trn_dt between f.date_from and f.date_to
                              and f.fees_process = pidproces
                              and trn.ac_no=trn.related_account
                            group by trn.ac_no) t
                  on (m.cust_ac_no = t.ac_no)
         where --nvl(MGR_IN_STMT_FLAG, 'N') = 'N' --nu s-a afisat inca in extras --comentat pt eoy
            m.MGR_ACCRUED_DR_INTRT + m.MGR_ACCRUED_CR_INTRT = t.suma) baza
  on (s.account_number = baza.cust_ac_no)
  when matched then update
  set s.MGR_ACCRUED_DR_INTRT = baza.MGR_ACCRUED_DR_INTRT
    , s.MGR_ACCRUED_CR_INTRT = baza.MGR_ACCRUED_CR_INTRT
    , s.mgr_in_stmt_flag     = 'Y'
  where fees_process = pidproces
  and exists (select 1 from bv_fees_statements w
        where w.account_number=s.account_number
        and w.mgr_in_stmt_flag='Y'
        and w.fees_process <> pidproces
        and (w.date_from between s.date_from and s.date_to or  w.date_to between s.date_from and s.date_to)) ;
  --exista extras vechi care a avut dobanda asta pe extras
  commit;
  EXECUTE IMMEDIATE 'ALTER SESSION DISABLE PARALLEL DML';
end if;*/

/*
merge into bv_fees_mgr_accrued m
using(
select * from bv_fees_statements
where fees_process=pidproces
and mgr_in_stmt_flag = 'Y' --s-a afisat in extras
)baza
on (m.cust_ac_no=baza.account_number /*and m.branch_code=baza.branch_code*//*) --modificat 07.02.2020
when matched then update
  set m.stmt_number=baza.FEES_STMT_NUMBER
  , m.stmt_date = baza.STMT_DATE
  , m.MGR_IN_STMT_FLAG = 'Y'
  , m.updated_by = wproces.pr_created_by
  , m.date_updated = sysdate;
commit;
*/

-----------
--populare total_fees_paid
/*update bv_fees_statements s
set total_fees_paid=nvl(
    nvl((select sum(amount) from stg_fees_transactions t
    where s.account_number=t.ac_no and fee_heading is not null and drcr_ind='D'),0)--total_dr
    -nvl((select sum(amount) from stg_fees_transactions t
    where s.account_number=t.ac_no and fee_heading is not null and drcr_ind='C'),0)--total_cr
    ,0) ---nvl(total_dr - total_cr)
where fees_process=pidproces;*/
merge into BV_FEES_STATEMENTS s --modificat 07.02.2020
using (
 select total_dr - total_cr as total_fees_paid, ac_no/*, branch_code*/
 from (
        select sum(case when DRCR_IND = 'D' then AMOUNT else 0 end) total_dr
             , sum(case when DRCR_IND = 'C' then AMOUNT else 0 end) total_cr
             , ac_no
             /*, branch_code*/
        from stg_fees_transactions t
        where t.fee_heading is not null
        group by AC_NO/*, branch_code*/)
) baza
on ( baza.ac_no=s.account_number /*and baza.branch_code=s.branch_code*/)
when matched then update
set s.TOTAL_FEES_PAID=nvl(baza.total_fees_paid,0)
where s.FEES_PROCESS = pidproces;
commit;

  --populare coloana total_interest_paid
  merge /*+ PARALLEL */ into bv_fees_statements b
  using (select sum(t.fcy_amount)as suma1, --lcy_amount
                a.account_number, a.fees_id
         from bv_fees_statements a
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
  merge /*+ PARALLEL */ into bv_fees_statements b
  using (select sum(t.fcy_amount)as suma2, --lcy_amount
                a.account_number, a.fees_id
         from bv_fees_statements a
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

update bv_fees_statements t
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

update bv_fees_statements t
set int_paid_not_applicable_flag='N'
where t.fees_process=pidproces
and int_paid_not_applicable_flag='Y'
and nvl(dr_interest_rt,0)<>0;-- is not null;
commit;


update bv_fees_statements t --CREQ-828 D.
set int_earn_not_applicable_flag='N'
where t.fees_process=pidproces
and int_earn_not_applicable_flag='Y'
and cr_rate_code_flag='Y';
commit;

update bv_fees_statements t --CREQ-828 D.
set int_paid_not_applicable_flag='N'
where t.fees_process=pidproces
and int_paid_not_applicable_flag='Y'
and dr_rate_code_flag='Y';
commit;



/*
--sterg STG_FEE_INTERESTS
if prun_type='batch' then
  sqlstmt:='truncate table STG_FEE_INTERESTS';
  execute immediate sqlstmt;
else --pentru adhoc
  delete from STG_FEE_INTERESTS where account_number=wproces.pr_cont_adhoc;
  commit;
end if;

insert into STG_FEE_INTERESTS
(
branch_code,
account_number,
prod,
value_date,
from_interest_dt,
to_interest_dt,
from_stmt_dt,
to_stmt_dt,
result,
daily_interest,
no_interest_days,
total_stmt_interest,
process_id,
date_created,
created_by,
ude_id,
ude_value
)
select t.brn
, t.acc
, t.prod
, t.value_date
, t.from_dt
, t.to_dt
, t.date_from
, t.date_to
, t.result
, t.dobanda_pe_o_zi
, t.nr_zile
, dobanda_pe_o_zi * nr_zile as dobanda
, pidproces
, sysdate
, 'admin'
, ude_id
, ude_value
from (
select result/(to_dt-from_dt+1) as dobanda_pe_o_zi
,case when date_from >=from_dt and date_to<=to_dt then date_to - date_from +1
when date_from < from_dt and date_to > to_dt then  to_dt - from_dt +1
when date_from<= from_dt and date_to between from_dt and to_dt then date_to - from_dt +1
when date_from between from_dt and to_dt and date_to>to_dt then to_dt - date_from +1
else 0
end as nr_zile
,a.*,b.*
from (select * from (
select BRN, ACC, PROD, VALUE_DATE, FRM_NO, EXPR_LINE, UDE_ID, FROM_DT, TO_DT, result, ude_value
,row_number() over (partition by BRN, ACC, PROD, VALUE_DATE, FRM_NO, EXPR_LINE, FROM_DT, TO_DT order by ude_value desc) rn
from fcbov.ictb_icalc_stmt_ee_cu
where UDE_ID like 'DR%'
UNION ALL
select BRN, ACC, PROD, VALUE_DATE, FRM_NO, EXPR_LINE, UDE_ID, FROM_DT, TO_DT, result, ude_value
,row_number() over (partition by BRN, ACC, PROD, VALUE_DATE, FRM_NO, EXPR_LINE, FROM_DT, TO_DT order by ude_value desc) rn
from fcbov.ictb_icalc_stmt_ee_cu
where UDE_ID like 'CR%'
) t
where rn=1) a
inner join bv_fees_statements b on (acc=account_number and brn=branch_code)
where 1=1
and fees_process=pidproces
)t;
commit;

merge into bv_fees_statements s
using (
select sum(total_stmt_interest) suma,account_number,branch_code
from stg_fee_interests
where ude_id like 'DR%'
group by account_number,branch_code
)baza
on (s.account_number=baza.account_number and s.branch_code=baza.branch_code)
when matched then update
set s.total_interest_paid=nvl(baza.suma,0)
, s.int_paid_not_applicable_flag='N'
where  s.fees_process=pidproces;
commit;

merge into bv_fees_statements s
using (
select sum(total_stmt_interest) suma,account_number,branch_code
from stg_fee_interests
where ude_id like 'CR%'
group by account_number,branch_code
)baza
on (s.account_number=baza.account_number and s.branch_code=baza.branch_code)
when matched then update
set s.total_interest_earned=nvl(baza.suma,0)
, s.int_earn_not_applicable_flag='N'
where  s.fees_process=pidproces;
commit;
*/
----------------
--populare total_interest_paid
/*update bv_fees_statements s
set total_interest_paid=nvl((select sum(result) from fcbov.ictb_icalc_stmt_ee_cu i
where i.acc=s.account_number
and i.brn=s.branch_code
and i.ude_id in ('DR_INT_RATE','DR_INT_RT_ADD_XS')
and s.date_from <=i.value_date --from_dt --conditii adaugate 06.06.2019
and s.date_to >= i.value_date --to_dt
),0)
where fees_process=pidproces;*/

-----am scos asta
/*
merge into bv_fees_statements s
using (
  select sum(result) suma,acc ,brn
  from fcbov.ictb_icalc_stmt_ee_cu i
  inner join bv_fees_statements t on (i.acc=t.account_number and i.brn=t.branch_code)
  where  i.ude_id like 'DR%' --in ('DR_INT_RATE','DR_INT_RT_ADD_XS')
  and i.to_dt between t.date_from and t.date_to --value_date
  --and t.date_from <=i.value_date
  --and t.date_to >= i.value_date
  and t.fees_process=pidproces
  group by acc,brn
)baza
on (s.account_number=baza.acc and s.branch_code=baza.brn)
when matched then update
set total_interest_paid=nvl(baza.suma,0)
where  s.fees_process=pidproces;
commit;
*/
--populare total_interest_earned
/*update bv_fees_statements s
set total_interest_earned=nvl((select sum(i.result) from fcbov.ictb_icalc_stmt_ee_cu i
where i.acc=s.account_number
and i.brn=s.branch_code
and i.ude_id in ('CR_INT_RATE_T1')
and s.date_from <=i.value_date --from_dt --conditii adaugate 06.06.2019
and s.date_to >= i.value_date --to_dt
),0)
where fees_process=pidproces;*/
-----am scos asta
/*
merge into bv_fees_statements s
using (
  select sum(result) suma,acc ,brn
  from fcbov.ictb_icalc_stmt_ee_cu i
  inner join bv_fees_statements t on (i.acc=t.account_number and i.brn=t.branch_code)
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
--pentru adhoc se face update pe tabela fcbov.sttm_cust_account --adaugat pe 06.06.2019
if prun_type='adhoc' then
  begin
    select branch_code,fees_stmt_number into wbranch_code,wstmt_no
    from bv_fees_statements
    where account_number=wproces.pr_cont_adhoc  and fees_process=pidproces; --modificat cu fees_process
  exception
    when no_data_found then
    wmesaj:='Was not found branch code from account '||wproces.pr_cont_adhoc||'!';
    raise exceptie;
  end;

  fcbov.Global.PR_INIT(wbranch_code, 'SYSTEM');

  update fcbov.STTM_CUST_ACCOUNT
  set last_statement_no=wstmt_no,
  last_generation_date=wproces.pr_bank_date
  where cust_ac_no=wproces.pr_cont_adhoc;
  commit;

end if;

update bv_processes a set a.pr_status=3
where a.pr_id=pidproces and a.pr_bank_date=wproces.pr_bank_date;

commit;


message_log
(pidproces
,1  --info
,'fee_statements'
,wproces.pr_bank_date
,'End'
,wproces.pr_created_by
,prun_type
,wproces.pr_cont_adhoc);

------------------------------------------------------------------------------------------





return 'OK';

exception
 when exceptie then
 rollback;
 message_log
 (pidproces
 ,2  --error
 ,'fee_statements'
 ,nvl(wproces.pr_bank_date,sysdate)
 ,wmesaj
 ,wproces.pr_created_by
 ,prun_type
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
 ,'fee_statements'
  ,nvl(wproces.pr_bank_date,sysdate) --,wproces.pr_bank_date
 ,wmesaj
 ,wproces.pr_created_by
 ,prun_type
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

end fee_statements_pkg;

/
