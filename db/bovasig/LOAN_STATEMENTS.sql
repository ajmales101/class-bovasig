--------------------------------------------------------
--  DDL for Package Body LOAN_STATEMENTS
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."LOAN_STATEMENTS" is


function loan_accounts_set(pidproces in out number
                          , pdate in out date
                          , puser in varchar2
                          , pbranch in varchar2
                          , prun_type in varchar2
                          , pcont varchar2
                          , pmotiv varchar2)
RETURN varchar2 is

wmesaj varchar2(4000);
exceptie exception;
wdataprec date;

wmonth number(2);
--wday number(2);
--wday_in_week number;
--wday_in_week_char varchar2(25);
weom varchar2(1);
weomd date; --added for CREQ-1019 at 12.03.2025
wdeftrnno number;
p_stmt_large_no_trn number;

wproces bv_processes%rowtype;
wsttmdate bv_sttm_dates%rowtype; --fcbov.sttm_dates%rowtype;
wsystemparams bovsecurity.bv_system_parameters%rowtype;

wcnt number;

sqlstmt varchar2(4000);

--wdata date;
wnr_zile number;
ii number;
--wmaxvalori number;
type wvector is VARRAY(4000) of date;
wvaloridate wvector:= wvector();

wprev_working_day date;
wfinal_flag varchar2(1);

wac_no varchar2(35);
w_raspuns_int_rate varchar2(255); --adaugat 27.05.2021 pentru FCRC-619 si CPRD-3754

begin

/*
modificat 05.08.2019
am inlocuit 31 MAR AND 30 SEPT cu 30 JUNE AND 31 DEC pentru statement_frequency

modificat 10.10.2019
am modificat joinul pe tabelul FCBOV.CLTB_ACCOUNT_EVENTS_DIARY pentru ca multiplica tranzactii pe stg_cltb_event_entries

modificat 11.10.2019
-am gasit cateva greseli, pentru adhoc mai mult.

modificat 15.10.2019
when lnst_stmt_reason='Account Closed' then 'N' --era gresit Closed Account

modificat 11.11.2019
pentru CUAT-2479 -> daca postcode nu se gaseste in fcbov.CLTB_ACCOUNT_ADDR_CUSTOM atunci lasam null in extras.

modificat 13.11.2019
pentru CUAT-2477 -> am comentat and sttl_acc is not null din popularea tabelei bv_cltb_event_entries
si am adaugat and ev.event_code<>'ACCR' -----adaugat pe 13.11.2019 --CUAT-2477

modificat 14.11.1019
popularea tabelei stg_loan_transactions

modificat 15.11.2019
pentru CUAT-2561 -> am pus nvl(c.execution_date,ev.value_date) cand setez flagurile FTR_TRN_FLAG si PAST_TRN_FLAG
-- sa nu afiseze pe extras tranzactii care au execution_date null si value_date in trecut/viitor

modificat 18.11.2019
pentru CUAT-2561 -> am adaugat coloana reversal_flag, am populat-o si am scos tranzactiile cu Y pe col asta sa nu se afiseze pe extras

modificat 19.11.2019
pentru CUAT-2529 -> iau in calcul si tranzactiile cu amount_tag like '%RNOG' cand calculez soldurile

mdificat 20.11.2019
pentru CUAT-1822 -> numele xml-urilor

modificat 21.11.2019
pentru CUAT-2606 -> join-ul cu tabela fcbov.sttm_country
pentru CUAT-2602 -> am modificat coloana PRODUCT_CATEGORY -> am scos '_' si am inlocuit cu ' '
am scos merge-ul initial din bv_loan_account_set pentru adhoc, este facut de la ultimul eod
am modificat update-ul pe current_status_flag in merge

modificat 02.12.2019
pentru CUAT-2674 -> sa faca extras cu scheduled, chiar daca nu are tranzactii

modificat 03.12.2019
pentru CUAT-2616, CUAT-2739 -> nu se pune bine execution_date pe extras.
Initial pun cel mai mic execution_date pe fiecare linie din cltb_event_entries (Interest, Principal, Penality),
 dupa iau cel mai mare din aceste minimuri pe fiecare tranzactie(event_seq_no, event_code, acc, bran) si il pun pe stg_lon_transactions pentru tag-ul TransactionDate

modificat 05.12.2019
pentru CUAT-2740 -> nu este execution_date din ecran in tabela diary, si am gasit in tabela cltbs_liq
-am adaugat tabela cltbs_liq

modificat 09.12.2019
-pentru CUAT-2582 -> am scos round-ul de pe coloana interest_rate

modificat 10.12.2019
pentru CUAT-2788 si CUAT-2835 -> sa nu imi puna unele tranzactii pe extras care dubleaza suma de pe tag-ul TransactionAmount
-in plus, am pus un nvl(drtrnrefno,crtrnrefno) -> sa nu mai pun null pe extras daca nu am nimic pe una din ele

modificat 17.12.2019
pentru CUAT-2936 -> am scos tranzactiile din extras care au amount_tag=SUBSIDY_INT_LIQD

modificat 05.02.2020
CPRD-725 -> sa nu se dubleze main_int + sa nu mai puna tranzactii vechi, facute inainte de 01.01.2020

modificat 07.02.2020 (pe TEST)
am creat copii la tabela bv_loan_account_set
(bv_loan_duplic_acc_20200206 -> toata tabela; duplic_acc_from_loan_20200206 -> contine doar conturile dublate)
am modificat pachetul -> sa nu imi dubleze conturile daca se schimba branch-ul
                      -> sa nu imi afiseze tranzactiile de migrare pe extras
                      -> sa inceapa (date_from) cu data migrarii
am modificat clasa java (LoanStatements.java) -> linia 129 + 949 (sa nu mai tin cont de branch)

modificat 19.02.2020 (pe TEST)
pentru CPRD-879 -> am exclus event_code REVC, REVV din extras.
                -> REVD -> la fel ca REVP (se afiseaza doar daca nu s-a facut in aceeasi zi cu tranzactia originala)

modificat 04.03.2020 (pus pe DEV modificarile de mai sus pentru CPRD-725, 879) (11.03.2020 am pus pe TEST modificarile acestea)
+ am comentat conditia cu branch din join-ul cu adresa clientului (liniile 554,555)

modificat 17.03.2020 (pe test)
pentru CPRD-1325 -> event_desc si trn_desc pe de tabela de tranzactii (pentru REVP/REVD)

modificat 18.03.2020 (pe test)
pentru CPRD-1314 -> am inlocuit conditia amount_settled is not null cu amount_settled is not null si event_code<>RNOG/REOP
+am modificat soldul in functie de RNOG si amount_tag

modificat 23.03.2020 (pe test)
pentru CPRD-879 -> sa nu imi afiseze tranzactia daca a fost un REVD sau REVP in aceeasi zi (nici tranzactia cu REV)
pentru CPRD-1314 -> am inversat CR/DR la tranzactia RNOG in calcularea soldurilor

modificat 24.03.2020 (pe test)
pentru CPRD-1314 -> am scos PEN_PRIN_RNOG si MAIN_INT_RNOG din tranzactii (sumele astea sunt pe tranzactiile REOP si au alt amount_tag)

modificat 30.03.2020 (pe test)
pentru CPRD-1314 -> trn_desc (pentru Waiving->LOAN SETTLEMENT, Capitalisation->INTEREST POSTING, Liquidation->LOAN REPAYMENT)
                 -> MainInt or PenPrin are liquidated, capitalised or waived -> pe XML trebuie sa avem tag-ul Interest
                 -> pentru REOP: trn_code = Interest Posting si component_desc = Interest
pentru CPRD-1329 -> la fel, daca am main_int sau pen_prin -> le pun pe tag-ul Interest + o singura valoare cu suma lor (suma o fac in clasa)

modificat 08.04.2020 (pe test)
pentru CPRD-1314 -> am adaugat event-ul REVV (reversal pt RNOG/REOP) (unele amount_tag)
                 -> trn_desc pentru REVV
                 -> am modificat conditiile la popularea tabelului stg_cltb_event_entries
                 -> am adaugat o coloana noua pe ambele tabele de tranzactii si am populat-o
                 -> am modificat conditia pe component_name de la tabelul FCBOV.CLTB_ACCOUNT_EVENTS_DIARY (pentru REVV avem ALL)

modificat 10.04.2020 (pe test)
pentru CPRD-1439 -> am adaugat nvl-ul la popularea interest_rate: nvl(a.field_number_2, t1.resolved_value) as INTEREST_RATE

modificat 24.06.2020 (pe dev)
pentru CPRD-751 -> am pus toate modificarile din functia de regenerare loan de pe prod
pentru CPRD-2006 -> am adaugat sa imi taxeze extrasele adhoc indiferent de stmt_del_method
pentru CREQ-378 -> am adaugat componenta COVID_19 in BV_LOAN_COMPONENTS si am luat-o in extras

modificat 02.07.2020 (pe dev)
pentru CREQ-378 -> am modificat interest_accrued si tranzactiile reversed care sunt pe tranzactii care nu se pun in extras

modificat 16.07.2020 (pe dev)
pentru CPRD-751 -> nu mai fac extras (adhoc sau la eod) pentru commitment

modificat 11.11.2020 (pe dev)
pentru CPRD-2735 -> am modificat selectul de la mergeul in care setez col. trnno_from_last_stmt

modificat 21.01.2021 (pe dev)
pentru CPRD-3002 -> nu trebuie sa generam extras la batch pentru stmt_del_method=N (no printing)

modificat 17.03.2021 (pe dev)
pentru CPRD-3388 -> generez extras la eod pt conturile adhoc cu Print Mode = Print Mail

modificat 07.05.2021
pentru CREQ-541 si mail: BOVAsig Pending CR 1500 Refresh - am adaugat parametrul p_stmt_large_no_trn
Whenever a statement exceeds X transactions then the statement XML is to be generated in a separate folder and not batched together with the other statements.

modificat 27.05.2021
pentru FCRC-619 + CPRD-3754 -> am facut o functie pt update pe interest_rate + product_code=BEX7 si BL02 si am scos modificarea pentru CPRD-1438 (pt un cont luam int_rate din alta parte)

modificat 07.07.2021
pentru CPRD-3888 -> generez extras cu account closed chiar daca nu are tranzactii pe extras, doar daca nu exista extras cu account closed

changed 12.03.2025 (Carmen)
for CREQ-1019 - all the statements that are issued for statement periodicity M, Q, H, Y, 30 JUNE and 31 DEC need to have last day in month on date_to

changed 02.03.2026 -Andreea
for CPRD-14680 and CREQ-1173 -> eliminate entries with PROV_12C for dr_acc_role from transaction list and balances
  
changed 23.06.2026 -Andreea
for NCHR-18351 and CREQ-1173 -> Added TC7 - Covid_19_PROV_12C component on BOVASIG statement regarding NCHR-18351

changed 27.07.2026 - Andreea, Carmen 
for CPRD-15682 -> Enhance performance

*/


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

if wsystemparams.system_type='TEST' then
   if pbranch is null then
     wmesaj:='Process cant have branch set to null on the TEST enviroment!';
     raise exceptie;
   end if;
else if wsystemparams.system_type='PROD' or wsystemparams.system_type='UAT' then
   if pbranch is not null then
       wmesaj:='Pbranch is not null on the PROD or UAT enviroment!';
       raise exceptie;
   end if;
end if;
end if;

--verificari initiale --adaugate 11.10.2019
if prun_type<>'batch' and prun_type<>'adhoc' then
  wmesaj:='Error, prun_type is not batch or adhoc!';
  raise exceptie;
end if;

if prun_type='batch' and pcont is not null then
  wmesaj:='Error, prun_type is batch and pcont is not null!';
  raise exceptie;
end if;

if  prun_type='adhoc' and pcont is null then
  wmesaj:='Error, prun_type is adhoc and pcont is null!';
  raise exceptie;
end if;

/*
begin
  select Max(today) into pdate from fcbov.sttm_dates where branch_code=pbranch;
  if pdate <= wdataprec then
    wmesaj:='Statement process already runned for '||to_char(pdate,'dd/mm/yyyy');
    raise exceptie;
  end if;
exception
  when no_data_found then
    if pdate is null then pdate:=to_date('01/01/2000','dd/mm/yyyy'); end if;
    wmesaj:='Banking date not found in fcbov.sttm_dates!';
    raise exceptie;
end;
*/

begin
  select * into wsttmdate from bv_sttm_dates --fcbov.sttm_dates--@fcrptprd
  where (1= case when wsystemparams.system_type<>'TEST' and branch_code='301' then 1
            when wsystemparams.system_type='TEST' and branch_code=pbranch then 1
            else 0
            end);
  pdate:=wsttmdate.today;
  wprev_working_day:=wsttmdate.prev_working_day;
exception
  when no_data_found then
    wmesaj:='Banking date not found in fcbov.sttm_dates!';
    raise exceptie;
end;


pdate:=pdate-1;

begin
  select bank_date, final_stmt_flag into wdataprec, wfinal_flag
  from bv_loan_account_set
  WHERE ( 1 = case when pbranch is null then 1
            when pbranch is not null and BRANCH_CODE=pbranch then 1
            else 0 end)
  and (1=case when pcont is null then 1
              when (pcont is not null and pcont=account_number) then 1
              else 0 end) --pentru adhoc
  and current_status_flag='Y'
  and rownum=1;

  --pe exception nu trebuie sa mai verific data precedenta!
  if pdate <= wdataprec and (pcont is null or(pcont is not null and wfinal_flag='Y')) then
    wmesaj:='Statement process already runned for '||to_char(pdate,'dd/mm/yyyy');
    raise exceptie;
  end if;
exception
  when no_data_found then
    wdataprec:=wsystemparams.fcc_start_date;
end;
------------------------




message_log
(pidproces
,1  --info
,'loan_accounts_set'
,wprev_working_day --pdate --sa am aceeasi data bancara in procese
,'Start with parameters pidproces='||to_char(pidproces) ||' and pdate='||to_char(wprev_working_day,'dd/mm/yyyy') ||' and pbranch='||pbranch ||' and prun_type='||prun_type||' and pcont='||pcont ||'and pmotiv='||pmotiv
,puser
,prun_type
,pcont);

/*
wdata:=wdataprec;
ii:=1;

while wdata<=pdate loop
wdata:=wdata+1;
wvaloridate.extend;
wvaloridate(ii):=wdata;
ii:=ii+1;
end loop;
*/

execute immediate 'alter session enable parallel dml';


if prun_type='batch' then --adaugat 11.10.2019 --sa nu se mai faca pt adhoc
  wnr_zile:=pdate-wdataprec;
  weom:='0';--added for CREQ-1019 at 12.03.2025
  weomd:=null;--added for CREQ-1019 at 12.03.2025
  for ii in 1..wnr_zile loop
    wvaloridate.extend;
    wvaloridate(ii):=wdataprec+ii;
    if last_day(wvaloridate(ii))=wvaloridate(ii)--added for CREQ-1019 at 12.03.2025
          then
            weom:='1';
            weomd:=wvaloridate(ii);
            wmonth:=to_number(to_char(wvaloridate(ii),'mm'));
      end if;
  end loop;

  --wmaxvalori:=wnr_zile;

  begin
    select to_number(pr_valoare1_ro) into wdeftrnno
    from bv_parametrii a
    where a.pr_nume='DEF_STMT_TRN_LIMIT'
    and pr_id=1;
  exception
    when no_data_found then
    wmesaj:='Transaction limit parameter for statement DEF_STMT_TRN_LIMIT is not defined!';
    raise exceptie;
  end;

    --populare p_stmt_large_no_trn
  begin
    SELECT to_number(PR_VALOARE1_RO,'999999999') as nr into p_stmt_large_no_trn FROM BV_PARAMETRII WHERE PR_NUME='STMT_LARGE_NO_TRN' and pr_id=1;
  exception
    when no_data_found then
    wmesaj:='Error, bv_parametrii, no_data_found p_stmt_large_no_trn';
    raise exceptie;
  end;
end if;

if prun_type='batch' then --pcont is null then
  begin
    select * into wproces from bv_processes a
    where a.pr_bank_date=wprev_working_day--pdate
    and a.pr_type=3; --Loan Statements
    wmesaj:='Account Set process already defined for banking date '|| to_char(wprev_working_day,'dd/mm/yyyy')||'!';
    raise exceptie;
    exception
      when no_data_found then
       wproces.pr_id:=pidproces;
       wproces.pr_type:=3;
       wproces.pr_status:=2; -- in procesare
       wproces.pr_bank_date:=wprev_working_day;--pdate;
       wproces.pr_errors:=0;
       wproces.pr_started:=sysdate;
       wproces.pr_date_created:=sysdate;
       wproces.pr_created_by:=puser;
       wproces.pr_branch:=pbranch;
       wproces.pr_reason:='EOD';
       insert into bv_processes values wproces;
       commit;
 end;
else ---aici nu am mai verificat daca s-a mai rulat adhoc pt data asta bancara + contul pcont
     wproces.pr_id:=pidproces;
     wproces.pr_type:=3; --Adhoc Loan Statements
     wproces.pr_status:=2; -- in procesare
     wproces.pr_bank_date:=wprev_working_day;--pdate;
     wproces.pr_errors:=0;
     wproces.pr_started:=sysdate;
     wproces.pr_date_created:=sysdate;
     wproces.pr_created_by:=puser;
     wproces.pr_cont_adhoc:=pcont; --prun_type||', '||pcont||', '||pmotiv;
     wproces.pr_branch:=pbranch;
     wproces.pr_reason:=prun_type||', '||pcont||', '||pmotiv; --'Adhoc';
     insert into bv_processes values wproces;
     commit;
end if;


if prun_type='batch' then
   --delete from stg_loan_account_set a where a.bank_date <= pdate -7;
   sqlstmt:='drop table bv_loan_account_set_'||to_char(wprev_working_day,'yyyymmdd');
  begin
    execute immediate sqlstmt;
  exception
    when others then
      null;
  end;

  sqlstmt:='create table bv_loan_account_set_'||to_char(wprev_working_day,'yyyymmdd')||' as select * from bv_loan_account_set';
  begin
    execute immediate sqlstmt;
  exception
    when others then
      null;
  end;

--else
    --delete from stg_loan_account_set a where a.account_number=pcont;
end if;
commit;

/*
insert into stg_loan_account_set select * from BV_LOAN_ACCOUNT_SET;
commit;
*/

if prun_type='batch' then --pe batch pun current_status_flag=N la conturile care nu sunt in fcbov/ au statusul <> Activ(nu afecteaza)
  /*update BV_LOAN_ACCOUNT_SET bv
  set
  bv.current_status_flag='N'
  where bv.account_number not in (select ca.account_number from fcbov.CLTB_ACCOUNT_MASTER@fcrptprd ca
                                  where (1=1)
                                  and ca.branch_code=bv.branch_code
                                  and ca.account_status='A'
                                  )
  and (1=case when pbranch is null then 1
              when pbranch is not null and bv.branch_code=pbranch then 1
              else 0 end); --conditie pbranch
*/

  merge into BV_LOAN_ACCOUNT_SET bv --modificat 07.02.2020
  using(
    select account_number /*,branch_code*/ from BV_LOAN_ACCOUNT_SET
    where current_status_flag='Y' --le iau doar pe cele cu Y, sa nu fac update la fiecare rulare
    minus
    select account_number /*, branch_code*/ from fcbov.CLTB_ACCOUNT_MASTER@fcrptprd
    where account_status='A' --cred ca nu trebuie conditia asta, dar nu strica
  )baza
  on (bv.account_number=baza.account_number /*and bv.branch_code=baza.branch_code*/)
  when matched then update
  set
    bv.current_status_flag='N', --fac statusul N
    bv.DATE_UPDATED=sysdate,
    bv.UPDATED_BY=puser
  where (1=1)
  and (1=case when pbranch is null then 1
              when pbranch is not null and bv.branch_code=pbranch then 1
              else 0
          end);
  commit;
end if;

/* --modificat 05.02.2020 --am comentat pentru ca nu mai folosesc
if prun_type='batch' then
  sqlstmt:='truncate table stg_loan_ftr_date';--doar pe batch
  execute immediate sqlstmt;

 insert into stg_loan_ftr_date(branch_code
         , account_number
         , trn_ftr_date
         , created_by
         , date_created
         , process_number)
 (select branch_code
       , account_number
       ,  min(value_date) as ftr_date
       , puser
       , sysdate
       , pidproces
       from fcbov.cltb_event_entries@fcrptprd
       where (1=1)
       and component_name in ('PRINCIPAL')
       and (1=case when pbranch is null then 1
                   when pbranch is not null and branch_code=pbranch then 1
                   else 0
              end)
       group by branch_code, account_number
 );
 commit;
end if;
*/



if prun_type='batch' then --se face doar pe batch, la adhoc este facut de la ultimul eod

  merge into BV_LOAN_ACCOUNT_SET a
  using
  (select
  a.ACCOUNT_NUMBER
  ,a.BRANCH_CODE
  ,a.APPLICATION_NUM
  ,a.CUSTOMER_ID
  ,a.PRODUCT_CODE
  ,replace(prod.PRODUCT_CATEGORY,'_',' ') PRODUCT_CATEGORY --modificat 21.11.2019 pentru CUAT-2602
  ,A.IBAN_AC_NO
  ,a.BOOK_DATE
  ,a.VALUE_DATE
  ,a.MATURITY_DATE
  ,a.AMOUNT_FINANCED
  ,a.DOWNPAYMENT_AMOUNT
  ,a.CURRENCY
  ,a.ORIGINAL_ST_DATE
  ,a.PRIMARY_APPLICANT_ID
  ,a.PRIMARY_APPLICANT_NAME
  ,a.USER_DEFINED_STATUS
  ,a.CALC_REQD
  ,a.BACK_VAL_EFF_DT
  ,a.AUTO_MAN_ROLLOVER
  ,a.SCHEDULE_BASIS
  ,a.UDE_ROLLOVER_BASIS
  ,a.ROLLOVER_TYPE
  ,a.SPECIAL_AMOUNT
  ,a.RATE_CODE_PREF
  ,a.PASSBOOK_FACILITY
  ,a.ATM_FACILITY
  ,a.ALLOW_BACK_PERIOD_ENTRY
  ,a.INT_STMT
  ,a.TRACK_RECEIVABLE_ALIQ
  ,a.TRACK_RECEIVABLE_MLIQ
  ,a.LIQUIDATION_MODE
  ,a.AMEND_PAST_PAID_SCHEDULE
  ,a.CHEQUE_BOOK_FACILITY
  ,a.LIQ_BACK_VALUED_SCHEDULES
  ,a.LIQ_COMP_DATES_FLAG
  ,a.RETRIES_AUTO_LIQ
  ,a.RESIDUAL_AMOUNT
  ,a.ACCOUNT_STATUS
  ,a.AUTH_STAT
  ,a.VERSION_NO
  ,a.LATEST_ESN
  ,a.NEXT_ACCR_DATE
  ,a.HAS_PROBLEMS
  ,a.PROCESS_NO
  ,a.AMOUNT_DISBURSED
  ,a.STOP_ACCRUALS
  ,a.FUNDED_STATUS
  ,a.AMORTIZED
  ,a.RECALC_ACTION_CODE
  ,a.ARVN_APPLIED
  ,a.ALT_ACC_NO
  ,a.PARTIAL_LIQUIDATION
  ,a.ALIQ_REVERSED_PMT
  ,a.NO_OF_INSTALLMENTS
  ,a.FREQUENCY
  ,a.FREQUENCY_UNIT
  ,a.FIRST_INS_DATE
  ,a.LINKED_REFERENCE
  ,a.LINKAGE_TYPE
  ,prod.PRODUCT_DESC
  ,decode(j.field_no,'7',a.field_char_7,'8',a.field_char_8,'9',a.field_char_9,'10',a.field_char_10,
  '11',a.field_char_11,'12',a.field_char_12,'6',a.field_char_6,'5',a.field_char_5) statement_frequency
  ,decode(stdel.field_no,'7',a.field_char_7,'8',a.field_char_8,'9',a.field_char_9,'10',a.field_char_10,
  '11',a.field_char_11,'12',a.field_char_12,'6',a.field_char_6,'5',a.field_char_5) stmt_del_method
  --,nvl(ftr.trn_ftr_date,wdataprec) as trn_ftr_date --modificat 05.02.2020 --am comentat ca nu mai folosesc
  ,a.cr_prod_ac
  ,a.dr_prod_ac
  --,acc.settle_acc --charge_account (Settlement Account Number)
  ,--case when acc.settle_acc in (select cust_ac_no from fcbov.sttm_cust_account where a.customer_id = cust_no) then acc.settle_acc
      --  else t5.cust_ac_no end  as settle_acc--charge_account
  --comp.dr_prod_ac as settle_acc--charge_account --comentat 16.04.2019
  nvl(stt.cust_Ac_no,a.dr_prod_ac) as settle_acc--charge_account  --iau contul curent care =comp.dr_prod_ac sau null, daca comp.dr_prod_ac nu este cont curent
  ,a.user_ref_no
  --,nvl(a.field_number_2, t1.resolved_value) as INTEREST_RATE --round(t1.resolved_value,4) --scos round-ul pe 09.12.2019 --modificat 10.04.2020 pentru CPRD-1439
  ,t1.resolved_value as INTEREST_RATE --modiifcat 27.05.2021 pentru FCRC-619 --am scos ce pusesem pe CPRD-1439 pt ca am facut functii separat pt interest_rate
  ,round(t2.resolved_value,4) as ODPR_PNL_RATE
  ,round(t3.resolved_value,4) as ODIN_PNL_RATE
  ,acc_des.acc_desc  --pentru account designation
  ,cust.customer_name1 as ac_desc --ac desc
  ,nvl(cltb.address1,stt.address1) as address1
  ,nvl(cltb.address2,stt.address2) as address2
  ,nvl(cltb.address3,stt.address3) as address3
  ,nvl(cltb.address4,stt.address4) as address4
  ,cltb.pincode  as postal_code  -- modificat 11.11.2019 CUAT-2479 --nvl(cltb.pincode,stt.pincode) as postal_code
  ,cc.description --country desc
  ,br.branch_name
  ,delmet.del_method_update_value
  from fcbov.CLTB_ACCOUNT_APPS_MASTER@fcrptprd a
  left join fcbov.cltm_product@fcrptprd prod on a.product_code=prod.product_code
  left join fcbov.CLTM_PRODUCT_UDF@fcrptprd j on (a.product_code=j.product_code and j.field_name='STATEMENT_FREQUENCY')
  left join fcbov.CLTM_PRODUCT_UDF@fcrptprd stdel on (a.product_code=stdel.product_code and stdel.field_name='STATEMENT_DELIVERY_METHOD')
  --left join stg_loan_ftr_date ftr on (a.account_number=ftr.account_number and a.branch_code=ftr.branch_code) --modificat 05.02.2020 --am comentat pt ca nu mai folosesc
  left join (select account_number,ude_id,branch_code,effective_date,resolved_value from
    (select account_number,ude_id,branch_code,effective_date,resolved_value,
    row_number() over( partition by account_number,branch_code order by effective_date desc) rn
    from fcbov.cltb_account_ude_values@fcrptprd
    where effective_date<=pdate and ude_id='INTEREST_RATE' ) where rn=1) t1
    on( a.account_number=t1.account_number  and a.branch_code=t1.branch_code)
  left join (select account_number,ude_id,branch_code,effective_date,resolved_value from
    (select account_number,ude_id,branch_code,effective_date,resolved_value,
    row_number() over( partition by account_number,branch_code order by effective_date desc) rn
    from fcbov.cltb_account_ude_values@fcrptprd
    where effective_date<=pdate and ude_id='ODPR_PNL_RATE') where rn=1) t2
    on( a.account_number=t2.account_number  and a.branch_code=t2.branch_code)
  left join (select account_number,ude_id,branch_code,effective_date,resolved_value from
    (select account_number,ude_id,branch_code,effective_date,resolved_value,
    row_number() over( partition by account_number,branch_code order by effective_date desc) rn
    from fcbov.cltb_account_ude_values@fcrptprd
    where effective_date<=pdate and ude_id='ODIN_PNL_RATE') where rn=1) t3
    on( a.account_number=t3.account_number  and a.branch_code=t3.branch_code)
  --left join fcbov.CLTB_ACCOUNT_DSBR_DETAIL acc on (a.account_number=acc.account_number and a.branch_code=acc.branch_code)
  /*left join (select settle_acc, account_number, branch_code
    from ( select settle_acc,account_number,branch_code, row_number() over(partition by account_number,branch_code order by settle_acc ) rn
    from fcbov.CLTB_ACCOUNT_DSBR_DETAIL)
    where rn=1 )acc
    on ( a.account_number=acc.account_number  and a.branch_code=acc.branch_code)
  left join (select cust_ac_no,cust_no, ccy from
    (select cust_ac_no,cust_no, ccy,row_number() over(partition by cust_no, ccy order by cust_ac_no ) rn from fcbov.sttm_cust_account b
    where b.cust_ac_no not in (select  acc from fcbov.ICTMS_ACC t where maturity_date is not null and t.acc= b.cust_ac_no )
    ) where rn=1)t5
    on (a.customer_id = t5.cust_no and a.currency=t5.ccy)*/
  left join fcbov.CLTBS_ACC_DEQ_EE_CU@fcrptprd acc_des on (a.account_number=acc_des.account_number and a.branch_code=acc_des.branch_code )
  left join fcbov.STVW_CUSTOMER_QUERY@fcrptprd cust on cust.customer_no=a.customer_id
  /*left join fcbov.sttm_cust_account stt on (stt.cust_ac_no=settle_acc and stt.branch_code=a.BRANCH_CODE)
  left join fcbov.sttm_country cc on cc.country_code=stt.country_code
  left join fcbov.CLTB_ACCOUNT_ADDR_CUSTOM cltb on cltb.cust_ac_no=settle_acc and cltb.branch_code=a.BRANCH_CODE*/
  left join fcbov.STTM_BRANCH@fcrptprd br on br.branch_code=a.branch_code

  --comentat 16.04.2019 (nu se leaga bine pe cheia primara, tabelul sttm_cust_account
  /*left join fcbov.sttm_cust_account stt on (stt.cust_no=a.customer_id)*/
  left join fcbov.CLTBS_ACCOUNT_COMPONENTS@fcrptprd comp
       on (comp.component_name='MAIN_INT'
       --and comp.dr_prod_ac=stt.cust_ac_no --comentat 16.04.2019
       and comp.branch_code=a.branch_code --stt.branch_code
       and comp.account_number=a.account_number)
  left join fcbov.sttm_cust_account@fcrptprd stt on (--stt.cust_no=a.customer_id and
    stt.cust_Ac_no=comp.dr_prod_ac --iau conturile curente
    /*and stt.branch_code=comp.branch_code*/) --comentat 04.03.2020
  left join fcbov.CLTB_ACCOUNT_ADDR_CUSTOM@fcrptprd cltb on (cltb.cust_ac_no=a.account_number /*and cltb.branch_code=a.BRANCH_CODE*/) --comentat 04.03.2020
  left join fcbov.sttm_country@fcrptprd cc on cc.country_code=nvl(cltb.country_code,stt.country_code) --modificat 21.11.2019 pentru CUAT-2606
  left join (select * from stg_loan_del_method delmet where delmet.status='A') delmet on (a.account_number=delmet.account_number) --adaugat 01.11.2022 pentru CPRD-6456 Data Amendment to mark stmt_del_method from N to P for liquidated loan
  where (1=1)
  and (1=case when pbranch is null then 1
                when pbranch is not null and a.branch_code=pbranch then 1
                else 0 end) --conditie pentru branch
  ) baza
  on (baza.account_number=a.account_number /*and baza.branch_code=a.branch_code*/) --modificat 07.02.2020
  when matched then update
  set
  a.branch_code=baza.branch_code --modificat 07.02.2020 -- am adaugat
  ,a.APPLICATION_NUM=baza.APPLICATION_NUM
  ,a.CUSTOMER_ID=baza.CUSTOMER_ID
  ,a.PRODUCT_CODE=baza.PRODUCT_CODE
  ,a.PRODUCT_CATEGORY=baza.PRODUCT_CATEGORY
  ,a.iban_ac_no=baza.iban_ac_no
  ,a.BOOK_DATE=baza.BOOK_DATE
  ,a.VALUE_DATE=baza.VALUE_DATE
  ,a.MATURITY_DATE=baza.MATURITY_DATE
  ,a.AMOUNT_FINANCED=baza.AMOUNT_FINANCED
  ,a.accrued_interest=0
  ,a.DOWNPAYMENT_AMOUNT=baza.DOWNPAYMENT_AMOUNT
  ,a.CURRENCY=baza.CURRENCY
  ,a.ORIGINAL_ST_DATE=baza.ORIGINAL_ST_DATE
  ,a.PRIMARY_APPLICANT_ID=baza.PRIMARY_APPLICANT_ID
  ,a.PRIMARY_APPLICANT_NAME=baza.PRIMARY_APPLICANT_NAME
  ,a.USER_DEFINED_STATUS=baza.USER_DEFINED_STATUS
  ,a.CALC_REQD=baza.CALC_REQD
  ,a.BACK_VAL_EFF_DT=baza.BACK_VAL_EFF_DT
  ,a.AUTO_MAN_ROLLOVER=baza.AUTO_MAN_ROLLOVER
  ,a.SCHEDULE_BASIS=baza.SCHEDULE_BASIS
  ,a.UDE_ROLLOVER_BASIS=baza.UDE_ROLLOVER_BASIS
  ,a.ROLLOVER_TYPE=baza.ROLLOVER_TYPE
  ,a.SPECIAL_AMOUNT=baza.SPECIAL_AMOUNT
  ,a.RATE_CODE_PREF=baza.RATE_CODE_PREF
  ,a.PASSBOOK_FACILITY=baza.PASSBOOK_FACILITY
  ,a.ATM_FACILITY=baza.ATM_FACILITY
  ,a.ALLOW_BACK_PERIOD_ENTRY=baza.ALLOW_BACK_PERIOD_ENTRY
  ,a.INT_STMT=baza.INT_STMT
  ,a.TRACK_RECEIVABLE_ALIQ=baza.TRACK_RECEIVABLE_ALIQ
  ,a.TRACK_RECEIVABLE_MLIQ=baza.TRACK_RECEIVABLE_MLIQ
  ,a.LIQUIDATION_MODE=baza.LIQUIDATION_MODE
  ,a.AMEND_PAST_PAID_SCHEDULE=baza.AMEND_PAST_PAID_SCHEDULE
  ,a.CHEQUE_BOOK_FACILITY=baza.CHEQUE_BOOK_FACILITY
  ,a.LIQ_BACK_VALUED_SCHEDULES=baza.LIQ_BACK_VALUED_SCHEDULES
  ,a.LIQ_COMP_DATES_FLAG=baza.LIQ_COMP_DATES_FLAG
  ,a.RETRIES_AUTO_LIQ=baza.RETRIES_AUTO_LIQ
  ,a.RESIDUAL_AMOUNT=baza.RESIDUAL_AMOUNT
  ,a.ACCOUNT_STATUS=baza.ACCOUNT_STATUS
  ,a.AUTH_STAT=baza.AUTH_STAT
  ,a.VERSION_NO=baza.VERSION_NO
  ,a.LATEST_ESN=baza.LATEST_ESN
  ,a.NEXT_ACCR_DATE=baza.NEXT_ACCR_DATE
  ,a.HAS_PROBLEMS=baza.HAS_PROBLEMS
  ,a.PROCESS_NO=baza.PROCESS_NO
  ,a.AMOUNT_DISBURSED=baza.AMOUNT_DISBURSED
  ,a.STOP_ACCRUALS=baza.STOP_ACCRUALS
  ,a.FUNDED_STATUS=baza.FUNDED_STATUS
  ,a.AMORTIZED=baza.AMORTIZED
  ,a.RECALC_ACTION_CODE=baza.RECALC_ACTION_CODE
  ,a.ARVN_APPLIED=baza.ARVN_APPLIED
  ,a.ALT_ACC_NO=baza.ALT_ACC_NO
  ,a.PARTIAL_LIQUIDATION=baza.PARTIAL_LIQUIDATION
  ,a.ALIQ_REVERSED_PMT=baza.ALIQ_REVERSED_PMT
  ,a.NO_OF_INSTALLMENTS=baza.NO_OF_INSTALLMENTS
  ,a.FREQUENCY=baza.FREQUENCY
  ,a.FREQUENCY_UNIT=baza.FREQUENCY_UNIT
  ,a.FIRST_INS_DATE=baza.FIRST_INS_DATE
  ,a.LINKED_REFERENCE=baza.LINKED_REFERENCE
  ,a.LINKAGE_TYPE=baza.LINKAGE_TYPE
  ,a.PRODUCT_DESCRIPTION=baza.PRODUCT_DESC
  ,a.LAST_STMT_DATE = case when a.last_stmt_date<wsystemparams.fcc_start_date then wsystemparams.fcc_start_date - 1
                           else a.last_stmt_date end --modificat 05.02.2020 --daca s-a completat gresit last_stmt_date, atunci pun data migrarii
  --,a.LAST_STMT_NUMBER=baza.LAST_STMT_NUMBER
  --,a.ACCOUNT_STMT_FLAG='N' --change for CREQ-1019 at 12.03.2025
  ,a.ACCOUNT_STMT_FLAG=case when (weom='1' and baza.account_status='A' and baza.statement_frequency is not null
                            and (1=case when (substr(baza.statement_frequency,1,1) ='Q' and  wmonth in (3, 6, 9, 12)) then 1
                                    when (substr(baza.statement_frequency,1,1) ='M') then 1
                                    when (substr(baza.statement_frequency,1,1) ='H' and  wmonth in ( 6, 12)) then 1
                                    when (substr(baza.statement_frequency,1,1) ='Y' and  wmonth =12) then 1
                                    when (substr(baza.statement_frequency,1,18) ='30 JUNE AND 31 DEC' and  wmonth in(6,12)) then 1
                                    else 0
                                 end)
                           )then 'Y'
                           else  'N'
                          end
  ,a.TRNNO_STMT_FLAG='N'
  ,a.CLOSED_STMT_FLAG='N'
  ,a.FINAL_STMT_FLAG='N'
  --a.BANK_DATE=pdate  --change for CREQ-1019 at 12.03.2025
  ,a.STMT_DATE_TO= case when (weom='1' and baza.account_status='A' and baza.statement_frequency is not null
                            and (1=case when (substr(baza.statement_frequency,1,1) ='Q' and  wmonth in (3, 6, 9, 12)) then 1
                                    when (substr(baza.statement_frequency,1,1) ='M') then 1
                                    when (substr(baza.statement_frequency,1,1) ='H' and  wmonth in ( 6, 12)) then 1
                                    when (substr(baza.statement_frequency,1,1) ='Y' and  wmonth =12) then 1
                                    when (substr(baza.statement_frequency,1,18) ='30 JUNE AND 31 DEC' and  wmonth in(6,12)) then 1
                                    else 0
                                 end)
                           )then weomd
                           else  pdate
                          end
  ,a.TRNNO_FROM_LAST_STMT=0--baza.TRNNO_FROM_LAST_STMT
  --,a.FACILITY_LIMIT=baza.FACILITY_LIMIT
  --,a.STMT_DEL_METHOD= baza.STMT_DEL_METHOD
  --11.10.2022 CPRD-6456 Data Amendment to mark stmt_del_method from N to P for liquidated loan 40025363274
  --,a.STMT_DEL_METHOD= case when delmet.ACCOUNT_NUMBER is not null and a.STMT_DEL_METHOD='N' then delmet.del_method_update_value else baza.STMT_DEL_METHOD end
  ,a.STMT_DEL_METHOD= case when baza.del_method_update_value is not null and baza.STMT_DEL_METHOD='N' then baza.del_method_update_value else baza.STMT_DEL_METHOD end
  ,a.STATEMENT_FREQUENCY=baza.STATEMENT_FREQUENCY
  --,a.INITIAL_BALANCE=baza.INITIAL_BALANCE
  --,a.TOTAL_CR=baza.TOTAL_CR
  --,a.TOTAL_DR=baza.TOTAL_DR
  --,a.CURRENT_BALANCE=baza.CURRENT_BALANCE
  ,a.CURRENT_STATUS_FLAG='Y'
  ,a.ADHOC_FLAG='N'
  ,a.TOTAL_FTR_DR=0
  ,a.TOTAL_FTR_CR=0
  ,a.FUTURE_TRN_FLAG='N'
  ,a.ADHOC_PRINT_FLAG='N'
  ,a.REASON_ADHOC=pmotiv
  --,a.DATE_CREATED=baza.DATE_CREATED
  --,a.CREATED_BY=baza.CREATED_BY
  ,a.DATE_UPDATED=sysdate
  ,a.UPDATED_BY=puser
  ,a.charge_account=baza.settle_acc
  ,a.account_designation=baza.acc_desc --user_ref_no
  ,a.INTEREST_RATE=baza.INTEREST_RATE
  ,a.ODPR_PNL_RATE=baza.ODPR_PNL_RATE
  ,a.ODIN_PNL_RATE=baza.ODIN_PNL_RATE
  ,ac_desc=baza.ac_desc
  ,address1=baza.address1
  ,address2=baza.address2
  ,address3=baza.address3
  ,address4=baza.address4
  ,postal_code=baza.postal_code
  ,COUNTRY_DESC=baza.description --country desc
  ,BRANCH_NAME=baza.branch_name
  ,a.bank_date=pdate --change for CREQ-1019 at 12.03.2025
   when not matched then
  insert (
  ACCOUNT_NUMBER
  ,BRANCH_CODE
  ,APPLICATION_NUM
  ,CUSTOMER_ID
  ,PRODUCT_CODE
  ,PRODUCT_CATEGORY
  ,iban_ac_no
  ,BOOK_DATE
  ,VALUE_DATE
  ,MATURITY_DATE
  ,AMOUNT_FINANCED
  ,DOWNPAYMENT_AMOUNT
  ,CURRENCY
  ,ORIGINAL_ST_DATE
  ,PRIMARY_APPLICANT_ID
  ,PRIMARY_APPLICANT_NAME
  ,USER_DEFINED_STATUS
  ,CALC_REQD
  ,BACK_VAL_EFF_DT
  ,AUTO_MAN_ROLLOVER
  ,SCHEDULE_BASIS
  ,UDE_ROLLOVER_BASIS
  ,ROLLOVER_TYPE
  ,SPECIAL_AMOUNT
  ,RATE_CODE_PREF
  ,PASSBOOK_FACILITY
  ,ATM_FACILITY
  ,ALLOW_BACK_PERIOD_ENTRY
  ,INT_STMT
  ,TRACK_RECEIVABLE_ALIQ
  ,TRACK_RECEIVABLE_MLIQ
  ,LIQUIDATION_MODE
  ,AMEND_PAST_PAID_SCHEDULE
  ,CHEQUE_BOOK_FACILITY
  ,LIQ_BACK_VALUED_SCHEDULES
  ,LIQ_COMP_DATES_FLAG
  ,RETRIES_AUTO_LIQ
  ,RESIDUAL_AMOUNT
  ,ACCOUNT_STATUS
  ,AUTH_STAT
  ,VERSION_NO
  ,LATEST_ESN
  ,NEXT_ACCR_DATE
  ,HAS_PROBLEMS
  ,PROCESS_NO
  ,AMOUNT_DISBURSED
  ,STOP_ACCRUALS
  ,FUNDED_STATUS
  ,AMORTIZED
  ,RECALC_ACTION_CODE
  ,ARVN_APPLIED
  ,ALT_ACC_NO
  ,PARTIAL_LIQUIDATION
  ,ALIQ_REVERSED_PMT
  ,NO_OF_INSTALLMENTS
  ,FREQUENCY
  ,FREQUENCY_UNIT
  ,FIRST_INS_DATE
  ,LINKED_REFERENCE
  ,LINKAGE_TYPE
  ,PRODUCT_DESCRIPTION
  ,LAST_STMT_DATE
  ,LAST_STMT_NUMBER
  ,ACCOUNT_STMT_FLAG
  ,TRNNO_STMT_FLAG
  ,CLOSED_STMT_FLAG
  ,FINAL_STMT_FLAG
  ,STMT_DATE_TO -- BANK_DATE --change for CREQ-1019 at 12.03.2025
  ,TRNNO_FROM_LAST_STMT
  ,FACILITY_LIMIT
  ,STMT_DEL_METHOD
  ,statement_frequency
  ,INITIAL_BALANCE
  ,TOTAL_CR
  ,TOTAL_DR
  ,CURRENT_BALANCE
  ,CURRENT_STATUS_FLAG
  ,ADHOC_FLAG
  ,TOTAL_FTR_DR
  ,TOTAL_FTR_CR
  ,FUTURE_TRN_FLAG
  ,ADHOC_PRINT_FLAG
  ,REASON_ADHOC
  ,DATE_CREATED
  ,CREATED_BY
  ,DATE_UPDATED
  ,UPDATED_BY
  ,a.charge_account
  ,a.account_designation
  ,a.INTEREST_RATE
  ,a.ODPR_PNL_RATE
  ,a.ODIN_PNL_RATE
  ,ac_desc
  ,address1
  ,address2
  ,address3
  ,address4
  ,postal_code
  ,COUNTRY_DESC
  ,BRANCH_NAME
  ,bank_date --change for CREQ-1019 at 12.03.2025
  )
  values
  (baza.ACCOUNT_NUMBER
  ,baza.BRANCH_CODE
  ,baza.APPLICATION_NUM
  ,baza.CUSTOMER_ID
  ,baza.PRODUCT_CODE
  ,baza.PRODUCT_CATEGORY
  ,baza.iban_ac_no
  ,baza.BOOK_DATE
  ,baza.VALUE_DATE
  ,baza.MATURITY_DATE
  ,baza.AMOUNT_FINANCED
  ,baza.DOWNPAYMENT_AMOUNT
  ,baza.CURRENCY
  ,baza.ORIGINAL_ST_DATE
  ,baza.PRIMARY_APPLICANT_ID
  ,baza.PRIMARY_APPLICANT_NAME
  ,baza.USER_DEFINED_STATUS
  ,baza.CALC_REQD
  ,baza.BACK_VAL_EFF_DT
  ,baza.AUTO_MAN_ROLLOVER
  ,baza.SCHEDULE_BASIS
  ,baza.UDE_ROLLOVER_BASIS
  ,baza.ROLLOVER_TYPE
  ,baza.SPECIAL_AMOUNT
  ,baza.RATE_CODE_PREF
  ,baza.PASSBOOK_FACILITY
  ,baza.ATM_FACILITY
  ,baza.ALLOW_BACK_PERIOD_ENTRY
  ,baza.INT_STMT
  ,baza.TRACK_RECEIVABLE_ALIQ
  ,baza.TRACK_RECEIVABLE_MLIQ
  ,baza.LIQUIDATION_MODE
  ,baza.AMEND_PAST_PAID_SCHEDULE
  ,baza.CHEQUE_BOOK_FACILITY
  ,baza.LIQ_BACK_VALUED_SCHEDULES
  ,baza.LIQ_COMP_DATES_FLAG
  ,baza.RETRIES_AUTO_LIQ
  ,baza.RESIDUAL_AMOUNT
  ,baza.ACCOUNT_STATUS
  ,baza.AUTH_STAT
  ,baza.VERSION_NO
  ,baza.LATEST_ESN
  ,baza.NEXT_ACCR_DATE
  ,baza.HAS_PROBLEMS
  ,baza.PROCESS_NO
  ,baza.AMOUNT_DISBURSED
  ,baza.STOP_ACCRUALS
  ,baza.FUNDED_STATUS
  ,baza.AMORTIZED
  ,baza.RECALC_ACTION_CODE
  ,baza.ARVN_APPLIED
  ,baza.ALT_ACC_NO
  ,baza.PARTIAL_LIQUIDATION
  ,baza.ALIQ_REVERSED_PMT
  ,baza.NO_OF_INSTALLMENTS
  ,baza.FREQUENCY
  ,baza.FREQUENCY_UNIT
  ,baza.FIRST_INS_DATE
  ,baza.LINKED_REFERENCE
  ,baza.LINKAGE_TYPE
  ,baza.PRODUCT_DESC
  ,case when nvl(baza.original_st_date, baza.value_date) >= /*wdataprec*/wsystemparams.fcc_start_date then nvl(baza.original_st_date, baza.value_date)-1 --modificat 07.02.2020 --> sa imi puna start_date daca e mai mare decat data deschiderii
     else /*baza.trn_ftr_date*/ /*wdataprec*/ wsystemparams.fcc_start_date -1 end  -- as last_statement_date -- aici ar trebui sa fie data migrarii la Flex --modificat 05.02.2020
  ,0 --as LAST_STMT_NUMBER
  --,'N' --ACCOUNT_STMT_FLAG --change for CREQ-1019 at 12.03.2025
  ,case when (weom='1' and baza.account_status='A' and baza.statement_frequency is not null
                            and (1=case when (substr(baza.statement_frequency,1,1) ='Q' and  wmonth in (3, 6, 9, 12)) then 1
                                    when (substr(baza.statement_frequency,1,1) ='M') then 1
                                    when (substr(baza.statement_frequency,1,1) ='H' and  wmonth in ( 6, 12)) then 1
                                    when (substr(baza.statement_frequency,1,1) ='Y' and  wmonth =12) then 1
                                    when (substr(baza.statement_frequency,1,18) ='30 JUNE AND 31 DEC' and  wmonth in(6,12)) then 1
                                    else 0
                                 end)
                           )then 'Y'
                           else  'N'
                          end --ACCOUNT_STMT_FLAG
  ,'N' --TRNNO_STMT_FLAG
  ,'N' --CLOSED_STMT_FLAG
  ,'N' --FINAL_STMT_FLAG
  ,--pdate --BANK_DATE--change for CREQ-1019 at 12.03.2025
  case when (weom='1' and baza.account_status='A' and baza.statement_frequency is not null
                            and (1=case when (substr(baza.statement_frequency,1,1) ='Q' and  wmonth in (3, 6, 9, 12)) then 1
                                    when (substr(baza.statement_frequency,1,1) ='M') then 1
                                    when (substr(baza.statement_frequency,1,1) ='H' and  wmonth in ( 6, 12)) then 1
                                    when (substr(baza.statement_frequency,1,1) ='Y' and  wmonth =12) then 1
                                    when (substr(baza.statement_frequency,1,18) ='30 JUNE AND 31 DEC' and  wmonth in(6,12)) then 1
                                    else 0
                                 end)
                           )then weomd
                           else  pdate
                          end---STMT_DATE_TO
  ,0 --TRNNO_FROM_LAST_STMT
  ,0 --as FACILITY_LIMIT
  ,case when baza.del_method_update_value is not null and baza.STMT_DEL_METHOD='N' then baza.del_method_update_value else baza.STMT_DEL_METHOD end
--  ,baza.STMT_DEL_METHOD
  ,baza.statement_frequency
  ,0 --INITIAL_BALANCE
  ,0 --TOTAL_CR
  ,0 --TOTAL_DR
  ,0 --CURRENT_BALANCE
  ,'Y' --CURRENT_STATUS_FLAG
  ,'N' --ADHOC_FLAG
  ,0 --TOTAL_FTR_DR
  ,0 --TOTAL_FTR_CR
  ,'N' --FUTURE_TRN_FLAG
  ,'N' --ADHOC_PRINT_FLAG
  ,null --REASON_ADHOC
  ,sysdate --DATE_CREATED
  ,puser -- CREATED_BY
  ,null --DATE_UPDATED
  ,null --UPDATED_BY
  ,baza.settle_acc --a.charge_account
  ,baza.acc_desc --user_ref_no --account_designation
  ,baza.INTEREST_RATE
  ,baza.ODPR_PNL_RATE
  ,baza.ODIN_PNL_RATE
  ,baza.ac_desc
  ,baza.address1
  ,baza.address2
  ,baza.address3
  ,baza.address4
  ,baza.postal_code
  ,baza.description --country desc
  ,baza.branch_name
  ,pdate --BANK_DATE --change for CREQ-1019 at 12.03.2025
  );
 commit;
end if;


if prun_type='batch' then --pe adhoc nu trebuiesc facute urm merge-uri
  /*merge into BV_LOAN_ACCOUNT_SET a ---mai trebuie modificat !!!! --modificat 05.02.2020 + trebuie sa nu numar tranzactiile de migrare
  using(--modificat 06.02.2020
  with comp as (select * from  BV_LOAN_COMPONENTS comp where
                    1=case when component_name='PRINCIPAL' then 1
                           when rep_type='Interest' then 1
                           else 0
                    end)
  , evdesc as (select event_code, max(event_descr) as event_descr
            from fcbov.Cstb_event@fcrptprd
            where (1=1)
            and module='CL'--event_code='ACCR'
            group by event_code)
      select account_number, count(*) nrtrn/*, branch_code * /
      from (
        select acc.account_number, value_date/*, acc.branch_code * /
        from
        (select account_number/*, branch_code* /, last_stmt_date
          from BV_LOAN_ACCOUNT_SET
        ) acc,
        (select a.account_number/*, branch_code* /, a.value_date, a.component_name, a.sttl_acc,a.event_code,a.amount_tag ,a.amount_settled
          from fcbov.cltb_event_entries@fcrptprd a
          where 1= case when a.value_date=wsystemparams.fcc_start_date and a.event_code in ('MLIQ','DSBR') then 0 --sunt tranzactii de migrare --adaugat 05.02.2020
                   else 1 end
        ) stm
        inner join  comp on (stm.component_name=comp.component_name)
        inner join evdesc on (stm.event_code=evdesc.event_code)
        where (1=1)
        and acc.account_number=stm.account_number /*and acc.branch_code=stm.branch_code* /
        and stm.value_date > last_stmt_date --aici poate fi minim data de migrare = 01.01.2020, + ar trebui sa nu iau tranzactiile de migrare
        and stm.value_date <= pdate
        --and stm.sttl_acc is not null -- prin asta se elimina ACCR
        --and stm.event_code<>'ACCR' --inlocuita
        and stm.event_code not in ('ACCR','DLNK','LINK','RACR','VAMI','CLOC','REVC') --,'REVV') --> modificat 19.02.2020 pt CPRD-879
        and 1=case when stm.event_code='REVV' and stm.amount_tag in ('MAIN_INT_LIQD','MAIN_INT_WAVD','PEN_PRIN_LIQD','PEN_PRIN_WAVD','PRINCIPAL_INCR','PRINCIPAL_LIQD','PRINCIPAL_WAVD') then 1
                   when stm.event_code='REVV' then 0 --nu a intrat pe prima --> nu e bun amount_tag-ul
                   else 1 end --pt restul event-urilor --adaugat 08.04.2020 pt CPRD-1314 --iau event-ul REVV, dar nu toate componentele
        and stm.component_name not like '%FEE%' -- prin asta se elimina comisioanele
        --and stm.amount_tag<>'SUBSIDY_INT_LIQD' --modificat 05.02.2020 --nu era conditia, am adaugat-o eu
        and stm.amount_tag not in ('SUBSIDY_INT_LIQD','PEN_PRIN_RNOG','MAIN_INT_RNOG')--modificat 24.03.2020 pentru CPRD-1314
        --and stm.amount_settled is not null --modificat 05.02.2020 --am adaugat conditia pentru CPRD-725
        and 1= case when stm.amount_settled is not null then 1 --iau ori tranzactiile care au ceva pe amount settled
                    when stm.event_code='RNOG' then 1 --ori tranzactiile cu RNOG/REOP
                    when stm.event_code='REOP' then 1
                    when stm.event_code='REVV' then 1 --adaugat 08.04.2020 pt CPRD-1314 -iau tranzactiile REVV (sunt reversal RNOG/REOP)
               else 0 end --adaugat 18.03.2020 - CPRD-1314
      ) group by account_number/*, branch_code* /
  ) baza
  on (a.account_number=baza.account_number /*and a.branch_code=baza.branch_code* /)
  when matched then update
  set a.trnno_from_last_stmt=nrtrn
  , a.trnno_stmt_flag = case when baza.nrtrn >= wdeftrnno then 'Y' else a.trnno_stmt_flag end --adaugat 21.11.2019 --setare flag pt Transaction Limit
  where (1=case when pbranch is null then 1
                when pbranch is not null and a.branch_code=pbranch then 1
                else 0 end) --conditia pentru branch
  and nvl(a.current_status_flag,'N')='Y';*/

  --am comentat ce era si am pus alt merge fara toate comentariile
--------------------------------------------------------------------------------------------------------
  execute immediate 'truncate table stg_ACCOUNT_EVENTS_DIARY_step1 reuse storage';
  
  begin
  execute immediate 'drop index IDX01_stg_ACCOUNT_EVENTS_DIARY_step1';
  exception when others
    then null;
  end;

  message_log
  (pidproces
  ,1  --info
  ,'loan_accounts_set'
  ,wprev_working_day --pdate --sa am aceeasi data bancara in procese
  ,'Start: Insert into stg_ACCOUNT_EVENTS_DIARY'
  ,puser
  ,prun_type
  ,pcont);


  insert /*+ append nologging */ into stg_ACCOUNT_EVENTS_DIARY_step1(
  EXECUTION_DATE,
  ACCOUNT_NUMBER,
  COMPONENT_NAME, 
  EVENT_CODE, 
  EVENT_SEQ_NO
  )
  select /*+ parallel(8) */ max(stm.EXECUTION_DATE) exec_date, stm.ACCOUNT_NUMBER, stm.COMPONENT_NAME, stm.EVENT_CODE, stm.EVENT_SEQ_NO
  from FCBOV.CLTB_ACCOUNT_EVENTS_DIARY@fcrptprd stm
  where exists (select 1 from bv_loan_events_mapping m where stm.event_code=m.event_code)
  group by stm.ACCOUNT_NUMBER, stm.COMPONENT_NAME, stm.EVENT_CODE, stm.EVENT_SEQ_NO; 
  
  commit;

  begin
  execute immediate 'create index IDX01_stg_ACCOUNT_EVENTS_DIARY_step1 on stg_ACCOUNT_EVENTS_DIARY_step1 (ACCOUNT_NUMBER, EXECUTION_DATE)';
  exception when others
    then null;
  end;
  
  
  execute immediate 'truncate table stg_ACCOUNT_EVENTS_DIARY';
  
  begin
  execute immediate 'drop index IDX01_stg_ACCOUNT_EVENTS_DIARY';
  exception when others
    then null;
  end;

  insert /*+ append nologging */ into stg_ACCOUNT_EVENTS_DIARY
  select /*+ parallel(8) */ stm.* from stg_ACCOUNT_EVENTS_DIARY_step1 stm 
       inner join BV_LOAN_ACCOUNT_SET bv on (stm.account_number=bv.account_number 
                                         and bv.current_status_flag='Y' 
                                         and stm.execution_date>bv.last_stmt_date);
  
  commit;
  
  begin
  execute immediate 'create index IDX01_stg_ACCOUNT_EVENTS_DIARY on stg_ACCOUNT_EVENTS_DIARY (ACCOUNT_NUMBER, COMPONENT_NAME, EVENT_CODE, EVENT_SEQ_NO)';
  exception when others
    then null;
  end;
  
  message_log
  (pidproces
  ,1  --info
  ,'loan_accounts_set'
  ,wprev_working_day --pdate --sa am aceeasi data bancara in procese
  ,'End: Insert into stg_ACCOUNT_EVENTS_DIARY'
  ,puser
  ,prun_type
  ,pcont);
 
  
  execute immediate 'truncate table STG_EVENT_ENTRIES_REVERSAL_step2 reuse storage';
  
    begin
  execute immediate 'drop index IDX01_STG_EVENT_ENTRIES_REVERSAL_step2';
  exception when others
    then null;
  end;
  
  begin
  execute immediate 'drop index IDX02_STG_EVENT_ENTRIES_REVERSAL_step2';
  exception when others
    then null;
  end;
  
  
  message_log
  (pidproces
  ,1  --info
  ,'loan_accounts_set'
  ,wprev_working_day --pdate --sa am aceeasi data bancara in procese
  ,'Start: Insert into STG_EVENT_ENTRIES_REVERSAL_step2'
  ,puser
  ,prun_type
  ,pcont);
  
  insert /*+ APPEND NOLOGGING */  into  STG_EVENT_ENTRIES_REVERSAL_step2
    (event_code,
    ACCOUNT_NUMBER ,
    BRANCH_CODE ,
    EVENT_SEQ_NO, 
    CRTRNREFNO,
    DRTRNREFNO,
    AMOUNT_TAG,
    event_code_b,
    ACCOUNT_NUMBER_b ,
    BRANCH_CODE_b ,
    EVENT_SEQ_NO_b, 
    CRTRNREFNO_b,
    DRTRNREFNO_b,
    AMOUNT_TAG_b)
            select /*+ parallel(8) */
                    a.event_code,
                    a.ACCOUNT_NUMBER,
                    a.BRANCH_CODE,
                    a.EVENT_SEQ_NO,
                    nvl(a.CRTRNREFNO,'null') CRTRNREFNO,
                    nvl(a.DRTRNREFNO,'null') DRTRNREFNO,
                    nvl(a.AMOUNT_TAG,'null') AMOUNT_TAG,
                    b.event_code as event_code_b,
                    b.ACCOUNT_NUMBER as ACCOUNT_NUMBER_b,
                    b.BRANCH_CODE as BRANCH_CODE_b,
                    b.EVENT_SEQ_NO as EVENT_SEQ_NO_b,
                    nvl(b.CRTRNREFNO,'null') as CRTRNREFNO_b,
                    nvl(b.DRTRNREFNO,'null') as DRTRNREFNO_b,
                    nvl(b.AMOUNT_TAG,'null') as AMOUNT_TAG_b
            from fcbov.cltb_event_entries@fcrptprd a --stm a
            inner join fcbov.cltb_event_entries@fcrptprd b --stm b
            on (a.account_number=b.account_number
                and a.branch_code=b.branch_code
                and a.value_date=b.value_date --a.execution_date=b.execution_date
                and -a.amount=b.amount
                and a.reversed_entry_no=b.event_seq_no
            )
            where (1=1)
            and ((a.event_code='REVP' and b.event_code<>'REVP') or (a.event_code='REVD' and b.event_code<>'REVD'))
            and (1=case
                    when a.dr_acc_role = 'COVID_19_PROV_12C' then 1
                    when b.dr_acc_role = 'COVID_19_PROV_12C' then 1
                    when a.dr_acc_role like ('%PROV_12C%') then 0
                    when b.dr_acc_role like ('%PROV_12C%') then 0
                else 1 end);--added for CPRD-14680
  commit;
  
    begin
  execute immediate 'create index IDX01_STG_EVENT_ENTRIES_REVERSAL_step2 on STG_EVENT_ENTRIES_REVERSAL_step2 (event_code,
    ACCOUNT_NUMBER ,
    BRANCH_CODE ,
    EVENT_SEQ_NO, 
    CRTRNREFNO,
    DRTRNREFNO,
    AMOUNT_TAG)';
  exception when others
    then null;
  end;

  begin
  execute immediate 'create index IDX02_STG_EVENT_ENTRIES_REVERSAL_step2 on STG_EVENT_ENTRIES_REVERSAL_step2 (event_code_b,
      ACCOUNT_NUMBER_b ,
      BRANCH_CODE_b ,
      EVENT_SEQ_NO_b, 
      CRTRNREFNO_b,
      DRTRNREFNO_b,
      AMOUNT_TAG_b)';
  exception when others
    then null;
  end;    
  
  message_log
  (pidproces
  ,1  --info
  ,'loan_accounts_set'
  ,wprev_working_day --pdate --sa am aceeasi data bancara in procese
  ,'End: Insert into STG_EVENT_ENTRIES_REVERSAL_step2'
  ,puser
  ,prun_type
  ,pcont);
  
  message_log
  (pidproces
  ,1  --info
  ,'loan_accounts_set'
  ,wprev_working_day --pdate --sa am aceeasi data bancara in procese
  ,'Start: Merge into STG_STM'
  ,puser
  ,prun_type
  ,pcont);  

  execute immediate 'truncate table STG_STM';

  begin
  execute immediate 'drop index IDX01_STG_STM';
  exception when others
    then null;
  end;
  
  
  insert /*+ append nologging */ into STG_STM
  with comp as (select * from  BV_LOAN_COMPONENTS comp where
                      1=case when component_name='PRINCIPAL' then 1
                             when rep_type='Interest' then 1
                             when component_name='COVID_19' then 1 --adaugat 24.06.2020 pentru CREQ-378
                             else 0
                      end)
    , evdesc as (select event_code, max(event_descr) as event_descr
              from fcbov.Cstb_event@fcrptprd
              where (1=1)
              and module='CL'--event_code='ACCR'
              group by event_code)

        select /*+ parallel(8) */ a.account_number, coalesce(liq.execution_date,c.execution_date,a.value_date) value_date
        , a.component_name, a.sttl_acc,a.event_code,a.amount_tag ,a.amount_settled
              , a.crtrnrefno, a.drtrnrefno, a.DR_ACC, a.EVENT_SEQ_NO, a.BRANCH_CODE
              ,a.reversed_entry_no,a.amount, a.dr_acc_role
        from fcbov.cltb_event_entries@fcrptprd a
        inner join  comp on (a.component_name=comp.component_name)
        inner join evdesc on (a.event_code=evdesc.event_code)
        inner join bv_loan_events_mapping m on (a.event_code=m.event_code and a.amount_tag = m.amount_tag)
        left join stg_ACCOUNT_EVENTS_DIARY c on (a.account_number=c.account_number
                  and a.event_code=c.event_code
                  and a.event_seq_no=c.event_seq_no
                  and a.component_name = case when c.component_name='ALL' then a.component_name else c.component_name end
                  )
        left join fcbov.cltbs_liq@fcrptprd liq on (liq.account_number=a.account_number
                        and liq.event_seq_no=a.event_seq_no
                        and liq.branch_code=a.branch_code);--added for CPRD-14680

   commit;
    
   begin
    execute immediate 'create index IDX01_STG_STM on STG_STM (account_number,value_date,event_code) NOLOGGING PARALLEL 8';
    execute immediate 'ALTER INDEX IDX01_STG_STM NOPARALLEL';
    exception when others
      then null;
    end;
  
     begin
    execute immediate 'create index IDX01_STG_STM on STG_STM (account_number,value_date,event_code)';
    exception when others
      then null;
    end;
  
   message_log
  (pidproces
  ,1  --info
  ,'loan_accounts_set'
  ,wprev_working_day --pdate --sa am aceeasi data bancara in procese
  ,'End: Merge into STG_STM'
  ,puser
  ,prun_type
  ,pcont); 
    
    execute immediate 'truncate table stg_transaction_number';
    
      begin
    execute immediate 'drop index IDX01_stg_transaction_number';
    exception when others
      then null;
    end;
    
  
   message_log
  (pidproces
  ,1  --info
  ,'loan_accounts_set'
  ,wprev_working_day --pdate --sa am aceeasi data bancara in procese
  ,'Start: Merge into BV_LOAN_ACCOUNT_SET'
  ,puser
  ,prun_type
  ,pcont); 

 insert /*+ APPEND NOLOGGING */  into stg_transaction_number
    with trn_mgr as (select related_account,event_sr_no,event from stg_loan_trn_migration where trn_code='MGR')--se exclud
  ,stm as (select stm.*
        from BV_LOAN_ACCOUNT_SET  acc
        inner join stg_stm stm on acc.account_number=stm.account_number
        inner join bv_loan_events_mapping m on (stm.event_code=m.event_code and stm.amount_tag = m.amount_tag and nvl(m.showin_stmt_flag,'N')='Y')
        where (1=1)
        and stm.value_date > acc.last_stmt_date
        and stm.value_date <= acc.stmt_date_to 
        and stm.component_name not like '%FEE%'
        and 1= case
                    when stm.event_code='MLIQ' and stm.DR_ACC='44.03.930' then 0
                    when m.take_drcr_leg='DR' and trim(stm.drtrnrefno) is not null and nvl(m.condition,'N')='Y' and substr(nvl(stm.STTL_ACC,'N'),1,3)<>'16.'  then 1
                    when m.take_drcr_leg='DR' and trim(stm.drtrnrefno) is not null and nvl(m.condition,'N')='N' then 1
                    when m.take_drcr_leg='CR' and trim(stm.crtrnrefno) is not null then 1
               else 0 end
       and acc.current_status_flag='Y'
       and (1=case when stm.dr_acc_role = 'COVID_19_PROV_12C' then 1
                   when stm.dr_acc_role like ('%PROV_12C%') then 0
         else 1 end)
  )
  ,reversal_trn as (select * from STG_EVENT_ENTRIES_REVERSAL_step2 )

  select /*+ parallel(8) */ account_number, count(*) nrtrn
      from (
        select  stm.account_number, stm.value_date,
               case when mgr.related_account is not null then 1
                 else 0 end as exists_in_trn_mgr,
               case when baza.ACCOUNT_NUMBER is not null then 1
                 else 0 end as exists_in_reversal,
               case when baza2.ACCOUNT_NUMBER is not null then 1
                 else 0 end as exists_in_reversal2
        from  stm
        left join trn_mgr mgr on ( stm.account_number=mgr.related_account
         and mgr.event_sr_no=stm.event_seq_no
         and mgr.event=stm.event_code)
        left join reversal_trn baza on
             (stm.event_code=baza.event_code
              and stm.ACCOUNT_NUMBER=baza.ACCOUNT_NUMBER
              and stm.BRANCH_CODE=baza.BRANCH_CODE
              and stm.EVENT_SEQ_NO=baza.EVENT_SEQ_NO
              and nvl(stm.CRTRNREFNO,'null')=baza.CRTRNREFNO
              and nvl(stm.DRTRNREFNO,'null')=baza.DRTRNREFNO
              and nvl(stm.AMOUNT_TAG,'null')=baza.AMOUNT_TAG
              )
        left join reversal_trn baza2 on
             (stm.event_code=baza2.event_code_b
              and stm.ACCOUNT_NUMBER=baza2.ACCOUNT_NUMBER_b
              and stm.BRANCH_CODE=baza2.BRANCH_CODE_b
              and stm.EVENT_SEQ_NO=baza2.EVENT_SEQ_NO_b
              and nvl(stm.CRTRNREFNO,'null')=baza2.CRTRNREFNO_b
              and nvl(stm.DRTRNREFNO,'null')=baza2.DRTRNREFNO_b
              and nvl(stm.AMOUNT_TAG,'null')=baza2.AMOUNT_TAG_b
              )

      ) where exists_in_trn_mgr=0
        and exists_in_reversal=0
        and exists_in_reversal2=0
        group by account_number;
  
  commit;
  
  
  begin
    execute immediate 'create index IDX01_stg_transaction_number on stg_transaction_number (account_number)';
    exception when others
      then null;
    end;
  
  merge into BV_LOAN_ACCOUNT_SET a ---modificat 18.02.2020 pentru CPRD-751
  using(
        select * from stg_transaction_number
  ) baza
  on (a.account_number=baza.account_number)
  when matched then update
  set a.trnno_from_last_stmt=nrtrn
  , a.trnno_stmt_flag = case when baza.nrtrn >= wdeftrnno then 'Y' else a.trnno_stmt_flag end
  where (1=case when pbranch is null then 1
                when pbranch is not null and a.branch_code=pbranch then 1
                else 0 end)
  and nvl(a.current_status_flag,'N')='Y';

  commit;
  
  message_log
  (pidproces
  ,1  --info
  ,'loan_accounts_set'
  ,wprev_working_day --pdate --sa am aceeasi data bancara in procese
  ,'End: Merge into BV_LOAN_ACCOUNT_SET'
  ,puser
  ,prun_type
  ,pcont);
  
  ---------------------------------------------
  /* asta am scos pentru credite
  merge into BV_LOAN_ACCOUNT_SET a
  using(select b.account_class, b.stmt_trnno_limit
        from bv_acc_class_param b
        where (1=1)
        and pdate between b.clpar_valid_from_date and b.clpar_valid_to_date) baza
  on (a.account_class=baza.account_class)
  when matched then update
  set a.accset_trnno_stmt_flag='Y'
  where a.trnno_from_last_stmt >= stmt_trnno_limit;

  commit;
  */
  -----
--mutat in merge-ul se mai sus --21.11.2019
    /*update BV_LOAN_ACCOUNT_SET a
    set a.trnno_stmt_flag='Y'
    where a.trnno_from_last_stmt >= wdeftrnno
    and (1=case when pbranch is null then 1
                when pbranch is not null and a.branch_code=pbranch then 1
                else 0 end) --conditia pentru branch
    and nvl(a.current_status_flag,'N')='Y';
    commit;*/

    /*--change for CREQ-1019 at 12.03.2025 --commented and moved up in the first merge on bv_loan_account_set
    weom:='0';

    for ii in 1 .. wmaxvalori
    loop
      wmonth:=to_number(to_char(wvaloridate(ii),'mm'));
      wday:=to_number(to_char(wvaloridate(ii),'dd'));
      if last_day(wvaloridate(ii))=wvaloridate(ii)
          then
            weom:='1';
          else weom:=0;
      end if;
    ----------------------------
      update BV_LOAN_ACCOUNT_SET a
      set a.account_stmt_flag='Y'
      where (1=1)
      and a.account_status='A'
      and a.statement_frequency is not null
      and
      (1=case when statement_frequency  = 'D' then 1 --not applicable for loans(commented by Michelle Caruana on CREQ-1019)
              when (substr(statement_frequency,1,1) ='Q' and  wmonth in (3, 6, 9, 12) and weom='1') then 1
              when (substr(statement_frequency,1,1) ='M' and  weom='1') then 1
              when (substr(statement_frequency,1,1) ='H' and  wmonth in ( 6, 12) and weom='1') then 1
              when (substr(statement_frequency,1,1) ='Y' and  wmonth =12 and weom='1') then 1
              --when (substr(statement_frequency,1,17) ='31 MAR AND 30 SEP' and  wmonth in(3,9) and weom='1') then 1
              when (substr(statement_frequency,1,18) ='30 JUNE AND 31 DEC' and  wmonth in(6,12) and weom='1') then 1
              else 0
           end
      )
      and  (1=case when pbranch is null then 1
                   when pbranch is not null and a.branch_code=pbranch then 1
                   else 0 end) --conditia pentru branch
      and nvl(a.current_status_flag,'N')='Y';

      commit;
    end loop;
    */
    --------------------------------------------------------

    update BV_LOAN_ACCOUNT_SET a
    set a.closed_stmt_flag='Y'
    where (1=1)
    and a.account_status in ('C','L','V') --<>'A' --modificat 24.06.2020
    --and nvl(a.trnno_from_last_stmt,0) <> 0 --comentat 07.07.2021 - CPRD-3888 --generez extras daca nu a avut vreun extras cu account closed
    and not exists (select 1 from bv_loan_statements s where s.account_number=a.account_number and s.lnst_stmt_reason='Account Closed' ) --adaugat 07.07.2021 CPRD-3888
    and  (1=case when pbranch is null then 1
                 when pbranch is not null and a.branch_code=pbranch then 1
                 else 0 end) --conditia pentru branch
    and nvl(a.current_status_flag,'N')='Y';
    commit;

    --populez flagul adhoc_print_flag cu Y pentru Print Mode = Print Mail --adaugat 17.03.2021 -> CPRD-3388
    merge into BV_LOAN_ACCOUNT_SET bv
    using(
      select cust_ac_no,case when reason='C' then 'Customer' when reason='I' then 'Internal Purpose' else '' end as reason
      from (
        select cust_ac_no ,reason ,row_number() over  (partition by cust_ac_no order by seq_no desc) as rn
        from fcbov.STTM_CUST_STMT_CUSTOM t
        where (1=1)
        and status='U'
        and auth_stat='A'
        and record_stat='O'
        and print_mode='M'
      ) where rn=1
    )baza
    on (bv.account_number=baza.cust_ac_no)
    when matched then update
    set
    bv.adhoc_print_flag='Y',
    bv.reason_adhoc=baza.reason
    where nvl(bv.current_status_flag,'N')='Y'
    and  (1=case when pbranch is null then 1
                 when pbranch is not null and bv.branch_code=pbranch then 1
                 else 0 end); --conditia pentru branch
    commit;

end if;
---------------------------------------------------------
--o sa fie y daca class statement=y sau closed statement flag=y sau trnno statement flag=y sau (accset statement flag=y si trnno_from_last_stmt>0)
if prun_type='batch' then
  update BV_LOAN_ACCOUNT_SET a
  set a.final_stmt_flag='Y'
  where (1=1)
  and 1=( case 
      when nvl(a.account_stmt_flag,'N')='Y' then 1--modificat 02.12.2019 pentru CUAT-2674---((nvl(a.account_stmt_flag,'N')='Y' and trnno_from_last_stmt>0)
      when nvl(a.trnno_stmt_flag,'N')='Y' then 1
      when nvl(a.closed_stmt_flag,'N')='Y' then 1
    --and nvl(a.stmt_del_method,'null')<>'N' --eliminat pentru CREQ-786 Doru --mutat aici 17.03.2021 CPRD-3388 -> pentru print_mode=Mail generez extras indiferent de stmt_del_method
      when nvl(a.adhoc_print_flag,'N')='Y' then 1 --adaugat 17.03.2021 pentru CPRD-3388 -> pentru Print Mode = Print Mail
      else 0 
       end
      )
  and  (1=case when pbranch is null then 1
               when pbranch is not null and a.branch_code=pbranch then 1
               else 0 end) --conditia pentru branch
  and nvl(a.current_status_flag,'N')='Y'
  --and nvl(a.stmt_del_method,'null')<>'N' --mutat mai sus 17.03.2021 --adaugat 21.01.2021 pentru CPRD-3002 -> la batch nu fac extras daca metoda de livrare este N-no printing
  and nvl(a.product_category,'N')<>'COMMITMENT'; --nu fac extras la eod pentru commitment --adaugat 16.07.2020 pentru CPRD-751
  commit;


end if;

--generez extras daca pcont este diferit de null
if prun_type='adhoc' then
 begin ---daca contul are current_status_flag=N, atunci eroare => contul nu este in FCBOV.
    select account_number into wac_no
    from bv_loan_account_set
    where account_number=pcont
    and nvl(current_status_flag,'N')='Y'
    and nvl(product_category,'N')<>'COMMITMENT' --nu fac extras adhoc pentru commitment --adaugat 16.07.2020 pentru CPRD-751
    and rownum=1; --sa nu am eroare daca returneaza mai multe linii
  exception
    when no_data_found then
    wmesaj:='Account number '||pcont||' is not in FCBOV!';
    raise exceptie;
  end;

   update BV_LOAN_ACCOUNT_SET t
   set --t.final_stmt_flag='Y'
   t.adhoc_flag='Y' --setez flag-ul de adhoc cu Y
   where t.account_number=pcont
   and  (1=case when pbranch is null then 1
                when pbranch is not null and t.branch_code=pbranch then 1
                else 0 end) --conditia pentru branch
   and nvl(t.current_status_flag,'N')='Y';
   commit;
end if;

---------
--adaugat 27.05.2021 pentru FCRC-619 si CPRD-3754 --apelez si pt adhoc si pt batch
w_raspuns_int_rate:='';
w_raspuns_int_rate:=update_int_rate(pidproces,wprev_working_day,puser,prun_type,pcont);
if w_raspuns_int_rate<>'OK' then
  message_log
  (pidproces
  ,2  --eorare --dar nu opresc executia, in caz ca da eroare nu se pune interest_rate
  ,'loan_accounts_set'
  ,wprev_working_day
  ,'Error: we could not calculate interest_rate for BEX7 and BL02 - '||w_raspuns_int_rate
  ,puser
  ,prun_type
  ,pcont);
end if;
-------------------------------------------------------------------------------------------

merge into bv_loan_account_set a --modificat 07.02.2020
using( --modificat 09.05.2019 --CSIT-4567
  select  account_number
        /*, branch_code*/
        --, sum(nvl(accrued_amount,0)-nvl(amount_settled,0)) as dobanda --sum(nvl(amount_due,0)-nvl(amount_settled,0))
        ,sum(case when component_name='COVID_19' then  nvl(amount_due,0)-nvl(amount_settled,0)
                 else nvl(accrued_amount,0)-nvl(amount_settled,0)
            end ) as dobanda --modificat 02.07.2020 pentru CREQ-378
  from fcbov.cltb_account_schedules@fcrptprd a
  where (1=1)
  and (1=case when pbranch is null then 1
              when pbranch is not null and a.branch_code=pbranch then 1
              else 0 end)
  --and schedule_due_date<=pdate
  and component_name in ('MAIN_INT','PEN_PRIN','COVID_19') --modificat 24.06.2020 CPRD-751 --='MAIN_INT'
  and (1=case when prun_type='batch' then 1
              when prun_type='adhoc' and pcont=account_number then 1
              else 0 end)
  group by /*branch_code,*/ account_number
) baza
on (/*a.branch_code=baza.branch_code and */a.account_number=baza.account_number)
when matched then update
set a.accrued_interest=--baza.dobanda --setez doar pt conturile pt care fac extras
                       case when a.account_status in ('Closed','Liquidated') and  abs(baza.dobanda)<=1 then 0
                                   else baza.dobanda end --modificat 24.06.2020 pentru CUAT-751
where (1=1)
and current_status_flag='Y'
and (1=case when prun_type='batch' and nvl(a.final_stmt_flag,'N')='Y' then 1
            when prun_type='adhoc' and pcont=a.account_number and nvl(a.adhoc_flag,'N')='Y' then 1
            else 0 end) --adaugat 11.10.2019 --conditie pt adhoc
and  (1=case when pbranch is null then 1
              when pbranch is not null and a.branch_code=pbranch then 1
              else 0 end); --conditia pentru branch
commit;
----------------------------------------------------------
if prun_type='adhoc' then
   delete from stg_cltb_event_entries where account_number=pcont;
   commit;
else
    execute immediate 'truncate table stg_cltb_event_entries';
end if;

  message_log
  (pidproces
  ,1  --info
  ,'loan_accounts_set'
  ,wprev_working_day --pdate --sa am aceeasi data bancara in procese
  ,'Start: Insert into stg_cltb_event_entries'
  ,puser
  ,prun_type
  ,pcont);


INSERT /*+ APPEND NOLOGGING */ INTO stg_cltb_event_entries(
BRANCH_CODE
,ACCOUNT_NUMBER
,EVENT_CODE
,EVENT_DESC
,VALUE_DATE
,AMOUNT
,AMOUNT_SETTLED
,AMOUNT_TAG
,CCY
,ENTRY_PASSED
,DRTRNREFNO
,CRTRNREFNO
,LCY_AMOUNT
,STTL_MODE
,STTL_PROD
,STTL_ACC
,STTL_CCY
,STTL_BRN
,STTL_DETAILS
,EVENT_SEQ_NO
,PROCESS_NO
,AMOUNT_EXP
,AMOUNT_ODUE
,INCR_DECR_FLAG
,LCY_UPDATED
,FROM_STATUS
,TO_STATUS
,SOURCE_CODE
,RELATED_CUSTOMER
,OLD_RELATED_CUSTOMER
,EXCH_RATE
,SCHEDULE_DUE_DATE
,COMPONENT_NAME
,DR_BRN
,DR_ACC
,DR_CCY
,DR_TRN_CODE
,DR_INSTRUMENT_CODE
,CR_BRN
,CR_ACC
,CR_CCY
,CR_TRN_CODE
,CR_INSTRUMENT_CODE
,STTL_REF_NO
,MODE_REF_NO
,ROUTING_NO
,END_POINT
,EXTERNAL_ACCOUNT_NO
,EXTERNAL_ACCOUNT_NAME
,CLEARING_BANK
,CLEARING_BRANCH
,INSTRUMENT_NO
,SECTOR_CODE
,INTERFACE_ID
,DR_ACC_ROLE
,CR_ACC_ROLE
,ENTRY_PAIR_NO
,REIM_STTL_MODE
,REIM_STTL_PROD
,REIM_STTL_ACC
,REIM_STTL_CCY
,REIM_STTL_BRN
,REIM_STTL_DETAILS
,REIM_AMOUNT_SETTLED
,DR_MIS_HEAD
,CR_MIS_HEAD
,DR_INTERNAL_GL_TYPE
,CR_INTERNAL_GL_TYPE
,CR_GAAP_INDICATOR
,DR_GAAP_INDICATOR
,DR_NETTING
,CR_NETTING
,DR_ROLE_TYPE
,CR_ROLE_TYPE
,DR_AMT_TAG_TYPE
,CR_AMT_TAG_TYPE
,PRODUCT_CODE
,DR_AMOUNT_TAG_TYPE
,CR_AMOUNT_TAG_TYPE
,EVENT_ENTRY_SR_NO
,REVERSED_ENTRY_NO
,PAYMENT_DETAILS_1
,PAYMENT_DETAILS_2
,PAYMENT_DETAILS_3
,PAYMENT_DETAILS_4
,STMT_PROCESS_NO
,FUTURE_TRN_FLAG
,PAST_TRN_FLAG
,DATE_CREATED
,CREATED_BY
,trn_desc
,execution_date
,component_desc
,reversal_flag
,rnog_trn_component_type --adaugat 08.04.2020 pentru CPRD-1314
)
Select
EV.BRANCH_CODE
,EV.ACCOUNT_NUMBER
,EV.EVENT_CODE
,/*case when ev.event_code='REVP' then 'Reversal Loan Repayment'
when ev.event_code='REVD' then 'Reversal Loan Disbursement'
else nvl(evdesc.event_descr, ev.event_code) end --modificat 17.03.2020 --CPRD-1325
  */
   nvl(evdesc.event_descr, ev.event_code) --modificat 24.06.2020 inapoi
,EV.VALUE_DATE
,AMOUNT
,AMOUNT_SETTLED
,ev.AMOUNT_TAG
,CCY
,ENTRY_PASSED
,DRTRNREFNO
,CRTRNREFNO
,LCY_AMOUNT
,STTL_MODE
,STTL_PROD
,STTL_ACC
,STTL_CCY
,STTL_BRN
,STTL_DETAILS
,ev.EVENT_SEQ_NO
,EV.PROCESS_NO
,AMOUNT_EXP
,AMOUNT_ODUE
,INCR_DECR_FLAG
,LCY_UPDATED
,FROM_STATUS
,TO_STATUS
,SOURCE_CODE
,RELATED_CUSTOMER
,OLD_RELATED_CUSTOMER
,EXCH_RATE
,SCHEDULE_DUE_DATE
,ev.COMPONENT_NAME
,DR_BRN
,DR_ACC
,DR_CCY
,DR_TRN_CODE
,DR_INSTRUMENT_CODE
,CR_BRN
,CR_ACC
,CR_CCY
,CR_TRN_CODE
,CR_INSTRUMENT_CODE
,STTL_REF_NO
,MODE_REF_NO
,ROUTING_NO
,END_POINT
,EXTERNAL_ACCOUNT_NO
,EXTERNAL_ACCOUNT_NAME
,CLEARING_BANK
,CLEARING_BRANCH
,INSTRUMENT_NO
,SECTOR_CODE
,ev.INTERFACE_ID
,DR_ACC_ROLE
,CR_ACC_ROLE
,ENTRY_PAIR_NO
,REIM_STTL_MODE
,REIM_STTL_PROD
,REIM_STTL_ACC
,REIM_STTL_CCY
,REIM_STTL_BRN
,REIM_STTL_DETAILS
,REIM_AMOUNT_SETTLED
,DR_MIS_HEAD
,CR_MIS_HEAD
,DR_INTERNAL_GL_TYPE
,CR_INTERNAL_GL_TYPE
,CR_GAAP_INDICATOR
,DR_GAAP_INDICATOR
,DR_NETTING
,CR_NETTING
,DR_ROLE_TYPE
,CR_ROLE_TYPE
,DR_AMT_TAG_TYPE
,CR_AMT_TAG_TYPE
,EV.PRODUCT_CODE
,DR_AMOUNT_TAG_TYPE
,CR_AMOUNT_TAG_TYPE
,EVENT_ENTRY_SR_NO
,REVERSED_ENTRY_NO
,PAYMENT_DETAILS_1
,PAYMENT_DETAILS_2
,PAYMENT_DETAILS_3
,PAYMENT_DETAILS_4
,PIDPROCES
,CASE WHEN  coalesce(liq.execution_date,c.execution_date,ev.value_date)>acc.stmt_date_to/*pdate*/ then 'Y' else 'N' end as FTR_TRN_FLAG --ev.value_date --change for CREQ-1019 at 12.03.2025
,case when coalesce(liq.execution_date,c.execution_date,ev.value_date)<=acc.last_stmt_date then 'Y'
  --when ev.value_date = wsystemparams.fcc_start_date and ev.event_code in ('MLIQ','DSBR') then 'Y' --> daca value_date este data migrarii + event atunci setez tranzactia ca fiind din trecut -> nu o afisez pe extras
  else 'N' end as PAST_TRN_FLAG --ev.value_date
,SYSDATE --DATE_CREATED
,PUSER
,/*case when ev.event_code='REVP' then 'Reversal Loan Repayment' --modificat 17.03.2020
      when ev.event_code='REVD' then 'Reversal Loan Disbursement' --modificat 17.03.2020
      when ev.event_code='REOP' then 'Interest Posting' --modificat 30.03.2020 pentru CPRD-1314
      when ev.event_code='REVV' and ev.AMOUNT_TAG='PRINCIPAL_LIQD' then 'Reversal Loan Repayment' --modificat 08.04.2020 pentru CPRD-1314
      when ev.event_code='REVV' and ev.AMOUNT_TAG='MAIN_INT_LIQD' then 'Reversal Loan Repayment'
      when ev.event_code='REVV' and ev.AMOUNT_TAG='PEN_PRIN_LIQD' then 'Reversal Loan Repayment'

      when ev.event_code='REVV' and ev.AMOUNT_TAG='PRINCIPAL_WAVD' then 'Reversal Loan Settlement'
      when ev.event_code='REVV' and ev.AMOUNT_TAG='MAIN_INT_WAVD' then 'Reversal Loan Settlement'
      when ev.event_code='REVV' and ev.AMOUNT_TAG='PEN_PRIN_WAVD' then 'Reversal Loan Settlement'

      when ev.event_code='REVV' and ev.AMOUNT_TAG='PRINCIPAL_INCR' then 'Reversal Interest Posting'

      when ev.AMOUNT_TAG='PRINCIPAL' then 'Loan Disbursement'
      when ev.AMOUNT_TAG='MAIN_INT_LIQD' then 'Loan Repayment'
      when ev.AMOUNT_TAG='PRINCIPAL_LIQD' then 'Loan Repayment'
      when ev.AMOUNT_TAG='PEN_PRIN_LIQD' then 'Loan Repayment' --modificat 17.03.2020

      when ev.AMOUNT_TAG='PEN_PRIN_WAVD' then 'Loan Settlement'--modificat 30.03.2020 pentru CPRD-1314
      when ev.AMOUNT_TAG='PRINCIPAL_WAVD' then 'Loan Settlement' --modificat 30.03.2020 pentru CPRD-1314
      when ev.AMOUNT_TAG='MAIN_INT_WAVD' then 'Loan Settlement' --modificat 30.03.2020 pentru CPRD-1314

      when ev.AMOUNT_TAG='MAIN_INT_CAP' then 'Interest Posting'--modificat 30.03.2020 pentru CPRD-1314
      when ev.AMOUNT_TAG='PEN_PRIN_CAP' then 'Interest Posting' --modificat 30.03.2020 pentru CPRD-1314

      else ev.AMOUNT_TAG end */
 nvl(m.transaction_desc,ev.amount_tag)--trn_desc
,nvl(liq.execution_date,c.execution_date)
,case --when ev.event_code='REOP' then 'Interest' --modificat 30.03.2020 pentru CPRD-1314
      --when ev.event_code='REVV' and ev.AMOUNT_TAG='PRINCIPAL_INCR' then 'Interest' --adaugat 08.04.2020 pentru CPRD-1314 -- reversal REOP
      when m.component_desc is not null then m.component_desc
      when ev.component_name='PRINCIPAL' then 'Capital' --Residual Amount
      when ev.component_name='MAIN_INT' then 'Interest' --Interest Portion
      when ev.component_name='PEN_PRIN' then 'Interest' -- modificat 30.03.2020 pentru CPRD-1314 si CPRD-1329
      when ev.component_name='COVID_19' then 'Interest' --adaugta 24.06.2020 pentru CREQ-378
      else replace(initcap(comp.component_desc),' ','') end --elimin spatiile si las doar primele litere mari
,'N' --reversal_flag --initial va fi N
,case --when ev.event_code in ('RNOG','REVV') and ev.amount_tag in ('PRINCIPAL_WAVD','PRINCIPAL_LIQD') then ev.amount_tag
      --when ev.event_code in ('RNOG','REVV') then substr(ev.amount_tag,-4) --ultimele 4 caractere: WAVD sau LIQD pentru main_int si pen_prin
      when ev.amount_tag like '%_WAVD' then 'WAVD'
      when ev.amount_tag like '%_LIQD' then 'LIQD'
      else 'N' end --rnog_trn_component_type --adaugat 08.04.2020
FROM fcbov.CLTB_EVENT_ENTRIES@fcrptprd EV
inner join BV_LOAN_ACCOUNT_SET ACC ON (/*EV.BRANCH_CODE=ACC.BRANCH_CODE AND*/ EV.ACCOUNT_NUMBER=ACC.ACCOUNT_NUMBER) --modificat 07.02.2020
inner join bv_loan_events_mapping m on (ev.event_code=m.event_code and ev.amount_tag = m.amount_tag and nvl(m.showin_stmt_flag,'N')='Y')
inner join (select * from  BV_LOAN_COMPONENTS comp where
            1=case when component_name='PRINCIPAL' then 1
                   when rep_type='Interest' then 1
                   when component_name='COVID_19' then 1 --adaugat 24.06.2020 pentru CREQ-378
                   else 0
            end) comp on (ev.component_name=comp.component_name)
inner join (select event_code, max(event_descr) as event_descr
    from fcbov.Cstb_event@fcrptprd
    where (1=1)
    and module='CL'--event_code='ACCR'
    group by event_code) evdesc on (ev.event_code=evdesc.event_code)
left join ---FCBOV.CLTB_ACCOUNT_EVENTS_DIARY@fcrptprd c --modificat 10.10.2019
  (select * from
    (select row_number() over (partition by  ACCOUNT_NUMBER/*, BRANCH_CODE*/, COMPONENT_NAME, EVENT_CODE, EVENT_SEQ_NO
                                         order by EXECUTION_DATE) as rn --desc modificat 03.12.2019 -- cuat-2616
        , t.*
        from FCBOV.CLTB_ACCOUNT_EVENTS_DIARY@fcrptprd t
        where (1=case when prun_type='batch' then 1
            when prun_type='adhoc' and pcont=t.account_number then 1
            else 0 end) --adaugata 24.06.2020 sa mearga mai repede selectul
    )where rn=1
  ) c
     on (ev.account_number=c.account_number
          --and ev.branch_code=c.branch_code
          and ev.event_code=c.event_code
          and ev.event_seq_no=c.event_seq_no
          --and ev.component_name=c.component_name --modificat mai jos
          and ev.component_name = case when c.component_name='ALL' then ev.component_name else c.component_name end --modificat 08.04.2020 pentru CPRD-1314 --la REVV avem doar ALL pe col asta
          )
--left join fcbov.cltm_product_components@fcrptprd comp on (ev.product_code=comp.product_code
          --and ev.component_name=comp.component_name)--pentru component_desc
left join fcbov.cltbs_liq@fcrptprd liq on (liq.account_number=ev.account_number --adaugat 04.12.2019 --CUAT-2740
                                  and liq.event_seq_no=ev.event_seq_no
                                  and liq.branch_code=ev.branch_code)
WHERE  (1=1)
--and ev.VALUE_DATE > ACC.last_stmt_date
--and sttl_acc is not null -- prin asta se elimina ACCR --comentat 13.11.2019
--and ev.event_code<>'ACCR' --adaugat pe 13.11.2019 --CUAT-2477
--and ev.event_code not in ('ACCR','DLNK','LINK','RACR','VAMI','CLOC','REVC') --,'REVV') --> modificat 17.02.2020,19.02.2020 pt CPRD-879
--and 1=case when ev.event_code='REVV' and ev.amount_tag in ('MAIN_INT_LIQD','MAIN_INT_WAVD','PEN_PRIN_LIQD','PEN_PRIN_WAVD','PRINCIPAL_INCR','PRINCIPAL_LIQD','PRINCIPAL_WAVD') then 1
         --  when ev.event_code='REVV' then 0 --nu a intrat pe prima --> nu e bun amount_tag-ul
          -- else 1 end --pt restul event-urilor --adaugat 08.04.2020 pt CPRD-1314 --iau event-ul REVV, dar nu toate componentele
and ev.component_name not like '%FEE%' -- prin asta se elimina comisioanele
and nvl(acc.current_status_flag,'N')='Y'
--and ev.amount_tag<>'SUBSIDY_INT_LIQD' -- adaugat 17.12.2019 -> pentru CUAT-2936 --mutat mai jos 24.03.2020
--and ev.amount_tag not in ('SUBSIDY_INT_LIQD','PEN_PRIN_RNOG','MAIN_INT_RNOG')--modificat 24.03.2020 pentru CPRD-1314 -> nu afisez pen print capitalizat sau main int capitalizat
--and ev.amount_settled is not null --modificat 05.02.2020 --am adaugat conditia,
and 1= case --when ev.amount_settled is not null then 1 --iau ori tranzactiile care au ceva pe amount settled
            --when ev.event_code='RNOG' then 1 --ori tranzactiile cu RNOG/REOP
            --when ev.event_code='REOP' then 1
            --when ev.event_code='REVV' then 1 --adaugat 08.04.2020 pt CPRD-1314 -iau tranzactiile REVV (sunt reversal RNOG/REOP)
            when ev.event_code='MLIQ' and ev.DR_ACC='44.03.930' then 0 --adaugat 27.05.2020 -mail: Wrong transactions in loan statements (CPRD-751) --nu iau tranzactia
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='Y' and substr(nvl(ev.STTL_ACC,'N'),1,3)<>'16.'  then 1
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='N' then 1 --modificat 26.05.2020 pentru CPRD-751
            when m.take_drcr_leg='CR' and trim(ev.crtrnrefno) is not null then 1
       else 0 end --adaugat 18.03.2020 - CPRD-1314
/*and 1 = (case when ev.event_code in ('MLIQ','REVV','REVP') then --modificat 07.02.2020 -> am comentat conditia pentru ca exclude tranzactii, este de ajuns cea de mai sus cu amount_settled is not null
                case when nvl(ev.dr_netting,'X')='N' then 1
                     when nvl(ev.cr_netting,'X')='N' then 1
                     else 0 end
      else 1 end)*/--adaugata 10.12.2019 -- CUAT-2835 si CUAT-2788
--and bv_loan_account_set.trnno_from_last_stmt>0
---and acc.final_stmt_flag='Y' --depinde, pt adhoc nu este asta flag-ul final
and (1=case when prun_type='batch' and nvl(acc.final_stmt_flag,'N')='Y' then 1
            when prun_type='adhoc' and pcont=acc.account_number and nvl(acc.adhoc_flag,'N')='Y' then 1
            else 0 end) --adaugat 11.10.2019 --conditie pt adhoc
and  (1=case when pbranch is null then 1
             when pbranch is not null and ev.branch_code=pbranch then 1
             else 0 end) --conditia pentru branch
and  (1=case when ev.dr_acc_role = 'COVID_19_PROV_12C' then 1
             when ev.dr_acc_role like ('%PROV_12C%') then 0 
       else 1 end);-- added 02.03.2026 for CPRD-14680
commit;


  message_log
  (pidproces
  ,1  --info
  ,'loan_accounts_set'
  ,wprev_working_day --pdate --sa am aceeasi data bancara in procese
  ,'End: Insert into stg_cltb_event_entries'
  ,puser
  ,prun_type
  ,pcont);

update stg_cltb_event_entries ev
set PAST_TRN_FLAG='Y'
where exists(select 1 from stg_loan_trn_migration m --in pachet trebuie pusa si la numararea tranzactiilor
       where ev.account_number=m.related_account
       and m.event_sr_no=ev.event_seq_no
       and m.trn_code='MGR'
       and m.event=ev.event_code);--adaugat 07.05.2020 --nu mai trebuie cond trn_code=MGR
commit;

--update pe flag-ul reversal_flag
merge into stg_cltb_event_entries c
using (
  with bb as (select  ev.*
  from fcbov.cltb_event_entries@fcrptprd ev
  inner join BV_LOAN_ACCOUNT_SET ACC ON (EV.ACCOUNT_NUMBER=ACC.ACCOUNT_NUMBER)
  inner join bv_loan_events_mapping m on (ev.event_code=m.event_code and ev.amount_tag = m.amount_tag and nvl(m.showin_stmt_flag,'N')='Y')
  where  0= case when ev.event_code='MLIQ' and ev.DR_ACC='44.03.930' then 0
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='Y' and substr(nvl(ev.STTL_ACC,'N'),1,3)<>'16.'  then 1
            when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='N' then 1
            when m.take_drcr_leg='CR' and trim(ev.crtrnrefno) is not null then 1
       else 0 end
         and (1=case when prun_type='batch' and nvl(acc.final_stmt_flag,'N')='Y' then 1
            when prun_type='adhoc' and pcont=acc.account_number and nvl(acc.adhoc_flag,'N')='Y'  then 1
            else 0 end)
         and  (1=case when ev.dr_acc_role = 'COVID_19_PROV_12C' then 1
                      when ev.dr_acc_role like ('%PROV_12C%') then 0 
              else 1 end)
         ) --adaugat 02.07.2020 pentru CREQ-378



  select a.* --iau tranzactia cu REVP sau REVD
  from stg_cltb_event_entries a
  inner join stg_cltb_event_entries b
  on (a.account_number=b.account_number
      and a.branch_code=b.branch_code
      and a.execution_date=b.execution_date
      and -a.amount=b.amount
      --and substr(a.drtrnrefno,1,length(a.drtrnrefno)-1)=substr(b.drtrnrefno,1,length(b.drtrnrefno)-1) --comentat 23.03.2020
      and a.reversed_entry_no=b.event_seq_no
  )
  where (1=1)
  and ((a.event_code='REVP' and b.event_code<>'REVP') or (a.event_code='REVD' and b.event_code<>'REVD'))
  and (1 = case when prun_type='batch' then 1
                when prun_type='adhoc' and pcont=a.account_number then 1
                else 0
            end)

  union all

  select b.* --iau celalalta tranzactie
  from stg_cltb_event_entries a
  inner join stg_cltb_event_entries b
  on (a.account_number=b.account_number
      and a.branch_code=b.branch_code
      and a.execution_date=b.execution_date
      and -a.amount=b.amount
      --and substr(a.drtrnrefno,1,length(a.drtrnrefno)-1)=substr(b.drtrnrefno,1,length(b.drtrnrefno)-1) --comentat 23.03.2020
      and a.reversed_entry_no=b.event_seq_no
  )
  where (1=1)
  and ((a.event_code='REVP' and b.event_code<>'REVP') or (a.event_code='REVD' and b.event_code<>'REVD'))
  and (1 = case when prun_type='batch' then 1
                when prun_type='adhoc' and pcont=a.account_number then 1
                else 0
            end)

--adaugat 02.07.2020 pentru CREQ-378
--changed at 20201009 froom union all to simple union  union all
union
  select a.* --iau trazatia REVD/REVP care este pe o tranzactie care nu se afiseaza pe extras
  from stg_cltb_event_entries a
  inner join bb
  on (a.account_number=bb.account_number
      and a.branch_code=bb.branch_code
     -- and a.execution_date=b.execution_date --nu e nevoie pt ca
      and -a.amount=bb.amount
      and a.reversed_entry_no=bb.event_seq_no
  )
  where (1=1)
  and ((a.event_code='REVP' and bb.event_code<>'REVP') or (a.event_code='REVD' and bb.event_code<>'REVD'))
  and (1 = case when prun_type='batch' then 1
                when prun_type='adhoc' and pcont=a.account_number then 1
                else 0
            end)
)baza
on(c.event_code=baza.event_code
  and c.ACCOUNT_NUMBER=baza.ACCOUNT_NUMBER--cheia unica in jos
  and c.BRANCH_CODE=baza.BRANCH_CODE
  and c.EVENT_SEQ_NO=baza.EVENT_SEQ_NO
  and nvl(c.CRTRNREFNO,'null')=nvl(baza.CRTRNREFNO,'null') --modificat 23.03.2020 -> am adaugat nvl sa mearga on
  and nvl(c.DRTRNREFNO,'null')=nvl(baza.DRTRNREFNO,'null')
  and nvl(c.AMOUNT_TAG,'null')=nvl(baza.AMOUNT_TAG,'null'))
when matched then update
  set c.reversal_flag='Y'
  where (1 = case when prun_type='batch' then 1
                  when prun_type='adhoc' and pcont=c.account_number then 1
                  else 0
              end);
commit;


merge into bv_loan_account_set a --modificat 07.02.2020
using(
  select /*branch_code,*/
    account_number
    ,sum(case when crdr_flag='DR' and PAST_TRN_FLAG='Y' then amount else 0 end) past_dr --value_date < pdate
    ,sum(case when crdr_flag='CR' and PAST_TRN_FLAG='Y' then amount else 0 end) past_cr --value_date < pdate
    ,sum(case when crdr_flag='DR' and FUTURE_TRN_FLAG='N' and PAST_TRN_FLAG='N' then amount else 0 end) total_dr --value_date >= pdate
    ,sum(case when crdr_flag='CR' and FUTURE_TRN_FLAG='N' and PAST_TRN_FLAG='N' then amount else 0 end) total_cr --value_date >= pdate
    ,sum(case when crdr_flag='DR' and FUTURE_TRN_FLAG='Y' then amount else 0 end) ftr_dr
    ,sum(case when crdr_flag='CR' and FUTURE_TRN_FLAG='Y' then amount else 0 end) ftr_cr
  from(
    select /*branch_code,*/ account_number
      ,case when CCY='EUR' then LCY_AMOUNT else AMOUNT end as amount
      ,case --when event_code='RNOG' and amount_tag in ('PEN_PRIN_CAP','MAIN_INT_CAP') then 'DR' --modificat 23.03.2020 CPRD-1314
            --when event_code='RNOG' and amount_tag in ('PRINCIPAL_LIQD','PRINCIPAL_WAVD') then 'CR' --tranzactia cu REOP se incadreaza mai jos la cr/dr_acc_role
            --when event_code='REVV' and amount_tag in ('PRINCIPAL_LIQD','PRINCIPAL_WAVD') then 'DR' --adaugat 08.04.2020 pentru CPRD-1314
            ----when event_code='REVV' and amount_tag='PRINCIPAL_INCR' then 'CR' --adaugat 08.04.2020 pentru CPRD-1314 --> suma e negatva, intra pe cond de mai jos
            --when DR_ACC_ROLE='LOAN_ACCOUNT' then 'DR'
            --when CR_ACC_ROLE='LOAN_ACCOUNT' then 'CR'
            ----when amount_tag like '%RNOG' then 'DR' --modificat 19.11.2019 pentru CUAT-2529
            when m.balance_impact_sign='+' then 'CR'
            when m.balance_impact_sign='-' then 'DR'
            else null end as CRDR_FLAG
      ,FUTURE_TRN_FLAG
      ,PAST_TRN_FLAG
      ,value_date
    from stg_cltb_event_entries tr
    left join bv_loan_events_mapping m on (tr.event_code=m.event_code and tr.amount_tag = m.amount_tag and nvl(m.showin_stmt_flag,'N')='Y')
    where  nvl(reversal_flag,'N')='N'  --fara tranzactiile cu reversal_flag=Y, sa nu imi strice total_cr si total_dr
  )
  group by
  /*branch_code,*/ account_number
) baza
on (/*a.branch_code=baza.branch_code and */a.account_number=baza.account_number)
when matched then update
set a.initial_balance=nvl(past_cr,0) - nvl(past_dr,0),
    a.total_dr=baza.total_dr,
    a.total_cr=baza.total_cr,
    a.current_balance=nvl(past_cr,0) - nvl(past_dr,0) -baza.total_dr + baza.total_cr,
    a.total_ftr_dr=baza.ftr_dr,
    a.total_ftr_cr=baza.ftr_cr
where (1=1) --final_stmt_flag='Y'
and (1=case when prun_type='batch' and nvl(a.final_stmt_flag,'N')='Y' then 1
            when prun_type='adhoc' and pcont=a.account_number and nvl(a.adhoc_flag,'N')='Y' then 1
            else 0 end) --adaugat 11.10.2019 --conditie pt adhoc
and nvl(a.current_status_flag,'N')='Y'
and  (1=case when pbranch is null then 1
             when pbranch is not null and a.branch_code=pbranch then 1
             else 0 end); --conditia pentru branch
commit;

--sterg tranzactiile din trecut si pe cele din viitor
delete from stg_cltb_event_entries  -- where past_trn_flag='Y' or future_trn_flag='Y';
where (1 = case when nvl(past_trn_flag,'N')='Y' then 1
                when nvl(future_trn_flag,'N')='Y' then 1
                when nvl(reversal_flag,'N')='Y' then 1 --adaug asta, sterg tranzactiile cu reversal, sa nu le afisez pe extras
                else 0 end);
commit;

--truncate table stg_loan_transactions
if prun_type='adhoc' then
   delete from stg_loan_transactions where account_number=pcont;
   commit;
else
    execute immediate 'truncate table stg_loan_transactions';
end if;


  message_log
  (pidproces
  ,1  --info
  ,'loan_accounts_set'
  ,wprev_working_day --pdate --sa am aceeasi data bancara in procese
  ,'Start: Insert into stg_loan_transactions'
  ,puser
  ,prun_type
  ,pcont);


--insert in tabelul stg_loan_transactions
insert /*+ APPEND NOLOGGING */ into stg_loan_transactions(
  branch_code,
  account_number,
  event_code,
  event_desc,
  trn_ref_no,
  transaction_date,
  value_date,
  trn_desc,
  transaction_amt,
  exch_rate,
  incr_decr_flag,
  event_seq_no,
  date_created,
  created_by,
  rnog_trn_component_type --adaugat 08.04.2020 pentru CPRD-1314
)
/*select br,ac_no,ev_code,ev_desc,trn_ref_no,dt,trn_desc,suma,exch_rate,incr_decr_flag,ev_seq,sysdate,puser
from (
  select sum(amount) suma,
  branch_code br,
  account_number ac_no,
  event_code ev_code,
  event_seq_no ev_seq,
  event_desc ev_desc,
  execution_date dt
  from stg_cltb_event_entries
  group by
  branch_code,account_number, event_code,event_desc, execution_date, event_seq_no
) t1
,(select case when incr_decr_flag='D' then  drtrnrefno else crtrnrefno end as trn_ref_no ,
  trn_desc,exch_rate, incr_decr_flag,
  branch_code,
  account_number,
  event_code,
  event_seq_no,
  event_desc,
  execution_date
  from stg_cltb_event_entries where component_name='PRINCIPAL'
) t2
where t1.ac_no=t2.account_number
and t1.br=t2.branch_code
and t1.ev_code=t2.event_code
and t1.dt=t2.execution_date
and t1.ev_seq=t2.event_seq_no
and (1=case when prun_type='batch' then 1
            when prun_type='adhoc' and pcont=t2.account_number  then 1
            else 0 end); --adaugat 11.10.2019 --conditie pt adhoc
commit;
*/
select nvl(t2.branch_code,t3.branch_code)--t1.br --branch_code --modificat 07.02.2020
  ,t1.ac_no --account_number
  ,t1.ev_code --event_code
  ,t1.ev_desc --event_desc
  ,nvl(t2.trn_ref_no,t3.trn_ref_no) --trn_ref_no
  ,nvl(t1.exec_date,t1.dt) --COALESCE(t2.execution_date,t3.execution_date,t1.dt) --daca execution_date e null, at iau value_date
  ,t1.dt --value_date
  ,nvl(t2.trn_desc,t3.trn_desc)  --trn_desc
  ,t1.suma  --transaction_amt
  ,nvl(t2.exch_rate,t3.exch_rate)  --exch_rate
  ,nvl(t2.incr_decr_flag,t3.incr_decr_flag)  --incr_decr_flag
  ,t1.ev_seq  --event_seq_no
  ,sysdate --date_created
  ,puser --created by
  ,t1.rnog_trn_component_type --iau din primul select (este la fel peste tot)
from (select sum(amount) suma,
            max(execution_date) exec_date ,--daca execution_date se ia din cltbs_liq, va fi la fel pe toate liniile, altfel e bine cu max
            --branch_code br, --modificat 07.02.2020
            account_number ac_no,
            event_code ev_code,
            event_desc ev_desc,
            event_seq_no ev_seq,
            value_date dt,
            rnog_trn_component_type --adaugat 08.04.2020 pt cprd-1314
       from stg_cltb_event_entries
       group by account_number/*, branch_code*/, event_seq_no, event_code, value_date,event_desc --modificat 07.02.2020
       ,rnog_trn_component_type
  )t1 --suma pe fiecare tranzactie
  left join (select case when incr_decr_flag='D' then  nvl(drtrnrefno,crtrnrefno) --am adaugat nvl, sa nu imi puna null pe extras
                         else nvl(crtrnrefno,drtrnrefno) end as trn_ref_no ,
                trn_desc,exch_rate, incr_decr_flag,
                branch_code,
                account_number,
                event_code,
                event_seq_no,
                event_desc,
                execution_date,
                value_date,
                rnog_trn_component_type,
                row_number() over (partition by  account_number, branch_code, event_seq_no, event_code, value_date,rnog_trn_component_type order by event_entry_sr_no desc)rn
              from stg_cltb_event_entries where component_name='PRINCIPAL' --tranzactia cu principal
) t2 on (t1.ac_no=t2.account_number
        --and t1.br=t2.branch_code --modificat 07.02.2020
        and t1.ev_seq=t2.event_seq_no
        and t1.ev_code=t2.event_code
        and t1.dt=t2.value_date and t2.rn=1
        and t1.rnog_trn_component_type=t2.rnog_trn_component_type) --adaugat 08.04.2020 pt cprd-1314
  left join (select row_number() over (partition by  account_number, branch_code, event_seq_no, event_code, value_date,rnog_trn_component_type order by value_date )rn,
                case when incr_decr_flag='D' then  nvl(drtrnrefno,crtrnrefno) --am adaugat nvl, sa nu imi puna null pe extras
                     else nvl(crtrnrefno,drtrnrefno) end as trn_ref_no ,
                trn_desc,exch_rate, incr_decr_flag,
                branch_code,
                account_number,
                event_code,
                event_seq_no,
                event_desc,
                execution_date,
                value_date,
                rnog_trn_component_type
              from stg_cltb_event_entries
) t3 on (t1.ac_no=t3.account_number
        --and t1.br=t3.branch_code --modificat 07.02.2020
        and t1.ev_seq=t3.event_seq_no
        and t1.ev_code=t3.event_code
        and t1.dt=t3.value_date and t3.rn=1
        and t1.rnog_trn_component_type=t3.rnog_trn_component_type)--o tranzactie, se ia cu nvl, ori cea cu principal, ori una de aici
where (1=1)
and (1=case when prun_type='batch' then 1
            when prun_type='adhoc' and pcont=t1.ac_no  then 1
            else 0 end); --adaugat 11.10.2019 --conditie pt adhoc
commit;

  message_log
  (pidproces
  ,1  --info
  ,'loan_accounts_set'
  ,wprev_working_day --pdate --sa am aceeasi data bancara in procese
  ,'End: Insert into stg_loan_transactions'
  ,puser
  ,prun_type
  ,pcont);


  message_log
  (pidproces
  ,1  --info
  ,'loan_accounts_set'
  ,wprev_working_day --pdate --sa am aceeasi data bancara in procese
  ,'Start: Insert into bv_loan_statements'
  ,puser
  ,prun_type
  ,pcont);

insert /*+ APPEND NOLOGGING */ into bv_loan_statements(
LNST_ID
,LNST_PROCESS
,BRANCH_CODE
,ACCOUNT_NUMBER
,CCY
,CUSTOMER_ID
,CUSTOMER_NAME
,PRODUCT_CODE
,PRODUCT_CATEGORY
,product_description
,LNST_STMT_REASON
,LNST_STMT_NUMBER
,LNST_FILE_NAME
,LNST_STATUS
,LNST_DATE_FROM
,LNST_DATE_TO
,LNST_FILE_PATH
,LNST_ERRORS_NUMBER
,LNST_INITIAL_BALANCE
,LNST_TOTAL_DR
,LNST_TOTAL_CR
,LNST_FINAL_BALANCE
,stmt_del_method
,statement_frequency
,ADHOC_FLAG
,IBAN_AC_NO
,CHARGE_FLAG
,CHARGE_STATUS
,FIRST_STMT_OF_MONTH
,LNST_CREATED_BY
,LNST_DATE_CREATED
,charge_account
,account_designation
,INTEREST_RATE
,ODPR_PNL_RATE
,ODIN_PNL_RATE
,lnst_accrued_interest
,address1
,address2
,address3
,address4
,country_desc
,postal_code
,branch_name
,ac_desc
,account_status
)
select bv_statements_sq.nextval
,pidproces
,b.branch_code
,b.account_number
,currency
,customer_id
,cust.customer_name1
,product_code
,product_category
,product_description
,case when pcont is not null then 'REQUESTED' --pmotiv is not null then pmotiv
      when nvl(b.adhoc_print_flag,'N')='Y' then 'REQUESTED' --adaugat 17.03.2021 - CPRD-3388 -> pentru Print Mode=Print Mail
      when nvl(closed_stmt_flag,'N')='Y' then 'Account Closed'
      when nvl(account_stmt_flag,'N')='Y'  then 'Scheduled'
      when nvl(trnno_stmt_flag,'N')='Y' then 'Transaction Limit'
      else ''
  end as LNST_STMT_REASON --reason
,nvl(b.last_stmt_number,0) + 1/*bv_stmt_number,*/
/*,case when prun_type='adhoc' then 'loan_'||b.account_number||'.xml'
  else --prun_type=batch
    case when b.branch_code in (select pr_valoare1_en from bv_parametrii where pr_nume='BRANCH_CODE') then 'group_by_BRANCH/'||'loan_'||b.account_number||'.xml'
        when b.address1 in (select pr_valoare1_en from bv_parametrii where pr_nume='SPLIT_BY_ADDRESS') then 'group_by_ADDRESS/'||'loan_'||b.account_number||'.xml'
        when b.account_number in (select ac_account from bv_upload_accounts) then 'group_by_ACCOUNT/'||'loan_'||b.account_number||'.xml'
        else 'XML/'||'loan_'||b.account_number||'.xml'
    end
  end */--file name --,'loan_'||b.account_number||'.xml'

,case when prun_type='adhoc' then 'loans_adhoc_'||b.account_number||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml'
  else --prun_type=batch
    case when b.branch_code in (select pr_valoare1_en from bv_parametrii where pr_nume='BRANCH_CODE') then 'group_by_BRANCH/'||'loans_batch_'||b.account_number||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml'
        when b.address1 in (select pr_valoare1_en from bv_parametrii where pr_nume='SPLIT_BY_ADDRESS') then 'group_by_ADDRESS/'||'loans_batch_'||b.account_number||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml'
        when b.account_number in (select ac_account from bv_upload_accounts) then 'group_by_ACCOUNT/'||'loans_batch_'||b.account_number||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml'
    when p_stmt_large_no_trn <= b.trnno_from_last_stmt then 'Large_Xml_Statements/' ||
       'loans_batch_'||b.account_number||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml'
        else 'XML/'||'loans_batch_'||b.account_number||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml'
    end
  end --file name
,1/*bv_status,*/
,last_stmt_date+1 as lnst_date_from
,stmt_date_to  as lnst_date_to --bank_date --change for CREQ-1019 at 12.03.2025
,null as lnstfile_path
,null as LNST_ERRORS_NUMBER
,initial_balance as LNST_INITIAL_BALANCE
,total_dr as LNST_TOTAL_DR
,total_cr as LNST_TOTAL_CR
,current_balance as LNST_FINAL_BALANCE
,stmt_del_method
,statement_frequency
,ADHOC_FLAG
,iban_ac_no as IBAN_AC_NO
,null as CHARGE_FLAG
,null as CHARGE_STATUS
,case when to_char(last_stmt_date+1,'mmyyyy')= to_char(stmt_date_to,'mmyyyy')--to_char(bank_date,'mmyyyy') --change for CREQ-1019 at 12.03.2025
      and (nvl(b.last_stmt_number,0) + 1 >1) --daca este =1, atunci este primul extras din luna
      then 'N'
      else 'Y' end --first_stmt_of_monthFIRST_STMT_OF_MONTH
,puser
,sysdate
,charge_account
,account_designation
,INTEREST_RATE
,ODPR_PNL_RATE
,ODIN_PNL_RATE
,accrued_interest
,address1
,address2
,address3
,address4
,country_desc
,postal_code
,branch_name
,ac_desc
,case when account_status='V' then 'Reversed'
      when account_status='H' then 'Hold'
      when account_status='I' then 'Inactive'
      when account_status='Y' then 'Y' --???
      when account_status='A' then 'Active'
      when account_status='C' then 'Closed'
      when account_status='L' then 'Liquidated'
      else account_status end --account_status
from BV_LOAN_ACCOUNT_SET b
inner join fcbov.sttm_customer@fcrptprd cust on (b.customer_id=cust.customer_no)
where (1=1) --final_stmt_flag='Y'
and (1=case when prun_type='batch' and nvl(b.final_stmt_flag,'N')='Y' then 1
            when prun_type='adhoc' and pcont=b.account_number and nvl(b.adhoc_flag,'N')='Y' then 1
            else 0 end) --adaugat 11.10.2019 --conditie pt adhoc
and nvl(b.current_status_flag,'N')='Y'
and  (1=case when pbranch is null then 1
             when pbranch is not null and b.branch_code=pbranch then 1
             else 0 end); --conditia pentru branch

commit;

  message_log
  (pidproces
  ,1  --info
  ,'loan_accounts_set'
  ,wprev_working_day --pdate --sa am aceeasi data bancara in procese
  ,'End: Insert into bv_loan_statements'
  ,puser
  ,prun_type
  ,pcont);


--adaugat 17.03.2021 - CPRD-3388 -> pentru Print Mode=Print Mail -> setez P pe tabela din flex
if prun_type='batch' then
  update fcbov.STTM_CUST_STMT_CUSTOM
  set status='P'--setez statusul P
  where (1=1)
  and status='U'
  and auth_stat='A'
  and record_stat='O'
  and print_mode='M'
  and cust_ac_no in --(select account_number from bv_loan_account_set where adhoc_print_flag='Y' and current_status_flag='Y');
  (select account_number from bv_loan_statements where lnst_process=pidproces and lnst_status='1');
  commit;
end if;

--adaugat 24.06.2020 -> soldul final dupa fiecare tranzactie ---> trebuie verificata
merge into stg_loan_transactions l
using (
  select account_number ,balanta_curenta,event_seq_no,event_code,rnog_trn_component_type ,lnst_initial_balance,lnst_final_balance,value_date
  from (
  select s.account_number ac_no,s.lnst_initial_balance,lnst_final_balance
  ,s.lnst_initial_balance +
  sum (case when m.balance_impact_sign='-' then -trn.amount
                                when m.balance_impact_sign='+' then trn.amount else 0 end )
                      over (partition by trn.account_number order by trn.event_seq_no,trn.value_date,trn.rnog_trn_component_type) as balanta_curenta
  ,trn.*
  ,row_number() over (partition by trn.account_number, trn.event_seq_no, trn.event_code, trn.value_date , trn.rnog_trn_component_type order by trn.event_seq_no) rn
  from bv_loan_statements s --bv_loan_regenerate_20200416 s
  inner join stg_cltb_event_entries trn on (s.account_number=trn.account_number)
  left join bv_loan_events_mapping m on (trn.event_code=m.event_code and trn.amount_tag=m.amount_tag)
  where s.lnst_process=pidproces
  ) where rn =1
  --order by account_number,event_seq_no
) baza
on (l.account_number=baza.account_number and l.event_seq_no=baza.event_seq_no and l.event_code=baza.event_code and l.rnog_trn_component_type=baza.rnog_trn_component_type
and l.value_date=baza.value_date)
when matched then update
  set balanta_curenta=baza.balanta_curenta;

commit;

update bv_loan_statements s
set charge_flag=case when lnst_stmt_reason='Transaction Limit' then 'N'
      when nvl(pmotiv,'N')='Internal Purpose' then 'N'--lnst_stmt_reason='Internal Purpose' then 'N' --modificat 20.05.2019
      when (select nvl(reason_adhoc,'N') from bv_loan_account_set a where a.account_number=s.account_number)='Internal Purpose' then 'N' --adaugat 17.03.2021 - CPRD-3388 -> pentru Print mode=Mail
      when lnst_stmt_reason='Account Closed' then 'N' --era gresit Closed Account
      when lnst_stmt_number=1 then 'N'
      when stmt_del_method='I' and prun_type='batch' then 'N' --modificat 24.06.2020 pentru CPRD-2006 --statement delivery method = Internet Banking
      when stmt_del_method='N' and prun_type='batch' then 'N' --modificat 24.06.2020 pentru CPRD-2006 --statement delivery method = No Printing
      --daca s-a generat mai multe extrase intr-o luna
      when first_stmt_of_month='Y' then 'N'
      else  'Y'
    end
where lnst_process=pidproces;
commit;

update bv_loan_statements
set charge_status=case when nvl(charge_flag,'N')='Y' then 'U' else 'P' end
where lnst_process=pidproces;
commit;

update bv_loan_account_set b
set last_stmt_number=nvl(b.last_stmt_number,0) + 1,
    last_stmt_date=b.stmt_date_to --pdate --change for CREQ-1019 at 12.03.2025
where (1=1)
and (1=case when prun_type='batch' and nvl(b.final_stmt_flag,'N')='Y' then 1
            when prun_type='adhoc' and pcont=b.account_number and nvl(b.adhoc_flag,'N')='Y' then 1
            else 0 end) --adaugat 11.10.2019 --conditie pt adhoc
and nvl(b.current_status_flag,'N')='Y'
and (1=case when pbranch is null then 1
            when pbranch is not null and b.branch_code=pbranch then 1
            else 0 end); --conditie pbranch 18.10.2018
commit;


if prun_type='batch' then
update stg_loan_del_method a
set a.status='C'
,a.bank_date=pdate
,a.date_updated=sysdate
where a.status='A';
commit;
end if;






-------------

update bv_processes a set a.pr_status=3 --pachet finalizat cu success
where a.pr_id=pidproces and a.pr_bank_date=wprev_working_day; --pdate;

commit;


message_log
(pidproces
,1  --info
,'loan_accounts_set'
,wprev_working_day --pdate
,'End'
,puser
,prun_type
,pcont);

------------------------------------------------------------------------------------------





return 'OK';

exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'loan_accounts_set'
  ,nvl(wprev_working_day,sysdate) --pdate
  ,wmesaj
  ,puser
  ,nvl(prun_type,'batch')
  ,pcont);

  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces and a.pr_bank_date=wprev_working_day; --pdate;
  commit;

  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'loan_accounts_set'
  ,nvl(wprev_working_day,sysdate) --pdate
  ,wmesaj
  ,puser
  ,nvl(prun_type,'batch')
  ,pcont);


  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces and a.pr_bank_date=wprev_working_day; --pdate;
  commit;

  return wmesaj;

end loan_accounts_set;

----------------------------

function update_int_rate(pidproces in number, pdate in date, puser in varchar2, prun_type in varchar2,pcont in varchar2) return varchar2
is
wmesaj varchar2(4000);
cursor c_conturi_loan is select * from bv_loan_account_set b
        where product_code in ('BL02','BEX7')
        and (1=case when prun_type='batch' and nvl(b.final_stmt_flag,'N')='Y' then 1
                    when prun_type='adhoc' and pcont=b.account_number and nvl(b.adhoc_flag,'N')='Y' then 1
                    else 0 end); --conditie pt adhoc; --fac doar pe ce conturi am extras

w_conturi_loan           bv_loan_account_set%rowtype;
w_errcode                varchar2(255);
w_err_params             varchar2(255);
w_final_interest_rate    number;


BEGIN
 ---comentat pentru UAT1 - 03.06.2021 - FCRC-619 --decomentat 07.07.2021 pentru CPRD-3888
open c_conturi_loan;
loop
fetch c_conturi_loan into w_conturi_loan;
exit when c_conturi_loan%notfound;

  w_final_interest_rate :=0;
  fcbov.global.pr_init(w_conturi_loan.branch_code, 'SYSTEM');
  if w_conturi_loan.product_code ='BEX7' then
     w_final_interest_rate := fcbov.FN#_GET_FINAL_INT_RATE_BEX7(w_conturi_loan.branch_code,
                                           w_conturi_loan.account_number,
                                           w_conturi_loan.product_code,
                                           w_errcode,
                                           w_err_params);
  else --sunt pe BL02
    w_final_interest_rate := fcbov.FN#_GET_FINAL_INT_RATE_BL02(w_conturi_loan.branch_code,
                                           w_conturi_loan.account_number,
                                           w_conturi_loan.product_code,
                                           w_errcode,
                                           w_err_params);
  end if;

  if w_errcode is not null then --a returnat o eroare
    message_log (pidproces
    ,1 --info, nu cred ca pun 2 -> eroare
    ,'loan_accounts_set'
    ,pdate
    ,'The w_errcode is not null (fcbov.FN#_GET_FINAL_INT_RATE_). All parrameters: branch_code='||w_conturi_loan.branch_code
    ||', ac_no='||w_conturi_loan.account_number||', product_code='||w_conturi_loan.product_code||', w_errcode='||w_errcode
    ||', w_err_params='||w_err_params||', response='||w_final_interest_rate ---sau sa zic nu am putut sa calculez interest_rate pt contul x .. functia y returneaza eroarea..
    ,puser
    ,prun_type
    ,pcont);
  else---daca nu avem eroare --> fac update cu ce primesc de la functie
    update bv_loan_account_set t
    set t.INTEREST_RATE=w_final_interest_rate
    where t.account_number=w_conturi_loan.account_number
    and t.branch_code=w_conturi_loan.branch_code;
    commit;
  end if;
end loop;
close c_conturi_loan;


-----
return 'OK';

EXCEPTION
  when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  return wmesaj;


end update_int_rate;
----------
end loan_statements;

/
