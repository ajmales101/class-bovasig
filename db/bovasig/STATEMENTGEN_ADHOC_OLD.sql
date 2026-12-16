--------------------------------------------------------
--  DDL for Package Body STATEMENTGEN_ADHOC_OLD
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."STATEMENTGEN_ADHOC_OLD" is


----------------------------------------------------------
function accounts_set(pidproces in out number
                      , pdate in out date
                      , puser in varchar2
                      , pbranch in varchar2
                      , prun_type in varchar2
                      --, pcont varchar2
                      --, pmotiv varchar2
                      )
RETURN varchar2 is

wmesaj varchar2(4000);
exceptie exception;

wdataprec date;

wmonth number(2);
wday number(2);
wday_in_week number;
wday_in_week_char varchar2(25);
weom varchar2(1);
wdeftrnno number;

wproces bv_processes%rowtype;
wsystemparams bovsecurity.bv_system_parameters%rowtype;
wfinal_flag bv_casa_account_set.accset_final_stmt_flag%type;

wac_no bv_statements.bv_account_number%type;
wcnt number;
sqlstmt varchar2(4000);
wnr_zile number;
p_stmt_large_no_trn number;
ii number;
wmaxvalori number;
wmaxvalori_td number;
type wvector is VARRAY(1000) of date;
wvaloridate wvector:= wvector();
wvaloridate_td wvector:= wvector();
wsttm_dates bv_sttm_dates%rowtype;--fcbov.sttm_dates%rowtype;

--modificat 19.09.2019 sa ia tipul de pe tabela de parametrii (tipul este al coloanei pr_valoare2_en pentru toate variabilele!)
wvaloare1_capital_disp bv_parametrii.pr_valoare2_en%type;
wvaloare2_capital_disp bv_parametrii.pr_valoare2_en%type;
wvaloare1_interest_disp bv_parametrii.pr_valoare2_en%type;
wvaloare2_interest_disp bv_parametrii.pr_valoare2_en%type;
wvaloare3_interest_disp bv_parametrii.pr_valoare2_en%type;

--wprev_working_day date;

--le iau din baza de raportare
w_prev_bank_date  date;
w_today date;
w_next_bank_date date;
wsttm_dates_raportare fcbov.sttm_dates@fcrptprd%rowtype;
wbv_sttm_dates bv_sttm_dates%rowtype;

w_nr_conturi_adhoc number;


begin
/*
creat de: carmen
data: 05.04.2019
modificat: 18.04.2019
scop: se pregatesc datele pentru extrasele Casa si TD
!atentie: pe productie trebuie sters delete-ul din bv_casa_account_set cu branch_code=341

modificat 15.07.2019 -> carmen
am modificat merge-urile care nu se rulau, am adaugat tabele temporare: stg_getm_facility, stg_ictb_acc_pr
+ conditii cu or modificate in case.

modificat 08.08.2019
am populat tabelul stg_ictb_acc_pr doar pentru batch, pentru adhoc este populat de la ultimul eod.

modificat 28.08.2019
era gresita o conditie unde puneam daca sa se taxeze sau nu contul. (coloana reason era Account Closed, iar eu verificam cu Closed Account)

modificat 06.09.2019
--term_period - actualizat cu mail-ul de la Teo Macovei - Certificate of Fixed Deposit

modificat 09.09.2019
am modificat popularea coloanelor: td_capital_disp_instr, td_interest_disp_instr --cf cu mailul e la Teo Macovei - Certificate of Fixed Deposit

modificat 10.09.2019
am adaugat apelul la procedura delete_stg_tables() pentru a sterge copiile vechi ale tabelelor bv_casa_account_set, bv_loan_account_set

modificat 16.09.2019
pentru CUAT-851  am comentat bv.STMT_DEL_METHOD='M' --pentru print mode=print mail
+am taxat contul adhoc daca nu este la primul extras din luna.

modificat 20.09.2019
pentru CUAT-608 am populat coloana td_start_date pentru TD

modificat 23.09.2019
pentru CUAT-1193 -> nu am taxat extrasele care au account_class in tabelul bv_charge_exceptions

modificat 24.09.2019
--pentru CUAT-608
pe bv_statements am pus date_to= last_rollover_date (pentru auto_rollover=y) / maturity_date (pentru close_on_maturity=y) / accset_bank_date (pentru casa)
+ la fel si pe accset_last_stmt_date
+ tot pentru CUAT-608 -> bv_stmt_number (pentru tag-ul StatementRef)
(la TD incepe cu stmt_number = 2)
+ si update-ul pe accset_last_stmt_number la fel (pt TD incepe cu 2)

modificat 25.09.2019
la popularea coloanei date_to din bv_statements si accset_last_stmt_date (modificat case-ul) -- pt CUAT-608

modificat 26.09.2019
popularea coloanei last_stmt_date, daca baza.account_type=Y (asta inseamna ca e TD) atunci pun ac_open_date
+ modificat accset_last_stmt_date (in merge-ul pentru TD) pentru TD + renewed=Y, am luat din tabela fcbov.ICTM_TD_CLOSURE_RENEW
+ comentat else pentru merge-urile pe adhoc (la TD): extrasele TD nu se genereaza cu adhoc

modificat 02.10.2019
pentru CUAT-608 am pus Y pe td_renewed_flag si daca maturity_date este in vectorul de date si auto_rollover='Y'

modificat 07.10.2019
am adaugat nvl la popularea coloanei bv_date_to in bv_statements

modificat 08.10.2019 -> in pachetul cu _temp + modificat 09.10.2019 (aici)
--masiv pentru TD --CUAT-608
-> am facut alt vector de date pentru TD (sa verific daca generez extras) pt conturile care trebuie sa se faca extras intr-o zi nelucratoare
-> se va face extras in prima zi lucratoare dupa data programarii (care e nelucratoare),
-> la TD pt un cont programat duminica se va face luni, la casa se face vineri
-> la TD iau tranzactiile in functie de value_date

modificat 15.10.2019
-> pentru CUAT-608 am adaugat ||'.' la tagurile Td_CapitalDisposalInstruction, Td_InterestDisposalInstruction
-> la taxarea extraselor comparam bv_account_class (din bv_statements) sa fie account_class (din bv_charge_exceptions),
 dar in bv_statements avem descriere, nu account_class
 -- am pus N la popularea in bv_statements daca se gaseste account_class in tabelul bv_charge_exceptions

modificat 17.10.2019
-> am adaugat coloana account_type pe bv_casa (am luat-o din fcbov.sttm_cust_account) stim ca este 'Y' pt TD
-> am inlocuit conditia : and maturity_date is not null ---asa se verifica daca un cont este TD
   cu: and account_type='Y'  ----acum verificam asa
-> am inlocuit unele update-uri (cel de la inceput pe current_status_flag, update-ul pe td_capital_disp_instr)

modificat 18.10.2019
-> pentru adhoc

modificat 28.10.2019
sa imi puna Y pe renewed_flag daca date_to (last_follover_date) este intre date_from (last_stmt_date+1) si data bancara

modificat 01.11.2019
-am adaugat 2 coloane pe bv_casa_account_set: MGR_ACCRUED_CR_INTRT, MGR_ACCRUED_DR_INTRT --> pentru CUAT-1176
-reprezinta dobanda acumulata inainte de migrare, se vor afisa pe SOF la primul extras daca sunt <>0
-se populeaza doar pe when not mached la insertul pe bv_casa_account_set

modificat 21.11.2019
pentru CUAT-1822 -> numele xml-urilor

modificat 27.11.2019
pentru adhoc, sa se ia data bancara din tabela noastra

modificat 28.11.2019
merge-ul pentru facility_limit -> returna 2 linii pentru un cont
merge-ul pentru initial_balance -> nu facea update pe soldul initial daca nu aveam tranzactii

modificat 06.12.2019
-> am adaugat substr la popularea unor coloane, sa nu dea eroare daca sunt mai multe caractere.

modificat 16.01.2020
pentru CPRD-397 -> la popularea col dr_intrt_rate am comentat conditia rate<>0 sau amt<>0 pentru cond_key=brn_acc (la fel ca la fee)


modificat 05.02.2020
CPRD-665, 667 -> actualizat cu dev(am modificat tabelul bv_casa_account_set, cheia primara este cust_ac_no, am modificat merge-urile)
-la fiecare modificare, am pus comentariul: modificat 05.02.2020

modificat 30.03.2020 (pe test)
pentru CPRD-1401 -> am pus P pe stmt_del_method daca stmt_del_method=I si contul este inchis (am adaugat conditia and stmt_del_method='I')

modificat 30.04.2020 (pe test)
pentru CPRD-1666 -> date_to este gresit pt TD-urile care nu se inchid la maturity_date (motivul este Account Closed dar maturity_date este in trecut/viitor)

modificat 04.05.2020 (pe test)
pentru CPRD-1666 -> pentru TD+AccountClosed -> pe date_to am pus data bancara

modificat 11.06.2020 (pe dev)
pentru CPRD-1930 -> am facut extras cu Account Closed chiar daca contul nu a avut tranzactii

modificat 05.08.2020 (pe dev)
pentru CPRD-2170 -> pentru adhoc nu mai rulez functia pt un singur cont, rulez pentru toate conturile

modificat 30.10.2020 (pe dev)
pentru CPRD-2627 + mail subiect CPRD-2627; data 29.10.2020 -> am luat dr_intrt_final si dr_intrt_addxs_final din tabelul fcbov.BPTB_ORION_IC_RATES

modificat 16.03.2021 (pe dev)
pentru CPRD-3388 -> am modificat update-ul pe STTM_CUST_STMT_CUSTOM sa nu mai faca statusul P pe toate conturile

modificat 01.04.2021 (pe dev)
pentru CPRD-3422 -> am adaugat conditia and a.record_stat='O' cand se fac extrase TD la EOY (sa nu mai faca extrase pt conturile care sunt inchise)

modificat 07.05.2021 ( pe dev )
pentru CREQ-541 si mail: BOVAsig Pending CR 1500 Refresh
Whenever a statement exceeds X transactions then the statement XML is to be generated in a separate folder and not batched together with the other statements.

modificat 30.03.2022
pentru imbunatatire performanta -> se ruleaza greu merge-urile pe coloane trnno_from_last_stmt si future_trn_flag.
       -> am inlocuit merge-urile cu 1 singur

modificat 24.05.2022
pentru CREQ-700 -> am adaugat verificarea daca sunt procese nefinalizate sa nu se mai ruleze EOD si ADHOC in acelasi timp

modificat 03.01.2024
--CPRD 9267 EOD ISSUE

modificat 06.03.2024
--CREQ-883 NEW TEMPLATES 40 41 42 43 (RADU)

*/

if prun_type='adhoc' then
  begin
    select * into wproces from bv_processes a
    where a.pr_type in (1,2)
    and a.pr_status<>10; --adaugat 24.05.2022 - daca sunt procese CASA(batch sau adhoc) nefinalizate -> return CPRD 5772
    return 'There is a process running right now.';
  exception
    when no_data_found then
      null;
  end;
end if;


if pidproces is null then --daca nu dau id de proces, generez unul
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
   wmesaj:='Error, system_type is not TEST, PROD or UAT!'; --system_type trebuie sa fie TEST, PROD sau UAT altfel eroare
  raise exceptie;
end if;

if wsystemparams.system_type='TEST' then
   if pbranch is null then --system_type=TEST si pbranch=null -> eroare
     wmesaj:='Process cant have branch set to null on the TEST enviroment!';
     raise exceptie;
   end if;
else if wsystemparams.system_type='PROD' or wsystemparams.system_type='UAT' then
   if pbranch is not null then--system_type=TEST si pbranch<>null -> eroare
       wmesaj:='Pbranch is not null on the PROD or UAT enviroment!';
       raise exceptie;
   end if;
end if;
end if;

if wsystemparams.fcc_start_date is null then --verific daca data la care incepe sa ruleze pe flex este null
  wmesaj:='bv_system_parameters.FCC_START_DATE is null!';
  raise exceptie;
end if;


--verificari initiale
if prun_type<>'batch' and prun_type<>'adhoc' then
  wmesaj:='Error, prun_type is not batch or adhoc!';
  raise exceptie;
end if;

/*if prun_type='batch' and pcont is not null then
  wmesaj:='Error, prun_type is batch and pcont is not null!';
  raise exceptie;
end if;

if  prun_type='adhoc' and pcont is null then
  wmesaj:='Error, prun_type is adhoc and pcont is null!';
  raise exceptie;
end if;

if  prun_type='adhoc' and pmotiv is null then
  wmesaj:='Error, prun_type is adhoc and pmotiv is null!';
  raise exceptie;
end if;
*/---comentat 05.08.2020 nu mai e nevoie

if prun_type='batch' then
  ---iau data din baza de raportare
  begin
    select * into wsttm_dates_raportare from fcbov.sttm_dates@fcrptprd
     where (1=1)
     and 1= case when wsystemparams.system_type<>'TEST' and branch_code=wsystemparams.ho_branch_code then 1
              when wsystemparams.system_type='TEST' and branch_code=pbranch then 1
              else 0
              end;
    w_today:=wsttm_dates_raportare.today;
    w_prev_bank_date:=nvl(wsttm_dates_raportare.prev_working_day,wsystemparams.fcc_start_date);
    w_next_bank_date:=wsttm_dates_raportare.next_working_day;

    pdate:=w_next_bank_date; --din baza de raportare
    pdate:=pdate-1;
  exception
    when no_data_found then
      wmesaj:='Banking date not found in fcbov.sttm_dates@fcrptprd!';
      raise exceptie;
  end;
else --sunt pe adhoc
  ---iau data bancara de la noi pentru adhoc
  begin
    select * into wbv_sttm_dates from bv_sttm_dates --fcbov.sttm_dates@fcrptprd
     where (1=1)
     and 1= case when wsystemparams.system_type<>'TEST' and branch_code=wsystemparams.ho_branch_code then 1
              when wsystemparams.system_type='TEST' and branch_code=pbranch then 1
              else 0
              end;
    --pentru adhoc, today este prev din tabela noastra
    w_today:=nvl(wbv_sttm_dates.prev_working_day,wsystemparams.fcc_start_date); --wsttm_dates_raportare.today;
    --w_prev_bank_date:=nvl(wsttm_dates_raportare.prev_working_day,wsystemparams.fcc_start_date);
    w_next_bank_date:=wbv_sttm_dates.today; --next bank date este today de la noi--wsttm_dates_raportare.next_working_day;

    pdate:=w_today; --w_next_bank_date; --din baza de raportare
    pdate:=pdate-1;
  exception
    when no_data_found then
      wmesaj:='Banking date not found in bv_sttm_dates!'; --fcbov.sttm_dates@fcrptprd!';
      raise exceptie;
  end;
end if;

if prun_type='batch' then --se folosesc doar la eod
  --populare wvaloare1_capital_disp pentru Auto Rollover (tagul <Td_CaptalDisposalInstruction>)
  begin
    select pr_valoare2_en into wvaloare1_capital_disp from bv_parametrii where pr_nume='TD_CAPITAL_DISP_INSTR' and pr_id=1;
  exception
    when no_data_found then
    wmesaj:='Error, bv_parametrii, no_data_found TD_CAPITAL_DISP_INSTR';
    raise exceptie;
  end;

  --populare wvaloare2_capital_disp pentru Close on Maturity (tagul <Td_CaptalDisposalInstruction>)
  begin
    select pr_valoare2_en into wvaloare2_capital_disp from bv_parametrii where pr_nume='TD_CAPITAL_DISP_INSTR' and pr_id=2;
  exception
    when no_data_found then
    wmesaj:='Error, bv_parametrii, no_data_found TD_CAPITAL_DISP_INSTR';
    raise exceptie;
  end;

  --populare wvaloare1_interest_disp
  begin
    select pr_valoare2_en into wvaloare1_interest_disp from bv_parametrii where pr_nume='TD_INTEREST_DISP_INSTR' and pr_id=1;
  exception
    when no_data_found then
    wmesaj:='Error, bv_parametrii, no_data_found TD_INTEREST_DISP_INSTR';
    raise exceptie;
  end;

  --populare wvaloare2_interest_disp
  begin
    select pr_valoare2_en into wvaloare2_interest_disp from bv_parametrii where pr_nume='TD_INTEREST_DISP_INSTR' and pr_id=2;
  exception
    when no_data_found then
    wmesaj:='Error, bv_parametrii, no_data_found TD_INTEREST_DISP_INSTR';
    raise exceptie;
  end;

  --populare wvaloare3_interest_disp
  begin
    select pr_valoare2_en into wvaloare3_interest_disp from bv_parametrii where pr_nume='TD_INTEREST_DISP_INSTR' and pr_id=3;
  exception
    when no_data_found then
    wmesaj:='Error, bv_parametrii, no_data_found TD_INTEREST_DISP_INSTR';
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

--asta mai avem nevoie, sa stim daca s-a mai rulat pachetul cu data asta
if prun_type='batch' then --am pus pe batch --05.08.2020, la adhoc am facut o verificare mai jos, pt fiecare cont
  begin
    select accset_bank_date,accset_final_stmt_flag into wdataprec, wfinal_flag
    from bv_casa_account_set
    WHERE ( 1 = case when pbranch is null then 1
              when pbranch is not null and BRANCH_CODE=pbranch then 1
              else 0 end)
    /*and (1=case when pcont is null then 1
                when (pcont is not null and pcont=cust_ac_no) then 1
                else 0 end) --pentru adhoc*/
    and current_status_flag='Y'
    and rownum=1;

    --w_today<=wdataprec -> s-a rulat deja, pt adhoc + conditia pcont not null si la data_prec daca are final_flag=Y -> s-a generat extras
    --fac verificarea doar cand avem date pe bv_casa_account_set
    if w_today <= wdataprec /*and (pcont is null or(pcont is not null and wfinal_flag='Y'))*/ then
      wmesaj:='Statement process already runned for '||to_char(w_today,'dd/mm/yyyy');
      raise exceptie;
    end if;
  exception
    when no_data_found then
      wdataprec:=wsystemparams.fcc_start_date; -- to_date(to_char(pdate,'yyyy')||'0101','yyyymmdd');
  end;
end if;
------------------------

--adaugat 05.08.2020 pentru CPRD-2170
if prun_type='adhoc' then

  insert into stg_conturi_adhoc_hist (idproces,
    cont_adhoc,
    branch_code,
    reason,
    status,
    descriere,
    seq_no,
    bank_date,
    date_created,
    created_by)
  select idproces,
    cont_adhoc,
    branch_code,
    reason,
    status,
    descriere,
    seq_no,
    bank_date,
    date_created,
    created_by
  from stg_conturi_adhoc;
  commit;

  sqlstmt:='truncate table stg_conturi_adhoc';
  begin
    execute immediate sqlstmt;
  exception
    when others then
      null;
  end;

  merge into stg_conturi_adhoc c
  using (
    select
    t.cust_ac_no,
    a.branch_code,
    t.seq_no,
    case when t.reason='C' then 'Customer' when t.reason='I' then 'Internal Purpose' else t.reason end as reason,
    case when s.accset_last_stmt_date=w_next_bank_date-1 then 'E'
      when nvl(s.current_status_flag,'N')='N' then 'E'
        else t.status end as status,
    case when s.accset_last_stmt_date=w_next_bank_date-1 then 'The account '||t.cust_ac_no||' has a statement for bank date '||to_char(w_next_bank_date-1,'dd.mm.yyyy') --este today de la noi
        when nvl(s.current_status_flag,'N')='N' then 'Account number '||t.cust_ac_no||' is not in FCBOV'
        else '' end as descriere
    from fcbov.STTM_CUST_STMT_CUSTOM t
    inner join fcbov.sttm_cust_account a on (t.cust_ac_no=a.cust_ac_no)
    left join bv_casa_account_set s on (s.cust_ac_no=t.cust_ac_no)
    where t.status = 'U' AND t.auth_stat ='A' and t.record_stat = 'O' and t.print_mode='I'
  )baza
  on (c.cont_adhoc=baza.cust_ac_no and c.seq_no=baza.seq_no)
  when matched then update
    set idproces=pidproces,
    branch_code=baza.branch_code,
    reason=baza.reason,
    status=baza.status,
    bank_date=w_today,
    descriere=baza.descriere,
    date_created=sysdate,
    created_by=nvl(puser,'admin')
  when not matched then
    insert
    (idproces,
    cont_adhoc,
    branch_code,
    seq_no,
    reason,
    status,
    bank_date,
    descriere,
    date_created,
    created_by)
    values
    (pidproces,
    baza.cust_ac_no,
    baza.branch_code,
    baza.seq_no,
    baza.reason,
    baza.status,
    w_today,
    baza.descriere,
    sysdate,
    nvl(puser,'admin'))
  ;
  commit;

  --update-ul pe fcbov pt conturile cu eroare
  update fcbov.STTM_CUST_STMT_CUSTOM t
  set stmt_status='E', status='P'
  where t.status = 'U'
  and t.auth_stat ='A'
  and t.record_stat = 'O'
  and t.print_mode='I'
  and exists (select 1 from stg_conturi_adhoc c where c.status='E' and c.idproces=pidproces and c.cont_adhoc=t.cust_ac_no and c.seq_no=t.seq_no)
  ;
  commit;
end if;

message_log
(pidproces
,1  --info
,'accounts_set'
,w_today --pdate --sa avem la toate procesele la fel (today din bd raportare)
,'Start with parameters pidproces='||to_char(pidproces) ||' and pdate='||to_char(w_today,'dd/mm/yyyy')
 ||' and pbranch='||pbranch ||' and prun_type='||prun_type--||' and pcont='||pcont ||' and pmotiv='||pmotiv
,puser
,prun_type
,''--pcont
);

if prun_type='batch' then
  --setare vector pentru CASA --- vectorul trebuie sa fie de la today pana la next_working_day -1
  wnr_zile:=w_next_bank_date - w_today; --wnr_zile:=pdate-wdataprec;
  for ii in 1 .. wnr_zile loop --pentru next-1 = today trebuie sa imi puna today in vector => ii trebuie sa fie 0
    wvaloridate.extend;
    wvaloridate(ii):=w_today -1 + ii; ---vectorul de date pentru CASA
  end loop;
  wmaxvalori:=wnr_zile;

  --setare vector pentru TD --- vector trebuie sa fie de la prev +1 pana la today
  wnr_zile:=w_today - w_prev_bank_date;
  for ii in 1..wnr_zile loop --aici trebuie sa plec de la prev + 1
    wvaloridate_td.extend;
    wvaloridate_td(ii):=w_prev_bank_date+ii; ---vectorul de date pentru TD
  end loop;
  wmaxvalori_td:=wnr_zile;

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
end if;

if prun_type='batch' then
begin
select * into wproces from bv_processes a where pr_type=1 and pr_status<>10; --verific daca este proces in procesare
wmesaj:='Account Set already runned';
raise exceptie;
exception
when no_data_found then
  begin
    select * into wproces from bv_processes a
    where a.pr_bank_date=w_today -- wprev_working_day--pdate
    and a.pr_type=1;
    wmesaj:='Account Set process already defined for banking date '|| to_char(w_today,'dd/mm/yyyy')||'!';
    raise exceptie;
    exception
      when no_data_found then
       wproces.pr_id:=pidproces;
       wproces.pr_type:=1;
       wproces.pr_status:=2; -- in procesare
       wproces.pr_bank_date:=w_today; --wprev_working_day;--pdate;
       wproces.pr_errors:=0;
       wproces.pr_started:=sysdate;
       wproces.pr_date_created:=sysdate;
       wproces.pr_created_by:=puser;
       wproces.pr_reason:='EOD';
       wproces.pr_branch:=pbranch;
       wproces.pr_run_type:='batch';
       insert into bv_processes values wproces;
       commit;
 end;
end;
else
    begin
         select * into wproces from bv_processes a --daca se ruleaza in acelasi timp extras pentru acelasi cont
         where a.pr_status<>10 and a.pr_type=2; --and pr_cont_adhoc=pcont; --comentat 04.08.2020
         wmesaj:='Account Set process already runned'; -- defined for account number '|| pcont||'!'; --comentat 04.08.2020
         raise exceptie;
         exception
         when no_data_found then
           wproces.pr_id:=pidproces;
           wproces.pr_type:=2;
           wproces.pr_status:=2; -- in procesare
           wproces.pr_bank_date:=w_today; --wprev_working_day;--pdate;
           wproces.pr_errors:=0;
           wproces.pr_started:=sysdate;
           wproces.pr_date_created:=sysdate;
           wproces.pr_created_by:=puser;
           wproces.pr_cont_adhoc:='';--pcont;
           wproces.pr_reason:='Adhoc';
           wproces.pr_branch:=pbranch;
           wproces.pr_run_type:='adhoc';
           insert into bv_processes values wproces;
           commit;
     end;
end if;

/*
if prun_type='batch' then
    delete from stg_casa_account_set a where a.accset_bank_date <= pdate -7;
else
    delete from stg_casa_account_set a where a.cust_ac_no=pcont;
end if;
commit;
*/

if prun_type='batch' then
  --insert into stg_casa_account_set select * from bv_casa_account_set; --pentru batch
  --commit;
  sqlstmt:='drop table bv_casa_account_set_'||to_char(w_today,'yyyymmdd');--wsttm_dates.prev_working_day
  begin
    execute immediate sqlstmt;
  exception
    when others then
      null;
  end;
  sqlstmt:='create table bv_casa_account_set_'||to_char(w_today,'yyyymmdd')||' as select * from bv_casa_account_set'; --wsttm_dates.prev_working_day
  begin
    execute immediate sqlstmt;
  exception
    when others then
      null;
  end;

  --copie a tabelei fcbov.sttm_cust_account
    sqlstmt:='drop table bv_sttm_cust_account_'||to_char(w_today,'yyyymmdd'); --wsttm_dates.prev_working_day
  begin
    execute immediate sqlstmt;
  exception
    when others then
      null;
  end;
  sqlstmt:='create table bv_sttm_cust_account_'||to_char(w_today,'yyyymmdd')||' as select * from fcbov.sttm_cust_account@fcrptprd'; --wsttm_dates.prev_working_day
  begin
    execute immediate sqlstmt;
  exception
    when others then
      null;
  end;
/*else ---la adhoc nu mai fac nimic, tabelul e salvat la eod
  insert into stg_casa_account_set select * from bv_casa_account_set where cust_ac_no=pcont; --pentru adhoc
  commit;
  */
end if;

if prun_type='batch' then
  sqlstmt:='truncate table STG_DR_INTEREST_PROD';--doar pe batch
  execute immediate sqlstmt;

  insert into stg_dr_interest_prod(prod, process, date_created, ude_id)--doar pt batch
  select prod, pidproces, sysdate, ude_id
  from (
    SELECT DISTINCT PROD, ude_id
    FROM  FCBOV.ICTB_UDEVALS@fcrptprd where (1=1)
    and ude_id IN ('DR_INT_RT_ADD_XS','DR_INT_RATE')
  );
  commit;
end if;

--------------------------------
EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML' ;

--fac current_status_flag=N pentru conturile care nu mai sunt in fcbov
if prun_type='batch' then --pe adhoc nu mai trebuie, e facut update-ul asta de la ultimul eod
  /*update bv_casa_account_set bv
  set --bv.ACCSET_FINAL_STMT_FLAG='N'
  bv.current_status_flag='N',
  bv.ACCSET_DATE_UPDATED=sysdate,
  bv.ACCSET_UPDATED_BY=puser
  where bv.cust_ac_no not in (select ca.cust_ac_no from fcbov.sttm_cust_account@fcrptprd ca where ca.branch_code=bv.branch_code)
  and (1=case when pbranch is null then 1
           when pbranch is not null and bv.branch_code=pbranch then 1
           else 0 end);
  */
  merge into bv_casa_account_set bv --modificat 05.02.2020
  using(
    select cust_ac_no /*,branch_code*/ from bv_casa_account_set
    where current_status_flag='Y' --le iau doar pe cele cu Y, sa nu fac update la fiecare rulare
    minus
    select cust_ac_no/*, branch_code*/ from fcbov.sttm_cust_account@fcrptprd
  )baza
  on (bv.cust_ac_no=baza.cust_ac_no /*and bv.branch_code=baza.branch_code*/)
  when matched then update
  set
    bv.current_status_flag='N', --fac statusul N
    bv.ACCSET_DATE_UPDATED=sysdate,
    bv.ACCSET_UPDATED_BY=puser
  where (1=1)
  and (1=case when pbranch is null then 1
           when pbranch is not null and bv.branch_code=pbranch then 1
           else 0 end);
  commit;
end if;

----------------------------------
if prun_type='batch' then --se face doar pe batch, la adhoc e facut de la ultimul eod
  merge /*+ parallel */  into bv_casa_account_set a
  using(
    select
    ac.BRANCH_CODE,
    ac.CUST_AC_NO,
    ac.AC_DESC,
    ac.CUST_NO,
    ac.CCY,
    ac.ACCOUNT_CLASS,
    ac.RECORD_STAT,
    nvl(ac.ACY_CURR_BALANCE,0) as ACY_CURR_BALANCE,
    ac.ACY_BLOCKED_AMOUNT,
    ac.ACY_ACCRUED_DR_IC,
    ac.ACY_ACCRUED_CR_IC,
    ac.IBAN_AC_NO,
    ac.AC_STMT_DAY,
    ac.AC_STMT_CYCLE,
    cl.description as  CLASS_DESCRIPTION,
    cl.ac_class_type as CLASS_TYPE,
    cl.acc_stmt_type as CLASS_STMT_TYPE,
    cl.acc_stmt_cycle as CLASS_STMT_CYCLE,
    cl.statement_day as CLASS_STMT_DAY,
    cl.record_stat as CLASS_RECORD_STAT,
    cl.overdraft_facility as overdraft_facility,
    ac.ac_open_date,
    cu.DEDUCT_FINAL_WITHOLDING_TAX,
    ac.tod_limit,
    cl.stmt_of_fees_req,
    'N' as future_trn_flag,
    ct.customer_type,
    ac.address1,
    ac.address2,
    ac.address3,
    ac.address4,
    ac.pincode as postal_code,
    cc.description,
    br.branch_name,
    cu.STMT_DEL_METHOD,
    ac.account_type
    from fcbov.sttm_cust_account@fcrptprd ac
    left join fcbov.sttm_account_class@fcrptprd cl on (ac.account_class=cl.account_class)
    left join fcbov.STTM_CUST_ACCOUNT_CUSTOM@fcrptprd cu on (cu.cust_ac_no=ac.cust_ac_no and cu.BRANCH_CODE=ac.BRANCH_CODE)
    left join fcbov.STTM_CUSTOMER@fcrptprd ct on ac.CUST_NO=ct.CUSTOMER_NO
    left join fcbov.sttm_country@fcrptprd cc on cc.country_code=ac.country_code --CYTM_CCY_COUNTRY_MAP_MASTER
    left join fcbov.STTM_BRANCH@fcrptprd br on br.branch_code=ac.branch_code
    where (1=1) /* (1=case when pcont is null then 1
                  when (pcont is not null and pcont=ac.cust_ac_no)then 1
                  else 0 end)*/ --comentat 04.08.2020 --merge-ul se face doar pe batch
    and (1=case when pbranch is null then 1
                when pbranch is not null and ac.branch_code=pbranch then 1
                else 0 end) --conditie pbranch 18.10.2018
  ) baza
  on (baza.cust_ac_no=a.cust_ac_no /*and baza.branch_code=a.branch_code*/)  --modificat 05.02.2020
  when matched then update
  set
  a.branch_code=baza.branch_code, --modificat 05.02.2020
  AC_DESC=baza.ac_desc,
  CUST_NO=baza.cust_no,
  CCY=baza.ccy,
  ACCOUNT_CLASS=baza.account_class,
  RECORD_STAT=baza.record_stat,
  ACY_CURR_BALANCE=baza.ACY_CURR_BALANCE,
  ACY_BLOCKED_AMOUNT=baza.ACY_BLOCKED_AMOUNT,
  ACY_ACCRUED_DR_IC= baza.acy_accrued_dr_ic,
  ACY_ACCRUED_CR_IC=baza.ACY_ACCRUED_CR_IC,
  IBAN_AC_NO=baza.iban_ac_no,
  AC_STMT_DAY=baza.ac_stmt_day,
  AC_STMT_CYCLE=baza.ac_stmt_cycle,
  CLASS_DESCRIPTION=baza.class_description,
  CLASS_TYPE=baza.class_type,
  CLASS_STMT_TYPE=baza.class_stmt_type,
  CLASS_STMT_CYCLE=baza.CLASS_STMT_CYCLE,
  CLASS_STMT_DAY=baza.CLASS_STMT_DAY,
  CLASS_RECORD_STAT=baza.class_record_stat,
  /*ACCSET_LAST_STMT_DATE = case when baza.ac_open_date > wdataprec--to_date('01/01/2000','dd/mm/yyyy')
  and ACCSET_LAST_STMT_DATE = wdataprec--to_date('01/01/2000','dd/mm/yyyy')
  then baza.ac_open_date-1
  else ACCSET_LAST_STMT_DATE end ,*/ --modificat 26.09.2019
  /*ACCSET_LAST_STMT_DATE = case when baza.ac_open_date > wdataprec and ACCSET_LAST_STMT_DATE = wdataprec
                                    then case when baza.account_type='Y' then baza.ac_open_date
                                              else baza.ac_open_date-1
                                         end
                               else ACCSET_LAST_STMT_DATE
                           end , --last_stmt_date
  */ --am inlocuit cu
  ACCSET_LAST_STMT_DATE = case when baza.ac_open_date > ACCSET_LAST_STMT_DATE
                                    then case when baza.account_type='Y' then baza.ac_open_date
                                              else baza.ac_open_date-1
                                         end
                               else ACCSET_LAST_STMT_DATE
                           end , --last_stmt_date

  --ACCSET_LAST_STMT_NUMBER=  ,
  --ACCSET_LAST_TRN_DATE=  ,
  ACCSET_BANK_DATE = w_today, --pdate, --punem today din baza de raportare
  ACCSET_ACC_STMT_FLAG='N',
  ACCSET_CLASS_STMT_FLAG='N',
  ACCSET_TRNNO_STMT_FLAG='N',
  ACCSET_VISA_STMT_FLAG='N',
  ACCSET_FINAL_STMT_FLAG='N',
  DIRECT_MARKETING_OPT_OUT='N',
  ACCSET_CLOSED_STMT_FLAG='N',
  ------TRNNO_FROM_LAST_STMT= 0 , ---comentat 30.03.2022
  --ACCSET_DATE_CREATED=  ,
  --ACCSET_CREATED_BY=  ,
  ACCSET_DATE_UPDATED=sysdate,
  ACCSET_UPDATED_BY=puser,
  DEDUCT_FINAL_WITHOLDING_TAX=baza.DEDUCT_FINAL_WITHOLDING_TAX,
  overdraft_facility=baza.overdraft_facility,
  tod_limit=baza.tod_limit,
  stmt_of_fees_req=baza.stmt_of_fees_req,
  current_status_flag='Y',
  future_trn_flag='N',
  td_renewed_flag='N',
  adhoc_print_flag='N',
  td_eoy_flag='N',
  td_capital_disp_instr='N',
  adhoc_flag='N',
  customer_type=baza.customer_type,
  address1=baza.address1,
  address2=baza.address2,
  address3=baza.address3,
  address4=baza.address4,
  postal_code=baza.postal_code,
  country_desc=baza.description,
  branch_name=baza.branch_name,
  STMT_DEL_METHOD=baza.STMT_DEL_METHOD,
  INTEREST_EARNED=0,
  interest_incurred=0,
  CHARGES_INCURRED=0,
  account_type=baza.account_type
  when not matched then
  insert (
  BRANCH_CODE,
  CUST_AC_NO,
  AC_DESC,
  CUST_NO,
  CCY,
  ACCOUNT_CLASS,
  RECORD_STAT,
  ACY_CURR_BALANCE,
  ACY_BLOCKED_AMOUNT,
  ACY_ACCRUED_DR_IC,
  ACY_ACCRUED_CR_IC,
  IBAN_AC_NO,
  AC_STMT_DAY,
  AC_STMT_CYCLE,
  CLASS_DESCRIPTION,
  CLASS_TYPE,
  CLASS_STMT_TYPE,
  CLASS_STMT_CYCLE,
  CLASS_STMT_DAY,
  CLASS_RECORD_STAT,
  ACCSET_LAST_STMT_DATE,
  ACCSET_LAST_STMT_NUMBER,
  ACCSET_ACC_STMT_FLAG,
  ACCSET_CLASS_STMT_FLAG,
  ACCSET_TRNNO_STMT_FLAG,
  ACCSET_BANK_DATE,
  DIRECT_MARKETING_OPT_OUT,
  ACCSET_DATE_CREATED,
  ACCSET_CREATED_BY,
  DEDUCT_FINAL_WITHOLDING_TAX,
  overdraft_facility,
  tod_limit,
  ACCSET_VISA_STMT_FLAG,
  ACCSET_FINAL_STMT_FLAG,
  ACCSET_CLOSED_STMT_FLAG,
  stmt_of_fees_req,
  current_status_flag,
  future_trn_flag,
  td_renewed_flag,
  adhoc_print_flag,
  td_eoy_flag,
  td_capital_disp_instr,
  TRNNO_FROM_LAST_STMT,
  adhoc_flag,
  customer_type,
  address1,
  address2,
  address3,
  address4,
  postal_code,
  country_desc,
  branch_name,
  STMT_DEL_METHOD,
  INTEREST_EARNED,
  interest_incurred,
  CHARGES_INCURRED,
  account_type,
  MGR_ACCRUED_CR_INTRT, --se populeaza doar la insert, este dobanda acumulata inainte de migrare.
  MGR_ACCRUED_DR_INTRT)
  values
  (baza.BRANCH_CODE,
  baza.CUST_AC_NO,
  baza.AC_DESC,
  baza.CUST_NO,
  baza.CCY,
  baza.ACCOUNT_CLASS,
  baza.RECORD_STAT,
  baza.ACY_CURR_BALANCE,
  baza.ACY_BLOCKED_AMOUNT,
  baza.ACY_ACCRUED_DR_IC,
  baza.ACY_ACCRUED_CR_IC,
  baza.IBAN_AC_NO,
  baza.AC_STMT_DAY,
  baza.AC_STMT_CYCLE,
  baza.CLASS_DESCRIPTION,
  baza.CLASS_TYPE,
  baza.CLASS_STMT_TYPE,
  baza.CLASS_STMT_CYCLE,
  baza.CLASS_STMT_DAY,
  baza.CLASS_RECORD_STAT,
  /*case when baza.ac_open_date >= wdataprec then baza.ac_open_date-1
  else wsystemparams.fcc_start_date - 1 end, -- as last_statement_date,
  */--modificat 26.09.2019
  /*case when baza.ac_open_date >= wdataprec
         then case when baza.account_type='Y' then baza.ac_open_date
                   else baza.ac_open_date-1
              end
       else wsystemparams.fcc_start_date - 1
  end, --last_stmt_date
  */
  --aici nu aveam nevoie de data precedenta, suntem pe insert, asta inseamna ca punem ori data migrarii ori data deschiderii
  case when baza.ac_open_date >= wsystemparams.fcc_start_date
         then case when baza.account_type='Y' then baza.ac_open_date
                   else baza.ac_open_date-1
              end
       else wsystemparams.fcc_start_date - 1
  end, --last_stmt_date
  0,  --LAST_STMT_NUMBER
  'N', --ACCSET_ACC_STMT_FLAG
  'N', --ACCSET_CLASS_STMT_FLAG
  'N', --ACCSET_TRNNO_STMT_FLAG
  w_today, -- pdate, --ACCSET_BANK_DATE
  'N', -- DIRECT_MARKETING_OPT_OUT='N'
  sysdate, --date_created
  puser,
  baza.DEDUCT_FINAL_WITHOLDING_TAX,
  baza.overdraft_facility,
  baza.tod_limit,
  'N',
  'N',
  'N',
  baza.stmt_of_fees_req,
  'Y', --as current_status_flag
  'N',  -- as future_trn_flag
  'N', --td_renewed_flag
  'N', --adhoc_print_flag
  'N', --td_eoy_flag
  'N', --td_capital_disp_instr
  0 ,--TRNNO_FROM_LAST_STMT
  'N', --adhoc_flag
  baza.customer_type,
  baza.address1,
  baza.address2,
  baza.address3,
  baza.address4,
  baza.postal_code,
  baza.description,
  baza.branch_name,
  baza.STMT_DEL_METHOD,
  0, --INTEREST_EARNED
  0,  --interest_incurred
  0, --CHARGES_INCURRED
  baza.account_type,
  baza.ACY_ACCRUED_CR_IC, --mgr_accrued_cr_intrt
  baza.ACY_ACCRUED_DR_IC --mgr_accrued_dr_intrt
  );
  commit;
end if;

--pentru Term Deposit
if prun_type='batch' then
  /*
  for ii in 1 .. wmaxvalori_td
  loop
    merge into bv_casa_account_set a
    using (select maturity_date
        , INTEREST_RATE
        , AUTO_ROLLOVER
        , MOVE_INT_TO_UNCLAIMED
        , acc
        , last_rollover_date
        , close_on_maturity
        , rollover_type
        , case when last_rollover_date is not null--=pdata
        then
            --actualizat cu mail-ul de la Teo Macovei - Certificate of Fixed Deposit
            case when nvl(roll_tenor_days,orig_tenor_days)>0 and nvl(roll_tenor_months,orig_tenor_months)>0 and nvl(roll_tenor_years,orig_tenor_years)>0 then nvl(roll_tenor_years,orig_tenor_years) ||' year/s, '||nvl(roll_tenor_months,orig_tenor_months)||' month/s, '||nvl(roll_tenor_days,orig_tenor_days)||' day/s'
            when nvl(roll_tenor_days,orig_tenor_days)>0 and nvl(roll_tenor_months,orig_tenor_months)>0  then nvl(roll_tenor_months,orig_tenor_months)||' month/s, '||nvl(roll_tenor_days,orig_tenor_days)||' day/s'
            when nvl(roll_tenor_days,orig_tenor_days)>0 and  nvl(roll_tenor_years,orig_tenor_years)>0 then nvl(roll_tenor_years,orig_tenor_years) ||' year/s, '||nvl(roll_tenor_days,orig_tenor_days)||' day/s'
            when nvl(roll_tenor_months,orig_tenor_months)>0 and nvl(roll_tenor_years,orig_tenor_years)>0 then nvl(roll_tenor_years,orig_tenor_years) ||' year/s, '||nvl(roll_tenor_months,orig_tenor_months)||' month/s'
            when nvl(roll_tenor_years,orig_tenor_years)>0 then nvl(roll_tenor_years,orig_tenor_years) ||' year/s'
            when nvl(roll_tenor_months,orig_tenor_months)>0  then nvl(roll_tenor_months,orig_tenor_months)||' month/s'
            when nvl(roll_tenor_days,orig_tenor_days)>0  then nvl(roll_tenor_days,orig_tenor_days)||' day/s'
            else ''
            end
        else
           case when orig_tenor_days>0 and orig_tenor_months>0 and orig_tenor_years>0 then orig_tenor_years ||' year/s, '||orig_tenor_months||' month/s, '||orig_tenor_days||' day/s'
            when orig_tenor_days>0 and orig_tenor_months>0  then orig_tenor_months||' month/s, '||orig_tenor_days||' day/s'
            when orig_tenor_days>0 and  orig_tenor_years>0 then orig_tenor_years ||' year/s, '||orig_tenor_days||' day/s'
            when orig_tenor_months>0 and orig_tenor_years>0 then orig_tenor_years ||' year/s, '||orig_tenor_months||' month/s'
            when orig_tenor_years>0 then orig_tenor_years ||' year/s'
            when orig_tenor_months>0  then orig_tenor_months||' month/s'
            when orig_tenor_days>0  then orig_tenor_days||' day/s'
            else ''
            end
        end as term_period
        , int_start_date
        , old_mat_date as date_from
        , brn
        from  fcbov.ICTMS_ACC@fcrptprd
        left join
        (
          select * from (
            select t.acc ac_no,t.brn brn_code,t.old_mat_date,row_number() over (partition by t.acc,t.brn order by t.seqno desc) as rn
             from  fcbov.ICTM_TD_CLOSURE_RENEW@fcrptprd t
          )where rn=2
        ) on (acc=ac_no and brn_code=brn)

        where (1=case when pcont is null then 1
                      when (pcont is not null and acc=pcont)then 1
                      else 0  end)
        and (1=case when pbranch is null then 1
                    when pbranch is not null and brn=pbranch then 1
                    else 0 end) --conditie pbranch 18.10.2018
    ) baza
    on(a.cust_ac_no=baza.acc and a.branch_code=baza.brn)
    when matched then update
    set a.td_maturity_date=baza.maturity_date,
    a.td_cr_interest_rate=baza.INTEREST_RATE,
    --a.td_capital_disp_instr=baza.AUTO_ROLLOVER, --se populeaza in functie de td_auto_rollover si td_close_on_maturity
    a.td_auto_rollover=baza.AUTO_ROLLOVER,
    a.td_close_on_maturity=baza.close_on_maturity,
    --a.td_interest_disp_instr=baza.MOVE_INT_TO_UNCLAIMED, -- se populeaza in functie de MOVE_INT_TO_UNCLAIMED, td_rollover_type
    a.td_MOVE_INT_TO_UNCLAIMED=baza.MOVE_INT_TO_UNCLAIMED,
    a.td_rollover_type=baza.rollover_type,
    a.last_rollover_date=baza.last_rollover_date,
    a.td_renewed_flag=case when baza.last_rollover_date=wvaloridate_td(ii) then 'Y'
                           when baza.maturity_date=wvaloridate_td(ii) and baza.auto_rollover='Y' then 'Y' --modificat 02.10.2019 --CUAT-608
                           else td_renewed_flag end, --baza.last_rollover_date=pdate
    a.accset_last_stmt_date=case when baza.last_rollover_date=wvaloridate_td(ii) then nvl(baza.date_from ,accset_last_stmt_date)
                                 --cred ca trebuie si asta
                                 when baza.maturity_date=wvaloridate_td(ii) and baza.auto_rollover='Y' then nvl(baza.date_from ,accset_last_stmt_date)
                                 else accset_last_stmt_date end, --last_stmt_date --pentru CUAT-608 --date_from
    a.td_term_period=baza.term_period,
    a.td_start_date=baza.int_start_date --pentru CUAT-608
    where a.current_status_flag='Y'
    --and a.td_maturity_date is not null --pentru TD ----
    ;
    commit;

    --verific daca in vectorul de date este ultima zi din an pentru TD
    update bv_casa_account_set a
    set a.td_eoy_flag='Y'
    where (1=1)
    and a.current_status_flag='Y'
    and (1=case when pbranch is null then 1
                when pbranch is not null and a.branch_code=pbranch then 1
                else 0 end)
    and a.td_maturity_date is not null --pentru TD
    and wvaloridate_td(ii)=to_date('31/12/'||to_char(wvaloridate_td(ii),'yyyy'),'dd/mm/yyyy');
    commit;

  end loop;
 */ ----am inlocuit cu urm merge-uri:

 merge /*+ parallel */ into bv_casa_account_set a
    using (select maturity_date
        , INTEREST_RATE
        , AUTO_ROLLOVER
        , MOVE_INT_TO_UNCLAIMED
        , acc
        , last_rollover_date
        , close_on_maturity
        , rollover_type
        , case when last_rollover_date is not null
        then
           --actualizat cu mail-ul de la Teo Macovei - Certificate of Fixed Deposit
           case when nvl(roll_tenor_days,orig_tenor_days)>0 and nvl(roll_tenor_months,orig_tenor_months)>0 and nvl(roll_tenor_years,orig_tenor_years)>0 then nvl(roll_tenor_years,orig_tenor_years) ||' year/s, '||nvl(roll_tenor_months,orig_tenor_months)||' month/s, '||nvl(roll_tenor_days,orig_tenor_days)||' day/s'
                when nvl(roll_tenor_days,orig_tenor_days)>0 and nvl(roll_tenor_months,orig_tenor_months)>0  then nvl(roll_tenor_months,orig_tenor_months)||' month/s, '||nvl(roll_tenor_days,orig_tenor_days)||' day/s'
                when nvl(roll_tenor_days,orig_tenor_days)>0 and  nvl(roll_tenor_years,orig_tenor_years)>0 then nvl(roll_tenor_years,orig_tenor_years) ||' year/s, '||nvl(roll_tenor_days,orig_tenor_days)||' day/s'
                when nvl(roll_tenor_months,orig_tenor_months)>0 and nvl(roll_tenor_years,orig_tenor_years)>0 then nvl(roll_tenor_years,orig_tenor_years) ||' year/s, '||nvl(roll_tenor_months,orig_tenor_months)||' month/s'
                when nvl(roll_tenor_years,orig_tenor_years)>0 then nvl(roll_tenor_years,orig_tenor_years) ||' year/s'
                when nvl(roll_tenor_months,orig_tenor_months)>0  then nvl(roll_tenor_months,orig_tenor_months)||' month/s'
                when nvl(roll_tenor_days,orig_tenor_days)>0  then nvl(roll_tenor_days,orig_tenor_days)||' day/s'
                else ''
           end
        else
           case when orig_tenor_days>0 and orig_tenor_months>0 and orig_tenor_years>0 then orig_tenor_years ||' year/s, '||orig_tenor_months||' month/s, '||orig_tenor_days||' day/s'
                when orig_tenor_days>0 and orig_tenor_months>0  then orig_tenor_months||' month/s, '||orig_tenor_days||' day/s'
                when orig_tenor_days>0 and  orig_tenor_years>0 then orig_tenor_years ||' year/s, '||orig_tenor_days||' day/s'
                when orig_tenor_months>0 and orig_tenor_years>0 then orig_tenor_years ||' year/s, '||orig_tenor_months||' month/s'
                when orig_tenor_years>0 then orig_tenor_years ||' year/s'
                when orig_tenor_months>0  then orig_tenor_months||' month/s'
                when orig_tenor_days>0  then orig_tenor_days||' day/s'
                else ''
            end
        end as term_period
        , int_start_date
        , brn
        from  fcbov.ICTMS_ACC@fcrptprd
        where (1=1)
        and (1=case when pbranch is null then 1
                    when pbranch is not null and brn=pbranch then 1
                    else 0 end) --conditie pbranch 18.10.2018
    ) baza
    on(a.cust_ac_no=baza.acc and a.branch_code=baza.brn)--aici las asa, cheia in ictms_acc este brn,acc --verificat 05.02.2020
    when matched then update
    set a.td_maturity_date=baza.maturity_date,
        a.td_cr_interest_rate=baza.INTEREST_RATE,
        a.td_auto_rollover=baza.AUTO_ROLLOVER,
        a.td_close_on_maturity=baza.close_on_maturity,
        a.td_MOVE_INT_TO_UNCLAIMED=baza.MOVE_INT_TO_UNCLAIMED,
        a.td_rollover_type=baza.rollover_type,
        a.last_rollover_date=baza.last_rollover_date,
        a.td_term_period=baza.term_period,
        a.td_start_date=baza.int_start_date --pentru CUAT-608
    where a.current_status_flag='Y'
    and a.account_type='Y' --conditie pentru TD --adaugata 17.10.2019
    ;
    commit;

    for ii in 1 .. wmaxvalori_td --ne trebuie vectorul doar pt setarea flagului td_eoy_flag
      loop
        --verific daca in vectorul de date este ultima zi din an pentru TD
        update bv_casa_account_set a
        set a.td_eoy_flag='Y'
        where (1=1)
        and a.current_status_flag='Y'
        and a.record_stat='O' --adaugat 01.04.2021 pentru CPRD-3422 -- sa fac extras doar pentru conturile deschise
        and (1=case when pbranch is null then 1
                    when pbranch is not null and a.branch_code=pbranch then 1
                    else 0 end)
        and a.account_type='Y' --conditie pentru TD --adaugata 17.10.2019
        and wvaloridate_td(ii)=to_date('31/12/'||to_char(wvaloridate_td(ii),'yyyy'),'dd/mm/yyyy');
        commit;
    end loop;

  --populare td_capital_disp_instr
  /*update bv_casa_account_set bv
  set bv.td_capital_disp_instr=case when nvl(bv.td_auto_rollover,'N')='Y' then wvaloare1_capital_disp||'.'
                                    when nvl(bv.td_close_on_maturity,'N')='Y'
                                    then wvaloare2_capital_disp||' '||--(select offset_acc from fcbov.ICTMS_TDPAYOUT_DETAILS where payout_component='P' and acc=bv.cust_ac_no)
                                    --(select offset_acc from ( select offset_acc,acc,brn,seqno,row_number() over(partition by acc,brn order by seqno desc) rn
                                    --from fcbov.ICTMS_TDPAYOUT_DETAILS@fcrptprd t where payout_component='P')t where rn=1 and t.acc=bv.cust_ac_no)
                                    (select  LISTAGG(t.offset_acc||' ('||t.percentage||'%)',', ') WITHIN GROUP (ORDER BY t.seqno)--modificat 09.09.2019
                                    from FCBOV.ICTMS_TDPAYOUT_DETAILS@fcrptprd t where t.payout_component='P' and bv.cust_ac_no=t.acc)||'.'
                                    else ''
                                    end
  where (1=case when pbranch is null then 1
                when pbranch is not null and bv.branch_code=pbranch then 1
                else 0 end)
  --and bv.td_maturity_date is not null --pentru TD
  and bv.account_type='Y' --conditie pentru TD --adaugata 17.10.2019
  and bv.current_status_flag='Y';
  */ ---am inlocuit cu urm. merge

  merge /*+ parallel */ into bv_casa_account_set bv --modificat 05.02.2020
  using (
    select  bv.cust_ac_no
          /*, bv.branch_code*/
          , LISTAGG(t.offset_acc||' ('||t.percentage||'%)',', ') WITHIN GROUP (ORDER BY t.seqno) as rezultat
    from bv_casa_account_set bv
    left join FCBOV.ICTMS_TDPAYOUT_DETAILS@fcrptprd t on(bv.cust_ac_no=t.acc and bv.branch_code=t.brn and t.payout_component='P')
    where (1=1)
    and bv.account_type='Y' --conditie pentru TD --adaugata 17.10.2019
    and bv.current_status_flag='Y'
    group by /*bv.branch_code,*/bv.cust_ac_no
  )baza
  on (bv.cust_ac_no=baza.cust_ac_no /*and bv.branch_code=baza.branch_code*/)
  when matched then update
  set bv.td_capital_disp_instr = substr( case when nvl(bv.td_auto_rollover,'N')='Y' then wvaloare1_capital_disp||'.'
                                              when nvl(bv.td_close_on_maturity,'N')='Y' then wvaloare2_capital_disp||' '||baza.rezultat||'.'
                                              else ''
                                        end ,1,255)
  where (1=case when pbranch is null then 1
                when pbranch is not null and bv.branch_code=pbranch then 1
                else 0 end)
  and bv.account_type='Y' --conditie pentru TD --adaugata 17.10.2019
  and bv.current_status_flag='Y';
  commit;

  --populare td_interest_disp_instr
  update bv_casa_account_set bv
  set bv.td_interest_disp_instr=substr(case when nvl(td_MOVE_INT_TO_UNCLAIMED,'N')='Y' then wvaloare1_interest_disp||'.'
                                           when nvl(bv.td_auto_rollover,'N')='Y' and td_rollover_type='I' then wvaloare2_interest_disp||'.'
                                           when td_rollover_type='P' and (nvl(bv.td_auto_rollover,'N')='Y' or nvl(bv.td_close_on_maturity,'N')='Y')
                                                then wvaloare3_interest_disp||' '||--(select offset_acc from fcbov.ICTMS_TDPAYOUT_DETAILS where payout_component='I' and acc=bv.cust_ac_no)
                                                --(select offset_acc from ( select offset_acc,acc,brn,seqno,row_number() over(partition by acc,brn order by seqno desc) rn
                                                --from fcbov.ICTMS_TDPAYOUT_DETAILS@fcrptprd t where payout_component='I')t where rn=1 and t.acc=bv.cust_ac_no)
                                                (select  LISTAGG(t.offset_acc||' ('||t.percentage||'%)',', ') WITHIN GROUP (ORDER BY t.seqno)--modificat 09.09.2019
                                                from FCBOV.ICTMS_TDPAYOUT_DETAILS@fcrptprd t where t.payout_component='I' and bv.cust_ac_no=t.acc)||'.'
                                            when bv.td_rollover_type='S' AND bv.td_MOVE_INT_TO_UNCLAIMED='N'  --adaugata in 09.09.2019
                                            AND NOT EXISTS (SELECT 1 FROM  FCBOV.ICTMS_TDPAYOUT_DETAILS@fcrptprd C where C.payout_component='I' and bv.cust_ac_no=C.acc)
                                                then wvaloare3_interest_disp||' '||
                                                (select  LISTAGG(t.offset_acc||' ('||t.percentage||'%)',', ') WITHIN GROUP (ORDER BY t.seqno)
                                                from FCBOV.ICTMS_TDPAYOUT_DETAILS@fcrptprd t where t.payout_component='P' and bv.cust_ac_no=t.acc)||'.'
                                           when bv.td_rollover_type='S' AND bv.td_MOVE_INT_TO_UNCLAIMED='N' then wvaloare3_interest_disp||' '|| --adaugat in 09.09.2019
                                                (select  LISTAGG(t.offset_acc||' ('||t.percentage||'%)',', ') WITHIN GROUP (ORDER BY t.seqno)
                                                from FCBOV.ICTMS_TDPAYOUT_DETAILS@fcrptprd t where t.payout_component='I' and bv.cust_ac_no=t.acc)||'.'
                                           else ''
                                       end,1,255)
  where (1=case when pbranch is null then 1
                when pbranch is not null and bv.branch_code=pbranch then 1
                else 0 end)
  and bv.account_type='Y' --conditie pentru TD --adaugata 17.10.2019
  and bv.current_status_flag='Y';
  commit;

  merge into bv_casa_account_set bv --modificat 05.02.2020
  using(
    select max(nvl(t.value_dt,t.trn_dt)) date_max, t.ac_no/*,t.branch_code*/
    from stg_trn_daily_log t
    inner join bv_casa_account_set s on (s.cust_ac_no=t.ac_no /*and s.branch_code=t.branch_code*/)
    where (1=1)
    and s.account_type='Y' --conditie pentru TD --adaugata 17.10.2019
    and nvl(s.current_status_flag,'N')='Y'
    and 1=case when t.trn_code='TLQ' then 1
               when t.trn_code='ITS' then 1
               when t.trn_code='ATL' then 1
               else 0 end --fac Y daca gasesc anumite tranzactii
    and s.last_rollover_date between s.accset_last_stmt_date +1 and w_today  --adaugat+1 pe 28.10
    group by t.ac_no/*,t.branch_code*/
  )baza
  on (baza.ac_no=bv.cust_ac_no /*and baza.branch_code=bv.branch_code*/)
  when matched then update
  set bv.td_renewed_flag='Y'
  where (1=case when pbranch is null then 1
                  when pbranch is not null and bv.branch_code=pbranch then 1
                  else 0 end)
  and bv.account_type='Y' --conditie pentru TD --adaugata 17.10.2019
  and nvl(bv.current_status_flag,'N')='Y';
  commit;

--else--prun_type=adhoc --comentat 26.09.2019 --extrasele TD nu se genereaza cu adhoc
end if;


if prun_type='batch' then
    --am inlocuit merge-urile astea pt trnno_from_last_stmt si future_trn_flag cu unul --30.03.2022
    -- setez nr de tranzactii pentru fiecare cont, trebuie si pt TD sa decid daca generez extras cu motiv: Account Closed
    /*merge into bv_casa_account_set a --modificat 05.02.2020
    using(
      select ac_no, count(*) nrtrn from (
        select ac_no, trn_dt from
        (select cust_ac_no, accset_last_stmt_date, account_type
          from bv_casa_account_set ) acc,
        (select ac_no, TRN_DT, value_dt
          from bv_all_ac_entries a
          where (1=1)
          and dont_showin_stmt='N' --and IC_BAL_INCLUSION='Y' --comentat 18.04.2019 --CSIT-4392
          and TRN_CODE<>'RVL'
          and TRN_CODE<>'REV'--adaugate 10.06.2019 --CGST-1332
          and trn_code<>'MGR' --nu iau in considerare nici tranzactia de migrare
        ) stm
        where (1=1)
        and acc.cust_ac_no=stm.ac_no
        and (case when nvl(acc.account_type,'N')<>'Y' then stm.trn_dt
                  else nvl(stm.value_dt,stm.trn_dt)
             end) > acc.accset_last_stmt_date -----and trn_dt(pt CASA) sau value_dt (pt TD) > accset_last_stmt_date
        and (1= case when nvl(acc.account_type,'N')<>'Y' and stm.trn_dt <= w_next_bank_date - 1 then 1 --pt CASA
                     when nvl(acc.account_type,'N')='Y' and nvl(stm.value_dt,stm.trn_dt) <= w_today then 1 --pt TD
                     else 0
                 end )-----and trn_dt(pt CASA) sau value_dt (pt TD) <= next_working_day-1 (pt CASA) sau today (pt TD) din baza de raportare
      ) group by ac_no
    ) baza
    on (a.cust_ac_no=baza.ac_no )
    when matched then update
    set a.trnno_from_last_stmt=nrtrn
    where (1=case when pbranch is null then 1
                  when pbranch is not null and a.branch_code=pbranch then 1
                  else 0 end) --conditie pbranch 18.10.2018
    and a.current_status_flag='Y';
    commit;
    ---------------------------------------------
    --setez flagul ca are tranzactii in viitor, la fel, trebuie si pt TD
    merge into bv_casa_account_set a --modificat 05.02.2020
      using(
        select ac_no, count(*) nrtrn from (
          select ac_no, trn_dt from
          (select cust_ac_no, accset_last_stmt_date,account_type
            from bv_casa_account_set ) acc,
          (select ac_no, TRN_DT , value_dt
            from BV_ALL_AC_ENTRIES a
            where (1=1)
            and dont_showin_stmt='N' --and IC_BAL_INCLUSION='Y' --comentat 18.04.2019 --CSIT-4392
            and TRN_CODE<>'RVL'
            and TRN_CODE<>'REV'--adaugate 10.06.2019 --CGST-1332
            and trn_code<>'MGR' --nu iau in considerare nici tranzactia de migrare
          ) stm
          where (1=1)
          and acc.cust_ac_no=stm.ac_no
          and (1= case when nvl(acc.account_type,'N')<>'Y' and stm.trn_dt > w_next_bank_date - 1 then 1 --pt CASA
                       when nvl(acc.account_type,'N')='Y' and nvl(stm.value_dt,stm.trn_dt) > w_today then 1 --pt TD
                       else 0
                   end ) --and trn_dt(pt CASA) sau value_dt (pt TD) <= next_working_day-1 (pt CASA) sau today (pt TD) din baza de raportare
        ) group by ac_no
      ) baza
      on (a.cust_ac_no=baza.ac_no  )
      when matched then update
      set a.future_trn_flag='Y'
      where (1=case when pbranch is null then 1
                    when pbranch is not null and a.branch_code=pbranch then 1
                    else 0 end)--conditie pbranch 18.10.2018
      and nvl(a.current_status_flag,'N')='Y';
      */
    ---------------------------------------------
    --adaugat 30.03.2022
    merge /*+ parallel */ into bv_casa_account_set a
    using(
      select ac_no--, count(*) nrtrn
      ,sum(trn_curenta) nr_trn
      ,sum(case when trn_curenta=0 then 1 else 0 end) trn_viitor
      from (
        select  stm.ac_no, stm.trn_dt
        ,case when nvl(acc.account_type,'N')<>'Y' and stm.trn_dt <= w_next_bank_date - 1 then 1 --pt CASA
              when nvl(acc.account_type,'N')='Y' and nvl(stm.value_dt,stm.trn_dt) <= w_today then 1 --pt TD
         else 0 end  trn_curenta
        from bv_casa_account_set acc
        inner join stg_trn_daily_log stm  on acc.cust_ac_no=stm.ac_no
          where (1=1)
          and nvl(stm.delete_stat,'N')<>'D'
          and nvl(stm.balance_upd,'N')='U'
          and stm.dont_showin_stmt='N'
          and stm.TRN_CODE<>'RVL'
          and stm.TRN_CODE<>'REV'
          and stm.trn_code<>'MGR'
        and (case when nvl(acc.account_type,'N')<>'Y' then stm.trn_dt
                  else nvl(stm.value_dt,stm.trn_dt)
             end) > acc.accset_last_stmt_date
      ) group by ac_no
    ) baza
    on (a.cust_ac_no=baza.ac_no)
    when matched then update
    set a.trnno_from_last_stmt= a.trnno_from_last_stmt + nr_trn
    ,a.future_trn_flag = case when trn_viitor>0 then 'Y' else 'N' end --fac  update si pe flagul asta, sa nu mai am 2 merge-uri
    where (1=case when pbranch is null then 1
                  when pbranch is not null and a.branch_code=pbranch then 1
                  else 0 end) --conditie pbranch 18.10.2018
    and a.current_status_flag='Y';

    commit;


    merge into bv_casa_account_set a
    using(--select b.account_class, b.stmt_trnno_limit from bv_acc_class_param b
           select b.account_class,b.stmt_trnno_limit
           from bv_trn_limit_params b
           where b.status=1 and b.end_date is null
          ) baza
    on (a.account_class=baza.account_class )
    when matched then update
    set a.accset_trnno_stmt_flag='Y'
    where a.trnno_from_last_stmt >= baza.stmt_trnno_limit
    and (1=case when pbranch is null then 1
                when pbranch is not null and a.branch_code=pbranch then 1
                else 0 end) --conditie pbranch 18.10.2018
    and nvl(a.account_type,'N')<>'Y' --fara TD --adaugata 17.10.2019
    and nvl(a.current_status_flag,'N')='Y';
    commit;

    update bv_casa_account_set a
    set a.accset_trnno_stmt_flag='Y'
    where a.trnno_from_last_stmt >= wdeftrnno
    and account_class not in
    (select b.account_class
          from bv_trn_limit_params b --bv_acc_class_param b
          where b.status=1 and b.end_date is null
    )
    and a.current_status_flag='Y'
    and (1=case when pbranch is null then 1
                when pbranch is not null and a.branch_code=pbranch then 1
                else 0 end) --conditie pbranch 18.10.2018
    and nvl(a.account_type,'N')<>'Y'; --fara TD --adaugata 17.10.2019
    commit;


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

      select trim(to_char(wvaloridate(ii), 'Day','NLS_DATE_LANGUAGE=English')) into wday_in_week_char from dual; --sysdate --pdate --

      --nu mai avem nevoie de insertul asta !!!!
      insert into bv_temp(coloana1,creat_la) values(wday_in_week_char, sysdate);
      commit;

      case wday_in_week_char
        when 'Sunday'    then wday_in_week:=1;
        when 'Monday'    then wday_in_week:=2;
        when 'Tuesday'   then wday_in_week:=3;
        when 'Wednesday' then wday_in_week:=4;
        when 'Thursday'  then wday_in_week:=5;
        when 'Friday'    then wday_in_week:=6;
        when 'Saturday'  then wday_in_week:=7;
      else null;
      end case;

      --setes Y pentru account_class din tabel daca wday este day_in_month
      merge into bv_casa_account_set a
      using (select b.account_class, b.day_in_month, b.stmt_freq
            from bv_trn_limit_params  b
            where b.stmt_freq='A'
            and b.status=1
            and b.end_date is null) baza
      on (a.account_class=baza.account_class and wday=baza.day_in_month)
      when matched then update
      set
      a.accset_class_stmt_flag='Y'
      where a.current_status_flag='Y'
      and (1=case when pbranch is null then 1
                  when pbranch is not null and a.branch_code=pbranch then 1
                  else 0 end)
      and a.record_stat='O'
      and nvl(a.account_type,'N')<>'Y' --fara TD --adaugata 17.10.2019
      and baza.stmt_freq='A' and mod(wmonth - a.class_stmt_day, 12)=0;
      commit;

      update bv_casa_account_set a
      set a.accset_class_stmt_flag='Y'
      where (1=1)
      and a.record_stat='O' --sa se seteze doar pentru conturile deschise
      and a.class_record_stat='O'
      and a.class_stmt_cycle is not null
      and
      (1=case when class_stmt_cycle ='D' then 1
              when (class_stmt_cycle ='Q' and  mod(wmonth - class_stmt_day, 3)= 0 and weom='1') then 1
              when (class_stmt_cycle='M' and (class_stmt_day=wday or (class_stmt_day=31 and weom='1') or (wmonth=2 and class_stmt_day in (29,30,31) and weom='1'))) then 1
              when (class_stmt_cycle='A' and mod(wmonth - class_stmt_day, 12)=0 and weom='1'
                      and a.account_class not in
                        (select b.account_class --nu generez extras la sfarsitul lunii daca se genereaza in alta zi din decembrie
                        from bv_trn_limit_params b
                        where b.status=1 and b.end_date is null and b.stmt_freq='A')
                   ) then 1
              when (class_stmt_cycle='S' and mod(wmonth - class_stmt_day, 6)=0 and weom='1') then 1
              when (class_stmt_cycle='F' and class_stmt_day=wday_in_week and wvaloridate(ii)-accset_last_stmt_date>=14) then 1
              ---when (class_stmt_cycle='S' and mod(wmonth - class_stmt_day, 6)=0 and weom='1') then 1  ---se repeta
              when (class_stmt_cycle='W' and class_stmt_day=wday_in_week) then 1
              else 0 end
      )
      and a.current_status_flag='Y'
      and (1=case when pbranch is null then 1
                  when pbranch is not null and a.branch_code=pbranch then 1
                  else 0 end) --conditie pbranch 18.10.2018
      and nvl(a.account_type,'N')<>'Y'; --fara TD --adaugata 17.10.2019

      commit;
      ----------------------------
      update bv_casa_account_set a
      set a.accset_acc_stmt_flag='Y'
      where (1=1)
      and a.record_stat='O'
      and a.ac_stmt_cycle is not null
      and
      (1=case when ac_stmt_cycle ='D' then 1
              when (ac_stmt_cycle ='Q' and  mod(wmonth - ac_stmt_day, 3)= 0 and weom='1') then 1
              when (ac_stmt_cycle='M' and (ac_stmt_day=wday or (ac_stmt_day=31 and weom='1') or (wmonth=2 and ac_stmt_day in (29,30,31) and weom='1'))) then 1
              when (ac_stmt_cycle='A' and mod(wmonth - ac_stmt_day, 12)=0 and weom='1') then 1
              when (ac_stmt_cycle='S' and mod(wmonth - ac_stmt_day, 6)=0 and weom='1') then 1
              when (ac_stmt_cycle='F' and ac_stmt_day=wday_in_week and wvaloridate(ii)-accset_last_stmt_date>=14) then 1
              --when (ac_stmt_cycle='S' and mod(wmonth - ac_stmt_day, 6)=0 and weom='1') then 1 --se repeta
              when (ac_stmt_cycle='W' and ac_stmt_day=wday_in_week) then 1
              else 0 end
      )
      and a.current_status_flag='Y'
      and (1=case when pbranch is null then 1
                  when pbranch is not null and a.branch_code=pbranch then 1
                  else 0 end) --conditie pbranch 18.10.2018
      and nvl(a.account_type,'N')<>'Y'; --fara TD --adaugata 17.10.2019

      commit;
    end loop;
    --------------------------------------------------------
    update bv_casa_account_set a --modificat 11.06.2020 pentru CPRD-1930
    set a.accset_closed_stmt_flag='Y'--se seteaza si pt TD (daca are tranzactii + fara trn in viitor)
    where (1=1)
    and nvl(a.record_stat,'N')='C'
    --and nvl(a.trnno_from_last_stmt,0) <> 0 --comentat 11.06.2020
    and nvl(a.current_status_flag,'N')='Y'
    and nvl(a.future_trn_flag,'N') <> 'Y'
    and not exists (
      with ultimul_extras as (select * from (select row_number() over (partition by bv_Account_number order by bv_stmt_number desc,bv_date_created desc) rn,s.*
                                             from bv_statements s
                                            )where rn=1
                             )
      select 1 from ultimul_extras s where s.bv_account_number=a.cust_ac_no and s.bv_stmt_reason='Account Closed') --ultimul extras nu a avut motivul Account Closed
    and (1=case when pbranch is null then 1
                  when pbranch is not null and a.branch_code=pbranch then 1
                  else 0 end); --conditie pbranch 18.10.2018
    commit;

end if;
---------------------------------------------------------
--populez flagul adhoc_print_flag cu Y
if prun_type='batch' then
  merge into bv_casa_account_set bv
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
  on (bv.cust_ac_no=baza.cust_ac_no)-- trebuie adaugata si conditia: and bv.branch_code=pbranch?
  when matched then update
  set
  bv.adhoc_print_flag='Y',
  bv.reason_adhoc=baza.reason
  --bv.STMT_DEL_METHOD='M' --STMT_DEL_METHOD='M' pentru print_mode='Mail' --pentru CUAT-751
  where nvl(bv.current_status_flag,'N')='Y';
  commit;
end if;
-----------------------------------------------------

--o sa fie y daca class statement=y sau closed statement flag=y sau trnno statement flag=y sau (accset statement flag=y si trnno_from_last_stmt>0)
if prun_type='batch' then --pcont is null then
  update bv_casa_account_set a
  set a.accset_final_stmt_flag='Y'
  where (1=1)
  and (1=case when (nvl(a.accset_acc_stmt_flag,'N')='Y' and trnno_from_last_stmt>0) then 1
              when nvl(a.accset_class_stmt_flag,'N')='Y' then 1
              when nvl(a.accset_trnno_stmt_flag,'N')='Y' then 1
              when nvl(a.accset_closed_stmt_flag,'N')='Y' then 1
              when nvl(a.td_renewed_flag,'N')='Y' then 1 --pentru TD reinnoit
              when nvl(a.adhoc_print_flag,'N')='Y' then 1 --pentru print_mode=Mail
              when nvl(a.td_eoy_flag,'N')='Y' then 1 --pentru TD, se genereaza extras daca a fost end of year
              else 0 end
  )
  and nvl(a.current_status_flag,'N')='Y'
  and (1=case when pbranch is null then 1
              when pbranch is not null and a.branch_code=pbranch then 1
              else 0 end); --conditie pbranch 18.10.2018
  commit;
end if;

--generez extras daca pcont este diferit de null
if prun_type='adhoc' then --pcont is not null then--pun un flag adhoc cu Y, fac update pe 2 coloane final si adhoc

 /* begin ---daca contul are current_status_flag=N, atunci eroare => contul nu este in FCBOV.
    select cust_ac_no into wac_no
    from bv_casa_account_set
    where cust_ac_no=pcont
    and nvl(current_status_flag,'N')='Y';
  exception
    when no_data_found then
    wmesaj:='Account number '||pcont||' is not in FCBOV!';
    raise exceptie;
  end;
*/ --am verificat mai sus

   begin
     select count(cont_adhoc) into w_nr_conturi_adhoc from stg_conturi_adhoc where idproces=pidproces and status='U';
   exception
     when no_data_found then
       wmesaj:='No adhoc accounts found';
       raise exceptie;
   end;
   if nvl(w_nr_conturi_adhoc,0)=0 then
     wmesaj:='No adhoc accounts found';
     raise exceptie;
   end if;

   update bv_casa_account_set t --
   set t.adhoc_flag='Y'
   --t.accset_final_stmt_flag='Y' --nu il mai facem y, punem flag adhoc
   where t.cust_ac_no in (select cont_adhoc from stg_conturi_adhoc where idproces=pidproces and status='U')--=pcont
   and nvl(t.current_status_flag,'N')='Y' --nu cred ca mai este nevoie
   and (1=case when pbranch is null then 1
               when pbranch is not null and t.branch_code=pbranch then 1
               else 0 end); --conditie pbranch 18.10.2018
   commit;

end if;


-------------------------------------------------------------------------------------------
if prun_type='batch' then
   execute immediate 'truncate table stg_transactions';
   --commit; comentariu victor dupa truncate nu se face commit; la truncate ai pierdut imediat datele, adio. nu se face nici commit; si nici rollback;
else --pentru adhoc
   delete  from stg_transactions where ac_no in (select cont_adhoc from stg_conturi_adhoc where idproces=pidproces and status='U') --=pcont
   and (1=case when pbranch is null then 1
               when pbranch is not null and branch_code=pbranch then 1
               else 0 end); --conditie pbranch 18.10.2018
   commit;
end if;

--populez tabelul de tranzactii diferit in functie de parametrul system_type
if wsystemparams.system_type='TEST' then
  wmesaj:=insert_trn_test(pidproces,puser,pbranch,prun_type,'');--pcont);
  if wmesaj<>'OK' then
     raise exceptie;
  end if;
else
  wmesaj:=insert_trn_gsit(pidproces,puser,pbranch,prun_type, w_next_bank_date-1);
  if wmesaj<>'OK' then
     raise exceptie;
  end if;
end if;


--populare coloana coloane total_cr total_dr
update bv_casa_account_set bv
set total_cr=0,
    total_dr=0,
    total_ftr_dr=0,
    total_ftr_cr=0
where (1=case when pbranch is null then 1
              when pbranch is not null and branch_code=pbranch then 1
              else 0 end)
and nvl(current_status_flag,'N')='Y'
/*and (1=case when pcont is null then 1
            when (pcont is not null and cust_ac_no=pcont)then 1
            else 0 end);--conditie pentru adhoc*/
and 1 = case when prun_type='batch' then 1
when prun_type='adhoc' and cust_ac_no in (select cont_adhoc from stg_conturi_adhoc t where idproces=pidproces and t.status='U') then 1
else 0 end;--modificat 05.08.2020
commit;

--modificat 30.03.2022 -> am impartit merge-ul pt adhoc si batch
if prun_type='batch' then
  merge /*+ parallel */ into bv_casa_account_set bv --se seteaza coloanele de total + soldul initial --modificat 05.02.2020
  using(
    select c.cust_ac_no/*,c.branch_code*/,tr.totalCR,tr.totalDR,tr.totalFutureCR,tr.totalFutureDR
     from bv_casa_account_set c left join (
          select tr.ac_no
          ,sum(case when future_trn_flag='N' then case when drcr_ind='D'
               then 0 else nvl(fcy_amount,lcy_amount) end else 0 end ) totalCR
          ,sum(case when future_trn_flag='N' then case when drcr_ind='C'
               then 0 else nvl(fcy_amount,lcy_amount) end else 0 end ) totalDR
          ,sum(case when future_trn_flag='Y' then case when drcr_ind='D'
               then 0 else nvl(fcy_amount,lcy_amount) end else 0 end ) totalFutureCR
          ,sum(case when future_trn_flag='Y' then case when drcr_ind='C'
               then 0 else nvl(fcy_amount,lcy_amount) end else 0 end ) totalFutureDR
          /*,tr.branch_code */
          from  stg_transactions tr
          where (1=1)
          and dont_showin_stmt='N'
          group by tr.ac_no/*, tr.branch_code*/)tr
    on (c.cust_ac_no=tr.ac_no /*and c.branch_code=tr.branch_code*/)
    where (1=1)
    and c.current_status_flag='Y'
    and nvl(c.accset_final_stmt_flag,'N')='Y'
  ) baza
  on (bv.cust_ac_no=baza.cust_ac_no /*and bv.branch_code=baza.branch_code*/)
  when matched then update
  set
  bv.total_cr = nvl(baza.totalCR,0),
  bv.total_dr = nvl(baza.totalDR,0),
  bv.total_ftr_cr = nvl(totalFutureCR,0),
  bv.total_ftr_dr = nvl(totalFutureDR,0),
  bv.accset_initial_balance = nvl(bv.acy_curr_balance,0) -
                              nvl(baza.totalCR,0) +
                              nvl(baza.totalDR,0) -
                              nvl(totalFutureCR,0) +
                              nvl(totalFutureDR,0)
  where (1=case when pbranch is null then 1
                when pbranch is not null and bv.branch_code=pbranch then 1
                else 0 end) --conditie pbranch 18.10.2018
  and bv.current_status_flag='Y';
  commit;
else --adhoc
  merge into bv_casa_account_set bv --se seteaza coloanele de total + soldul initial --modificat 05.02.2020
  using(
    select c.cust_ac_no/*,c.branch_code*/,tr.totalCR,tr.totalDR,tr.totalFutureCR,tr.totalFutureDR
     from bv_casa_account_set c left join (
          select tr.ac_no
          ,sum(case when future_trn_flag='N' then case when drcr_ind='D'
               then 0 else nvl(fcy_amount,lcy_amount) end else 0 end ) totalCR
          ,sum(case when future_trn_flag='N' then case when drcr_ind='C'
               then 0 else nvl(fcy_amount,lcy_amount) end else 0 end ) totalDR
          ,sum(case when future_trn_flag='Y' then case when drcr_ind='D'
               then 0 else nvl(fcy_amount,lcy_amount) end else 0 end ) totalFutureCR
          ,sum(case when future_trn_flag='Y' then case when drcr_ind='C'
               then 0 else nvl(fcy_amount,lcy_amount) end else 0 end ) totalFutureDR
          /*,tr.branch_code */
          from  stg_transactions tr
          where (1=1)
          and dont_showin_stmt='N'
          group by tr.ac_no/*, tr.branch_code*/)tr
    on (c.cust_ac_no=tr.ac_no /*and c.branch_code=tr.branch_code*/)
    where (1=1)
    and c.current_status_flag='Y'
    and nvl(c.adhoc_flag,'N')='Y'
    and c.cust_ac_no in (select cont_adhoc from stg_conturi_adhoc t where idproces=pidproces and t.status='U')
  ) baza
  on (bv.cust_ac_no=baza.cust_ac_no /*and bv.branch_code=baza.branch_code*/)
  when matched then update
  set
  bv.total_cr = nvl(baza.totalCR,0),
  bv.total_dr = nvl(baza.totalDR,0),
  bv.total_ftr_cr = nvl(totalFutureCR,0),
  bv.total_ftr_dr = nvl(totalFutureDR,0),
  bv.accset_initial_balance = nvl(bv.acy_curr_balance,0) -
                              nvl(baza.totalCR,0) +
                              nvl(baza.totalDR,0) -
                              nvl(totalFutureCR,0) +
                              nvl(totalFutureDR,0)
  where (1=case when pbranch is null then 1
                when pbranch is not null and bv.branch_code=pbranch then 1
                else 0 end) --conditie pbranch 18.10.2018
  and bv.cust_ac_no in (select cont_adhoc from stg_conturi_adhoc t where idproces=pidproces and t.status='U')
  and bv.current_status_flag='Y';
  commit;
end if;
--


-- acum se face soldul initial
/*--am comentat, am schimbat mai sus
----!!! trebuie, sa se faca update pe soldul initial, chiar daca nu avem tranzactii
update bv_casa_account_set a
set a.accset_initial_balance=nvl(a.acy_curr_balance,0) -
                             nvl(a.total_cr,0) +
                             nvl(a.total_dr,0) -
                             nvl(a.total_ftr_cr,0) +
                             nvl(a.total_ftr_dr,0)
where (1=case when pcont is null then 1
              when (pcont is not null and a.cust_ac_no=pcont) then 1
              else 0 end)
and  (1=case when pbranch is null then 1
             when pbranch is not null and branch_code=pbranch then 1
             else 0 end)
and current_status_flag='Y';
commit;
*/


---------------------------------------------------------
--nu cred ca mai trebuie sa le facem pentru adhoc, sunt facute de la eod
if prun_type='batch' then -- se seteaza direct_marketing_opt_out si dep_sch_non_eligible
    MERGE INTO bv_casa_account_set bv
    USING(--la fel sa tin cont de pcont
      select distinct cust_ac_no,branch_code
      from(
        select  a.cust_ac_no,a.branch_code, c.customer_no,JOINT_HOLDER_CODE
        from fcbov.STTM_CUSTOMER_CUSTOM@fcrptprd c ,fcbov.sttm_ac_linked_entities@fcrptprd a
        where (1=1)
        and a.JOINT_HOLDER_CODE =c.customer_no
        and c.direct_marketing='O'
      )
      /*where (1=case when pcont is null then 1
                    when (pcont is not null and pcont=cust_ac_no) then 1
                    else 0 end ) -- pentru adhoc*/ --am comentat 05.08.2020 pt ca suntem pe batch
    )baza
    ON (bv.cust_ac_no=baza.cust_ac_no
    and  bv.branch_code=baza.branch_code )
    WHEN MATCHED THEN UPDATE
    SET bv.direct_marketing_opt_out='Y'
    where (1=case when pbranch is null then 1
                  when pbranch is not null and bv.branch_code=pbranch then 1
                  else 0 end)--conditie pbranch 18.10.2018
    and nvl(bv.current_status_flag,'N')='Y';
    commit;
    --
    MERGE INTO bv_casa_account_set bv
    USING(
      select distinct  c.customer_no
      from fcbov.STTM_CUSTOMER_CUSTOM@fcrptprd c
      where (1=1)
      and c.direct_marketing='O'
    )baza
    ON ( bv.cust_no=baza.customer_no)
    WHEN MATCHED THEN UPDATE
    SET bv.direct_marketing_opt_out='Y'
    WHERE (1=1) /*(1=case when pcont is null then 1
                  when (pcont is not null and bv.cust_ac_no=pcont) then 1
                  else 0 end) --pentru adhoc*/ --am comentat pt ca suntem pe batch 05.08.2020
    and nvl(bv.current_status_flag,'N')='Y'
    and (1=case when pbranch is null then 1
                  when pbranch is not null and bv.branch_code=pbranch then 1
                  else 0 end); --conditie pbranch 18.10.2018
    commit;
    --
    MERGE INTO bv_casa_account_set bv
    USING(
      SELECT DISTINCT BRANCH_CODE, CUST_AC_NO
      FROM(
        SELECT BRANCH_CODE, CUST_AC_NO, JOINT_HOLDER_CODE
        from fcbov.sttm_ac_linked_entities@fcrptprd a,
             fcbov.STTMS_CUST_PERSONAL_EE_CU@fcrptprd c
        where (1=1)
        and c.customer_no=a.joint_holder_code
        and c.dep_sch_non_eligible='Y'

        UNION ALL

        SELECT BRANCH_CODE, CUST_AC_NO, JOINT_HOLDER_CODE
        from fcbov.sttm_ac_linked_entities@fcrptprd a,
             fcbov.STTMS_CUST_CORPORATE_EE_CU@fcrptprd c
        where (1=1)
        and c.customer_no=a.joint_holder_code
        and c.dep_sch_non_eligible='Y'
      )
    )baza
    ON (bv.cust_ac_no=baza.cust_ac_no
    and bv.branch_code=baza.branch_code )
    WHEN MATCHED THEN UPDATE
    SET bv.dep_sch_non_eligible='Y'
    WHERE (1=1) /*(1=case when pcont is null then 1
                  when (pcont is not null and bv.cust_ac_no=pcont) then 1
                  else 0 end) --pentru adhoc*/ --comentat 05.08.2020 pt ca suntem pe batch
    and nvl(bv.current_status_flag,'N')='Y'
    and (1=case when pbranch is null then 1
                  when pbranch is not null and bv.branch_code=pbranch then 1
                  else 0 end); --conditie pbranch 18.10.2018
    commit;
    --
    MERGE INTO bv_casa_account_set bv
    USING(
      SELECT DISTINCT CUSTOMER_NO
      FROM(
        SELECT CUSTOMER_NO
        FROM fcbov.STTMS_CUST_PERSONAL_EE_CU@fcrptprd
        WHERE dep_sch_non_eligible='Y'

        UNION ALL

        SELECT CUSTOMER_NO
        FROM fcbov.STTMS_CUST_CORPORATE_EE_CU@fcrptprd
        WHERE dep_sch_non_eligible='Y'
      )
    )baza
    ON (bv.cust_no=baza.customer_no)
    WHEN MATCHED THEN UPDATE
    SET bv.dep_sch_non_eligible='Y'
    WHERE (1=1) /*(1=case when pcont is null then 1
                  when (pcont is not null and bv.cust_ac_no=pcont) then 1
                  else 0 end) --pentru adhoc*/ --comentat 05.08.2020 pt ca suntem pe batch
    and nvl(bv.current_status_flag,'N')='Y'
    and (1=case when pbranch is null then 1
                  when pbranch is not null and bv.branch_code=pbranch then 1
                  else 0 end); --conditie pbranch 18.10.2018
    commit;
end if;
--pana aici nu cred ca mai trebuiesc facute pt adhoc
--------------------------------------------------------

if prun_type='batch' then --pentru adhoc nu mai trebuie, insertul este facut la ultimul eod
  --initial golesc tabelul temporar
  sqlstmt:='truncate table stg_ictb_acc_pr';
  execute immediate sqlstmt;

  --populez tabelul temporar
  insert into stg_ictb_acc_pr (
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
    nvl(puser,'admin')
  from FCBOV.ictb_acc_pr@fcrptprd;
  commit;
end if;

if prun_type='batch' then
    --- dr_intrt_rate
    merge /*+ parallel */ into bv_casa_account_set a
    using(
      select brn,acc,cont.prod, cond_key, ccy, ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance
      from
      (
        SELECT brn, acc, a.prod, a.ccy
        FROM stg_ictb_acc_pr a
             , STG_DR_INTEREST_PROD b --FCBOV.ictb_acc_pr@fcrptprd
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
          and ude_id= 'DR_INT_RATE' --IN ('DR_INT_RT_ADD_XS','DR_INT_RATE')
          AND (1=case when NVL(RATE,0) <> 0 then 1
                      when NVL(AMT,0) <> 0 then 1
                      else 0 end)
          and ude_eff_dt <=pdate
        ) where rn=1
      ) valori
      where (1=1)
      and cont.prod=valori.prod
      and valori.cond_key like 'ALL%' --adaugat
      --and cont.ccy=valori.rate_ccy
    ) baza
    on (a.branch_code=baza.brn
      and a.cust_ac_no=baza.acc
      and 'ALL'||a.account_class||a.ccy=baza.cond_key
    )
    when matched then update
    set a.product=baza.prod,
    a.dr_intrt_amt=baza.amt,
    a.dr_intrt_rate=baza.rate,
    a.dr_intrt_variance=baza.ude_variance,
    a.dr_intrt_rd=baza.ude_eff_dt,
    a.dr_intrt_final=nvl(baza.amt,0) + nvl(baza.rate,0) +nvl(baza.ude_variance,0)
    WHERE (1=1) /* (1=case when pcont is null then 1
                  when (pcont is not null and a.cust_ac_no=pcont) then 1
                  else 0 end) --pentru adhoc*/
    and nvl(a.current_status_flag,'N')='Y'
    and (1=case when pbranch is null then 1
                  when pbranch is not null and a.branch_code=pbranch then 1
                  else 0 end); --conditie pbranch 18.10.2018
    commit;
    ---------
    -- pentru conditii speciale se schimba and a.branch_code||a.cust_ac_no=cond_key

  --CPRD 9267 EOD ISSUE
    merge /*+ parallel */ into bv_casa_account_set a
    using(
        select * from (
              select brn,acc,cont.prod, cond_key, ccy, ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance,row_number() over (partition by brn,acc,cond_key order by ude_eff_dt desc) as r --last rate order by eff dt desc
              from
              (
                SELECT brn, acc, a.prod, a.ccy, a.brn_acc
                FROM stg_ictb_acc_pr a , STG_DR_INTEREST_PROD b --FCBOV.ictb_acc_pr@fcrptprd
                where a.prod=b.prod
                and b.ude_id='DR_INT_RATE'
              ) cont,
              (
                SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
                , ude_dt, rate_dt, ude_variance from
                (SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
                  , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
                  FROM  FCBOV.ICTB_UDEVALS@fcrptprd
                  where (1=1)
                  and ude_id= 'DR_INT_RATE' --IN ('DR_INT_RT_ADD_XS','DR_INT_RATE')
                  /*AND (1=case when NVL(RATE,0) <> 0  then 1
                              when NVL(AMT,0) <> 0 then 1
                              else 0 end)*/ --comentat 16.01.2020 --pt CPRD-397
                  and ude_eff_dt <=pdate
                ) where rn=1
              ) valori
              where (1=1)
              and cont.prod=valori.prod
              --and cont.ccy=valori.rate_ccy
              and cont.brn_acc=valori.cond_key --adaugat
        ) where r=1
    ) baza
    on (a.branch_code=baza.brn
    and a.cust_ac_no=baza.acc
    and a.branch_code||a.cust_ac_no=cond_key
    )
    when matched then update
    set a.product=baza.prod,
    a.dr_intrt_amt=baza.amt,
    a.dr_intrt_rate=baza.rate,
    a.dr_intrt_variance=baza.ude_variance,
    a.dr_intrt_rd=baza.ude_eff_dt,
    a.dr_intrt_final=nvl(baza.amt,0) + nvl(baza.rate,0) +nvl(baza.ude_variance,0)
    WHERE (1=1) /* (1=case when pcont is null then 1
                  when (pcont is not null and a.cust_ac_no=pcont) then 1
                  else 0 end) --pentru adhoc */
    and nvl(a.current_status_flag,'N')='Y'
    and (1=case when pbranch is null then 1
                  when pbranch is not null and a.branch_code=pbranch then 1
                  else 0 end); --conditie pbranch 18.10.2018
    commit;

    ---------
    -- additional excess DR_INT_RT_ADD_XS

    merge /*+ parallel */ into bv_casa_account_set a
    using(
      select brn,acc,cont.prod, cond_key, ccy, ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance
      from
      (
        SELECT brn, acc, a.prod, a.ccy
        FROM stg_ictb_acc_pr a --FCBOV.ictb_acc_pr@fcrptprd
             , STG_DR_INTEREST_PROD b
        where a.prod=b.prod
        and b.ude_id='DR_INT_RT_ADD_XS'
      ) cont,
      (
        SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
        , ude_dt, rate_dt, ude_variance
        from
        (
          SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
          , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
          FROM  FCBOV.ICTB_UDEVALS@fcrptprd
          where (1=1)
          and ude_id= 'DR_INT_RT_ADD_XS' --IN ('DR_INT_RT_ADD_XS','DR_INT_RATE')
          AND (1=case when NVL(RATE,0) <> 0 then 1
                      when NVL(AMT,0) <> 0 then 1
                      else 0 end)
          and ude_eff_dt <=pdate
        ) where rn=1
      ) valori
      where (1=1)
      and cont.prod=valori.prod
      --and cont.ccy=valori.rate_ccy
      and valori.cond_key like 'ALL%' --adaugat
    ) baza
    on (a.branch_code=baza.brn
    and a.cust_ac_no=baza.acc
    and 'ALL'||a.account_class||a.ccy=baza.cond_key
    )
    when matched then update
    set a.product=baza.prod,
    a.dr_intrt_addxs_amt=baza.amt,
    a.dr_intrt_addxs_rate=baza.rate,
    a.dr_intrt_addxs_variance=baza.ude_variance,
    a.dr_intrt_addxs_rd=baza.ude_eff_dt,
    a.dr_intrt_addxs_final=nvl(baza.amt,0) + nvl(baza.rate,0) +nvl(baza.ude_variance,0)
    WHERE (1=1) /* (1=case when pcont is null then 1
                  when (pcont is not null and a.cust_ac_no=pcont) then 1
                  else 0 end) --pentru adhoc */
    and nvl(a.current_status_flag,'N')='Y'
    and (1=case when pbranch is null then 1
                  when pbranch is not null and a.branch_code=pbranch then 1
                  else 0 end); --conditie pbranch 18.10.2018
    commit;
    ---------
    -- pentru conditii speciale se schimba and a.branch_code||a.cust_ac_no=cond_key

    merge /*+ parallel */ into bv_casa_account_set a
    using(
      select brn,acc,cont.prod, cond_key, ccy, ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance
      from
      (
        SELECT brn, acc, a.prod, a.ccy, a.brn_acc
        FROM stg_ictb_acc_pr a --FCBOV.ictb_acc_pr@fcrptprd
             , STG_DR_INTEREST_PROD b
        where a.prod=b.prod
        and b.ude_id='DR_INT_RT_ADD_XS'
      ) cont,
      (
        SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
        , ude_dt, rate_dt, ude_variance
        from
        (
          SELECT prod, cond_type, cond_key, ude_id, ude_eff_dt, amt, rate, rate_code, rate_ccy
          , ude_dt, rate_dt, ude_variance, row_number() over (partition by prod, cond_key, ude_id order by ude_eff_dt desc) rn
          FROM  FCBOV.ICTB_UDEVALS@fcrptprd
          where (1=1)
          and ude_id= 'DR_INT_RT_ADD_XS' --IN ('DR_INT_RT_ADD_XS','DR_INT_RATE')
          /*AND (1=case when NVL(RATE,0) <> 0 then 1
                      when NVL(AMT,0) <> 0 then 1
                      else 0 end)*/ ---modificat 16.01.2020 --pt CPRD-397
          and ude_eff_dt <=pdate
        ) where rn=1
      ) valori
      where (1=1)
      and cont.prod=valori.prod
      --and cont.ccy=valori.rate_ccy
      and cont.brn_acc=valori.cond_key --adaugat
    ) baza
    on (a.branch_code=baza.brn
    and a.cust_ac_no=baza.acc
    and a.branch_code||a.cust_ac_no=cond_key
    )
    when matched then update
    set a.product=baza.prod,
    a.dr_intrt_addxs_amt=baza.amt,
    a.dr_intrt_addxs_rate=baza.rate,
    a.dr_intrt_addxs_variance=baza.ude_variance,
    a.dr_intrt_addxs_rd=baza.ude_eff_dt,
    a.dr_intrt_addxs_final=nvl(baza.amt,0) + nvl(baza.rate,0) +nvl(baza.ude_variance,0)
    WHERE (1=1) /* (1=case when pcont is null  then 1
                  when (pcont is not null and a.cust_ac_no=pcont) then 1
                  else 0 end) --pentru adhoc */
    and nvl(a.current_status_flag,'N')='Y'
    and (1=case when pbranch is null then 1
                  when pbranch is not null and a.branch_code=pbranch then 1
                  else 0 end); --conditie pbranch 18.10.2018
    commit;

    --adaugat 30.10.2020 pentru CPRD-2627 --daca gasesc aici, fac update, chiar daca e 0
    --totusi aici am vazut ca avem toate conturile, nu cred ca mai e nevoie de merge-urile de mai sus
    merge into bv_casa_account_set c
    using( select t.cust_ac_no,t.debit_final_in, t.debit_int_excel from fcbov.BPTB_ORION_IC_RATES@fcrptprd t) baza
    on (c.cust_ac_no=baza.cust_ac_no)
    when matched then update
      set c.dr_intrt_final=baza.debit_final_in
          --, c.dr_intrt_addxs_final=baza.debit_int_excel ---probabil trebuie si asta actualizata, dar nu au fost probleme momentan
    where nvl(c.current_status_flag,'N')='Y'
    and (1=case when pbranch is null then 1
                when pbranch is not null and c.branch_code=pbranch then 1
                else 0 end); --conditie pbranch
end if;
-------------------
if prun_type='batch' then --pentru adhoc nu mai trebuie, insertul este facut la ultimul eod
  --initial golesc tabelul temporar
  sqlstmt:='truncate table stg_getm_facility';
  execute immediate sqlstmt;

  --populez tabelul temporar
  insert into stg_getm_facility(
    id,
    liab_id,
    line_code,
    line_serial,
    main_line_id,
    ccy_restriction,
    line_currency,
    revolving_line,
    line_start_date,
    line_expiry_date,
    last_new_util_date,
    availability_flag,
    limit_amount,
    collateral_contribution,
    uncollected_funds_limit,
    reporting_amount,
    available_amount,
    date_of_first_od,
    date_of_last_od,
    amount_utilised_today,
    amount_reinstated_today,
    uncollected_amount,
    excess_tenor,
    utilisation,
    liab_br,
    collateral_pct,
    netting_required,
    brn,
    lmt_amt_basis,
    unadvised,
    transfer_amount,
    dsp_eff_line_amount,
    funded,
    block_amount,
    tanked_util,
    netting_amount,
    availment_date,
    excep_txn_amt,
    excep_breach,
    user_define_status,
    category,
    external_refno,
    process_no,
    user_refno,
    conversion_date,
    record_stat,
    auth_stat,
    mod_no,
    maker_id,
    maker_dt_stamp,
    checker_id,
    checker_dt_stamp,
    once_auth,
    matured_util,
    source,
    udf_value_1,
    udf_value_2,
    udf_value_3,
    udf_value_4,
    udf_value_5,
    udf_value_6,
    udf_value_7,
    udf_value_8,
    udf_value_9,
    udf_value_10,
    udf_value_11,
    udf_value_12,
    udf_value_13,
    udf_value_14,
    udf_value_15,
    udf_value_16,
    udf_value_17,
    udf_value_18,
    udf_value_19,
    udf_value_20,
    udf_value_21,
    udf_value_22,
    udf_value_23,
    udf_value_24,
    udf_value_25,
    udf_value_26,
    udf_value_27,
    udf_value_28,
    udf_value_29,
    udf_value_30,
    udf_value_31,
    udf_value_32,
    udf_value_33,
    udf_value_34,
    udf_value_35,
    udf_value_36,
    udf_value_37,
    udf_value_38,
    udf_value_39,
    udf_value_40,
    udf_value_41,
    udf_value_42,
    udf_value_43,
    udf_value_44,
    udf_value_45,
    udf_value_46,
    udf_value_47,
    udf_value_48,
    udf_value_49,
    udf_value_50,
    tenor_rest_type,
    customer_rest_type,
    product_rest_type,
    branch_rest_type,
    ccy_rest_type,
    ext_system_rest_type,
    description,
    shadow_limit,
    exp_rest_type,
    revolving_amt,
    approved_amt,
    schedule_process_date,
    day_light_limit,
    user_def_stat_changed_dt,
    day_light_st_dt,
    day_light_ed_dt,
    daylight_od_limit,
    commitment_product,
    commitment_ref_no,
    commitment_settl_brn,
    commitment_settl_acc,
    lending_category_code,
    product_type,
    bulk_pmt_reqd,
    interest_reqd,
    interest_calc_acc,
    ppc_ref_no,
    ppc_project_id,
    internal_remarks,
    commitment_branch,
    booking_date,
    last_reval_date,
    last_reval_xrate,
    renewal_date,
    facility_creation_fee,
    facility_increase_fee,
    facility_renewal_fee,
    facility_expiry_fee,
    expiry_upfront_fee,
    expiry_fee_frequency,
    review_freq,
    next_review_due_date,
    closure_reason,
    freeze_reason,
    limit_status,
    grace_days,
    facility_type,
    primary_customer,
    line_code_line_serial,
    created_by,
    date_created
  )
  select
    id,
    liab_id,
    line_code,
    line_serial,
    main_line_id,
    ccy_restriction,
    line_currency,
    revolving_line,
    line_start_date,
    line_expiry_date,
    last_new_util_date,
    availability_flag,
    limit_amount,
    collateral_contribution,
    uncollected_funds_limit,
    reporting_amount,
    available_amount,
    date_of_first_od,
    date_of_last_od,
    amount_utilised_today,
    amount_reinstated_today,
    uncollected_amount,
    excess_tenor,
    utilisation,
    liab_br,
    collateral_pct,
    netting_required,
    brn,
    lmt_amt_basis,
    unadvised,
    transfer_amount,
    dsp_eff_line_amount,
    funded,
    block_amount,
    tanked_util,
    netting_amount,
    availment_date,
    excep_txn_amt,
    excep_breach,
    user_define_status,
    category,
    external_refno,
    process_no,
    user_refno,
    conversion_date,
    record_stat,
    auth_stat,
    mod_no,
    maker_id,
    maker_dt_stamp,
    checker_id,
    checker_dt_stamp,
    once_auth,
    matured_util,
    source,
    udf_value_1,
    udf_value_2,
    udf_value_3,
    udf_value_4,
    udf_value_5,
    udf_value_6,
    udf_value_7,
    udf_value_8,
    udf_value_9,
    udf_value_10,
    udf_value_11,
    udf_value_12,
    udf_value_13,
    udf_value_14,
    udf_value_15,
    udf_value_16,
    udf_value_17,
    udf_value_18,
    udf_value_19,
    udf_value_20,
    udf_value_21,
    udf_value_22,
    udf_value_23,
    udf_value_24,
    udf_value_25,
    udf_value_26,
    udf_value_27,
    udf_value_28,
    udf_value_29,
    udf_value_30,
    udf_value_31,
    udf_value_32,
    udf_value_33,
    udf_value_34,
    udf_value_35,
    udf_value_36,
    udf_value_37,
    udf_value_38,
    udf_value_39,
    udf_value_40,
    udf_value_41,
    udf_value_42,
    udf_value_43,
    udf_value_44,
    udf_value_45,
    udf_value_46,
    udf_value_47,
    udf_value_48,
    udf_value_49,
    udf_value_50,
    tenor_rest_type,
    customer_rest_type,
    product_rest_type,
    branch_rest_type,
    ccy_rest_type,
    ext_system_rest_type,
    description,
    shadow_limit,
    exp_rest_type,
    revolving_amt,
    approved_amt,
    schedule_process_date,
    day_light_limit,
    user_def_stat_changed_dt,
    day_light_st_dt,
    day_light_ed_dt,
    daylight_od_limit,
    commitment_product,
    commitment_ref_no,
    commitment_settl_brn,
    commitment_settl_acc,
    lending_category_code,
    product_type,
    bulk_pmt_reqd,
    interest_reqd,
    interest_calc_acc,
    ppc_ref_no,
    ppc_project_id,
    internal_remarks,
    commitment_branch,
    booking_date,
    last_reval_date,
    last_reval_xrate,
    renewal_date,
    facility_creation_fee,
    facility_increase_fee,
    facility_renewal_fee,
    facility_expiry_fee,
    expiry_upfront_fee,
    expiry_fee_frequency,
    review_freq,
    next_review_due_date,
    closure_reason,
    freeze_reason,
    limit_status,
    grace_days,
    facility_type,
    primary_customer,
    line_code||line_serial,
    'carmen',
    sysdate
  from fcbov.getm_facility@fcrptprd;
  commit;
end if;

if prun_type='batch' then --toate sunt setate de la ultimul eod
  --pentru facility_limit
  merge into bv_casa_account_set bv
  using(
    select branch_code, cust_ac_no, linked_ccy, limit_amount, line_currency, line_code_line_serial
    from (
      select  b.branch_code, b.cust_ac_no,b.linked_ccy, a.limit_amount, a.line_currency, a.line_code_line_serial
      ,row_number() over (partition by b.branch_code, b.cust_ac_no order by a.liab_id ) rn
      from stg_getm_facility  a --fcbov.getm_facility@fcrptprd
           , fcbov.sttm_cust_account_linkages@fcrptprd b
      where (1=1)
      and a.line_code_line_serial = b.linked_ref_no
      and a.record_stat='O'
    ) where rn=1
  ) baza
  on (bv.branch_code=baza.branch_code
  and bv.cust_ac_no=baza.cust_ac_no)
  when matched then update
  set bv.facility_limit=baza.limit_amount
  WHERE (1=1) /* (1=case when pcont is null then 1
                when (pcont is not null and bv.cust_ac_no=pcont) then 1
                else 0 end) --pentru adhoc */
  and nvl(bv.current_status_flag,'N')='Y'
  and (1=case when pbranch is null then 1
                when pbranch is not null and bv.branch_code=pbranch then 1
                else 0 end); --conditie pbranch 18.10.2018
  commit;


  --pentru dr_intrt_flag
  update bv_casa_account_set bv
  set bv.dr_intrt_flag='Y'
  where (1=1)
  and nvl(bv.dr_intrt_final,0) <> 0
  and (1=case when nvl(bv.overdraft_facility,'N')='Y' then 1
              when nvl(bv.tod_limit,0) <> 0  then 1
              when nvl(bv.facility_limit,0) <> 0 then 1
              when nvl(bv.acy_curr_balance,0) < 0 then 1
              else 0 end)
  and nvl(bv.current_status_flag,'N')='Y'
  /*and (1=case when pcont is null then 1
              when (pcont is not null and bv.cust_ac_no=pcont) then 1
              else 0 end)*/
  and (1=case when pbranch is null then 1
                when pbranch is not null and bv.branch_code=pbranch then 1
                else 0 end); --conditie pbranch 18.10.2018
  commit;

  --pentru dr_intrt_addxs_flag
  update bv_casa_account_set bv
  set bv.dr_intrt_addxs_flag='Y'
  where (1=1)
  and nvl(bv.dr_intrt_addxs_final,0) <> 0
  and (bv.acy_curr_balance < 0
           and (1=case when (bv.tod_limit<> 0 and abs(bv.acy_curr_balance) > bv.tod_limit) then 1
                       when (bv.facility_limit <> 0 and abs(bv.acy_curr_balance) > bv.facility_limit) then 1
                       else 0
                  end)
       )
  and nvl(bv.current_status_flag,'N')='Y'
  /*and (1=case when pcont is null then 1
              when (pcont is not null and bv.cust_ac_no=pcont) then 1
              else 0 end)*/
  and (1=case when pbranch is null then 1
                when pbranch is not null and bv.branch_code=pbranch then 1
                else 0 end); --conditie pbranch 18.10.2018
  commit;
end if;

/* ----modificat
--pentru CHARGES_INCURRED
merge into bv_casa_account_set bv
using(
  select ac_no,sum(fcy_amount) totalCR, branch_code
  from stg_transactions
  where drcr_ind='C'
  and future_trn_flag='N'
  and dont_showin_stmt='N'
  and trn_code in (select pr_valoare1_EN from bv_parametrii where pr_nume='TRANSACTION_CODE')
  group by ac_no, branch_code
) baza
on (bv.cust_ac_no=baza.ac_no
and bv.branch_code=baza.branch_code)
when matched then update
set bv.CHARGES_INCURRED=-nvl(totalCR,0) --pun minus, pentru ca este posibil sa nu am tranzactii cu drcr_ind=D si nu intra in merge-ul urmator!
WHERE (1=case when pcont is null then 1
              when (pcont is not null and bv.cust_ac_no=pcont)then 1
              else 0 end)
and nvl(bv.current_status_flag,'N')='Y'
and (1=case when pbranch is null then 1
              when pbranch is not null and bv.branch_code=pbranch then 1
              else 0 end); --conditie pbranch 18.10.2018
commit;
--
merge into bv_casa_account_set bv
using(
  select ac_no,sum(fcy_amount) totalDR, branch_code
  from stg_transactions
  where drcr_ind='D'
  and future_trn_flag='N'
  and dont_showin_stmt='N'
  and trn_code in (select pr_valoare1_EN from bv_parametrii where pr_nume='TRANSACTION_CODE')
  group by ac_no, branch_code
) baza
on (bv.cust_ac_no=baza.ac_no
and bv.branch_code=baza.branch_code)
when matched then update
set bv.CHARGES_INCURRED=nvl(totalDR,0)+nvl(bv.CHARGES_INCURRED,0) --nvl(bv.CHARGES_INCURRED,0)-nvl(totalDR,0) --schimbat CSIT-2846
WHERE (1=case when pcont is null then 1
              when (pcont is not null and bv.cust_ac_no=pcont)then 1
              else 0 end)
and nvl(bv.current_status_flag,'N')='Y'
and (1=case when pbranch is null then 1
              when pbranch is not null and bv.branch_code=pbranch then 1
              else 0 end); --conditie pbranch 18.10.2018
commit;
*/ --ambele merge-uri au fost inlocuite cu:

merge into bv_casa_account_set bv --ramane pt adhoc, contul nu avea tranzactii la batch in stg --modificat 05.02.2020
using(
  select t.ac_no
  , sum(case when t.drcr_ind='C' then nvl(-t.fcy_amount,0) else nvl(t.fcy_amount,0) end) suma
  /*, t.branch_code */
  from stg_transactions t
  inner join bv_parametrii p on (t.trn_code=p.pr_valoare1_EN  and pr_nume='TRANSACTION_CODE')
  where (1=1)
  and t.future_trn_flag='N'
  and t.dont_showin_stmt='N'
  group by t.ac_no/*, t.branch_code*/

) baza
on (bv.cust_ac_no=baza.ac_no /*and bv.branch_code=baza.branch_code*/)
when matched then update
set bv.CHARGES_INCURRED=baza.suma
WHERE (1=1)/*(1=case when pcont is null then 1
              when (pcont is not null and bv.cust_ac_no=pcont)then 1
              else 0 end)*/
and 1 = case when prun_type='batch' then 1
  when prun_type='adhoc' and bv.cust_ac_no in (select cont_adhoc from stg_conturi_adhoc t where idproces=pidproces and t.status='U') then 1
  else 0 end
and nvl(bv.current_status_flag,'N')='Y'
and (1=case when pbranch is null then 1
              when pbranch is not null and bv.branch_code=pbranch then 1
              else 0 end); --conditie pbranch 18.10.2018
commit;


--populare coloane: interest_earned,interest_incurred
merge into BV_CASA_ACCOUNT_SET bv --modificat 05.02.2020
using(
  select sum(case when trn_code='I01' then fcy_amount else 0 end ) as suma1
  , sum(case when trn_code='I03' then fcy_amount else 0 end) as suma2
  ,ac_no
  /*, branch_code*/
  from STG_TRANSACTIONS
  where MODULE='IC'
  AND nvl(DONT_SHOWIN_STMT,'N')='N'
  AND TRN_CODE in ('I01','I03')
  AND NVL(FUTURE_TRN_FLAG,'N')='N'
  group by ac_no/*,branch_code*/
)baza
on(bv.cust_ac_no=baza.ac_no /*and bv.branch_code=baza.branch_code*/)
when matched then update
set INTEREST_EARNED=baza.suma1,
    interest_incurred=baza.suma2
where (1=1)
  --and nvl(accset_final_stmt_flag,'N')='Y' ---nu e bine pt adhoc --modificat 09.10.2019
  and (1=case when (prun_type='batch' and bv.accset_final_stmt_flag='Y') then 1
              when (prun_type='adhoc' and bv.adhoc_flag='Y' and bv.cust_ac_no in (select cont_adhoc from stg_conturi_adhoc t where idproces=pidproces and t.status='U'))-- =pcont)
                then 1
              else 0
         end)--modificat 05.08.2020
  and nvl(current_status_flag,'N')='Y'
  and (1=case when pbranch is null then 1
            when pbranch is not null and bv.branch_code=pbranch then 1
            else 0 end)--pentru test
  ;
commit;

--insertul in bv_statements
insert into bv_statements(
bv_id
,bv_process
,bv_account_number
,bv_branch
,bv_account_type
,bv_stmt_reason
,bv_stmt_number
,bv_file_name
,bv_status
,bv_date_from
,bv_date_to
,bv_created_by
,bv_date_created
--bv_file_path,
--bv_errors_number
,bv_initial_balance
,bv_final_balance
,bv_ac_desc
,bv_account_class
,direct_marketing_opt_out
,dep_sch_non_eligible
,DEDUCT_FINAL_WITHOLDING_TAX
,DR_INTRT_AMT
,DR_INTRT_RATE
,DR_INTRT_VARIANCE
,DR_INTRT_RD
,DR_INTRT_FINAL
,DR_INTRT_ADDXS_AMT
,DR_INTRT_ADDXS_RATE
,DR_INTRT_ADDXS_VARIANCE
,DR_INTRT_ADDXS_RD
,DR_INTRT_ADDXS_FINAL
,PRODUCT
,OVERDRAFT_FACILITY
,STMT_DEL_METHOD
,CHARGES_INCURRED
,total_cr
,total_dr
,dr_intrt_flag
,dr_intrt_addxs_flag
,TD_START_DATE
,TD_MATURITY_DATE
,TD_TERM_PERIOD
,TD_CR_INTEREST_RATE
,TD_CAPITAL_DISP_INSTR
,TD_INTEREST_DISP_INSTR
,stmt_of_fees_req
,adhoc_flag
,iban_ac_no
,cust_no
,ccy
,first_stmt_of_month
,bank_date
,prevoius_working_date
,next_working_date
,customer_type
,address1
,address2
,address3
,address4
,country_desc
,postal_code
,branch_name
,interest_earned
,interest_incurred
,charge_flag
,nr_trn_from_stmt
)
with split_by_branch as (select pr_valoare1_en from bv_parametrii where pr_nume='BRANCH_CODE'),
    split_by_address as (select pr_valoare1_en from bv_parametrii where pr_nume='SPLIT_BY_ADDRESS'),
    split_by_account as (select ac_account from bv_upload_accounts)
select bv_statements_sq.nextval
,pidproces
,b.cust_ac_no
,b.branch_code
,case when nvl(account_type,'N')='Y' then 'TD' else 'Casa' end -- bv_account_type
,case when prun_type='adhoc' then 'REQUESTED'--pmotiv --'Adhoc' --adhoc --pmotiv = la cererea clientului/ pt utilizare interna
     when nvl(adhoc_print_flag,'N')='Y' then 'REQUESTED' --reason_adhoc --motivul pentru print_mode='M'--pentru CGST-517
     when nvl(td_eoy_flag,'N')='Y' then 'End Of Year' --motivul pentru TD cu End Of Year
     when nvl(accset_closed_stmt_flag,'N')='Y' then 'Account Closed'
     when nvl(td_renewed_flag,'N')='Y' then 'Renewed' --motivul pentru TD reinnoit --mutat ultimul pt TD
     when nvl(accset_acc_stmt_flag,'N')='Y' or nvl(accset_class_stmt_flag,'N')='Y' then 'Scheduled'
     when nvl(accset_trnno_stmt_flag,'N')='Y' then 'Transaction Limit'
     else ''
end --reason
,case when nvl(b.accset_last_stmt_number,0)=0 and nvl(b.account_type,'N')='Y'  then 2 -- pt TD sa inceapa cu 2
      else nvl(b.accset_last_stmt_number,0) + 1
 end -- as bv_stmt_number --modificat 24.09.2019 --pentru CUAT-608
,--'casa_'||b.cust_ac_no||'.xml'
case when prun_type='adhoc' then
   'casa_adhoc_'||b.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml' --pe adhoc se fac doar extrase CASA
else --prun_type=batch
  case when s1.pr_valoare1_en is not null then 'group_by_BRANCH/'||
              case when nvl(b.account_type,'N')<>'Y' then 'casa_batch_'||b.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml'
              else 'term_batch_'||b.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml' end
        when s2.pr_valoare1_en is not null then 'group_by_ADDRESS/'||
              case when nvl(b.account_type,'N')<>'Y' then 'casa_batch_'||b.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml'
              else 'term_batch_'||b.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml' end
        when s3.ac_account is not null then 'group_by_ACCOUNT/'|| --??
              case when nvl(b.account_type,'N')<>'Y' then 'casa_batch_'||b.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml'
              else 'term_batch_'||b.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml' end
        when p_stmt_large_no_trn <= b.trnno_from_last_stmt then 'Large_Xml_Statements/' ||
              case when nvl(b.account_type,'N')<>'Y' then 'casa_batch_'||b.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml'
              else 'term_batch_'||b.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml' end
    else 'XML/'||
         case when nvl(b.account_type,'N')<>'Y' then 'casa_batch_'||b.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml'
  else
       'term_batch_'||b.cust_ac_no||'_'||to_char(sysdate,'yyyyMMddHH24miss')||'.xml' end
  end
end--bv_file_name
,1/*bv_status,*/
,accset_last_stmt_date+1
--,accset_bank_date --modificat 24.09.2019 - pentru CUAT-608
, case --when nvl(b.account_type,'N')='Y' and nvl(accset_closed_stmt_flag,'N')='Y' and nvl(b.td_close_on_maturity,'N')='Y' then  nvl(b.td_maturity_date,b.accset_bank_date) --pt Account Closed la TD --comentat 04.05.2020
      when nvl(b.account_type,'N')='Y' and nvl(accset_closed_stmt_flag,'N')='Y' then b.accset_bank_date --modificat 30.04.2020, CPRD-1666 ->este cont inchis, dar nu s-a inchis la maturity_date (maturity_date ete in trecut/viitor)
      when nvl(b.account_type,'N')='Y' and nvl(td_renewed_flag,'N')='Y' then nvl(b.last_rollover_date,b.accset_bank_date) ---pt renewed la TD
      when nvl(b.account_type,'N')='Y' then  b.accset_bank_date ---pt eoy pe TD
      else w_next_bank_date - 1 --pentru CASA sa puna date_to
  end --as bv_date_to ----modificat 15.10.2019
,puser
,sysdate
,nvl(ACCSET_INITIAL_BALANCE,0) as bv_initial_balance
,ACY_CURR_BALANCE -nvl(b.total_ftr_cr,0) + nvl(b.total_ftr_dr,0) as bv_final_balance
,ac_desc
,class_description --account_class
,direct_marketing_opt_out
,dep_sch_non_eligible
,DEDUCT_FINAL_WITHOLDING_TAX
,DR_INTRT_AMT
,DR_INTRT_RATE
,DR_INTRT_VARIANCE
,DR_INTRT_RD
,DR_INTRT_FINAL
,DR_INTRT_ADDXS_AMT
,DR_INTRT_ADDXS_RATE
,DR_INTRT_ADDXS_VARIANCE
,DR_INTRT_ADDXS_RD
,DR_INTRT_ADDXS_FINAL
,PRODUCT
,OVERDRAFT_FACILITY
,case when nvl(accset_closed_stmt_flag,'N')='Y' and nvl(STMT_DEL_METHOD,'N')='I' then 'P' --modificat 30.03.2020
      else STMT_DEL_METHOD  end --stmt_del_method
,CHARGES_INCURRED
,nvl(total_cr,0)
,nvl(total_dr,0)
,dr_intrt_flag
,dr_intrt_addxs_flag
,TD_START_DATE
,TD_MATURITY_DATE
,TD_TERM_PERIOD
,TD_CR_INTEREST_RATE
,TD_CAPITAL_DISP_INSTR
,TD_INTEREST_DISP_INSTR
,stmt_of_fees_req
,adhoc_flag
,iban_ac_no
,cust_no
,ccy
--pt TD nu se taxeaza, nu conteaza flag-ul asta
,case when (to_char(accset_last_stmt_date,'mmyyyy')= --date_to difera pt TD/CASA (pt bank_date vineri se pune vineri/duminica)
      to_char((case when nvl(account_type,'N')<>'Y' then w_next_bank_date-1 else accset_bank_date end),'mmyyyy'))
  and (nvl(b.accset_last_stmt_number,0) + 1 >1) --daca este =1, atunci este primul extras din luna
  then 'N'
  else 'Y' end --first_stmt_of_month
,d.today --bank_date --w_today --
,d.prev_working_day --previous_working_date --w_prev_bank_date --
,d.next_working_day  --next_working_date --w_next_bank_date --
,customer_type
,address1
,address2
,address3
,address4
,country_desc
,postal_code
,branch_name
,interest_earned
,interest_incurred
,case when nvl(accset_class_stmt_flag,'N')='Y' then 'N' --nu se taxeaza pentru product periodicity
      when e.account_class is not null then 'N' --nu se taxeaza daca e in lista
      else ''
 end --as charge_flag
,b.trnno_from_last_stmt --adaugat 30.03.2022
from bv_casa_account_set b
left join fcbov.sttm_dates@fcrptprd d on b.branch_code=d.branch_code --il las, imi pune data bancara pt fiecare branch
left join bv_charge_exceptions e on (e.account_class=b.account_class)
left join split_by_branch  s1 on (s1.pr_valoare1_en = b.branch_code)
left join split_by_address  s2 on (s2.pr_valoare1_en = b.address1)
left join split_by_account  s3 on (s3.ac_account = b.cust_ac_no)
where  b.current_status_flag='Y'
and (1=case when (prun_type='batch' and b.accset_final_stmt_flag='Y') then 1
            when (prun_type='adhoc' and b.adhoc_flag='Y' and b.cust_ac_no in (select cont_adhoc from stg_conturi_adhoc t where idproces=pidproces and t.status='U')--=pcont
              )then 1
            else 0 end)
and (1=case when pbranch is null then 1
              when pbranch is not null and b.branch_code=pbranch then 1
              else 0 end); --conditie pbranch 18.10.2018
commit;

update bv_statements bv  -- Doru CREQ-604 --FCRC-1663 --FCRC-1673
    set first_stmt_of_month='Y',charge_flag='N'
    where bv_process=pidproces
    and charge_flag is null
    and exists (--DACA EXISTA EXTRAS PRECEDENT CARE S-A INTINS PE 2 LUNI
      select 1
    from bv_statements p
      inner join bv_casa_account_set t on (t.cust_ac_no = p.bv_account_number)
      where p.bv_account_number=bv.bv_account_number
    and t.ac_stmt_cycle='M' --FCRC-1673
      and p.bv_stmt_number=t.accset_last_stmt_number--EXTRAS PRECEDENT
      and p.bv_account_type='Casa'
      and to_char(p.bv_date_from,'mmyyyy') <> to_char(p.bv_date_to,'mmyyyy') ---VERIFICARE DACA EXTRASUL PRECEDENT LUNAR ARE PERIOADA DIN 2 LUNI
    );
commit;

if prun_type='batch' then
  update fcbov.STTM_CUST_STMT_CUSTOM
  set status='P'--setez statusul P
  where (1=1)
  and status='U'
  and auth_stat='A'
  and record_stat='O'
  and print_mode='M'
  --and cust_ac_no in (select cust_ac_no from bv_casa_account_set where adhoc_print_flag='Y' and current_status_flag='Y' and branch_code=pbranch);
  and cust_ac_no in (select bv_account_number from bv_statements where bv_process=pidproces and bv_status='1'); --adaugat 16.03.2021 - CPRD-3388
  commit;
end if;

update bv_statements s
set charge_flag=
  case  when bv_stmt_reason='Transaction Limit' then 'N'
        --when nvl(pmotiv,'N')='Internal Purpose' then 'N' --bv_stmt_reason --modificat 20.05.2019 --pentru adhoc
        when prun_type='adhoc'  --am comentat randu de mai sus 06.08.2020
          and exists (select 1 from stg_conturi_adhoc c where c.cont_adhoc=s.bv_account_number and c.idproces=pidproces and c.status='U' and c.reason='Internal Purpose') then 'N' --pt adhoc si Internal Purpose nu taxez
        when (select nvl(reason_adhoc,'N') from bv_casa_account_set a where a.cust_Ac_no=s.bv_account_number /*and a.branch_code=s.bv_branch*/)='Internal Purpose' then 'N' --reason pt primt mode=M (mail) --modificat 05.02.2020
        when bv_stmt_reason='Account Closed' then 'N' --Closed Account ----aoleeeu --CUAT-769
        when bv_stmt_number=1 then 'N'
        --pentru adhoc nu mai tin cont de internet banking sau no printing -- CUAT-851
        when stmt_del_method='I' and prun_type='batch' then 'N' --statement delivery method = Internet Banking
        when stmt_del_method='N' and prun_type='batch' then 'N' --statement delivery method = No Printing
        --daca s-a generat mai multe extrase intr-o luna
        when first_stmt_of_month='Y' then 'N'
        when bv_account_type='TD' then 'N' --daca este TD nu se taxeaza --CSIT-3911
        ---when bv_account_class in (select description from bv_charge_exceptions) then 'N' --pentru CUAT-1193 -- era gresita comparatia cu account_class --am mutat in insertul in bv_statements
        else  'Y'
  end
where bv_process=pidproces
and charge_flag is null;--poate fi N de la insertul in bv_statements, pentru product periodicity
commit;

update bv_statements
set charge_status=case when nvl(charge_flag,'N')='Y' then 'U'else 'P'end
where bv_process=pidproces;
commit;

update bv_casa_account_set b
set accset_last_stmt_number=---nvl(b.accset_last_stmt_number,0) + 1 ---modificat pentru CUAT-608
          case when nvl(b.accset_last_stmt_number,0)=0 and nvl(b.account_type,'N')='Y' then 2
                else nvl(b.accset_last_stmt_number,0) + 1
           end -- as bv_stmt_number --modificat 24.09.2019 --pentru CUAT-608
    , accset_last_stmt_date= ---pdate  --modificat  24.09.2019 --CUAT-608
       case --when nvl(b.account_type,'N')='Y' and nvl(accset_closed_stmt_flag,'N')='Y' and nvl(b.td_close_on_maturity,'N')='Y' then  nvl(b.td_maturity_date,b.accset_bank_date) --pt Account Closed la TD --comentat 04.05.2020
          when nvl(b.account_type,'N')='Y' and nvl(accset_closed_stmt_flag,'N')='Y' then b.accset_bank_date --modificat 30.04.2020 CPRD-1666 -> este cont inchis, dar nu s-a inchis la maturity_date
          when nvl(b.account_type,'N')='Y' and nvl(td_renewed_flag,'N')='Y' then nvl(b.last_rollover_date,b.accset_bank_date) ---pt renewed la TD
          when nvl(b.account_type,'N')='Y' then  b.accset_bank_date ---pt eoy pe TD
          else w_next_bank_date - 1 --pentru CASA sa puna date_to
       end --as accset_last_stmt_date ---la fel ca bv_date_to
    , trnno_from_last_stmt = 0   --adaugat 30.03.2022
where (1=case when (prun_type='batch' and b.accset_final_stmt_flag='Y') then 1
              when (prun_type='adhoc' and b.adhoc_flag='Y' and b.cust_ac_no in (select cont_adhoc from stg_conturi_adhoc t where idproces=pidproces and t.status='U') --=pcont
                )then 1
              else 0 end )
and nvl(b.current_status_flag,'N')='Y'
and (1=case when pbranch is null then 1
              when pbranch is not null and b.branch_code=pbranch then 1
              else 0 end); --conditie pbranch 18.10.2018
commit;

/* --nu mai trebuie, poate sa nu fie in bv_statements doar daca are current_status_flag=N, si am verificat la inceput
if prun_type='adhoc' then --dau eroare daca nu s-a adaugat contul adhoc in bv_statements
  begin
    select bv_account_number into wac_no
    from bv_statements
    where bv_account_number=pcont  and bv_process=pidproces;
  exception
    when no_data_found then
    wmesaj:='No row in BV_STATEMENTS for account_number '||pcont||'!';
    raise exceptie;
  end;

end if;
*/


--04.08.2020 --trebuie update-ul
if prun_type='adhoc' then
  update stg_conturi_adhoc
  set status='P'
  where idproces=pidproces
  and status='U';
  commit;
end if;

update bv_processes a
set a.pr_errors=0
, a.pr_status=3
where a.pr_id=pidproces
and a.pr_bank_date=w_today; --wprev_working_day; --pdate;
commit;

if prun_type='batch' then
  --apeles procedura care sterge tabele vechi
  begin
    delete_stg_tabels(pidproces,puser,w_today); --modificat 10.10.2019 sa imi faca extrasele chiar daca nu poate sterge tabele
  exception
    when others then
    wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

    message_log
    (pidproces
    ,2  --error
    ,'delete_stg_tabels'
    ,w_today
    ,wmesaj
    ,puser
    ,prun_type
    ,''--pcont
    );
  end;
end if;


message_log
(pidproces
,1  --info
,'accounts_set'
,w_today --pdate --sa avem aceeasi data bancara la toate procesele
,'End'
,puser
,prun_type
,''--pcont
);


------------------------------------------------------------------------------------------
return 'OK';

------
exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'accounts_set'
  ,nvl(w_today,sysdate)--pdate
  ,wmesaj
  ,puser
  ,prun_type
  ,''--pcont
  );

  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces and a.pr_bank_date=w_today; --wprev_working_day; --pdate;
  commit;

  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'accounts_set'
  ,w_today --pdate
  ,wmesaj
  ,puser
  ,prun_type
  ,''--pcont
  );

  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces and a.pr_bank_date=w_today; --pdate;
  commit;

  return wmesaj;

end accounts_set;

-------------------------------------------------------

function insert_trn_test(pidproces in number,puser in varchar2, pbranch in varchar2, prun_type in varchar2, pcont varchar2)
RETURN varchar2 is

wmesaj varchar2(4000);--nu cred ca mai trebuie
exceptie exception;

begin

/*
creat de: carmen
data: martie 2019
modificat 18.04.2019
scop: se face insertul in tabelul stg_transactions daca parametrul din bovsecurity system_type=TEST

modificat 16.09.2019
pentru CUAT-676:  and a.TRN_CODE<>'MGR' (sa excluda tranzactiile de migrare)
*/


--mai trebuie verificate datele din bovsecurity???
--adaug in bv_run_log?
--se apeleaza doar daca system_params=TEST

INSERT INTO stg_transactions(ac_no,
branch_code,
module,
trn_ref_no,
ac_entry_sr_no,
ac_ccy,
trn_code,
trn_dt,
value_dt,
fcy_amount,
lcy_amount,
drcr_ind,
external_ref_no,
txn_acc,
txn_ccy,
txn_amount,
ofs_acc,
ofs_ccy,
ofs_amount,
exch_rate,
narrative,
trn_desc,
details1,
details2,
details3,
details4,
details5,
details6,
details7,
details8,
created_by,
date_created,
process_number,
cheque_number,
future_trn_flag,
other_account,
related_account,
related_customer,
event_code,
dont_showin_stmt
)
select ACVW_ALL_AC_ENTRIES.ac_no
, bv_casa_account_set.Branch_Code
, ACVW_ALL_AC_ENTRIES.module
, ACVW_ALL_AC_ENTRIES.TRN_REF_NO
, ACVW_ALL_AC_ENTRIES.AC_ENTRY_SR_NO
, ACVW_ALL_AC_ENTRIES.AC_CCY
, ACVW_ALL_AC_ENTRIES.TRN_CODE
, ACVW_ALL_AC_ENTRIES.TRN_DT
,case when ACVW_ALL_AC_ENTRIES.module='RT' then DETB_RTL_TELLER.VALUE_DT
else ACVW_ALL_AC_ENTRIES.VALUE_DT
end --value_date
, case when ACVW_ALL_AC_ENTRIES.AC_CCY='EUR' then ACVW_ALL_AC_ENTRIES.LCY_AMOUNT
else  ACVW_ALL_AC_ENTRIES.FCY_AMOUNT end
, ACVW_ALL_AC_ENTRIES.LCY_AMOUNT
, ACVW_ALL_AC_ENTRIES.DRCR_IND
, ACVW_ALL_AC_ENTRIES.EXTERNAL_REF_NO
, DETB_RTL_TELLER.TXN_ACC
, DETB_RTL_TELLER.TXN_CCY
, DETB_RTL_TELLER.TXN_AMOUNT
, DETB_RTL_TELLER.OFS_ACC
, DETB_RTL_TELLER.OFS_CCY
, DETB_RTL_TELLER.OFS_AMOUNT
, DETB_RTL_TELLER.EXCH_RATE
, case when ACVW_ALL_AC_ENTRIES.TRN_CODE='TDO'  then ''
    when ACVW_ALL_AC_ENTRIES.TRN_CODE='DDF' then ''
    when ACVW_ALL_AC_ENTRIES.TRN_CODE='CHC' then ''
    when ACVW_ALL_AC_ENTRIES.TRN_CODE='CHP' then ''
    when ACVW_ALL_AC_ENTRIES.TRN_CODE='F50' then  ''
    when ACVW_ALL_AC_ENTRIES.TRN_CODE='S01' then ''
    when ACVW_ALL_AC_ENTRIES.TRN_CODE='AAT' and ACVW_ALL_AC_ENTRIES.DRCR_IND='D' then DETB_RTL_TELLER.NARRATIVE||
        case when DETB_RTL_TELLER.EXCH_RATE is null then ''
             when DETB_RTL_TELLER.EXCH_RATE=1 then ''
             else  ' Exchange Rate: '|| --trim(to_char(DETB_RTL_TELLER.EXCH_RATE,'99,999,999,999,999,990.9999'))
             (case when substr(to_char(DETB_RTL_TELLER.EXCH_RATE),1,1)='.' then '0'||to_char(DETB_RTL_TELLER.EXCH_RATE) else to_char(DETB_RTL_TELLER.EXCH_RATE) end)--sa afisez toate zecimalele
             || ' '|| DETB_RTL_TELLER.OFS_CCY|| ' '|| trim(to_char(DETB_RTL_TELLER.OFS_AMOUNT,'99,999,999,999,999,990.99'))
        end
    when ACVW_ALL_AC_ENTRIES.TRN_CODE='ITS' and bv_casa_account_set.cust_no=ACVW_ALL_AC_ENTRIES.related_customer and bv_casa_account_set.td_maturity_date is null  then 'From Term Account '||ACVW_ALL_AC_ENTRIES.related_account --pentru CSIT-3843
    when ACVW_ALL_AC_ENTRIES.TRN_CODE='ITS' and bv_casa_account_set.cust_no<>ACVW_ALL_AC_ENTRIES.related_customer and bv_casa_account_set.td_maturity_date is null then 'From Account '||bv_casa_account_set.ac_desc --pentru CSIT-3844
    when ACVW_ALL_AC_ENTRIES.TRN_CODE='CQW' and ACVW_ALL_AC_ENTRIES.DRCR_IND='D' then '' --pentru CSIT-3810
    when ACVW_ALL_AC_ENTRIES.TRN_CODE='EAC' then '' --pentru CSIT-4011
    when ACVW_ALL_AC_ENTRIES.TRN_CODE='BCC' then '' --pentru CSIT-3665
    when DETB_RTL_TELLER.product_code='DDSA' then '' -- pentru CSIT-3665, pentru toate trn_code din ecranul 1014 sa nu se completeze narrative
    else DETB_RTL_TELLER.NARRATIVE
  end --Narrative
, case when ACVW_ALL_AC_ENTRIES.TRN_CODE='ITS' and ACVW_ALL_AC_ENTRIES.DRCR_IND='D' then 'INTEREST TRANSFERRED TO ACCOUNT'
      when ACVW_ALL_AC_ENTRIES.TRN_CODE='ITS' and ACVW_ALL_AC_ENTRIES.DRCR_IND='C' then 'INTEREST EARNED'
      else STTM_TRN_CODE.TRN_DESC end --STTM_TRN_CODE.TRN_DESC
,case when ACVW_ALL_AC_ENTRIES.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=1 then cm.txn_ccy||' '||trim(to_char(cm.actual_amount,'99,999,999,999,999,990.99'))||
    case when cm.exch_rate<>1 and cm.exch_rate is not null then 'Exchange Rate '||--trim(to_char(cm.exch_rate,'99,999,999,999,999,990.9999'))
         (case when substr(to_char(cm.exch_rate),1,1)='.' then '0'||to_char(cm.exch_rate) else to_char(cm.exch_rate) end)--sa afisez toate zecimalele
         else ''
    end
    when bv_template_details.tmpldet_template_id=2 and ACVW_ALL_AC_ENTRIES.DRCR_IND='C'-- and-ul pentru CSIT-3637
         then fcbov.ISTBS_CONTRACTIS.ORDERING_CUSTOMER2 --FTTBS_CONTRACT_MASTER.payment_details2
    when bv_template_details.tmpldet_template_id=3 then cm.cpty_name
    when bv_template_details.tmpldet_template_id=4 then substr(to_char(t.cr_card_no),1,4)
      ||case when length(substr(to_char(t.cr_card_no),5,8))>0 then ' **** **** ' end
            ||substr(to_char(t.cr_card_no),13)
    when bv_template_details.tmpldet_template_id=5 and c.start_check_no is not null then  'CHEQUE(S) '||c.start_check_no|| case when c.start_check_no<>c.end_check_no then ' - '||c.end_check_no end
    when bv_template_details.tmpldet_template_id=6 then FTTBS_CONTRACT_MASTER.ULT_BENEFICIARY2
    when bv_template_details.tmpldet_template_id=7 then 'Exchange Rate '||--trim(to_char(DETB_RTL_TELLER.EXCH_RATE,'99,999,999,999,999,990.9999'))
         (case when substr(to_char(DETB_RTL_TELLER.EXCH_RATE),1,1)='.' then '0'||to_char(DETB_RTL_TELLER.EXCH_RATE) else to_char(DETB_RTL_TELLER.EXCH_RATE) end)--sa afisez toate zecimalele
  end
else ''
end --as details1
--
,case when ACVW_ALL_AC_ENTRIES.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=1 then cm.PAYMENT_DETAILS_1
    when bv_template_details.tmpldet_template_id=2 and ACVW_ALL_AC_ENTRIES.DRCR_IND='C'-- and-ul pentru CSIT-3637
         then 'Original Amt: '||FTTBS_CONTRACT_MASTER.dr_ccy||' '||trim(to_char(FTTBS_CONTRACT_MASTER.dr_amount,'99,999,999,999,999,990.99'))
    when bv_template_details.tmpldet_template_id=3 then cm.txn_ccy||' '||trim(to_char(cm.actual_amount,'99,999,999,999,999,990.99'))||
         case when cm.exch_rate<>1 and cm.exch_rate is not null then ' Exchange Rate '||--trim(to_char(cm.exch_rate,'99,999,999,999,999,990.9999'))
         (case when substr(to_char(cm.exch_rate),1,1)='.' then '0'||to_char(cm.exch_rate) else to_char(cm.exch_rate) end)--sa afisez toate zecimalele
         else '' end
    when bv_template_details.tmpldet_template_id=6 then FTTBS_CONTRACT_MASTER.cr_ccy||' '||trim(to_char(FTTBS_CONTRACT_MASTER.cr_amount,'99,999,999,999,999,990.99'))||
         case when FTTBS_CONTRACT_MASTER.exchange_rate<>1 and FTTBS_CONTRACT_MASTER.exchange_rate is not null then ' Exchange Rate '||--trim(to_char(FTTBS_CONTRACT_MASTER.exchange_rate,'99,999,999,999,999,990.9999'))
         (case when substr(to_char(FTTBS_CONTRACT_MASTER.exchange_rate),1,1)='.' then '0'||to_char(FTTBS_CONTRACT_MASTER.exchange_rate) else to_char(FTTBS_CONTRACT_MASTER.exchange_rate) end)--sa afisez toate zecimalele
         else '' end
   end
   else ''
end --as details2
--
,case when ACVW_ALL_AC_ENTRIES.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=1 then cm.PAYMENT_DETAILS_2
    when bv_template_details.tmpldet_template_id=2 and ACVW_ALL_AC_ENTRIES.DRCR_IND='C'-- and-ul pentru CSIT-3637
         then 'Received Amt: '||FTTBS_CONTRACT_MASTER.cr_ccy||' '||trim(to_char(FTTBS_CONTRACT_MASTER.cr_amount,'99,999,999,999,999,990.99'))
    when bv_template_details.tmpldet_template_id=3 then cm.PAYMENT_DETAILS_1
    when bv_template_details.tmpldet_template_id=6 then FTTBS_CONTRACT_MASTER.payment_details1
   end
   else ''
end --as details3
--
,case when ACVW_ALL_AC_ENTRIES.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=1 then cm.PAYMENT_DETAILS_3
    when bv_template_details.tmpldet_template_id=2 and ACVW_ALL_AC_ENTRIES.DRCR_IND='C'-- and-ul pentru CSIT-3637
         then case when FTTBS_CONTRACT_MASTER.exchange_rate<>1 and FTTBS_CONTRACT_MASTER.exchange_rate is not null then  'Rate: '||--trim(to_char(FTTBS_CONTRACT_MASTER.exchange_rate,'99,999,999,999,999,990.9999'))
         (case when substr(to_char(FTTBS_CONTRACT_MASTER.exchange_rate),1,1)='.' then '0'||to_char(FTTBS_CONTRACT_MASTER.exchange_rate) else to_char(FTTBS_CONTRACT_MASTER.exchange_rate) end)--sa afisez toate zecimalele
         else '' end
    when bv_template_details.tmpldet_template_id=3 then cm.PAYMENT_DETAILS_2
    when bv_template_details.tmpldet_template_id=6 then FTTBS_CONTRACT_MASTER.payment_details2
   end
   else ''
end --as details4
--
,case when ACVW_ALL_AC_ENTRIES.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=1 then cm.PAYMENT_DETAILS_4
    when bv_template_details.tmpldet_template_id=2 and ACVW_ALL_AC_ENTRIES.DRCR_IND='C'-- and-ul pentru CSIT-3637
         then FTTBS_CONTRACT_MASTER.payment_details1
    when bv_template_details.tmpldet_template_id=3 then cm.PAYMENT_DETAILS_3
    when bv_template_details.tmpldet_template_id=6 then FTTBS_CONTRACT_MASTER.payment_details3
   end
   else ''
end --as details5
--
,case when ACVW_ALL_AC_ENTRIES.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=2 and ACVW_ALL_AC_ENTRIES.DRCR_IND='C'-- and-ul pentru CSIT-3637
            then FTTBS_CONTRACT_MASTER.payment_details2
    when bv_template_details.tmpldet_template_id=3 then cm.PAYMENT_DETAILS_4
    when bv_template_details.tmpldet_template_id=6 then FTTBS_CONTRACT_MASTER.payment_details4
   end
   else ''
end --as details6
--
,case when ACVW_ALL_AC_ENTRIES.TRN_CODE=bv_template_details.tmpldet_trn_code
      and bv_template_details.tmpldet_template_id=2 and ACVW_ALL_AC_ENTRIES.DRCR_IND='C'-- and-ul pentru CSIT-3637
            then FTTBS_CONTRACT_MASTER.payment_details3
   else ''
end --as details7
--
,case when ACVW_ALL_AC_ENTRIES.TRN_CODE=bv_template_details.tmpldet_trn_code
      and bv_template_details.tmpldet_template_id=2 and ACVW_ALL_AC_ENTRIES.DRCR_IND='C'-- and-ul pentru CSIT-3637
             then FTTBS_CONTRACT_MASTER.payment_details4
   else ''
end --as details8
, puser
, sysdate
, pidproces
--, ISTM_INSTR_TXN.instr_no --DETB_RTL_TELLER.dr_instrument_code --chq number
,case when ACVW_ALL_AC_ENTRIES.TRN_CODE='CQW' and DETB_RTL_TELLER.product_code='LOCH' then DETB_RTL_TELLER.dr_instrument_code --pentru CSIT-3380
      when ACVW_ALL_AC_ENTRIES.TRN_CODE='CQW' and DETB_RTL_TELLER.product_code='LOCM' then DETB_RTL_TELLER.dr_instrument_code --pentru CSIT-3810
      when ACVW_ALL_AC_ENTRIES.TRN_CODE='BCI' and DETB_RTL_TELLER.product_code='BCSA' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3660
      when ACVW_ALL_AC_ENTRIES.TRN_CODE='BCQ' and DETB_RTL_TELLER.product_code='BCSA' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3660
      when ACVW_ALL_AC_ENTRIES.TRN_CODE='DDI' and DETB_RTL_TELLER.product_code='DDSA' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3665
      when ACVW_ALL_AC_ENTRIES.TRN_CODE='DDF' and DETB_RTL_TELLER.product_code='DDSA' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3665
      when ACVW_ALL_AC_ENTRIES.TRN_CODE='BCI' and DETB_RTL_TELLER.product_code='BCMI' then '' --cred --pentru CSIT 3786 nu trebuie sa pun nimic
      when ACVW_ALL_AC_ENTRIES.TRN_CODE='BCQ' and DETB_RTL_TELLER.product_code='BCMI' then '' --cred --dar pot fi comentate, pentru ca pe else nu am pus nimic
      when ACVW_ALL_AC_ENTRIES.TRN_CODE='BCC' and DETB_RTL_TELLER.product_code='BCMI' then '' --cred
      when ACVW_ALL_AC_ENTRIES.TRN_CODE='CQW' and DETB_RTL_TELLER.product_code='CQWL' then DETB_RTL_TELLER.dr_instrument_code--pentru CSIT-3778
      when ACVW_ALL_AC_ENTRIES.TRN_CODE='CQF' and DETB_RTL_TELLER.product_code='CQWL' then DETB_RTL_TELLER.dr_instrument_code--pentru CSIT-3778
      when ACVW_ALL_AC_ENTRIES.TRN_CODE='BCC' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3665
      when ACVW_ALL_AC_ENTRIES.TRN_CODE='CQW' and DETB_RTL_TELLER.product_code='CRCM' then DETB_RTL_TELLER.dr_instrument_code --pentru CSIT-4597
      end --chq number
, case when ACVW_ALL_AC_ENTRIES.trn_dt> bv_casa_account_set.accset_bank_date then 'Y' else 'N' end as future_trn_flag
, Case When drcr_ind='D' then DETB_RTL_TELLER.ofs_acc
  When drcr_ind='C' then DETB_RTL_TELLER.txn_acc
  Else null
  End as other_account --other account
,ACVW_ALL_AC_ENTRIES.related_account
,ACVW_ALL_AC_ENTRIES.related_customer
,ACVW_ALL_AC_ENTRIES.event --event_code
,dont_showin_stmt
FROM FCBOV.ACVW_ALL_AC_ENTRIES
Left join FCBOV.STTM_TRN_CODE  ON (STTM_TRN_CODE.TRN_CODE=ACVW_ALL_AC_ENTRIES.TRN_CODE)
Left join FCBOV.DETB_RTL_TELLER ON (ACVW_ALL_AC_ENTRIES.TRN_REF_NO=DETB_RTL_TELLER.TRN_REF_NO)
/*Left join FCBOV.FTTBS_CONTRACT_MASTER  ON (ACVW_ALL_AC_ENTRIES.module='FT' and ACVW_ALL_AC_ENTRIES.TRN_REF_NO=FTTBS_CONTRACT_MASTER.CONTRACT_REF_NO
  and( 1= case when ACVW_ALL_AC_ENTRIES.event_sr_no=FTTBS_CONTRACT_MASTER.event_seq_no then 1 --pentru CSIT-3637
  when
    to_char(FTTBS_CONTRACT_MASTER.accounting_date,'dd/mm/yyyy')= to_char(nvl(case when ACVW_ALL_AC_ENTRIES.module='RT' then DETB_RTL_TELLER.VALUE_DT
    else ACVW_ALL_AC_ENTRIES.VALUE_DT end ,ACVW_ALL_AC_ENTRIES.trn_dt),'dd/mm/yyyy')
    then 1
  else 0 end )
  )*/
Left join (select * from (select c.*,row_number() over (partition by contract_ref_no order by event_seq_no desc) rn
      from FCBOV.FTTBS_CONTRACT_MASTER  c) where rn=1
      )FTTBS_CONTRACT_MASTER on (FTTBS_CONTRACT_MASTER.contract_ref_no=ACVW_ALL_AC_ENTRIES.TRN_REF_NO and ACVW_ALL_AC_ENTRIES.module='FT')
inner join bv_casa_account_set ON ACVW_ALL_AC_ENTRIES.ac_no=bv_casa_account_set.cust_ac_no and bv_casa_account_set.branch_code=ACVW_ALL_AC_ENTRIES.ac_branch
--Left join FCBOV.ISTM_INSTR_TXN ON (ISTM_INSTR_TXN.contract_ref_no=ACVW_ALL_AC_ENTRIES.TRN_REF_NO)
Left join (select * from (select c.*,row_number() over (partition by contract_ref_no order by version_no desc) rn
      from FCBOV.ISTM_INSTR_TXN  c) where rn=1
      )ISTM_INSTR_TXN on (ISTM_INSTR_TXN.contract_ref_no=ACVW_ALL_AC_ENTRIES.TRN_REF_NO)
Left join fcbov.PCTB_CONTRACT_MASTER cm ON (ACVW_ALL_AC_ENTRIES.TRN_REF_NO=cm.AC_ENTRY_REF_NO--cm.contract_ref_no)
          and ACVW_ALL_AC_ENTRIES.ac_no=cm.cust_ac_no
          and ACVW_ALL_AC_ENTRIES.ac_branch =cm.cust_ac_brn
          and ACVW_ALL_AC_ENTRIES.fcy_amount=cm.fcy_amount)
Left join fcbov.CSTB_CC_PAYMENT_DTLS t ON (ACVW_ALL_AC_ENTRIES.TRN_REF_NO=t.trn_ref_no) --pentru credit card no
Left join fcbov.CATMS_STOP_PAYMENTS c on(ACVW_ALL_AC_ENTRIES.TRN_REF_NO=c.trn_ref_no --pentru CSIT-4026
          and ACVW_ALL_AC_ENTRIES.ac_no=c.account
          and ACVW_ALL_AC_ENTRIES.ac_branch =c.branch)
Left join bv_template_details on (ACVW_ALL_AC_ENTRIES.TRN_CODE=bv_template_details.tmpldet_trn_code and bv_template_details.tmpldet_status='1')
Left join fcbov.ISTBS_CONTRACTIS on(ISTBS_CONTRACTIS.contract_ref_no=ACVW_ALL_AC_ENTRIES.TRN_REF_NO
          and ISTBS_CONTRACTIS.event_seq_no=ACVW_ALL_AC_ENTRIES.event_sr_no
          and ISTBS_CONTRACTIS.account=ACVW_ALL_AC_ENTRIES.ac_no
          and ISTBS_CONTRACTIS.amount_tag=ACVW_ALL_AC_ENTRIES.amount_tag)--pentru completarea Details1 la F50,F51 --CSIT 3637
WHERE  (1=1)
--and ACVW_ALL_AC_ENTRIES.IC_BAL_INCLUSION='Y'  --comentat 18.04.2019 --CSIT-4392
and (ACVW_ALL_AC_ENTRIES.trn_dt > bv_casa_account_set.accset_last_stmt_date)
and ((prun_type='batch' and bv_casa_account_set.accset_final_stmt_flag='Y')
or (prun_type='adhoc' and bv_casa_account_set.adhoc_flag='Y' and ACVW_ALL_AC_ENTRIES.ac_no=pcont)) --pentru adhoc
and bv_casa_account_set.current_status_flag='Y'
and (1=case when pbranch is null then 1
            when pbranch is not null and bv_casa_account_set.branch_code=pbranch then 1
            else 0 end) --conditie pbranch 18.10.2018
and ACVW_ALL_AC_ENTRIES.TRN_CODE<>'RVL'
and ACVW_ALL_AC_ENTRIES.TRN_CODE<>'REV' --adaugata 03.06.2019
and ACVW_ALL_AC_ENTRIES.TRN_CODE<>'MGR';
commit;

--populare cheque_number pentru trn_code=CQR, CSIT-4009
/*merge into stg_transactions t
using(
select  listagg(cheque_number,'-') within group(order by cheque_number) as cheque_no, ac_no, trn_dt
from (select distinct cheque_number ,ac_no,trn_dt from stg_transactions
where (1=1) -- ac_no='50000099676'
and trn_code='CQW'
and drcr_ind='D'
and event_code in ('REVR' , 'INIT'))
group by ac_no,trn_dt
)baza
on(t.ac_no=baza.ac_no and t.trn_dt=baza.trn_dt )
when matched then update
set details1='CHQ NUMBER/S: '||baza.cheque_no--cheque_number=baza.cheque_no
where trn_code='CQR'
and event_code='ILIQ'
and details1 is null; --cheque_number is null;
commit;*/
merge into stg_transactions t
using(
Select t.account_no,
t.ent_dt,
t.amt,
rtrim(xmlagg(xmlelement(e, t.check_no || ';')).extract('//text()'),',') as cheque_no
from (Select distinct a.account_no, b.ent_dt, b.amt, a.check_no
from fcbov.fbtb_ovd_cu a, fcbov.ICTB_ENTRIES_HISTORY b
where (1=1)--a.account_no = '50000099676'--
and a.account_no = b.acc
and b.prod = 'CRCH'
and b.ent_dt = a.brn_ovddate) t
group by account_no, ent_dt, amt
)baza
on(t.ac_no=baza.account_no and t.trn_dt=baza.ent_dt and t.fcy_amount=baza.amt )
when matched then update
set details1='CHQ NUMBER/S: '||baza.cheque_no
where trn_code='CQR'
and event_code='ILIQ'
and details1 is null;
commit;

--populare account_designation cu ac_desc
merge into stg_transactions trn
USING(
select cust_ac_no, ac_desc
from fcbov.sttms_cust_account )baza
ON (trn.trn_code='AAT' and trn.other_account=baza.cust_ac_no)
when matched then update
set
account_designation=baza.ac_desc
where (1=1)
and trn.trn_code='AAT'
and dont_showin_stmt='N';
commit;


--populare account_designation cu other_account
merge into stg_transactions trn
USING(
select distinct
stanga.branch_code stbranch_code
,stanga.cust_ac_no stcust_ac_no
--,stanga.joint_holder_code stjhc
--,stanga.joint_holder_description stjhc_desc
,dreapta.branch_code drbranch_code
,dreapta.cust_ac_no drcust_ac_no
--,dreapta.joint_holder_code drjhc
--,dreapta.joint_holder_description drjhc_desc
from
(
select branch_code, cust_ac_no, joint_holder_code, joint_holder_description
from fcbov.sttm_ac_linked_entities a) stanga,
(
select branch_code, cust_ac_no, joint_holder_code, joint_holder_description
from fcbov.sttm_ac_linked_entities a) dreapta
where stanga.cust_ac_no <> dreapta.cust_ac_no
and stanga.joint_holder_code=dreapta.joint_holder_code
)baza
ON (trn.trn_code='AAT'
And trn.branch_code=baza.stbranch_code
And trn.ac_no=baza.stcust_ac_no
And trn.other_account=baza.drcust_ac_no
)
when matched then update
set
trn.account_designation= trn.other_account
where  trn.trn_code='AAT'
and dont_showin_stmt='N';
commit;




return 'OK';
---------
exception
  when exceptie then
  rollback;

  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  return wmesaj;

end insert_trn_test;
-------------------------------------------------------
function insert_trn_gsit(pidproces in number
  , puser in varchar2
  , pbranch in varchar2
  , prun_type in varchar2
  --, pcont varchar2
  ,pdate_to_casa date)
RETURN varchar2 is

wmesaj varchar2(4000);--nu stiu daca mai trebuie
exceptie exception;

begin
/*
creat de: carmen
data: martie 2019
modificat: 18.04.2019 --CSIT-4392
scop: se face insertul in tabelul stg_transactions daca parametrul din bovsecurity system_type=PROD

modificat 08.08.2019
am adaugat coloana product_code

modificat 16.09.2019
pentru CUAT-676:  and a.TRN_CODE<>'MGR' (sa excluda tranzactiile de migrare)

modificat 17.10.2019
-> am setat flag-ul future_trn_flag diferit pentru CASA si TD

modificat 30.04.2020 (pe test)
pentru CPRD-1666: pt TD -> daca motivul este Account Closed, dar nu s-a inchis la maturity_date (maturity_date este in viitor/trecut)

modificat 04.05.2020 (pe test)
pentru CPRD-1666: la TD + Account CLosed -> am pus bank_date pe date_to (am verificat cu bank_date)

modificat 07.05.2020 (pe test)
pentru CPRD-1681 - am scos conditiile trn_code<>REV , RVL si am adaugat alta

modificat 19.05.2020(pe test)
pentru CPRD-1681 - am inlocuit conditia fcy_amount is null cu nvl(fcy_amount,0)=0

modificat 05.08.2020 (pe dev)
pentru CPRD-2170
*/
if prun_type = 'batch' then
  EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML' ;

  insert into stg_transactions
  (process_number,
  ac_no,
  branch_code,
  module,
  trn_ref_no,
  ac_entry_sr_no,
  ac_ccy,
  trn_code,
  trn_dt,
  value_dt,
  fcy_amount,
  lcy_amount,
  drcr_ind,
  external_ref_no,
  txn_acc,
  txn_ccy,
  txn_amount,
  ofs_acc,
  ofs_ccy,
  ofs_amount,
  exch_rate,
  narrative,
  trn_desc,
  cheque_number,
  future_trn_flag,
  other_account,
  account_designation,
  related_account,
  related_customer,
  event_code,
  details1,
  details2,
  details3,
  details4,
  details5,
  details6,
  details7,
  details8,
  dont_showin_stmt,
  created_by,
  date_created,
  final_details1,
  final_details2,
  final_details3,
  final_details4,
  final_details5,
  final_details6,
  final_details7,
  final_details8,
  product_code)

  select /*+ parallel */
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
  --case when a.trn_dt> c.accset_bank_date then 'Y' else 'N' end as future_trn_flag, --nu o sa mai fie bank_date,
  case when (case when nvl(c.account_type,'N')<>'Y' then a.trn_dt else nvl(a.value_dt,a.trn_dt) end) >
  (case when nvl(c.account_type,'N')<>'Y' then pdate_to_casa --pt CASA
        --when nvl(c.account_type,'N')='Y' and nvl(c.accset_closed_stmt_flag,'N')='Y' and nvl(c.td_close_on_maturity,'N')='Y' then nvl(c.td_maturity_date, c.accset_bank_date) --TD+ AccountClosed --comentat 04.05.2020
        when nvl(c.account_type,'N')='Y' and nvl(c.accset_closed_stmt_flag,'N')='Y' then c.accset_bank_date -- modificat 30.04.2020, CPRD-1666: inseamna ca motivul este Account Closed, dar nu s-a inchis la maturity_date --> iau tranzactiile pana la data bancara curenta
        when nvl(c.account_type,'N')='Y' and nvl(c.td_renewed_flag,'N')='Y' then nvl(c.last_rollover_date, c.accset_bank_date) --TD+ Renewed
        else c.accset_bank_date --TD+EOY
   end) then 'Y' else 'N'  end as future_trn_flag, --future_trn_flag,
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
  puser, --a.created_by,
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
   from bv_all_ac_entries a
  inner join bv_casa_account_set c on (a.ac_no=c.cust_ac_no /*and a.branch_code=c.branch_code*/) --modificat 05.02.2020
  WHERE  (1=1)
  and  c.accset_final_stmt_flag='Y'
  --and a.IC_BAL_INCLUSION='Y' --comentat 18.04.2019 --CSIT-4392
  --and (a.trn_dt > c.accset_last_stmt_date) -inlocuita cu:
  and (case when nvl(c.account_type,'N')<>'Y' then a.trn_dt
            else nvl(a.value_dt,a.trn_dt)
       end) > c.accset_last_stmt_date --asta pun daca verific cu value_date pt TD

  and nvl(c.current_status_flag,'N')='Y'
  and (1=case when pbranch is null then 1
              when pbranch is not null and a.branch_code=pbranch then 1
              else 0 end)
  --and a.TRN_CODE<>'RVL'
  --and a.TRN_CODE<>'REV' --adaugata 03.06.2019 --CSIT-4697
  --and 1=case when a.ac_ccy<>'EUR' and nvl(a.fcy_amount,0)=0 then 0 --modificat 19.05.2020 a.fcy_amount is null pentru CPRD-1681 --modificat 07.05.2020 pt excluderea tranzactiilor revaluation CPRD-1681
         --    else 1 end
  and not (a.ac_ccy<>'EUR' and nvl(a.fcy_amount,0)=0) --modificat 28.05.2020 conditia de mai sus era inceata
  and a.TRN_CODE<>'MGR'; --adaugata pe 16.09.2019

else --sunt pe adhoc
  insert into stg_transactions
  (process_number,
  ac_no,
  branch_code,
  module,
  trn_ref_no,
  ac_entry_sr_no,
  ac_ccy,
  trn_code,
  trn_dt,
  value_dt,
  fcy_amount,
  lcy_amount,
  drcr_ind,
  external_ref_no,
  txn_acc,
  txn_ccy,
  txn_amount,
  ofs_acc,
  ofs_ccy,
  ofs_amount,
  exch_rate,
  narrative,
  trn_desc,
  cheque_number,
  future_trn_flag,
  other_account,
  account_designation,
  related_account,
  related_customer,
  event_code,
  details1,
  details2,
  details3,
  details4,
  details5,
  details6,
  details7,
  details8,
  dont_showin_stmt,
  created_by,
  date_created,
  final_details1,
  final_details2,
  final_details3,
  final_details4,
  final_details5,
  final_details6,
  final_details7,
  final_details8,
  product_code)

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
  --case when a.trn_dt> c.accset_bank_date then 'Y' else 'N' end as future_trn_flag, --nu o sa mai fie bank_date,
  case when (case when nvl(c.account_type,'N')<>'Y' then a.trn_dt else nvl(a.value_dt,a.trn_dt) end) >
  (case when nvl(c.account_type,'N')<>'Y' then pdate_to_casa --pt CASA
        --when nvl(c.account_type,'N')='Y' and nvl(c.accset_closed_stmt_flag,'N')='Y' and nvl(c.td_close_on_maturity,'N')='Y' then nvl(c.td_maturity_date, c.accset_bank_date) --TD+ AccountClosed --comentat 04.05.2020
        when nvl(c.account_type,'N')='Y' and nvl(c.accset_closed_stmt_flag,'N')='Y' then c.accset_bank_date -- modificat 30.04.2020, CPRD-1666: inseamna ca motivul este Account Closed, dar nu s-a inchis la maturity_date --> iau tranzactiile pana la data bancara curenta
        when nvl(c.account_type,'N')='Y' and nvl(c.td_renewed_flag,'N')='Y' then nvl(c.last_rollover_date, c.accset_bank_date) --TD+ Renewed
        else c.accset_bank_date --TD+EOY
   end) then 'Y' else 'N'  end as future_trn_flag, --future_trn_flag,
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
  puser, --a.created_by,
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
   from bv_all_ac_entries a
  inner join bv_casa_account_set c on (a.ac_no=c.cust_ac_no /*and a.branch_code=c.branch_code*/) --modificat 05.02.2020
  inner join stg_conturi_adhoc t on (a.ac_no=t.cont_adhoc and t.status='U' and t.idproces=pidproces)
  WHERE  (1=1)
  and c.adhoc_flag='Y'
  and (case when nvl(c.account_type,'N')<>'Y' then a.trn_dt
            else nvl(a.value_dt,a.trn_dt)
       end) > c.accset_last_stmt_date --asta pun daca verific cu value_date pt TD
  and nvl(c.current_status_flag,'N')='Y'
  and (1=case when pbranch is null then 1
              when pbranch is not null and a.branch_code=pbranch then 1
              else 0 end)
  and not (a.ac_ccy<>'EUR' and nvl(a.fcy_amount,0)=0) --modificat 28.05.2020 conditia de mai sus era inceata
  and a.TRN_CODE<>'MGR'; --adaugata pe 16.09.2019
end if;

commit;

return 'OK';
---------
exception
  when exceptie then
  rollback;

  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  return wmesaj;

end insert_trn_gsit;
-------------------------------------------------------
function get_daily_trn_step1(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2 is

wmesaj varchar2(4000);
exceptie exception;

sqlstmt varchar2(4000);
wsystemparams bovsecurity.bv_system_parameters%rowtype;
wsttm_dates fcbov.sttm_dates%rowtype;
--wcnt number;

begin
/*
creat de: carmen
data: martie 2019
modificat: 29.05.2019 --detaliile pe utility
scop: se face insertul in tabelul bv_all_ac_entries daca parametrul din bovsecurity system_type<>TEST
aici sunt toate tranzactiile, se face la fiecare EOD
modificat 08.07.2019: modificat insertul in bv_all_ac_entries (cu merge),
 adaugat UNION
     select 'TLQ' from dual)--pentru CSIT-3845
     + detaliile pentru N03 (details1 .. 8)

!atentie: pe productie se elimina conditia branch_code<>341 de la insertul pe bv_all_ac_entries

modificat 24.07.2019
insertul pe stg_trn_daily_log pentru CSIT-4543/4544 si pentru CSIT-4539/4538,
am populat coloanele exch_rate, other_account, ofs_ccy, of_amount, ofs_account
din tabela FCBOV.FTTBS_CONTRACT_MASTER (pentru CSIT-4543/4544)
din tabela FCBOV.SITBS_CONTRACT_MASTER (pentru CSIT-4539/4538)

modificat 25.07.2019
am adaugat trim(substr(account_designation,1,35)) la popularea pe details1, sa se puna maxim 35 caractere pentru ac_no/ac_desc

modificat 30.07.2019
cust_ac_no cu contract_ref_no pentru detaliile pe utility

modificat 31.07.2019
am adaugat coloana amount_tag pe stg_trn_daily_log si bv_all_ac_entries

modificat 02.08.2019
pentru CSIT-3844, trn_code=ITS, populare final_details1 cu From Account ac_no/ac_desc

modificat 05.08.2019
modificat update-ul pe final_details1 pentru CSIT-3844 (trn_code='ITS')

modificat 08.08.2019
am adaugat left join fcbov.cstb_clearing_master pentru CUAT-481 (sa pun pe narrative de aici pe tranzactii)
am adaugat left join fcbov.DETB_RT_MIC_MASTER_EE_CU pentru CUAT-426 (sa pun pe narrative de aici pe tranzactii)

modificat 13.08.2019
cf cu mailul de la Teo Macovei pentru Term deposit, pentru trn_desc am pus un case

modificat 14.08.2019
pentru CUAT-356, am luat narrative diferit pentru ecranul 1006 si drcr_ind=C
+ am modificat la popularea coloanelor details1,..8 pentru tipul 1,3,6 am adaugat conditia: and dl.DRCR_IND='D'

modificat 28.08.2019
pentru CUAT-756  - am pus nvl(narrative, addl_text) (Additional Text)
+ and trn_code<>'N02' la popularea coloanei final_details2 (nu trebuie sa se populeze pentru N02)

modificat 03.09.2019
pentru CUAT-793 - am modificat left join-ul cu sitb_cm
+ am adaugat conditia la popularea col trn_desc: and ictm.maturity_date is not null --adaugat pentru CUAT-746
sa imi puna pe trn_desc ce am scris doar pentru term deposit (pentru CASA sa imi lase descrierea)

modificat 04.09.2019
pentru CUAT-333 - am populat details1 .. details6 pentru trn_code=F09

modificat 06.09.2019
 --am adaugat replace-ul -- mail Certificate of Fixed Deposit (Teo Macovei) (am verificat sa fie la fel - pentru trn_desc)

modificat 11.09.2019
am adaugat la other_account pentru CUAT-790:
  when dl.TRN_CODE='N02' and drcr_ind='D' then sitb_cm.cr_account --pentru CUAT-790
  when dl.TRN_CODE='N02' and drcr_ind='C' then sitb_cm.dr_account --pentru CUAT-790

modificat 13.09.2019
pentru CUAT-1228: am scos and drcr_ind='D' din popularea coloanelor de detalii pentru template_id=3 (sa se populeze detaliile si pe partea de credit)

modificat 16.09.2019
CUAT-1231 - am modificat pe else sa ramana doar rtl.narrative si am mai pus un when pentru CUAT-756
CUAT-333 - am adaugat la popularea coloanei other_account when product in select...

modificat 17.09.2019
pentru CUAT-792 am modificat popularea coloanei exch_rate pentru ecranul SIDTRONL

modificat 04.10.2019
am adaugat coloana FT_PAYMENT_DETAILS1 (populata din tabela fcbov.FTTB_CONTRACT_MASTER  -> coloana payment_details1 in tabelele bv_all_ac_entries, stg_trn_daily_log

modificat 10.10.2019
pt TD popularea coloanei trn_desc (conform cu mailul de la Teo din 02.10.2019)
-am modificat din subinterogare in left join

modificat 15.10.2019
pentru CUAT-1763 --la ecranul DEDJNLON sa puna Additional Text pe Narrative daca exista
pentru CSIT-4538 --am comentat conditia ac_no (din tabela de tranzactii) = cust_ac_no (din tabelele de detalii pt utility)

modificat 22.10.2019
pentru CUAT-792 --> exchange_rate

modificat 23.10.2019
pentru CUAT-1763 - > am pus additional text pe narrative pentru trn_code=TAF

modificat 31.10.2019
pentru CUAT-2296 (sa adaug detalii pe tranzactiile 24T, 24B, 24A - la fel ca AAT)
+am adaugat trn_code: 24A, 24B si 24T in template_id=8 (sa se puna details1 cu ac_no/ac_desc si details2 cu exch_rate, ccy, amt daca are exch_rate)
+pt CUAT-608 sa imi afiseze 10% pe trn_desc, nu 10.0% (pentru trn_code=ITS)

modificat 01.11.2019
popularea coloanei value_dt  --> se ia doar din daily_log

modificat 14.11.2019
pentru CUAT-608 -> am modificat rtrim(to_char(udevals.suma,'FM99,999,999,999,999,990.99'),'.')
cu rtrim(to_char(udevals.suma,'FM99,999,999,999,999,990.99999'),'.') (mai multi 9 dupa virgula)

modificat 06.12.2019
->am adaugat substr la popularea coloanei details1 -> maxim 255 caractere

modificat 10.12.2019
pentru CUAT-2663 -> left join-ul cu udevals -> daca value_dt=data migrarii, atunci iau suma de pe intervalul cu value_date<next_eff_dt
altfel, iau suma de pe intervalul cu value_date>ude_eff_dt

modificat 14.01.2020
pentru CPRD-260 -> pe narrative pun additional text daca module=DE
pentru mail-ul de la Ricky : Statement Issues noted -> pct.2 -> am comentat product_code='CQWL' sa se puna chq_no pentru toate trn_code=CQF
       -> pentru punctul 3 -> am creat template cu id-ul 10 si am adaugat trn_code=OSW in bv_template_details
                           -> am populat details1 cu related_account pentru template_id=10

modificat 27.01.2020(pe test)
pentru CPRD-260 -> am modificat join-ul cu tabela de additional_text

modificat 12.03.2020(pe test)
am adaugat o coloana noua in stg_trn_daily_log si bv_all_ac_entries
(addl_text varchar2(255) -> se populeaza din fcbov.CSTBS_ADDL_TEXT coloana addl_text)

modificat 10.04.2020 (pe test)
am adaugat si populat coloanele save_timestamp si auth_timestamp pe bv_all_ac_entries si stg_trn_daily_log
(pentru Adrian mail: transaction details view)
pentru CPRD-969 -> am modificat selectul pe utility sa nu se mai ia 30 caractere si sa nu mai puna spatiu unde este null

modificat 04.08.2020 (dev)
pentru CPRD-2029 -> am pus pe details2 value_date pentru trn_code=CQR

Radu Olteanu-Constantin: change 4/25/2021 (prod)
added hints (paralell + append nologging) when inserting into the STG_STMT_UTILITY_DETAILS table, because the eod process got stuck.

modificat 17.05.2021
pentru CREQ-541 -> am facut delete din tabela STG_ACTB_DAILY_LOG_PREV_DAY

modificat 24.05.2021
pentru CREQ-541 -> am adaugat batch pe run_type cand am apelat message_log

modificat 01.03.2022 Creq 639 modificari OBPM- Victor

modificat 30.03.2022
pentru CREQ-423 -> am adaugat 2 template-uri (id 11 si 12) pentru trn_code DLD si TRN. Am populat narrative pt ele cu REMARKS_CREDIT/REMARKS_DEBIT

modificat 21.07.2021
pentru CREQ-690 -> selectul pe detalii utility pentru OBPM
*/
EXECUTE IMMEDIATE 'ALTER SESSION DISABLE PARALLEL DML';
if pidproces is null then
 select bv_processes_sq.nextval into pidproces  from dual;
end if;

--verific parametrii de sistem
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

if wsystemparams.fcc_start_date is null then --verific daca data la care incepe sa ruleze pe flex este null
  wmesaj:='bv_system_parameters.FCC_START_DATE is null!';
  raise exceptie;
end if;

--iau data bancara pentru branch-ul specificat sau 301
begin
  select * into wsttm_dates from fcbov.sttm_dates a
   where (1=1)
   and 1= case when wsystemparams.system_type<>'TEST' and branch_code=wsystemparams.ho_branch_code then 1
            when wsystemparams.system_type='TEST' and branch_code=pbranch then 1
            else 0
            end;
  --iau data bancara care s-a schimbat, sa fie la toate procesele la fel
  pdate:=wsttm_dates.prev_working_day; --.today;
exception
  when no_data_found then
    wmesaj:='Banking date not found in fcbov.sttm_dates!';
    raise exceptie;
end;

--pdate:=pdate-1; --doar se afiseaza in bv_run_log, nu se foloseste in alta parte, si este data bancara-1
--(sa fie aceeasi data bancara la toate procesele la o rulare)

message_log
(pidproces
,1 --info
,'get_daily_log step1'
,pdate
,'Start'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

--pasul 0, fac o copie a tabelului stg_actb_daily_log
--nu mai sterg, sa avem tranzactiile daca ruleaza cu eroare!!!
--sqlstmt:='truncate table STG_ACTB_DAILY_LOG_PREV_DAY';
--execute immediate sqlstmt;
delete from STG_ACTB_DAILY_LOG_PREV_DAY --adaugat 17.05.2021 -- CREQ-541
where bank_date < pdate - 5; --las doar ultimele 5 date bancare
commit;


insert into STG_ACTB_DAILY_LOG_PREV_DAY(module,
trn_ref_no,
event_sr_no,
event,
ac_entry_sr_no,
ac_branch,
ac_no,
ac_ccy,
drcr_ind,
trn_code,
amount_tag,
fcy_amount,
exch_rate,
lcy_amount,
related_customer,
related_account,
related_reference,
mis_flag,
mis_head,
trn_dt,
value_dt,
txn_init_date,
financial_cycle,
period_code,
instrument_code,
batch_no,
curr_no,
user_id,
bank_code,
avldays,
balance_upd,
type,
auth_id,
print_stat,
auth_stat,
category,
cust_gl,
distributed,
node,
delete_stat,
on_line,
updact,
node_sr_no,
netting_ind,
ib,
flg_position_status,
glmis_update_flag,
product_accrual,
glmis_update_status,
vdbal_update_flag,
product,
glmis_val_upd_flag,
external_ref_no,
processed_flag,
mis_spread,
cust_gl_update,
dont_showin_stmt,
ic_bal_inclusion,
aml_exception,
orig_pnl_gl,
stmt_dt,
entry_seq_no,
il_bvt_processed,
virtual_ac_no,
claim_amount,
save_timestamp,
auth_timestamp,
grp_ref_no,
rel_event_sr_no,
product_processor,
related_ac_entry_sr_no,
bank_date,
date_created,
created_by,
id_proces
) select module,
        trn_ref_no,
        event_sr_no,
        event,
        ac_entry_sr_no,
        ac_branch,
        ac_no,
        ac_ccy,
        drcr_ind,
        trn_code,
        amount_tag,
        fcy_amount,
        exch_rate,
        lcy_amount,
        related_customer,
        related_account,
        related_reference,
        mis_flag,
        mis_head,
        trn_dt,
        value_dt,
        txn_init_date,
        financial_cycle,
        period_code,
        instrument_code,
        batch_no,
        curr_no,
        user_id,
        bank_code,
        avldays,
        balance_upd,
        type,
        auth_id,
        print_stat,
        auth_stat,
        category,
        cust_gl,
        distributed,
        node,
        delete_stat,
        on_line,
        updact,
        node_sr_no,
        netting_ind,
        ib,
        flg_position_status,
        glmis_update_flag,
        product_accrual,
        glmis_update_status,
        vdbal_update_flag,
        product,
        glmis_val_upd_flag,
        external_ref_no,
        processed_flag,
        mis_spread,
        cust_gl_update,
        dont_showin_stmt,
        ic_bal_inclusion,
        aml_exception,
        orig_pnl_gl,
        stmt_dt,
        entry_seq_no,
        il_bvt_processed,
        virtual_ac_no,
        claim_amount,
        save_timestamp,
        auth_timestamp,
        grp_ref_no,
        rel_event_sr_no,
        product_processor,
        related_ac_entry_sr_no,
        bank_date,
        date_created,
        created_by,
        pidproces
 from STG_ACTB_DAILY_LOG;
commit;

--pas1: truncate STG_ACTB_DAILY_LOG
sqlstmt:='truncate table STG_ACTB_DAILY_LOG';
execute immediate sqlstmt;


message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'START:Insert into STG_ACTB_DAILY_LOG'
,puser
,'batch'
,'');

--pas2: insert-ul in STG_ACTB_DAILY_LOG (iau tranzactiile conturilor curente din fcc_orion)
insert into STG_ACTB_DAILY_LOG(module,
trn_ref_no,
event_sr_no,
event,
ac_entry_sr_no,
ac_branch,
ac_no,
ac_ccy,
drcr_ind,
trn_code,
amount_tag,
fcy_amount,
exch_rate,
lcy_amount,
related_customer,
related_account,
related_reference,
mis_flag,
mis_head,
trn_dt,
value_dt,
txn_init_date,
financial_cycle,
period_code,
instrument_code,
batch_no,
curr_no,
user_id,
bank_code,
avldays,
balance_upd,
type,
auth_id,
print_stat,
auth_stat,
category,
cust_gl,
distributed,
node,
delete_stat,
on_line,
updact,
node_sr_no,
netting_ind,
ib,
flg_position_status,
glmis_update_flag,
product_accrual,
glmis_update_status,
vdbal_update_flag,
product,
glmis_val_upd_flag,
external_ref_no,
processed_flag,
mis_spread,
cust_gl_update,
dont_showin_stmt,
ic_bal_inclusion,
aml_exception,
orig_pnl_gl,
stmt_dt,
entry_seq_no,
il_bvt_processed,
virtual_ac_no,
claim_amount,
save_timestamp,
auth_timestamp,
grp_ref_no,
rel_event_sr_no,
product_processor,
related_ac_entry_sr_no,
bank_date,
date_created,
created_by)

select --fcc.*
fcc.MODULE,
fcc.TRN_REF_NO,
fcc.EVENT_SR_NO,
fcc.EVENT,
fcc.AC_ENTRY_SR_NO,
fcc.AC_BRANCH,
fcc.AC_NO,
fcc.AC_CCY,
fcc.DRCR_IND,
fcc.TRN_CODE,
fcc.AMOUNT_TAG,
fcc.FCY_AMOUNT,
fcc.EXCH_RATE,
fcc.LCY_AMOUNT,
fcc.RELATED_CUSTOMER,
fcc.RELATED_ACCOUNT,
fcc.RELATED_REFERENCE,
fcc.MIS_FLAG,
fcc.MIS_HEAD,
fcc.TRN_DT,
fcc.VALUE_DT,
fcc.TXN_INIT_DATE,
fcc.FINANCIAL_CYCLE,
fcc.PERIOD_CODE,
fcc.INSTRUMENT_CODE,
fcc.BATCH_NO,
fcc.CURR_NO,
fcc.USER_ID,
fcc.BANK_CODE,
fcc.AVLDAYS,
fcc.BALANCE_UPD,
fcc.TYPE,
fcc.AUTH_ID,
fcc.PRINT_STAT,
fcc.AUTH_STAT,
fcc.CATEGORY,
fcc.CUST_GL,
fcc.DISTRIBUTED,
fcc.NODE,
fcc.DELETE_STAT,
fcc.ON_LINE,
fcc.UPDACT,
fcc.NODE_SR_NO,
fcc.NETTING_IND,
fcc.IB,
fcc.FLG_POSITION_STATUS,
fcc.GLMIS_UPDATE_FLAG,
fcc.PRODUCT_ACCRUAL,
fcc.GLMIS_UPDATE_STATUS,
fcc.VDBAL_UPDATE_FLAG,
fcc.PRODUCT,
fcc.GLMIS_VAL_UPD_FLAG,
fcc.EXTERNAL_REF_NO,
fcc.PROCESSED_FLAG,
fcc.MIS_SPREAD,
fcc.CUST_GL_UPDATE,
fcc.DONT_SHOWIN_STMT,
fcc.IC_BAL_INCLUSION,
fcc.AML_EXCEPTION,
fcc.ORIG_PNL_GL,
fcc.STMT_DT,
fcc.ENTRY_SEQ_NO,
fcc.IL_BVT_PROCESSED,
fcc.VIRTUAL_AC_NO,
fcc.CLAIM_AMOUNT,
fcc.SAVE_TIMESTAMP,
fcc.AUTH_TIMESTAMP,
fcc.GRP_REF_NO,
fcc.REL_EVENT_SR_NO,
fcc.PRODUCT_PROCESSOR,
fcc.RELATED_AC_ENTRY_SR_NO,
pdate,
sysdate,
nvl(puser,'admin')
from fcbov.ACTB_DAILY_LOG@fcrptprd fcc
inner join fcbov.sttm_cust_account@fcrptprd fcb
on (fcc.ac_no=fcb.cust_ac_no);
--where fcc.DELETE_STAT <> 'D';--adaugata 11.04.2019 --iau toate tranzactiile, asa cum sunt in fcc_orion, 17.04.2019
commit;

message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'END:Insert into STG_ACTB_DAILY_LOG'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');


--pas3: truncate stg_trn_daily_log (structura ca stg_transactions, contine tranzactiile din ziua curenta)
sqlstmt:='truncate table stg_trn_daily_log';
execute immediate sqlstmt;

sqlstmt:='truncate table STG_TRN_DAILY_NONUQ';
execute immediate sqlstmt;


message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'START:Insert into STG_TRN_DAILY_NONUQ'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

--pas4: insertul in stg_trn_daily_log
--INSERT INTO STG_TRN_DAILY_LOG modificat Victor CREQ- 639 removed the Unique Key. than insert back in stg_trn_daily_log
INSERT INTO STG_TRN_DAILY_NONUQ
(ac_no,
branch_code,
module,
trn_ref_no,
ac_entry_sr_no,
ac_ccy,
trn_code,
trn_dt,
value_dt,
fcy_amount,
lcy_amount,
drcr_ind,
external_ref_no,
txn_acc,
txn_ccy,
txn_amount,
ofs_acc,
ofs_ccy,
ofs_amount,
exch_rate,
narrative,
trn_desc,
details1,
details2,
details3,
details4,
details5,
details6,
details7,
details8,
created_by,
date_created,
process_number,
cheque_number,
--future_trn_flag, --am scos coloana din tabelul acesta!
other_account,
related_account,
related_customer,
event_code,
dont_showin_stmt,
bank_date,
IC_BAL_INCLUSION,
delete_stat,
BALANCE_UPD,
product_code,
user_id,
event_sr_no,
amount_tag,
FT_payment_details1, --adaugat 04.10.2019 -- pentru CORONA
addl_text, --adaugat 12.03.2020 -- pentru CORONA
save_timestamp, --adaugat 10.04.2020
auth_timestamp --adaugat 10.04.2020
)
with udevals as (select nvl(rate,0)+nvl(amt,0) as suma,cond_key,ude_eff_dt,prod
  ,lead(ude_eff_dt,1,to_date('01.01.3000','dd.mm.yyyy')) over (partition by cond_key,prod order by ude_eff_dt asc ) as next_dt
  from fcbov.ictb_udevals@fcrptprd
  where ude_id='INTEREST_RATE')  --adaugat 10.10.2019 pentru CUAT-608 si 1801
 --am creat o noua coloana cu urmatoare ude_eff_dt si cand iau linia din tabel, trebuie ca value_dt sa fie intre ude_eff_dt si urm valoare
 --dar strict mai mare decat ude_eff_dt (linia cu cea mai mare ude_eff_dt, dar ude_eff_dt < value_date!)

select dl.ac_no
, dl.ac_branch --casa.Branch_Code
, dl.module
, dl.TRN_REF_NO
, dl.AC_ENTRY_SR_NO
, dl.AC_CCY
, dl.TRN_CODE
, dl.TRN_DT
,/*case when dl.module='RT' then rtl.VALUE_DT
  else dl.VALUE_DT
  end --value_date*/
  dl.VALUE_DT ---modificat 01.11.2019 sa ia doar din daily_log
, case when dl.AC_CCY='EUR' then dl.LCY_AMOUNT
  else  dl.FCY_AMOUNT end
, dl.LCY_AMOUNT
, dl.DRCR_IND
, dl.EXTERNAL_REF_NO
--modificate pentru CSIT-4543
, case when dl.TRN_CODE='F01'  then FTTBS_CONTRACT_MASTER.dr_account
       when dl.TRN_CODE='N01'  then sitb_cm.dr_account
       else rtl.TXN_ACC end --TXN_ACC
, case when dl.TRN_CODE='F01'  then FTTBS_CONTRACT_MASTER.dr_ccy
       when dl.TRN_CODE='N01'  then sitb_cm.dr_acc_ccy
       else rtl.TXN_CCY end --TXN_CCY
, case when dl.TRN_CODE='F01'  then FTTBS_CONTRACT_MASTER.dr_amount
       --when dl.TRN_CODE='N01'  then sitb_cm.dr_amt
       else rtl.TXN_AMOUNT end --TXN_AMOUNT
, case when dl.TRN_CODE='F01'  then FTTBS_CONTRACT_MASTER.cr_account
       when dl.TRN_CODE='N01'  then sitb_cm.cr_account
       else rtl.OFS_ACC end -- OFS_ACC
, case when dl.TRN_CODE='F01'  then FTTBS_CONTRACT_MASTER.cr_ccy
       when dl.TRN_CODE='N01'  then sitb_cm.cr_acc_ccy
       else rtl.OFS_CCY end -- OFS_CCY
, case when dl.TRN_CODE='F01' then FTTBS_CONTRACT_MASTER.cr_amount
       when dl.TRN_CODE='N01'  then sitb_cm.si_amt
       else rtl.OFS_AMOUNT end --OFS_AMOUNT
, case when dl.TRN_CODE='F01' then FTTBS_CONTRACT_MASTER.exchange_rate
       when dl.product in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE in ('SI') AND RECORD_STAT='O' AND AUTH_STAT ='A') and dl.trn_code='N01'
            then nvl(ISTBS_CONTRACTIS_ex.ex_rate, rtl.EXCH_RATE) --pentru CUAT-792
       when dl.product in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE in ('SI') AND RECORD_STAT='O' AND AUTH_STAT ='A')
            then nvl(ISTBS_CONTRACTIS.ex_rate, rtl.EXCH_RATE) --pentru CUAT-792
       else nvl(rtl.EXCH_RATE, dl.exch_rate) end --exch_rate
, case when dl.TRN_CODE='TDO'  then ''
    when dl.TRN_CODE='DDF' then ''
    when dl.TRN_CODE='CHC' then ''
    when dl.TRN_CODE='CHP' then ''
    when dl.TRN_CODE='F50' then  ''
    when dl.TRN_CODE='S01' then ''
    /*when dl.TRN_CODE='AAT' and dl.DRCR_IND='D' then rtl.NARRATIVE||
        case when rtl.EXCH_RATE is null then ''
             when rtl.EXCH_RATE=1 then ''
             else  ' Exchange Rate: '|| --trim(to_char(rtl.EXCH_RATE,'99,999,999,999,999,990.9999'))
             (case when substr(to_char(rtl.EXCH_RATE),1,1)='.' then '0'||to_char(rtl.EXCH_RATE) else to_char(rtl.EXCH_RATE) end)--sa afisez toate zecimalele
             || ' '|| rtl.OFS_CCY|| ' '|| trim(to_char(rtl.OFS_AMOUNT,'99,999,999,999,999,990.99'))
        end*/
    --when dl.TRN_CODE='ITS'  and s.cust_ac_no=dl.related_customer and ictm.maturity_date is null then 'From Term Account '||dl.related_account --pentru CSIT-3843
    --when dl.TRN_CODE='ITS' and s.cust_no<>dl.related_customer and ictm.maturity_date is null then 'From Account '||s.ac_desc --pentru CSIT-3844
    when dl.TRN_CODE='CQW' and dl.DRCR_IND='D' then '' --pentru CSIT-3810
    when dl.TRN_CODE='EAC' then '' --pentru CSIT-4011
    when dl.TRN_CODE='BCC' then '' --pentru CSIT-3665
    when rtl.product_code='DDSA' then '' -- pentru CSIT-3665, pentru toate trn_code din ecranul 1014 sa nu se completeze narrative
    when dl.TRN_CODE='N01' then sitb_cm.internal_remarks --pentru CSIT-4538
    when dl.product in (SELECT PRODUCT_CODE FROM fcbov.CSTM_PRODUCT@fcrptprd
         WHERE MODULE = 'CG' AND PRODUCT_TYPE = 'OC' AND RECORD_STAT='O' AND AUTH_STAT ='A') and dl.drcr_ind='C'
         then cstb_cm.remarks --pentru CUAT-481 si CUAT-482
    when dl.product='LOCM' and dl.drcr_ind='C' then rt_m.remarks --pentru CUAT-426
    when dl.product='FTRQ' and dl.drcr_ind='C' then cstm_c_userdef.field_val_6 --pentru CUAT-356
    when dl.product='PTSO' then nvl(rtl.NARRATIVE,cstb_additional_text.addl_text) --addl_text pentru CUAT-756
    when dl.trn_code='TAF' then nvl(rtl.NARRATIVE,cstb_additional_text.addl_text) --pentru CUAT-1763 --pentru ecranul DEDJNLON sa puna Additional Text daca exista --dl.product='0000'
    when dl.module='DE' then nvl(rtl.NARRATIVE,cstb_additional_text.addl_text) --pentru CPRD-260 --additional text daca module=DE
    when bv_template_details.tmpldet_template_id=11 and dl.TRN_CODE=bv_template_details.tmpldet_trn_code and dl.event='DSBR' then cltb.field_char_7 --Populate Narrative with REMARKS_CREDIT for DSBR --adaugat 30.03.2022 pentru CREQ-423
    when bv_template_details.tmpldet_template_id=12 and dl.TRN_CODE=bv_template_details.tmpldet_trn_code and dl.event='MLIQ' then cltb.field_char_7 --Populate Narrative with REMARKS_DEBIT for MLIQ --adaugat 30.03.2022 pentru CREQ-423
    else rtl.NARRATIVE --modificat pentru CUAT-1231
  end --Narrative
--, STTM_TRN_CODE.TRN_DESC
/*, case when dl.TRN_CODE='ITS' and dl.DRCR_IND='D' then 'INTEREST TRANSFERRED TO ACCOUNT'
      when dl.TRN_CODE='ITS' and dl.DRCR_IND='C' then 'INTEREST EARNED'
      else STTM_TRN_CODE.TRN_DESC end --STTM_TRN_CODE.TRN_DESC */
, case when dl.TRN_CODE='ITS' and dl.DRCR_IND='D'
and ictm.maturity_date is not null --adaugat pentru CUAT-746 --doar pt TD trebuie sa se faca case-ul, pentru CASA trebuie sa intre pe else
and exists( select 1 from stg_actb_daily_log pp -- fcbov.actb_daily_log@fcrptprd pp
    where dl.ac_no=pp.ac_no
    and pp.value_dt<>ictm.int_start_date
    AND TO_CHAR(pp.value_dt,'DD/MM/YYYY')=TO_CHAR(dl.value_dt,'DD/MM/YYYY')
    and pp.trn_code='ITS'
    and dl.lcy_amount=pp.lcy_amount
    and pp.drcr_ind='C')
    /* Anna-Maria*/
and not exists (select 1 from stg_actb_daily_log pp -- fcbov.actb_daily_log@fcrptprd pp
    where dl.trn_ref_no=pp.trn_ref_no
    AND TO_CHAR(pp.value_dt,'DD/MM/YYYY')=TO_CHAR(dl.value_dt,'DD/MM/YYYY')
    and pp.trn_code='ITS'
    and dl.lcy_amount=pp.lcy_amount
    and pp.drcr_ind='C'
    and pp.ac_no<>dl.ac_no
    and pp.CUST_GL='A')
        then 'REVERSAL OF INTEREST EARNED '||rtrim(to_char(udevals.suma,'FM99,999,999,999,999,990.99999'),'.')||'%' --modificat 31.10.2019 pt CUAT-608 sa imi afiseze 10% in loc de 10.0%
           /*replace('REVERSAL OF INTEREST EARNED'||' '||
                trim(to_char(/*(select nvl(rate,0)+nvl(amt,0) from fcbov.ictb_udevals@fcrptprd where s.branch_code||dl.AC_NO=cond_key
                                and ude_id='INTEREST_RATE'
                                and ude_eff_dt=(select max(d.ude_eff_dt)
                                    from fcbov.ictb_udevals@fcrptprd d
                                    where s.branch_code||dl.AC_NO=d.cond_key
                                    and d.ude_eff_dt<nvl(ictm.last_rollover_date,(select today from fcbov.sttm_dates@fcrptprd where branch_code=s.branch_code )) --nvl(,pdate)
                                    --cf cu mail-ul lui Teo Macovei (din 02.10.2019) conditia de mai sus trebuia inlocuita cu:
                                    --and dl.value_dt>d.ude_eff_dt
                                    AND d.ude_id='INTEREST_RATE' )
                                )* /
                                udevals.suma
                           ,'99,999,999,999,999,990.99'  ))||'%','0%','%') --am adaugat replace-ul -- mail Certificate of Fixed Deposit (Teo Macovei)
            */
when dl.TRN_CODE='ITS'
    and dl.DRCR_IND='D'
    and ictm.maturity_date is not null --adaugat pentru CUAT-746
    then 'INTEREST TRANSFERRED TO ACCOUNT'
when dl.TRN_CODE='ITS' and dl.DRCR_IND='C' and ictm.maturity_date is not null --adaugat pentru CUAT-746
    then 'INTEREST EARNED '||rtrim(to_char(udevals.suma,'FM99,999,999,999,999,990.99999'),'.')||'%'
      /*replace('INTEREST EARNED'||' '||
    trim(to_char(/*(select nvl(rate,0)+nvl(amt,0) from fcbov.ictb_udevals@fcrptprd
                         where s.branch_code||dl.AC_NO=cond_key
                         and ude_id='INTEREST_RATE'
                         and ude_eff_dt=(select max(d.ude_eff_dt)
                             from fcbov.ictb_udevals@fcrptprd d
                             where s.branch_code||dl.AC_NO=d.cond_key
                             and d.ude_eff_dt<nvl(ictm.last_rollover_date,(select today from fcbov.sttm_dates@fcrptprd where branch_code=dl.ac_branch ))
                             --cf cu mail-ul lui Teo Macovei (din 02.10.2019) conditia de mai sus trebuia inlocuita cu:
                             --and dl.value_dt>d.ude_eff_dt
                             AND d.ude_id='INTEREST_RATE' )
                  )* /
                  udevals.suma
                  ,'99,999,999,999,999,990.99'  ))||'%','0%','%') --am adaugat replace-ul -- mail Certificate of Fixed Deposit (Teo Macovei)
*/
when dl.TRN_CODE='TLQ'
    and dl.DRCR_IND='D'
    and ictm.maturity_date is not null --adaugat pentru CUAT-746
    AND   exists (SELECT a.ac_no FROM stg_actb_daily_log a --fcbov.actb_daily_log@ a
      where a.drcr_ind='C'
      and a.trn_dt=dl.trn_dt
      and a.lcy_amount=dl.lcy_amount
      and a.trn_ref_no=dl.trn_ref_no
      and a.ac_no=dl.ac_no)
         then 'TERM DEPOSIT PARTIAL REDEMPTION - TRANSFER TO ACCOUNT'
when dl.TRN_CODE='TLQ' and dl.DRCR_IND='D' and ictm.maturity_date is not null then 'TERM DEPOSIT LIQUIDATION' ----adaugat pentru CUAT-746
when dl.TRN_CODE='TLQ' and dl.DRCR_IND='C' and dl.external_ref_no is null and ictm.maturity_date is not null then 'TERM DEPOSIT RENEWAL'
when dl.TRN_CODE='TLQ' and dl.DRCR_IND='C' and dl.external_ref_no is NOT null and ictm.maturity_date is not null then 'DEPOSIT TOP UP'
when dl.EVENT='DEBK' and dl.DRCR_IND='C' and ictm.maturity_date is not null  then 'INITIAL DEPOSIT'
when dl.EVENT='DTOP' and dl.DRCR_IND='C'  and ictm.maturity_date is not null then 'DEPOSIT TOP UP'
when dl.EVENT='INIT' and dl.DRCR_IND='D' and dl.TRN_CODE='CLA' and s.record_stat<>'C' and ictm.maturity_date is not null  then 'TERM DEPOSIT PARTIAL REDEMPTION - TRANSFER TO ACCOUNT'

else STTM_TRN_CODE.TRN_DESC end --trn_desc --modificat cf. mailul de la Teo Macovei: 13.08.2019 (Term deposit)
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case
      when bv_template_details.tmpldet_template_id=1 and dl.DRCR_IND='D' then cm.txn_ccy||' '||trim(to_char(cm.actual_amount,'99,999,999,999,999,990.99'))||
          case when cm.exch_rate<>1 and cm.exch_rate is not null then 'Exchange Rate '||--trim(to_char(cm.exch_rate,'99,999,999,999,999,990.9999'))
               (case when substr(to_char(cm.exch_rate),1,1)='.' then '0'||to_char(cm.exch_rate) else to_char(cm.exch_rate) end)--sa afisez toate zecimalele
            else ''
          end
      when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
           then fcbov.ISTBS_CONTRACTIS.ORDERING_CUSTOMER2
      when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.ext_party_name else cm.cpty_name end
      when bv_template_details.tmpldet_template_id=4 then substr(to_char(t.cr_card_no),1,4)
          ||case when length(substr(to_char(t.cr_card_no),5,8))>0 then ' **** **** ' else '' end
                  ||substr(to_char(t.cr_card_no),13)
      when bv_template_details.tmpldet_template_id=5 and c.start_check_no is not null then  'CHEQUE(S) '||c.start_check_no|| case when c.start_check_no<>c.end_check_no then ' - '||c.end_check_no else '' end
      when bv_template_details.tmpldet_template_id=6 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.ULT_BENEFICIARY2
      when bv_template_details.tmpldet_template_id=7 then 'Exchange Rate '||--trim(to_char(rtl.EXCH_RATE,'99,999,999,999,999,990.9999'))
           (case when substr(to_char(rtl.EXCH_RATE),1,1)='.' then '0'||to_char(rtl.EXCH_RATE) else to_char(rtl.EXCH_RATE) end)--sa afisez toate zecimalele
      when bv_template_details.tmpldet_template_id=10 then dl.related_account --pentru pct 3 din mail --modificat 14.01.2020
      when bv_template_details.tmpldet_template_id=20 and dl.DRCR_IND='D' then PATB_OUT_TXN.CR_NAME
      when bv_template_details.tmpldet_template_id=21 and dl.DRCR_IND='D' then PCTB_IN_TXN.CR_NAME
      when bv_template_details.tmpldet_template_id=22 and dl.DRCR_IND='C' then PCTB_OUT_TXN.CR_NAME
      when bv_template_details.tmpldet_template_id=23 and dl.DRCR_IND='C' then PXTB_IN_TXN.ORDERING_CUSTOMER2
      when bv_template_details.tmpldet_template_id=24 and dl.DRCR_IND='C' then PATB_IN_TXN.DR_NAME
      when bv_template_details.tmpldet_template_id=25 and dl.DRCR_IND='D' then PXTB_OUT_TXN.BENEFICIARY2
      when bv_template_details.tmpldet_template_id=26 and dl.DRCR_IND='D' then PBTB_TXN_DB.CR_AC_NO
      when bv_template_details.tmpldet_template_id=27 and dl.DRCR_IND='C' then PBTB_TXN_CR.DR_AC_NO
      when bv_template_details.tmpldet_template_id=28 and dl.DRCR_IND='D' then PSTB_OUT_TXN_C.CDTR_NM
      when bv_template_details.tmpldet_template_id=29 and dl.DRCR_IND='D' then PSTB_OUT_TXN_B.txn_ccy||' '||trim(to_char(PSTB_OUT_TXN_B.txn_amount,'99,999,999,999,999,990.99'))||
        case when PSTB_OUT_TXN_B.exch_rate<>1 and PSTB_OUT_TXN_B.exch_rate is not null then ' Exchange Rate '||
             (case when substr(to_char(PSTB_OUT_TXN_B.exch_rate),1,1)='.' then '0'||to_char(PSTB_OUT_TXN_B.exch_rate) else to_char(PSTB_OUT_TXN_B.exch_rate) end)--sa afisez toate zecimalele
             else '' end
       when bv_template_details.tmpldet_template_id=30 and dl.DRCR_IND='C' then PATB_OUT_TXN_RECALL.CR_NAME  --patb_out_txn  OBPM SCT OUT Recall
       --when bv_template_details.tmpldet_template_id=31 and dl.DRCR_IND='C' then PATB_IN_TXN_DETAIL.DR_NAME  --PATB_IN_TXN_DETAIL  OBPM Inward Recall
       when bv_template_details.tmpldet_template_id=32 and dl.DRCR_IND='C' and PSTB_IN_ISO_TXN_C.TRANSFER_TYPE='C' then PSTB_IN_ISO_TXN_C.DBTR_NM    -- OBPM Target 2 Inwards ?????????????????? Customer to Customer
       when bv_template_details.tmpldet_template_id=33 and dl.DRCR_IND='C' and PSTB_IN_ISO_TXN_B.TRANSFER_TYPE='B' then PSTB_IN_ISO_TXN_B.DBTR_NM    -- OBPM Target 2 Inwards ?????????????????? Bank to Bank
       when bv_template_details.tmpldet_template_id=34 and dl.DRCR_IND='D' then PATB_IN_RETURN_TXN.DR_NAME -- 34 OBPM SCT Inwards Reject
       when bv_template_details.tmpldet_template_id=35 and dl.DRCR_IND='C' then PCTB_IN_RETURN.CR_NAME -- 35 OBPM Return of SDD Inwards PCTB_IN_RETURN
       when bv_template_details.tmpldet_template_id=36 and dl.DRCR_IND='D' then PCTB_OUT_REVERSE.CR_NAME -- 36 OBPM SDD Reverse/Recall
       when bv_template_details.tmpldet_template_id=37 and dl.DRCR_IND='C' then PCTB_IN_REFUND.CR_NAME -- 37 OBPM Inbound Collections Refund
       when bv_template_details.tmpldet_template_id=38 and dl.DRCR_IND='C' then PCTB_OUT_REFUND.CR_NAME -- 38 OBPM Outbound Collections Refund
       when bv_template_details.tmpldet_template_id=39 and dl.DRCR_IND='D' then to_char(PCTB_OUT_REJECT_TXN.org_txn_ref_no) -- 39 OBPM SDD CPRD-7930
       when bv_template_details.tmpldet_template_id=40 and dl.DRCR_IND='C' then PFTB_IN_TXN.dr_name --40 OBPM 3.2 Incoming Instant Payments CREQ-883
       when bv_template_details.tmpldet_template_id=41 and dl.DRCR_IND='D' then PFTB_OUT_TXN.cr_name --41 OBPM 3.3 Outgoing Instant Payments CREQ-883
       when bv_template_details.tmpldet_template_id=42 and dl.DRCR_IND='D' then pftb_in_return_txn.dr_name --42 OBPM 3.4 Incoming Payment Recall CREQ-883
       when bv_template_details.tmpldet_template_id=43 and dl.DRCR_IND='C' then pftb_out_return_txn.cr_name --43 OBPM 3.5 Outgoing Payment Recall CREQ-883

else ''
end
end --as details1 --as details1
--
,case
  when dl.trn_code='CQR' then 'Value date - '||to_char(dl.value_dt,'dd.mm.yyyy') --modificat 04.08.2020 pentru CPRD-2029
  when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=1 and dl.DRCR_IND='D' then cm.PAYMENT_DETAILS_1
       when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
             then 'Original Amt: '||FTTBS_CONTRACT_MASTER.dr_ccy||' '||trim(to_char(FTTBS_CONTRACT_MASTER.dr_amount,'99,999,999,999,999,990.99'))
       when bv_template_details.tmpldet_template_id=3 then
             case when dl.trn_code='N03' and dl.module='SI' then
               ISTBS_CONTRACTIS.acc_ccy||' '||trim(to_char(ISTBS_CONTRACTIS.settlement_amt,'99,999,999,999,999,990.99'))||
               case when ISTBS_CONTRACTIS.ex_rate<>1 and ISTBS_CONTRACTIS.ex_rate is not null then ' Exchange Rate '||
               (case when substr(to_char(ISTBS_CONTRACTIS.ex_rate),1,1)='.' then '0'||to_char(ISTBS_CONTRACTIS.ex_rate) else to_char(ISTBS_CONTRACTIS.ex_rate) end)
               else '' end
             else
               cm.txn_ccy||' '||trim(to_char(cm.actual_amount,'99,999,999,999,999,990.99'))||
               case when cm.exch_rate<>1 and cm.exch_rate is not null then ' Exchange Rate '||--trim(to_char(cm.exch_rate,'99,999,999,999,999,990.9999'))
               (case when substr(to_char(cm.exch_rate),1,1)='.' then '0'||to_char(cm.exch_rate) else to_char(cm.exch_rate) end)--sa afisez toate zecimalele
               else '' end
             end
       when bv_template_details.tmpldet_template_id=6 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.cr_ccy||' '||trim(to_char(FTTBS_CONTRACT_MASTER.cr_amount,'99,999,999,999,999,990.99'))||
        case when FTTBS_CONTRACT_MASTER.exchange_rate<>1 and FTTBS_CONTRACT_MASTER.exchange_rate is not null then ' Exchange Rate '||--trim(to_char(FTTBS_CONTRACT_MASTER.exchange_rate,'99,999,999,999,999,990.9999'))
             (case when substr(to_char(FTTBS_CONTRACT_MASTER.exchange_rate),1,1)='.' then '0'||to_char(FTTBS_CONTRACT_MASTER.exchange_rate) else to_char(FTTBS_CONTRACT_MASTER.exchange_rate) end)--sa afisez toate zecimalele
             else '' end
       when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='C' then FTTBS_CONTRACT_MASTER.payment_details1 --adaugat pentru CUAT-333
       when bv_template_details.tmpldet_template_id=20 and dl.DRCR_IND='D' then PATB_OUT_TXN.INSTRUCTED_CCY||' '||trim(to_char(PATB_OUT_TXN.INSTRUCTED_AMT,'99,999,999,999,999,990.99'))||
          case when PATB_OUT_TXN.exch_rate<>1 and PATB_OUT_TXN.exch_rate is not null then 'Exchange Rate '||--trim(to_char(cm.exch_rate,'99,999,999,999,999,990.9999'))
               (case when substr(to_char(PATB_OUT_TXN.exch_rate),1,1)='.' then '0'||to_char(PATB_OUT_TXN.exch_rate) else to_char(PATB_OUT_TXN.exch_rate) end)--modificat Victor CREQ 639
             else ''
           end
      when bv_template_details.tmpldet_template_id=21 and dl.DRCR_IND='D' then PCTB_IN_TXN.TRF_CCY||' '||trim(to_char(PCTB_IN_TXN.TRF_AMT,'99,999,999,999,999,990.99'))||
          case when PCTB_IN_TXN.exch_rate<>1 and PCTB_IN_TXN.exch_rate is not null then 'Exchange Rate '||--trim(to_char(cm.exch_rate,'99,999,999,999,999,990.9999'))
               (case when substr(to_char(PCTB_IN_TXN.exch_rate),1,1)='.' then '0'||to_char(PCTB_IN_TXN.exch_rate) else to_char(PCTB_IN_TXN.exch_rate) end)--modificat Victor CREQ 639
             else ''
           end
       when bv_template_details.tmpldet_template_id=22 and dl.DRCR_IND='C' then PCTB_OUT_TXN.TRF_CCY||' '||trim(to_char(PCTB_OUT_TXN.TRF_AMT,'99,999,999,999,999,990.99'))||
          case when PCTB_OUT_TXN.ex_rate<>1 and PCTB_OUT_TXN.ex_rate is not null then 'Exchange Rate '||--trim(to_char(cm.exch_rate,'99,999,999,999,999,990.9999'))
               (case when substr(to_char(PCTB_OUT_TXN.ex_rate),1,1)='.' then '0'||to_char(PCTB_OUT_TXN.ex_rate) else to_char(PCTB_OUT_TXN.ex_rate) end)--modificat Victor CREQ 639
             else ''
           end
        when bv_template_details.tmpldet_template_id=23 and dl.DRCR_IND='C' then 'Original Amt: '||PXTB_IN_TXN.DR_AC_CCY||' '||trim(to_char(PXTB_IN_TXN.DR_AMOUNT,'99,999,999,999,999,990.99'))  --CREQ 639
        when bv_template_details.tmpldet_template_id=24 and dl.DRCR_IND='C' then PATB_IN_TXN.transfer_ccy||' '||trim(to_char(PATB_IN_TXN.transfer_amt,'99,999,999,999,999,990.99'))||
        case when PATB_IN_TXN.exch_rate<>1 and PATB_IN_TXN.exch_rate is not null then ' Exchange Rate '||
             (case when substr(to_char(PATB_IN_TXN.exch_rate),1,1)='.' then '0'||to_char(PATB_IN_TXN.exch_rate) else to_char(PATB_IN_TXN.exch_rate) end)--sa afisez toate zecimalele
             else '' end
        when bv_template_details.tmpldet_template_id=25 and dl.DRCR_IND='D' then PXTB_OUT_TXN.cr_ac_ccy||' '||trim(to_char(PXTB_OUT_TXN.cr_amount,'99,999,999,999,999,990.99'))||     --CREQ 639
        case when PXTB_OUT_TXN.exch_rate<>1 and PXTB_OUT_TXN.exch_rate is not null then ' Exchange Rate '||
             (case when substr(to_char(PXTB_OUT_TXN.exch_rate),1,1)='.' then '0'||to_char(PXTB_OUT_TXN.exch_rate) else to_char(PXTB_OUT_TXN.exch_rate) end)--sa afisez toate zecimalele
             else '' end
        when bv_template_details.tmpldet_template_id=26 and dl.DRCR_IND='D' then PBTB_TXN_DB.transfer_ccy||' '||trim(to_char(PBTB_TXN_DB.transfer_amt,'99,999,999,999,999,990.99'))||     --CREQ 639
        case when PBTB_TXN_DB.exch_rate<>1 and PBTB_TXN_DB.exch_rate is not null then ' Exchange Rate '||
             (case when substr(to_char(PBTB_TXN_DB.exch_rate),1,1)='.' then '0'||to_char(PBTB_TXN_DB.exch_rate) else to_char(PBTB_TXN_DB.exch_rate) end)--sa afisez toate zecimalele
             else '' end
        when bv_template_details.tmpldet_template_id=27 and dl.DRCR_IND='C' then PBTB_TXN_CR.REMITTANCE_INFO1 -- CREQ 639
        when bv_template_details.tmpldet_template_id=28 and dl.DRCR_IND='D' then PSTB_OUT_TXN_C.txn_ccy||' '||trim(to_char(PSTB_OUT_TXN_C.txn_amount,'99,999,999,999,999,990.99'))||
        case when PSTB_OUT_TXN_C.exch_rate<>1 and PSTB_OUT_TXN_C.exch_rate is not null then ' Exchange Rate '||
             (case when substr(to_char(PSTB_OUT_TXN_C.exch_rate),1,1)='.' then '0'||to_char(PSTB_OUT_TXN_C.exch_rate) else to_char(PSTB_OUT_TXN_C.exch_rate) end)--sa afisez toate zecimalele
             else '' end
        when bv_template_details.tmpldet_template_id=29 and dl.DRCR_IND='D' then PSTB_OUT_TXN_B.UNSTRD_INFO -- CREQ 639
        when bv_template_details.tmpldet_template_id=30 and dl.DRCR_IND='C' then PATB_OUT_TXN_RECALL.ORIG_TXN_REF_NO -- CREQ 639
        --when bv_template_details.tmpldet_template_id=31 and dl.DRCR_IND='C' then PATB_IN_TXN_DETAIL.ORIG_TXN_REF_NO  --PATB_IN_TXN_DETAIL  OBPM Inward Recall
        when bv_template_details.tmpldet_template_id=32 and dl.DRCR_IND='C'  and PSTB_IN_ISO_TXN_C.TRANSFER_TYPE='C' then PSTB_IN_ISO_TXN_C.TXN_CCY||' '||trim(to_char(PSTB_IN_ISO_TXN_C.TXN_amount,'99,999,999,999,999,990.99'))||     --CREQ 639
        case when PSTB_IN_ISO_TXN_C.exch_rate<>1 and PSTB_IN_ISO_TXN_C.exch_rate is not null then ' Exchange Rate '||
             (case when substr(to_char(PSTB_IN_ISO_TXN_C.exch_rate),1,1)='.' then '0'||to_char(PSTB_IN_ISO_TXN_C.exch_rate) else to_char(PSTB_IN_ISO_TXN_C.exch_rate) end)--sa afisez toate zecimalele
             else '' end
        when bv_template_details.tmpldet_template_id=33 and dl.DRCR_IND='C'  and PSTB_IN_ISO_TXN_B.TRANSFER_TYPE='B' then PSTB_IN_ISO_TXN_B.TXN_CCY||' '||trim(to_char(PSTB_IN_ISO_TXN_B.TXN_amount,'99,999,999,999,999,990.99'))||     --CREQ 639
        case when PSTB_IN_ISO_TXN_B.exch_rate<>1 and PSTB_IN_ISO_TXN_B.exch_rate is not null then ' Exchange Rate '||
             (case when substr(to_char(PSTB_IN_ISO_TXN_B.exch_rate),1,1)='.' then '0'||to_char(PSTB_IN_ISO_TXN_B.exch_rate) else to_char(PSTB_IN_ISO_TXN_B.exch_rate) end)--sa afisez toate zecimalele
             else '' end
        when bv_template_details.tmpldet_template_id=34 and dl.DRCR_IND='D' then PATB_IN_RETURN_TXN.ORIG_TXN_REF_NO -- 34 OBPM SCT Inwards Reject
        when bv_template_details.tmpldet_template_id=35 and dl.DRCR_IND='C'  then PCTB_IN_RETURN.RTRN_CCY||' '||trim(to_char(PCTB_IN_RETURN.RTRN_AMT,'99,999,999,999,999,990.99'))||     --CREQ 639
        case when PCTB_IN_RETURN.exch_rate<>1 and PCTB_IN_RETURN.exch_rate is not null then ' Exchange Rate '||
             (case when substr(to_char(PCTB_IN_RETURN.exch_rate),1,1)='.' then '0'||to_char(PCTB_IN_RETURN.exch_rate) else to_char(PCTB_IN_RETURN.exch_rate) end)--sa afisez toate zecimalele
             else '' end
        when bv_template_details.tmpldet_template_id=36 and dl.DRCR_IND='D' then to_char(PCTB_OUT_REVERSE.ORG_TXN_REF_NO) -- 36 OBPM SDD Reverse/Recall
        when bv_template_details.tmpldet_template_id=37 and dl.DRCR_IND='C' then to_char(PCTB_IN_REFUND.ORG_TXN_REF_NO) -- 37 OBPM Inbound Collections Refund
        when bv_template_details.tmpldet_template_id=38 and dl.DRCR_IND='C' then to_char(PCTB_OUT_REFUND.ORG_TXN_REF_NO) --38 OBPM Outbound Collections Refund
        when bv_template_details.tmpldet_template_id=39 and dl.DRCR_IND='D' then to_char(PCTB_OUT_REJECT_TXN.e2e_id) --CPRD-7930
        when bv_template_details.tmpldet_template_id=40 and dl.DRCR_IND='C' then PFTB_IN_TXN.transfer_ccy||' '||trim(to_char(PFTB_IN_TXN.transfer_amt,'99,999,999,999,999,990.99'))
          ||case when PFTB_IN_TXN.exch_rate<>1 and PFTB_IN_TXN.exch_rate is not null then ' Exchange Rate '||
             (case when substr(to_char(PFTB_IN_TXN.exch_rate),1,1)='.' then '0'||to_char(PFTB_IN_TXN.exch_rate) else to_char(PFTB_IN_TXN.exch_rate) end)
             else '' end --40 OBPM 3.2 Incoming Instant Payments CREQ-883
        when bv_template_details.tmpldet_template_id=41 and dl.DRCR_IND='D' then PFTB_OUT_TXN.transfer_ccy||' '||trim(to_char(PFTB_OUT_TXN.transfer_amt,'99,999,999,999,999,990.99'))
          ||case when PFTB_OUT_TXN.exch_rate<>1 and PFTB_OUT_TXN.exch_rate is not null then ' Exchange Rate '||
             (case when substr(to_char(PFTB_OUT_TXN.exch_rate),1,1)='.' then '0'||to_char(PFTB_OUT_TXN.exch_rate) else to_char(PFTB_OUT_TXN.exch_rate) end)
             else '' end --41 OBPM 3.3 Outgoing Instant Payments CREQ-883

       when bv_template_details.tmpldet_template_id=42 and dl.DRCR_IND='D' then pftb_in_return_txn.orig_txn_ref_no --42 OBPM 3.4 Incoming Payment Recall CREQ-883
       when bv_template_details.tmpldet_template_id=43 and dl.DRCR_IND='C' then pftb_out_return_txn.orig_txn_ref_no --43 OBPM 3.5 Outgoing Payment Recall CREQ-883

    else ''
end
end
--as details2
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=1 and dl.DRCR_IND='D' then cm.PAYMENT_DETAILS_2
    when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
         then 'Received Amt: '||FTTBS_CONTRACT_MASTER.cr_ccy||' '||trim(to_char(FTTBS_CONTRACT_MASTER.cr_amount,'99,999,999,999,999,990.99'))
    when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.PAYMENT_DETAILS1 else cm.PAYMENT_DETAILS_1 end
    when bv_template_details.tmpldet_template_id=6 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details1
    when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='C' then FTTBS_CONTRACT_MASTER.payment_details2 --adaugat pentru CUAT-333
    when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details1 --adaugat pentru CUAT-333
    when bv_template_details.tmpldet_template_id=20 and dl.DRCR_IND='D' then PATB_OUT_TXN.PAYMENT_DETAILS_1 -- CREQ 639
    when bv_template_details.tmpldet_template_id=21 and dl.DRCR_IND='D' then PCTB_IN_TXN.RMT_INF_1 -- CREQ 639
    when bv_template_details.tmpldet_template_id=22 and dl.DRCR_IND='C' then PCTB_OUT_TXN.RMT_INF_1 -- CREQ 639
    when bv_template_details.tmpldet_template_id=23 and dl.DRCR_IND='C' then 'Received Amt: '||PXTB_IN_TXN.CR_AC_CCY||' '||trim(to_char(PXTB_IN_TXN.CR_AMOUNT,'99,999,999,999,999,990.99')) --CREQ 639
    when bv_template_details.tmpldet_template_id=24 and dl.DRCR_IND='C' then PATB_IN_TXN.PAYMENT_DETAILS_1-- CREQ 639
    when bv_template_details.tmpldet_template_id=25 and dl.DRCR_IND='D' then PXTB_OUT_TXN.PAYMENT_DETAILS1 -- CREQ 639
    when bv_template_details.tmpldet_template_id=26 and dl.DRCR_IND='D' then PBTB_TXN_DB.REMITTANCE_INFO1 -- CREQ 639
    when bv_template_details.tmpldet_template_id=27 and dl.DRCR_IND='C' then PBTB_TXN_CR.REMITTANCE_INFO2 -- CREQ 639
    when bv_template_details.tmpldet_template_id=28 and dl.DRCR_IND='D' then PSTB_OUT_TXN_C.UNSTRD_INFO -- CREQ 639
    when bv_template_details.tmpldet_template_id=32 and dl.DRCR_IND='C' and PSTB_IN_ISO_TXN_C.TRANSFER_TYPE='C' then PSTB_IN_ISO_TXN_C.UNSTRD_INFO -- CREQ 639
    when bv_template_details.tmpldet_template_id=33 and dl.DRCR_IND='C' and PSTB_IN_ISO_TXN_B.TRANSFER_TYPE='B' then PSTB_IN_ISO_TXN_B.UNSTRD_INFO -- CREQ 639
    when bv_template_details.tmpldet_template_id=35 and dl.DRCR_IND='C' then to_char(PCTB_IN_RETURN.ORG_TXN_REF_NO) -- CREQ 639
    when bv_template_details.tmpldet_template_id=39 and dl.DRCR_IND='D' then to_char(PCTB_OUT_REJECT_TXN.dr_name) --CPRD-7930
    when bv_template_details.tmpldet_template_id=40 and dl.DRCR_IND='C' then pftb_in_txn.payment_details_1 --40 OBPM 3.2 Incoming Instant Payments CREQ-883
    when bv_template_details.tmpldet_template_id=41 and dl.DRCR_IND='D' then pftb_out_txn.payment_details_1 --41 OBPM 3.3 Outgoing Instant Payments CREQ-883

    else ''
   end
   else ''
end --as details3
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=1 and dl.DRCR_IND='D' then cm.PAYMENT_DETAILS_3
    when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
         then case when FTTBS_CONTRACT_MASTER.exchange_rate<>1 and FTTBS_CONTRACT_MASTER.exchange_rate is not null then  'Rate: '||--trim(to_char(FTTBS_CONTRACT_MASTER.exchange_rate,'99,999,999,999,999,990.9999'))
         (case when substr(to_char(FTTBS_CONTRACT_MASTER.exchange_rate),1,1)='.' then '0'||to_char(FTTBS_CONTRACT_MASTER.exchange_rate) else to_char(FTTBS_CONTRACT_MASTER.exchange_rate) end)--sa afisez toate zecimalele
         else '' end
    when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.PAYMENT_DETAILS2 else cm.PAYMENT_DETAILS_2 end
    when bv_template_details.tmpldet_template_id=6 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details2
    when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='C' then FTTBS_CONTRACT_MASTER.payment_details3 --adaugat pentru CUAT-333
    when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details2 --adaugat pentru CUAT-333
    when bv_template_details.tmpldet_template_id=20 and dl.DRCR_IND='D' then PATB_OUT_TXN.PAYMENT_DETAILS_2 -- CREQ 639
    when bv_template_details.tmpldet_template_id=21 and dl.DRCR_IND='D' then PCTB_IN_TXN.RMT_INF_2 -- CREQ 639
    when bv_template_details.tmpldet_template_id=22 and dl.DRCR_IND='C' then PCTB_OUT_TXN.RMT_INF_2 -- CREQ 639
    when bv_template_details.tmpldet_template_id=23 and dl.DRCR_IND='C' then PXTB_IN_TXN.PAYMENT_DETAILS1-- CREQ 639
    when bv_template_details.tmpldet_template_id=24 and dl.DRCR_IND='C' then PATB_IN_TXN.PAYMENT_DETAILS_2-- CREQ 639
    when bv_template_details.tmpldet_template_id=25 and dl.DRCR_IND='D' then PXTB_OUT_TXN.PAYMENT_DETAILS2 -- CREQ 639
    when bv_template_details.tmpldet_template_id=26 and dl.DRCR_IND='D' then PBTB_TXN_DB.REMITTANCE_INFO2 -- CREQ 639
    when bv_template_details.tmpldet_template_id=27 and dl.DRCR_IND='C' then PBTB_TXN_CR.REMITTANCE_INFO3 -- CREQ 639
    when bv_template_details.tmpldet_template_id=39 and dl.DRCR_IND='D' then to_char(PCTB_OUT_REJECT_TXN.rmt_inf_1) --39 OBPM SDD Reject CPRD-7930
    when bv_template_details.tmpldet_template_id=40 and dl.DRCR_IND='C' then pftb_in_txn.payment_details_2 --40 OBPM 3.2 Incoming Instant Payments CREQ-883
    when bv_template_details.tmpldet_template_id=41 and dl.DRCR_IND='D' then pftb_out_txn.payment_details_2 --41 OBPM 3.3 Outgoing Instant Payments CREQ-883


    else ''
   end
   else ''
end --as details4
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=1 and dl.DRCR_IND='D' then cm.PAYMENT_DETAILS_4
    when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
         then FTTBS_CONTRACT_MASTER.payment_details1
    when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.PAYMENT_DETAILS3 else cm.PAYMENT_DETAILS_3 end
    when bv_template_details.tmpldet_template_id=6 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details3
    when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='C' then FTTBS_CONTRACT_MASTER.payment_details4 --adaugat pentru CUAT-333
    when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details3 --adaugat pentru CUAT-333
    when bv_template_details.tmpldet_template_id=20 and dl.DRCR_IND='D' then PATB_OUT_TXN.PAYMENT_DETAILS_3 -- CREQ 639
    when bv_template_details.tmpldet_template_id=21 and dl.DRCR_IND='D' then PCTB_IN_TXN.RMT_INF_3 -- CREQ 639
    when bv_template_details.tmpldet_template_id=22 and dl.DRCR_IND='C' then PCTB_OUT_TXN.RMT_INF_3 -- CREQ 639
    when bv_template_details.tmpldet_template_id=23 and dl.DRCR_IND='C' then PXTB_IN_TXN.PAYMENT_DETAILS2-- CREQ 639
    when bv_template_details.tmpldet_template_id=24 and dl.DRCR_IND='C' then PATB_IN_TXN.PAYMENT_DETAILS_3-- CREQ 639
    when bv_template_details.tmpldet_template_id=25 and dl.DRCR_IND='D' then PXTB_OUT_TXN.PAYMENT_DETAILS3 -- CREQ 639
    when bv_template_details.tmpldet_template_id=26 and dl.DRCR_IND='D' then PBTB_TXN_DB.REMITTANCE_INFO3 -- CREQ 639
    when bv_template_details.tmpldet_template_id=27 and dl.DRCR_IND='C' then PBTB_TXN_CR.REMITTANCE_INFO4 -- CREQ 639
    when bv_template_details.tmpldet_template_id=39 and dl.DRCR_IND='D' then to_char(PCTB_OUT_REJECT_TXN.rmt_inf_2) --39 OBPM SDD Reject CPRD-7930
    when bv_template_details.tmpldet_template_id=40 and dl.DRCR_IND='C' then pftb_in_txn.payment_details_3 --40 OBPM 3.2 Incoming Instant Payments CREQ-883
    when bv_template_details.tmpldet_template_id=41 and dl.DRCR_IND='D' then pftb_out_txn.payment_details_3 --41 OBPM 3.3 Outgoing Instant Payments CREQ-883

    else ''
   end
   else ''
end --as details5
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
  case when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
            then FTTBS_CONTRACT_MASTER.payment_details2
    when bv_template_details.tmpldet_template_id=3 then case when dl.trn_code='N03' and dl.module='SI' then ISTBS_CONTRACTIS.PAYMENT_DETAILS4 else cm.PAYMENT_DETAILS_4 end
    when bv_template_details.tmpldet_template_id=6 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details4
    when bv_template_details.tmpldet_template_id=9 and dl.DRCR_IND='D' then FTTBS_CONTRACT_MASTER.payment_details4 --adaugat pentru CUAT-333
    when bv_template_details.tmpldet_template_id=20 and dl.DRCR_IND='D' then PATB_OUT_TXN.PAYMENT_DETAILS_4 -- CREQ 639
    when bv_template_details.tmpldet_template_id=21 and dl.DRCR_IND='D' then PCTB_IN_TXN.RMT_INF_4 -- CREQ 639
    when bv_template_details.tmpldet_template_id=22 and dl.DRCR_IND='C' then PCTB_OUT_TXN.RMT_INF_4 -- CREQ 639
    when bv_template_details.tmpldet_template_id=23 and dl.DRCR_IND='C' then PXTB_IN_TXN.PAYMENT_DETAILS3-- CREQ 639
    when bv_template_details.tmpldet_template_id=24 and dl.DRCR_IND='C' then PATB_IN_TXN.PAYMENT_DETAILS_4-- CREQ 639
    when bv_template_details.tmpldet_template_id=25 and dl.DRCR_IND='D' then PXTB_OUT_TXN.PAYMENT_DETAILS4 -- CREQ 639
    when bv_template_details.tmpldet_template_id=26 and dl.DRCR_IND='D' then PBTB_TXN_DB.REMITTANCE_INFO4 -- CREQ 639
    when bv_template_details.tmpldet_template_id=39 and dl.DRCR_IND='D' then to_char(PCTB_OUT_REJECT_TXN.rmt_inf_3) --39 OBPM SDD Reject CPRD-7930
    when bv_template_details.tmpldet_template_id=40 and dl.DRCR_IND='C' then pftb_in_txn.payment_details_4 --40 OBPM 3.2 Incoming Instant Payments CREQ-883
    when bv_template_details.tmpldet_template_id=41 and dl.DRCR_IND='D' then pftb_out_txn.payment_details_4 --41 OBPM 3.3 Outgoing Instant Payments CREQ-883

    else ''
   end
   else ''
end --as details6
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code
      and bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
            then FTTBS_CONTRACT_MASTER.payment_details3
      when bv_template_details.tmpldet_template_id=23 and dl.DRCR_IND='C' then PXTB_IN_TXN.PAYMENT_DETAILS4-- CREQ 639
         when bv_template_details.tmpldet_template_id=39 and dl.DRCR_IND='D' then to_char(PCTB_OUT_REJECT_TXN.rmt_inf_4) --39 OBPM SDD Reject CPRD-7930
   else ''
end --as details7
--
,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code
      and bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
             then FTTBS_CONTRACT_MASTER.payment_details4
   else ''
end --as details8
, puser
, sysdate
, pidproces
,case when dl.TRN_CODE='CQW' and rtl.product_code='LOCH' then rtl.dr_instrument_code --pentru CSIT-3380
      when dl.TRN_CODE='CQW' and rtl.product_code='LOCM' then rtl.dr_instrument_code --pentru CSIT-3810
      when dl.TRN_CODE='BCI' and rtl.product_code='BCSA' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3660
      when dl.TRN_CODE='BCQ' and rtl.product_code='BCSA' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3660
      when dl.TRN_CODE='DDI' and rtl.product_code='DDSA' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3665
      when dl.TRN_CODE='DDF' and rtl.product_code='DDSA' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3665
      when dl.TRN_CODE='BCI' and rtl.product_code='BCMI' then '' --cred --pentru CSIT 3786 nu trebuie sa pun nimic
      when dl.TRN_CODE='BCQ' and rtl.product_code='BCMI' then '' --cred
      when dl.TRN_CODE='BCC' and rtl.product_code='BCMI' then '' --cred
      when dl.TRN_CODE='CQW' and rtl.product_code='CQWL' then rtl.dr_instrument_code--pentru CSIT-3778
      when dl.TRN_CODE='CQF' /*and rtl.product_code='CQWL'*/ then rtl.dr_instrument_code--pentru CSIT-3778 --pentru mail Statement Issues noted pct 2 -> am comentat cond cu product
      when dl.TRN_CODE='BCC' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3665
      when dl.TRN_CODE='CQW' and rtl.product_code='CRCM' then rtl.dr_instrument_code --pentru CSIT-4597
      else ISTM_INSTR_TXN.instr_no
      end --chq number
, Case when dl.TRN_CODE='TLQ' then dl.related_account --modificat pentru CSIT-3845
  When dl.TRN_CODE='F01' and drcr_ind='D' and dl.module <> 'PM'  then FTTBS_CONTRACT_MASTER.cr_account --pentru CSIT-4543 --modificat si pentru OBPM
  When dl.TRN_CODE='F01' and drcr_ind='C' and dl.module <> 'PM' then FTTBS_CONTRACT_MASTER.dr_account --pentru CSIT-4543  -- modificat si pentru OBPM
  when bv_template_details.tmpldet_template_id=26 and dl.DRCR_IND='D' then PBTB_TXN_DB.CR_AC_NO -- CREQ 639 OBPM
  when bv_template_details.tmpldet_template_id=27 and dl.DRCR_IND='C' then PBTB_TXN_CR.DR_AC_NO -- CREQ 639 OBPM
  when dl.product in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE in ('FT') AND RECORD_STAT='O' AND AUTH_STAT ='A')
       and  drcr_ind='D' then FTTBS_CONTRACT_MASTER.cr_account --pentru CUAT-333
  when dl.product in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE in ('FT') AND RECORD_STAT='O' AND AUTH_STAT ='A')
       and  drcr_ind='C' then FTTBS_CONTRACT_MASTER.dr_account --pentru CUAT-333
  when dl.TRN_CODE='N01' and drcr_ind='D' then sitb_cm.cr_account --pentru CSIT-4538/4539
  when dl.TRN_CODE='N01' and drcr_ind='C' then sitb_cm.dr_account --pentru CSIT-4538/4539
  when dl.TRN_CODE='N02' and drcr_ind='D' then sitb_cm.cr_account --pentru CUAT-790
  when dl.TRN_CODE='N02' and drcr_ind='C' then sitb_cm.dr_account --pentru CUAT-790
  When drcr_ind='D' then nvl(rtl.ofs_acc, dl.related_account)
  When drcr_ind='C' then nvl(rtl.txn_acc, dl.related_account)
  Else null
  End as other_account --other account
,dl.related_account
,dl.related_customer
,dl.event --event_code
,dont_showin_stmt
,pdate --bank_date
,dl.IC_BAL_INCLUSION
,dl.delete_stat
,dl.BALANCE_UPD
,dl.product
,dl.user_id
,dl.event_sr_no
,dl.amount_tag
,FTTBS_CONTRACT_MASTER.payment_details1 --adaugat 04.10.2019 --pentru CORONA
,cstb_additional_text.addl_text --adaugat 12.03.2020 -- pentru CORONA
,dl.save_timestamp --adaugat 10.04.2020
,dl.auth_timestamp --adaugat 10.04.2020
FROM stg_actb_daily_log dl
inner join fcbov.sttm_cust_account@fcrptprd s on(dl.ac_no=s.cust_ac_no /*and s.branch_code=dl.ac_branch*/) --modificat 05.02.2020
Left join FCBOV.STTM_TRN_CODE@fcrptprd  ON (STTM_TRN_CODE.TRN_CODE=dl.TRN_CODE)
--Left join bv_template_details on (dl.TRN_CODE=bv_template_details.tmpldet_trn_code and bv_template_details.tmpldet_status='1') modificat victor CREQ-639 OBPM
Left join(select --* --from phbov.PSTB_OUT_TXN@PHUB
to_char(PSTB_OUT_TXN.txn_ref_no) txn_ref_no
,PSTB_OUT_TXN.txn_booking_date
,PSTB_OUT_TXN.txn_arch_dt
,PSTB_OUT_TXN.transfer_type
,PSTB_OUT_CCT_MSG.CDTR_NM
,PSTB_OUT_TXN.DR_AC_BRN
,PSTB_OUT_TXN.DR_AC_NO
,PSTB_OUT_TXN.TXN_CCY
,PSTB_OUT_TXN.TXN_AMOUNT
,PSTB_OUT_TXN.EXCH_RATE
,PSTB_OUT_TXN.DR_AC_CCY
,PSTB_OUT_CCT_UNSTRD_REM.UNSTRD_INFO
--. UNSTRD_INFO
from phbov.PSTB_OUT_TXN@PHUB PSTB_OUT_TXN
,phbov.PSTB_OUT_CCT_MSG@PHUB PSTB_OUT_CCT_MSG
,phbov.PSTB_OUT_CCT_UNSTRD_REM@PHUB PSTB_OUT_CCT_UNSTRD_REM
where (1=1)
--and PSTB_OUT_TXN.txn_booking_date>=pdate-4
--and PSTB_OUT_TXN.txn_arch_dt>=pdate-4
and PSTB_OUT_TXN.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$') )
and PSTB_OUT_TXN.txn_arch_dt=PSTB_OUT_CCT_MSG.txn_arch_dt
and PSTB_OUT_TXN.txn_ref_no=PSTB_OUT_CCT_MSG.txn_ref_no
and PSTB_OUT_TXN.transfer_type='C'
and PSTB_OUT_TXN.txn_ref_no=PSTB_OUT_CCT_UNSTRD_REM.txn_ref_no(+)
) PSTB_OUT_TXN_C
on(dl.TRN_REF_NO=PSTB_OUT_TXN_C.txn_ref_no
    and dl.ac_no=PSTB_OUT_TXN_C.DR_AC_NO
    and dl.ac_branch=PSTB_OUT_TXN_C.DR_AC_BRN
  --  and bv_template_details.transfer_type=PSTB_OUT_TXN.transfer_type
    )  --OBPM_Target_2_Outwards
left join ( select --* --from phbov.PSTB_OUT_TXN@PHUB
to_char(PSTB_OUT_TXN.txn_ref_no) txn_ref_no
,PSTB_OUT_TXN.txn_booking_date
,PSTB_OUT_TXN.txn_arch_dt
,PSTB_OUT_TXN.transfer_type
,PSTB_OUT_FICT_MSG.CDTA_FINID_NM CDTR_NM
,PSTB_OUT_TXN.DR_AC_BRN
,PSTB_OUT_TXN.DR_AC_NO
,PSTB_OUT_TXN.TXN_CCY
,PSTB_OUT_TXN.TXN_AMOUNT
,PSTB_OUT_TXN.EXCH_RATE
,PSTB_OUT_TXN.DR_AC_CCY
,PSTB_OUT_FICT_UNSTRD_REM.UNSTRD_INFO
--. UNSTRD_INFO
from phbov.PSTB_OUT_TXN@PHUB PSTB_OUT_TXN
,phbov.PSTB_OUT_FICT_MSG@PHUB PSTB_OUT_FICT_MSG
,phbov.PSTB_OUT_FICT_UNSTRD_REM@PHUB PSTB_OUT_FICT_UNSTRD_REM
where (1=1)
--and PSTB_OUT_TXN.txn_arch_dt>=pdate-4
and PSTB_OUT_TXN.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$') )
and PSTB_OUT_TXN.txn_arch_dt=PSTB_OUT_FICT_MSG.txn_arch_dt
and PSTB_OUT_TXN.txn_ref_no=PSTB_OUT_FICT_MSG.txn_ref_no
and PSTB_OUT_TXN.transfer_type='B'
and PSTB_OUT_TXN.txn_ref_no=PSTB_OUT_FICT_UNSTRD_REM.txn_ref_no(+)
--and PSTB_OUT_TXN.txn_ref_no='2221606346201000'
) PSTB_OUT_TXN_B
on(dl.TRN_REF_NO=PSTB_OUT_TXN_B.txn_ref_no
    and dl.ac_no=PSTB_OUT_TXN_B.DR_AC_NO
    and dl.ac_branch=PSTB_OUT_TXN_B.DR_AC_BRN
  --  and bv_template_details.transfer_type=PSTB_OUT_TXN.transfer_type
    )  --OBPM_Target_2_Outwards, PSDORBTV
left join (select --* --from phbov.PSTB_IN_ISO_TXN@PHUB
to_char(PSTB_IN_ISO_TXN.txn_ref_no) txn_ref_no
,PSTB_IN_ISO_TXN.txn_booking_date
,PSTB_IN_ISO_TXN.txn_arch_dt
,PSTB_IN_ISO_TXN.TRANSFER_TYPE
,PSTB_IN_CCT_MSG.DBTR_NM
,PSTB_IN_ISO_TXN.CR_AC_BRN
,PSTB_IN_ISO_TXN.CR_AC_NO
,PSTB_IN_ISO_TXN.TXN_CCY
,PSTB_IN_ISO_TXN.TXN_AMOUNT
,PSTB_IN_ISO_TXN.EXCH_RATE
,PSTB_IN_ISO_TXN.DR_AC_CCY
,PSTB_IN_CCT_UNSTRD_REM.UNSTRD_INFO
--. UNSTRD_INFO
from phbov.PSTB_IN_ISO_TXN@PHUB PSTB_IN_ISO_TXN
,phbov.PSTB_IN_CCT_MSG@PHUB PSTB_IN_CCT_MSG
,phbov.PSTB_IN_CCT_UNSTRD_REM@PHUB PSTB_IN_CCT_UNSTRD_REM
where (1=1)
--and PSTB_IN_ISO_TXN.txn_arch_dt>=pdate-4
and PSTB_IN_ISO_TXN.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
and PSTB_IN_ISO_TXN.txn_arch_dt=PSTB_IN_CCT_MSG.txn_arch_dt
and PSTB_IN_ISO_TXN.TRANSFER_TYPE='C'
--and PSTB_IN_ISO_TXN.txn_ref_no='2221502345272000'
and PSTB_IN_ISO_TXN.txn_ref_no=PSTB_IN_CCT_MSG.txn_ref_no
and PSTB_IN_ISO_TXN.txn_ref_no=PSTB_IN_CCT_UNSTRD_REM.txn_ref_no(+)
) PSTB_IN_ISO_TXN_C  --OBPM Target 2 Inwards ???????? Customer to Customer template 32 si 33
on(dl.TRN_REF_NO=PSTB_IN_ISO_TXN_C.txn_ref_no
    and dl.ac_no=PSTB_IN_ISO_TXN_C.CR_AC_NO
    and dl.ac_branch=PSTB_IN_ISO_TXN_C.CR_AC_BRN
--    and bv_template_details.transfer_type=PSTB_IN_ISO_TXN.TRANSFER_TYPE
)
left join (select --* --from phbov.PSTB_IN_ISO_TXN@PHUB
to_char(PSTB_IN_ISO_TXN.txn_ref_no) txn_ref_no
,PSTB_IN_ISO_TXN.txn_booking_date
,PSTB_IN_ISO_TXN.txn_arch_dt
,PSTB_IN_ISO_TXN.TRANSFER_TYPE
,PSTB_IN_FICT_MSG.DBTR_FINID_NM DBTR_NM
,PSTB_IN_ISO_TXN.CR_AC_BRN
,PSTB_IN_ISO_TXN.CR_AC_NO
,PSTB_IN_ISO_TXN.TXN_CCY
,PSTB_IN_ISO_TXN.TXN_AMOUNT
,PSTB_IN_ISO_TXN.EXCH_RATE
,PSTB_IN_ISO_TXN.DR_AC_CCY
,PSTB_IN_FICT_UNSTRD_REM.UNSTRD_INFO
--. UNSTRD_INFO
from phbov.PSTB_IN_ISO_TXN@PHUB PSTB_IN_ISO_TXN
,phbov.PSTB_IN_FICT_MSG@PHUB PSTB_IN_FICT_MSG
,phbov.PSTB_IN_FICT_UNSTRD_REM@PHUB PSTB_IN_FICT_UNSTRD_REM
where (1=1)
--and PSTB_IN_ISO_TXN.txn_arch_dt>=pdate -4
and PSTB_IN_ISO_TXN.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
and PSTB_IN_ISO_TXN.txn_arch_dt=PSTB_IN_FICT_MSG.txn_arch_dt
and PSTB_IN_ISO_TXN.TRANSFER_TYPE='B'
--and PSTB_IN_ISO_TXN.txn_ref_no='2220904356689000'
and PSTB_IN_ISO_TXN.txn_ref_no=PSTB_IN_FICT_MSG.txn_ref_no
and PSTB_IN_ISO_TXN.txn_ref_no=PSTB_IN_FICT_UNSTRD_REM.txn_ref_no(+)
) PSTB_IN_ISO_TXN_B  --OBPM Target 2 Inwards  Bank to Bank, template 32 si 33
on(dl.TRN_REF_NO=PSTB_IN_ISO_TXN_B.txn_ref_no
    and dl.ac_no=PSTB_IN_ISO_TXN_B.CR_AC_NO
    and dl.ac_branch=PSTB_IN_ISO_TXN_B.CR_AC_BRN
--    and bv_template_details.transfer_type=PSTB_IN_ISO_TXN.TRANSFER_TYPE
)
left join (select a.*, b.tmpldet_trn_code, b.tmpldet_template_id from bv_templates a, bv_template_details b where a.tmpl_id=b.TMPLDET_TEMPLATE_ID and b.tmpldet_status='1') bv_template_details
          on (dl.TRN_CODE=bv_template_details.tmpldet_trn_code
              and dl.module like bv_template_details.like_module
              and dl.module not like bv_template_details.not_like_module
              and 1=
              case
               when TMPL_DB_CR is null then 1
               when TMPL_DB_CR is not null and dl.drcr_ind=TMPL_DB_CR then 1 else 0
              end
              and 1=
              case
               when bv_template_details.transfer_type='%' then 1
               when bv_template_details.transfer_type=PSTB_OUT_TXN_C.transfer_type then 1
               when bv_template_details.transfer_type=PSTB_OUT_TXN_B.transfer_type then 1
               when bv_template_details.transfer_type=PSTB_IN_ISO_TXN_C.TRANSFER_TYPE then 1
               when bv_template_details.transfer_type=PSTB_IN_ISO_TXN_B.TRANSFER_TYPE then 1

               else 0
             end ---asta trebuie aici
)
Left join FCBOV.DETB_RTL_TELLER@fcrptprd rtl ON (dl.TRN_REF_NO=rtl.TRN_REF_NO)
/*Left join FCBOV.FTTBS_CONTRACT_MASTER  ON (dl.module='FT' and dl.TRN_REF_NO=FTTBS_CONTRACT_MASTER.CONTRACT_REF_NO
  and( 1= case when dl.event_sr_no=FTTBS_CONTRACT_MASTER.event_seq_no then 1
  when
    to_char(FTTBS_CONTRACT_MASTER.accounting_date,'dd/mm/yyyy')= to_char(nvl(case when dl.module='RT' then rtl.VALUE_DT
    else dl.VALUE_DT end ,dl.trn_dt),'dd/mm/yyyy')
    then 1
  else 0 end )
  )*/
Left join (select * from (select c.*,row_number() over (partition by contract_ref_no order by event_seq_no desc) rn
      from FCBOV.FTTBS_CONTRACT_MASTER@fcrptprd  c) where rn=1
      )FTTBS_CONTRACT_MASTER on (FTTBS_CONTRACT_MASTER.contract_ref_no=dl.TRN_REF_NO and dl.module='FT')
left join fcbov.ICTMS_ACC@fcrptprd ictm on (dl.ac_no=ictm.acc and dl.ac_branch=ictm.brn)
---Left join FCBOV.ISTM_INSTR_TXN ON (ISTM_INSTR_TXN.contract_ref_no=dl.TRN_REF_NO)
Left join (select * from (select c.*,row_number() over (partition by contract_ref_no order by version_no desc) rn
      from FCBOV.ISTM_INSTR_TXN@fcrptprd  c) where rn=1
      )ISTM_INSTR_TXN on (ISTM_INSTR_TXN.contract_ref_no=dl.TRN_REF_NO)
/*Left join fcbov.PCTB_CONTRACT_MASTER@fcrptprd cm ON (dl.TRN_REF_NO=cm.AC_ENTRY_REF_NO
          and dl.ac_no=cm.cust_ac_no
          and dl.ac_branch =cm.cust_ac_brn
          and dl.fcy_amount=cm.fcy_amount)*/
left join (select * from(select row_number() over(partition by AC_ENTRY_REF_NO,cust_ac_no,cust_ac_brn order by cust_ac_no ) rn,t.*
     from fcbov.PCTB_CONTRACT_MASTER@fcrptprd   t ) where rn=1)cm
          ON (dl.TRN_REF_NO=cm.AC_ENTRY_REF_NO
          and dl.ac_no=cm.cust_ac_no
          and dl.ac_branch =cm.cust_ac_brn)
          --and dl.fcy_amount=cm.fcy_amount
left join (select
to_char(PATB_OUT_TXN.txn_ref_no) txn_ref_no
,PATB_OUT_TXN.CR_NAME
,PATB_OUT_TXN.txn_arch_dt
,PATB_OUT_TXN.INSTRUCTED_CCY
,PATB_OUT_TXN.INSTRUCTED_AMT
,PATB_OUT_TXN.EXCH_RATE
,PATB_OUT_TXN.DR_AC_CCY
,PATB_OUT_TXN.DR_AC_NO
,PATB_OUT_TXN.DR_AC_BRN
,PATB_OUT_TXN_DETAIL.PAYMENT_DETAILS_1
,PATB_OUT_TXN_DETAIL.PAYMENT_DETAILS_2
,PATB_OUT_TXN_DETAIL.PAYMENT_DETAILS_3
,PATB_OUT_TXN_DETAIL.PAYMENT_DETAILS_4
from phbov.PATB_OUT_TXN@PHUB PATB_OUT_TXN
,phbov.PATB_OUT_TXN_detail@PHUB PATB_OUT_TXN_DETAIL
where (1=1)
--and PATB_OUT_TXN.txn_arch_dt>=pdate-4
and PATB_OUT_TXN.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
and PATB_OUT_TXN.txn_arch_dt=PATB_OUT_TXN_DETAIL.txn_arch_dt
and PATB_OUT_TXN.txn_ref_no=PATB_OUT_TXN_DETAIL.txn_ref_no
) PATB_OUT_TXN
ON (dl.TRN_REF_NO=PATB_OUT_TXN.txn_ref_no
    and dl.ac_no=PATB_OUT_TXN.DR_AC_NO
    and dl.ac_branch =PATB_OUT_TXN.DR_AC_BRN)
          --and dl.fcy_amount=cm.fcy_amount
/* FCRC - 1515 D02 debit missing transaction details
left join(select
to_char(PCTB_DD_IN.txn_ref_no) txn_ref_no
,PCTB_DD_IN.BOOK_DATE
,PCTB_DD_IN.TXN_ARCH_DT
,PCTB_DD_IN.CR_NAME
,PCTB_DD_IN.TRF_CCY
,PCTB_DD_IN.TRF_AMT
,PCTB_DD_IN.EXCH_RATE
,PCTB_DD_IN.DR_CCY
,PCTB_DD_IN.DR_AC_NO
,PCTB_DD_IN.DR_AC_BRN
,PCTB_DD_IN_RMT_INF.RMT_INF_1
,PCTB_DD_IN_RMT_INF.RMT_INF_2
,PCTB_DD_IN_RMT_INF.RMT_INF_3
,PCTB_DD_IN_RMT_INF.RMT_INF_4
from phbov.PCTB_DD_IN@PHUB PCTB_DD_IN
,phbov.PCTB_DD_IN_RMT_INF@PHUB PCTB_DD_IN_RMT_INF
where (1=1)
--and PCTB_DD_IN.TXN_ARCH_DT>=pdate -4
and PCTB_DD_IN.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
and PCTB_DD_IN.TXN_ARCH_DT=PCTB_DD_IN_RMT_INF.TXN_ARCH_DT
and PCTB_DD_IN.txn_ref_no=PCTB_DD_IN_RMT_INF.txn_ref_no
) PCTB_DD_IN
ON (dl.TRN_REF_NO=PCTB_DD_IN.txn_ref_no
    and dl.ac_no=PCTB_DD_IN.DR_AC_NO
    and dl.ac_branch =PCTB_DD_IN.DR_AC_BRN)
*/
--21
left join
(select
to_char(PCTB_IN_TXN.txn_ref_no) txn_ref_no
,PCTB_IN_TXN.BOOK_DATE
,PCTB_IN_TXN.TXN_ARCH_DT
,PCTB_IN_TXN.CR_NAME
,PCTB_IN_TXN.TRF_CCY
,PCTB_IN_TXN.TRF_AMT
,PCTB_IN_TXN.EXCH_RATE
,PCTB_IN_TXN.DR_CCY
,PCTB_IN_TXN.DR_AC_NO
,PCTB_IN_TXN.DR_AC_BRN
,PCTB_IN_TXN_RMT_INF.RMT_INF_1
,PCTB_IN_TXN_RMT_INF.RMT_INF_2
,PCTB_IN_TXN_RMT_INF.RMT_INF_3
,PCTB_IN_TXN_RMT_INF.RMT_INF_4
from phbov.PCTB_IN_TXN@PHUB PCTB_IN_TXN
,phbov.PCTB_IN_TXN_RMT_INF@PHUB PCTB_IN_TXN_RMT_INF
where (1=1)
and PCTB_IN_TXN.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
and PCTB_IN_TXN.txn_ref_no=PCTB_IN_TXN_RMT_INF.txn_ref_no(+)
and PCTB_IN_TXN.TXN_ARCH_DT=PCTB_IN_TXN_RMT_INF.TXN_ARCH_DT(+)
)PCTB_IN_TXN
ON (dl.TRN_REF_NO=PCTB_IN_TXN.txn_ref_no
    and dl.ac_no=PCTB_IN_TXN.DR_AC_NO
    and dl.ac_branch =PCTB_IN_TXN.DR_AC_BRN)
left join(SELECT to_char(TX.TXN_REF_NO) txn_ref_no, --adaugat to_char 28.07.2022 - FCRC-1433
TX.CR_NAME,
TX.TXN_ARCH_DT,
TX.TRF_CCY,
TX.TRF_AMT,
TX.EX_RATE,
TX.CR_AC_NO,
TX.CR_AC_BRN,
RM.RMT_INF_1,
RM.RMT_INF_2,
RM.RMT_INF_3,
RM.RMT_INF_4
FROM
phbov.PCTB_OUT_TXN@phub TX, phbov.PCTB_OUT_TXN_RMT_INF@phub RM
WHERE (1=1)
--and TX.TXN_ARCH_DT> pdate -4
and TX.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
and TX.TXN_REF_NO = RM.TXN_REF_NO(+)
AND TX.TXN_ARCH_DT = RM.TXN_ARCH_DT(+)
--AND TX.TXN_REF_NO = '2218708828956010';
) PCTB_OUT_TXN
ON (dl.TRN_REF_NO=PCTB_OUT_TXN.txn_ref_no
    and dl.ac_no=PCTB_OUT_TXN.CR_AC_NO
    and dl.ac_branch =PCTB_OUT_TXN.CR_AC_BRN)
left join(
select --* from phbov.PXTB_IN_TXN@PHUB PXTB_IN_TXN
to_char(PXTB_IN_TXN.txn_ref_no) txn_ref_no
,PXTB_IN_TXN.ORDERING_CUSTOMER2
,PXTB_IN_TXN.dr_ac_brn
,PXTB_IN_TXN.dr_ac_no
,PXTB_IN_TXN.DR_AC_CCY
,PXTB_IN_TXN.DR_AMOUNT
,PXTB_IN_TXN.cr_ac_brn
,PXTB_IN_TXN.cr_ac_no
,PXTB_IN_TXN.CR_AC_CCY
,PXTB_IN_TXN.CR_AMOUNT
,PXTB_IN_TXN.PAYMENT_DETAILS1
,PXTB_IN_TXN.PAYMENT_DETAILS2
,PXTB_IN_TXN.PAYMENT_DETAILS3
,PXTB_IN_TXN.PAYMENT_DETAILS4
from phbov.PXTB_IN_TXN@PHUB PXTB_IN_TXN
where (1=1)
--and PXTB_IN_TXN.TXN_ARCH_DT >=pdate -4
and PXTB_IN_TXN.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
)PXTB_IN_TXN
ON (dl.TRN_REF_NO=PXTB_IN_TXN.txn_ref_no
    and dl.ac_no=PXTB_IN_TXN.CR_AC_NO
    and dl.ac_branch =PXTB_IN_TXN.CR_AC_BRN)
left join(select
to_char(PATB_IN_TXN.txn_ref_no) txn_ref_no
,PATB_IN_TXN_DETAIL.DR_NAME
,PATB_IN_TXN.TRANSFER_CCY
,PATB_IN_TXN.TRANSFER_AMT
,PATB_IN_TXN.EXCH_RATE
,PATB_IN_TXN.CR_AC_CCY
,PATB_IN_TXN.CR_AC_BRN
,PATB_IN_TXN.CR_AC_NO
,PATB_IN_TXN_DETAIL.PAYMENT_DETAILS_1
,PATB_IN_TXN_DETAIL.PAYMENT_DETAILS_2
,PATB_IN_TXN_DETAIL.PAYMENT_DETAILS_3
,PATB_IN_TXN_DETAIL.PAYMENT_DETAILS_4
from phbov.PATB_IN_TXN@PHUB PATB_IN_TXN
,phbov.PATB_IN_TXN_DETAIL@PHUB PATB_IN_TXN_DETAIL
where (1=1)
--and PATB_IN_TXN.txn_arch_dt >=pdate - 4
and PATB_IN_TXN.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
and PATB_IN_TXN.txn_arch_dt=PATB_IN_TXN_DETAIL.txn_arch_dt
and PATB_IN_TXN.txn_ref_no=PATB_IN_TXN_DETAIL.txn_ref_no
)PATB_IN_TXN
ON (dl.TRN_REF_NO=PATB_IN_TXN.txn_ref_no
    and dl.ac_no=PATB_IN_TXN.CR_AC_NO
    and dl.ac_branch =PATB_IN_TXN.CR_AC_BRN)
left join(select
to_char(PXTB_OUT_TXN.TXN_REF_NO) txn_ref_no
,PXTB_OUT_TXN.ACC_WITH_INST2_CODE
,PXTB_OUT_TXN.BENEFICIARY2
,PXTB_OUT_TXN.BENEFICIARY3
,PXTB_OUT_TXN.BENEFICIARY4
,PXTB_OUT_TXN.BENEFICIARY5
,PXTB_OUT_TXN.BENEFICIARY_COUNTRY
,PXTB_OUT_TXN.CR_AC_CCY
,PXTB_OUT_TXN.CR_AMOUNT
,PXTB_OUT_TXN.EXCH_RATE
,PXTB_OUT_TXN.DR_AC_BRN
,PXTB_OUT_TXN.DR_AC_NO
,PXTB_OUT_TXN.DR_AC_CCY
,PXTB_OUT_TXN.PAYMENT_DETAILS1
,PXTB_OUT_TXN.PAYMENT_DETAILS2
,PXTB_OUT_TXN.PAYMENT_DETAILS3
,PXTB_OUT_TXN.PAYMENT_DETAILS4
from
--select * from
phbov.PXTB_OUT_TXN@PHUB PXTB_OUT_TXN
 where (1=1)
 --and PXTB_OUT_TXN.TXN_ARCH_DT >=pdate - 4
 and PXTB_OUT_TXN.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
 ) PXTB_OUT_TXN
ON (dl.TRN_REF_NO=PXTB_OUT_TXN.txn_ref_no
    and dl.ac_no=PXTB_OUT_TXN.DR_AC_NO
    and dl.ac_branch=PXTB_OUT_TXN.DR_AC_BRN)
left join(select
to_char(PBTB_TXN.TXN_REF_NO) txn_ref_no
,PBTB_TXN.TXN_ARCH_DT
,PBTB_TXN.TXN_BOOKING_DATE
,PBTB_TXN.CR_AC_BRN
,PBTB_TXN.CR_AC_NO
,PBTB_TXN.TRANSFER_CCY
,PBTB_TXN.TRANSFER_AMT
,PBTB_TXN.EXCH_RATE
,PBTB_TXN.DR_AC_BRN
,PBTB_TXN.DR_AC_NO
,PBTB_TXN.DR_AC_CCY
,PBTB_TXN.REMITTANCE_INFO1
,PBTB_TXN.REMITTANCE_INFO2
,PBTB_TXN.REMITTANCE_INFO3
,PBTB_TXN.REMITTANCE_INFO4
from phbov.PBTB_TXN@PHUB PBTB_TXN
where (1=1)
--and PBTB_TXN.TXN_ARCH_DT>=pdate-4
and PBTB_TXN.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
) PBTB_TXN_DB
ON (dl.TRN_REF_NO=PBTB_TXN_DB.txn_ref_no
    and dl.ac_no=PBTB_TXN_DB.DR_AC_NO
    and dl.ac_branch=PBTB_TXN_DB.DR_AC_BRN)
left join(select
to_char(PBTB_TXN.TXN_REF_NO) txn_ref_no
,PBTB_TXN.TXN_ARCH_DT
,PBTB_TXN.TXN_BOOKING_DATE
,PBTB_TXN.CR_AC_BRN
,PBTB_TXN.CR_AC_NO
,PBTB_TXN.TRANSFER_CCY
,PBTB_TXN.TRANSFER_AMT
,PBTB_TXN.EXCH_RATE
,PBTB_TXN.DR_AC_BRN
,PBTB_TXN.DR_AC_NO
,PBTB_TXN.DR_AC_CCY
,PBTB_TXN.REMITTANCE_INFO1
,PBTB_TXN.REMITTANCE_INFO2
,PBTB_TXN.REMITTANCE_INFO3
,PBTB_TXN.REMITTANCE_INFO4
from phbov.PBTB_TXN@PHUB PBTB_TXN
where (1=1)
--and PBTB_TXN.TXN_ARCH_DT>=pdate-4
and PBTB_TXN.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
) PBTB_TXN_CR
ON (dl.TRN_REF_NO=PBTB_TXN_CR.txn_ref_no
    and dl.ac_no=PBTB_TXN_CR.CR_AC_NO
    and dl.ac_branch=PBTB_TXN_CR.CR_AC_BRN)
left join(   --FCRC-1400 PADORTVW
select
to_char(PATB_OUT_RETURN_TXN.return_txn_ref_no) txn_ref_no
,patb_out_txn.txn_arch_dt
,PATB_OUT_TXN.CR_NAME CR_NAME
,PATB_OUT_TXN.DR_AC_BRN DR_AC_BRN
,PATB_OUT_TXN.DR_AC_NO DR_AC_NO
,to_char(PATB_OUT_RETURN_TXN.ORIG_TXN_REF_NO) ORIG_TXN_REF_NO
--select *
from
phbov.patb_out_txn@phub patb_out_txn
,phbov.PATB_OUT_RETURN_TXN@phub PATB_OUT_RETURN_TXN
where (1=1)
--and patb_out_txn.txn_arch_dt>=pdate - 4
and PATB_OUT_RETURN_TXN.return_txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
and patb_out_txn.txn_arch_dt=PATB_OUT_RETURN_TXN.txn_arch_dt
and patb_out_txn.txn_ref_no=PATB_OUT_RETURN_TXN.orig_txn_ref_no
) patb_out_txn_recall  -- 30 OBPM SCT OUT Recall
on(dl.TRN_REF_NO=patb_out_txn_recall.txn_ref_no
    and dl.ac_no=patb_out_txn_recall.DR_AC_NO
    and dl.ac_branch=patb_out_txn_recall.DR_AC_BRN)
left join (select --*
to_char(PATB_IN_RETURN_TXN.RETURN_TXN_REF_NO) RETURN_TXN_REF_NO
,to_char(PATB_IN_RETURN_TXN.ORIG_TXN_REF_NO) ORIG_TXN_REF_NO
,PATB_IN_TXN_DETAIL.DR_NAME
from phbov.PATB_IN_RETURN_TXN@phub PATB_IN_RETURN_TXN, phbov.PATB_IN_TXN_DETAIL@phub PATB_IN_TXN_DETAIL
where (1=1)
--and PATB_IN_RETURN_TXN.txn_arch_dt >=pdate - 4
and PATB_IN_RETURN_TXN.RETURN_TXN_REF_NO in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
and PATB_IN_RETURN_TXN.txn_arch_dt = PATB_IN_TXN_DETAIL.txn_arch_dt
and PATB_IN_RETURN_TXN.orig_txn_ref_no=PATB_IN_TXN_DETAIL.txn_ref_no
) PATB_IN_RETURN_TXN -- 34 OBPM SCT Inwards Reject
on(dl.TRN_REF_NO=PATB_IN_RETURN_TXN.RETURN_TXN_REF_NO --- ??? oare e bine
   -- and dl.ac_no=PATB_IN_TXN_DETAIL.DR_AC_NO
   -- and dl.ac_branch=PATB_IN_TXN_DETAIL.DR_AC_BRN
    )
left join(select PCTB_IN_RETURN_txn.txn_arch_dt
,to_char(PCTB_IN_RETURN_txn.RETURN_REF_NO)  RETURN_REF_NO
,nvl(PCTB_IN_RETURN_txn.CR_NAME, PCTB_IN_RETURN.CR_NAME) CR_NAME
,PCTB_IN_RETURN_txn.RTRN_CCY
,PCTB_IN_RETURN_txn.RTRN_AMT
,PCTB_IN_RETURN_txn.EXCH_RATE
,PCTB_IN_RETURN_txn.ORG_TXN_REF_NO
from phbov.PCTB_IN_RETURN_TXN@PHUB PCTB_IN_RETURN_TXN, phbov.PCTB_IN_RETURN@PHUB PCTB_IN_RETURN
where (1=1)
--and PCTB_IN_RETURN_TXN.txn_arch_dt >= pdate - 4
and PCTB_IN_RETURN_TXN.RETURN_REF_NO in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
and PCTB_IN_RETURN_TXN.txn_arch_dt = PCTB_IN_RETURN.txn_arch_dt
and PCTB_IN_RETURN_TXN.RETURN_REF_NO=to_char(PCTB_IN_RETURN.RETURN_REF_NO(+))
) PCTB_IN_RETURN
on(dl.TRN_REF_NO=PCTB_IN_RETURN.RETURN_REF_NO --- ??? oare e bine
   -- and dl.ac_no=PATB_IN_TXN_DETAIL.DR_AC_NO
   -- and dl.ac_branch=PATB_IN_TXN_DETAIL.DR_AC_BRN
    )
left join(select
to_char(PCTB_OUT_REVERSE.REVERSE_REF_NO) REVERSE_REF_NO
,PCTB_OUT_REVERSE.CR_NAME
,to_char(PCTB_OUT_REVERSE.ORG_TXN_REF_NO) ORG_TXN_REF_NO
from phbov.PCTB_OUT_REVERSE@PHUB PCTB_OUT_REVERSE
where (1=1)
--and PCTB_OUT_REVERSE.txn_arch_dt >= pdate -4
and PCTB_OUT_REVERSE.REVERSE_REF_NO  in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
) PCTB_OUT_REVERSE
on(dl.TRN_REF_NO=PCTB_OUT_REVERSE.REVERSE_REF_NO --- ??? oare e bine
   -- and dl.ac_no=PCTB_OUT_REVERSE.DR_AC_NO
   -- and dl.ac_branch=PCTB_OUT_REVERSE.DR_AC_BRN
    )    -- OBPM SDD Reverse/Recall Template 36
left join(
select
to_char(PCTB_IN_REFUND.REFUND_REF_NO) REFUND_REF_NO
,PCTB_IN_REFUND.CR_NAME
,to_char(PCTB_IN_REFUND.ORG_TXN_REF_NO) ORG_TXN_REF_NO
from phbov.PCTB_IN_REFUND@PHUB PCTB_IN_REFUND
where (1=1)
--and PCTB_IN_REFUND.TXN_ARCH_DT >= pdate - 4
and PCTB_IN_REFUND.REFUND_REF_NO  in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
) PCTB_IN_REFUND -- 37 OBPM Inbound Collections Refund
on(dl.TRN_REF_NO=PCTB_IN_REFUND.REFUND_REF_NO --- ??? oare e bine
   -- and dl.ac_no=PCTB_IN_REFUND.DR_AC_NO
   -- and dl.ac_branch=PCTB_IN_REFUND.DR_AC_BRN
    )
left join(
select
to_char(PCTB_OUT_REFUND.REFUND_REF_NO) REFUND_REF_NO
,PCTB_OUT_REFUND.CR_NAME
,to_char(PCTB_OUT_REFUND.ORG_TXN_REF_NO) ORG_TXN_REF_NO
from phbov.PCTB_OUT_REFUND@PHUB PCTB_OUT_REFUND
where (1=1)
--and PCTB_OUT_REFUND.TXN_ARCH_DT >= pdate -4
and PCTB_OUT_REFUND.REFUND_REF_NO  in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
) PCTB_OUT_REFUND -- 38 OBPM Outbound Collections Refund
on(dl.TRN_REF_NO=PCTB_OUT_REFUND.REFUND_REF_NO --- ??? oare e bine
   -- and dl.ac_no=PCTB_OUT_REFUND.DR_AC_NO
   -- and dl.ac_branch=PCTB_OUT_REFUND.DR_AC_BRN
    )
left join(
  select to_char(PCTB_OUT_REJECT_TXN.reject_ref_no) reject_ref_no
  ,PCTB_OUT_REJECT_TXN.org_txn_ref_no --CPRD-7930
  ,PCTB_OUT_REJECT_TXN.originator_name
  ,PCTB_OUT_REJECT_TXN.e2e_id
  ,cl.dr_name as DR_NAME
  ,rm.rmt_inf_1
  ,rm.rmt_inf_2
  ,rm.rmt_inf_3
  ,rm.rmt_inf_4
  from phbov.PCTB_OUT_REJECT_TXN@phub PCTB_OUT_REJECT_TXN, phbov.pctb_out_txn@phub cl, phbov.pctb_out_txn_rmt_inf@phub rm
  where (1=1)
  and PCTB_OUT_REJECT_TXN.org_txn_ref_no = cl.txn_ref_no(+)
  and PCTB_OUT_REJECT_TXN.org_txn_ref_no = rm.txn_ref_no(+)
  and PCTB_OUT_REJECT_TXN.reject_ref_no in   (select distinct to_number(trn_ref_no) trn_ref_no_num from
  stg_actb_daily_log
      where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
) PCTB_OUT_REJECT_TXN
on(dl.TRN_REF_NO=PCTB_OUT_REJECT_TXN.reject_ref_no
)   -- template 39 OBPM SDD Reject, screen PCDORJVW

--CREQ-883 40
LEFT JOIN (
     SELECT
     to_char(pftb_in_txn.TXN_REF_NO) txn_ref_no,
     pftb_in_txn.dr_name,
     pftb_in_txn.cr_name,
     pftb_in_txn.cr_ac_no,
     pftb_in_txn.cr_ac_brn,
     pftb_in_txn.txn_arch_dt,
     pftb_in_txn.transfer_ccy,
     pftb_in_txn.transfer_amt,
     pftb_in_txn_driver.exch_rate,   --Victor NCHR-10933 CREQ 883, 04.10.2024
     pftb_in_txn.payment_details_1,
     pftb_in_txn.payment_details_2,
     pftb_in_txn.payment_details_3,
     pftb_in_txn.payment_details_4
     FROM phbov.pftb_in_txn@PHUB pftb_in_txn
     left join phbov.pftb_in_txn_driver@phub pftb_in_txn_driver
     on(pftb_in_txn.txn_ref_no=pftb_in_txn_driver.txn_ref_no)
     WHERE (1=1)
     AND pftb_in_txn.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from stg_actb_daily_log
                                 where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))

) PFTB_IN_TXN ON (dl.Trn_Ref_No=PFTB_IN_TXN.txn_ref_no
                  and dl.ac_no=PFTB_IN_TXN.CR_AC_NO
                  and dl.ac_branch=PFTB_IN_TXN.CR_AC_BRN)
--CREQ-883

--CREQ-883 41
LEFT JOIN (
    SELECT
    to_char(pftb_out_txn.txn_ref_no) as txn_ref_no,
    pftb_out_txn.cr_name,
    pftb_out_txn.dr_name,
    pftb_out_txn.dr_ac_no,
    pftb_out_txn.dr_ac_brn,
    pftb_out_txn.txn_arch_dt,
    pftb_out_txn.transfer_ccy,
    pftb_out_txn.transfer_amt,
    pftb_out_txn_driver.exch_rate,  --CPRD-12737
    pftb_out_txn.payment_details_1,
    pftb_out_txn.payment_details_2,
    pftb_out_txn.payment_details_3,
    pftb_out_txn.payment_details_4

    FROM phbov.pftb_out_txn@PHUB pftb_out_txn
    left join phbov.pftb_out_txn_driver@phub pftb_out_txn_driver on(pftb_out_txn.txn_ref_no=pftb_out_txn_driver.txn_ref_no) --CPRD-12737
    WHERE (1=1)
    AND pftb_out_txn.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from stg_actb_daily_log
                                 where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
) PFTB_OUT_TXN ON (dl.Trn_Ref_No=PFTB_OUT_TXN.txn_ref_no
                   and dl.ac_no=PFTB_OUT_TXN.DR_AC_NO
                   and dl.ac_branch=PFTB_OUT_TXN.DR_AC_BRN)
--CREQ-883

--CREQ-883 42
LEFT JOIN(
    SELECT
    to_char(a.orig_txn_ref_no) as orig_txn_ref_no,--asta se pune pe detalii
    to_char(a.return_txn_ref_no) as txn_ref_no,
    b.dr_name--asta se pune pe detalii
    FROM phbov.pftb_in_return_txn@PHUB a --Aici e tranzactia returnata cu ref no return_tnx_ref_no sau recall_ref_no
    LEFT JOIN phbov.pftb_in_txn@PHUB b --Leg cu tranzactia originala pt ca am DR_NAME pe ea
    --ON (a.orig_txn_ref_no=b.txn_ref_no and a.txn_arch_dt=b.txn_arch_dt)--#### LEFT JOIN SAU INNER JOIN ?????
    on (a.orig_txn_ref_no=b.txn_ref_no) --Victor CREQ-883, NCHR-11591 04.11.2024
    WHERE (1=1)
    AND a.return_txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from stg_actb_daily_log
                                 where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
) PFTB_IN_RETURN_TXN ON (dl.trn_ref_no=PFTB_IN_RETURN_TXN.txn_ref_no) --conditii de brn si ac no nush ce sa pun)
--CREQ-883

--CREQ-883 43
LEFT JOIN (
    SELECT
    to_char(a.orig_txn_ref_no) as orig_txn_ref_no,
    to_char(a.return_txn_ref_no) as txn_ref_no,
    b.cr_name
    FROM phbov.pftb_out_return_txn@PHUB a
    LEFT JOIN phbov.pftb_out_txn@PHUB b
    ON (a.orig_txn_ref_no=b.txn_ref_no and a.txn_arch_dt=b.txn_arch_dt)
    WHERE (1=1)
    AND a.return_txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from stg_actb_daily_log
                                 where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
) PFTB_OUT_RETURN_TXN ON (dl.trn_ref_no=PFTB_OUT_RETURN_TXN.txn_ref_no)
--CREQ-883


Left join fcbov.CSTB_CC_PAYMENT_DTLS@fcrptprd t ON (dl.TRN_REF_NO=t.trn_ref_no)
Left join fcbov.CATMS_STOP_PAYMENTS@fcrptprd c on(dl.TRN_REF_NO=c.trn_ref_no
          and dl.ac_no=c.account
          and dl.ac_branch =c.branch)
Left join fcbov.ISTBS_CONTRACTIS@fcrptprd on(ISTBS_CONTRACTIS.contract_ref_no=dl.TRN_REF_NO
          and ISTBS_CONTRACTIS.event_seq_no=dl.event_sr_no
          --and ISTBS_CONTRACTIS.account=dl.ac_no
          and ISTBS_CONTRACTIS.amount_tag= case when dl.trn_code='N03' and dl.module='SI' then 'AMT_EQV'
                                           else dl.amount_tag end)
--am adaugat in plus --pentru CUAT-792
left join ( select * from (select t.*,
                                  row_number() over (partition by t.contract_ref_no order by t.event_seq_no desc,nvl(t.ex_rate,0) desc) rn
                           from fcbov.ISTBS_CONTRACTIS@fcrptprd t
                                    left join fcbov.cstb_contract@fcrptprd tt on (t.contract_ref_no = tt.contract_ref_no and t.event_seq_no = tt.latest_event_seq_no)
                          )where rn=1
    )ISTBS_CONTRACTIS_ex
    on (ISTBS_CONTRACTIS_ex.contract_ref_no=dl.TRN_REF_NO
        and ISTBS_CONTRACTIS_ex.value_date=dl.value_dt
        )

Left join (select * from (select c.*,row_number() over (partition by contract_ref_no order by event_seq_no desc) rn --,event_seq_no
      from FCBOV.sitb_contract_master@fcrptprd  c ) where rn=1 )  sitb_cm  --where event_code='OPEN' --modificat pentru CUAT-793
      on (sitb_cm.contract_ref_no=dl.TRN_REF_NO)--pentru CSIT-4538
Left join fcbov.cstb_clearing_master@fcrptprd cstb_cm on (cstb_cm.REFERENCE_NO=dl.trn_ref_no)--pentru CUAT-481
Left join fcbov.DETB_RT_MIC_MASTER_EE_CU@fcrptprd rt_m
      on (rt_m.ext_ref_no=rtl.xref and to_char(rt_m.cr_ac_no)=rtl.txn_acc and rt_m.cr_ac_brn=rtl.txn_branch) --pentru CUAT-426
Left join fcbov.ICTMS_ACC@fcrptprd c on dl.AC_NO=c.acc
Left join (select * from (
      select field_val_6,contract_ref_no,row_number() over (partition by contract_ref_no order by version_no desc) as rn
       from fcbov.cstm_contract_userdef_fields@fcrptprd
      ) where rn=1)cstm_c_userdef on (cstm_c_userdef.contract_ref_no=dl.trn_ref_no)
/*Left join (select addl_text, reference_no, evnt_seq_no
              from (select addl_text, reference_no, evnt_seq_no, row_number() over (partition by reference_no order by evnt_seq_no desc) as rn
                   from fcbov.CSTBS_ADDL_TEXT@fcrptprd
              ) where rn=1
          ) cstb_additional_text on (dl.trn_ref_no=cstb_additional_text.reference_no) --pentru CUAT-756*/ --comentat 04.02.2020 --CPRD-260
Left join fcbov.CSTBS_ADDL_TEXT@fcrptprd cstb_additional_text on (dl.trn_ref_no=cstb_additional_text.reference_no
                                                              and dl.event_sr_no = cstb_additional_text.evnt_seq_no)--pentru CPRD-260
left join udevals on (dl.ac_branch||dl.ac_no=udevals.cond_key
           and dl.product=udevals.prod
           and dl.value_dt between udevals.ude_eff_dt
           and udevals.next_dt
           --and dl.value_dt>udevals.ude_eff_dt
           and 1 = (case when dl.value_dt=wsystemparams.fcc_start_date and dl.value_dt<udevals.next_dt then 1---> pt value_dt=data migrarii, pentru CUAT-2663
                         when dl.value_dt<>wsystemparams.fcc_start_date and dl.value_dt>udevals.ude_eff_dt then 1 ---> altfel cum este acum.
                    else 0 end )
           )---adaugata 10.10.2019 --pt TD -CUAT-608 si 1801
left join (select account_number,esn,field_char_7 from
            (select account_number,esn,field_char_7,row_number() over (partition by account_number,esn order by esn) rn
                from fcbov.cltb_account_event_userdef@fcrptprd
            )where rn=1
           ) cltb on (cltb.account_number=dl.related_account and cltb.esn=dl.event_sr_no) --adaugat 30.03.2022 pentru CREQ-423
/*WHERE  (1=1)
and dl.IC_BAL_INCLUSION='Y'

and (dl.trn_dt > casa.accset_last_stmt_date)
and ((prun_type='batch' and casa.accset_final_stmt_flag='Y')
or (prun_type='adhoc' and casa.adhoc_flag='Y' and dl.ac_no=pcont))
and casa.current_status_flag='Y'
and (1=case when pbranch is null then 1
            when pbranch is not null and casa.branch_code=pbranch then 1
            else 0 end)

and dl.TRN_CODE<>'RVL'
*/;
commit;

message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'END:Insert into STG_TRN_DAILY_NONUQ'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

-- unicity

insert into STG_TRN_DAILY_LOG
(
ac_no,
branch_code,
module,
trn_ref_no,
ac_entry_sr_no,
ac_ccy,
trn_code,
trn_dt,
value_dt,
fcy_amount,
lcy_amount,
drcr_ind,
external_ref_no,
txn_acc,
txn_ccy,
txn_amount,
ofs_acc,
ofs_ccy,
ofs_amount,
exch_rate,
narrative,
trn_desc,
details1,
details2,
details3,
details4,
details5,
details6,
details7,
details8,
created_by,
date_created,
process_number,
cheque_number,
--future_trn_flag, --am scos coloana din tabelul acesta!
other_account,
related_account,
related_customer,
event_code,
dont_showin_stmt,
bank_date,
IC_BAL_INCLUSION,
delete_stat,
BALANCE_UPD,
product_code,
user_id,
event_sr_no,
amount_tag,
FT_payment_details1, --adaugat 04.10.2019 -- pentru CORONA
addl_text, --adaugat 12.03.2020 -- pentru CORONA
save_timestamp, --adaugat 10.04.2020
auth_timestamp --adaugat 10.04.2020
)
select
ac_no,
branch_code,
module,
trn_ref_no,
ac_entry_sr_no,
ac_ccy,
trn_code,
trn_dt,
value_dt,
fcy_amount,
lcy_amount,
drcr_ind,
external_ref_no,
txn_acc,
txn_ccy,
txn_amount,
ofs_acc,
ofs_ccy,
ofs_amount,
exch_rate,
narrative,
trn_desc,
details1,
details2,
details3,
details4,
details5,
details6,
details7,
details8,
created_by,
date_created,
process_number,
cheque_number,
--future_trn_flag, --am scos coloana din tabelul acesta!
other_account,
related_account,
related_customer,
event_code,
dont_showin_stmt,
bank_date,
IC_BAL_INCLUSION,
delete_stat,
BALANCE_UPD,
product_code,
user_id,
event_sr_no,
amount_tag,
FT_payment_details1, --adaugat 04.10.2019 -- pentru CORONA
addl_text, --adaugat 12.03.2020 -- pentru CORONA
save_timestamp, --adaugat 10.04.2020
auth_timestamp --adaugat 10.04.2020
from(
select --*
a.*,
row_number() over (partition by ac_entry_sr_no order by date_created) as  rn
from STG_TRN_DAILY_NONUQ a
) where rn=1;

commit;

---pas 4.1 populare alte coloane
--populare cheque_number pentru trn_code=CQR, CSIT-4009
/*merge into STG_TRN_DAILY_LOG t --modificat 06.05.2019 --CSIT-4009
using(
select  listagg(cheque_number,'-') within group(order by cheque_number) as cheque_no, ac_no, trn_dt
from (select distinct cheque_number ,ac_no,trn_dt from STG_TRN_DAILY_LOG
where (1=1) -- ac_no='50000099676'
and trn_code='CQW'
and drcr_ind='D'
and event_code in ('REVR' , 'INIT')
and delete_stat<>'D' --trebuiesc adaugate conditiile acestea
and balance_upd<>'T'
)
group by ac_no,trn_dt
)baza
on(t.ac_no=baza.ac_no and t.trn_dt=baza.trn_dt )
when matched then update
set details1='CHQ NUMBER/S: '||baza.cheque_no--cheque_number=baza.cheque_no
where trn_code='CQR'
and event_code='ILIQ'
and details1 is null; --cheque_number is null;
commit;*/

message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'START:Merge1 into STG_TRN_DAILY_LOG'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

merge into STG_TRN_DAILY_LOG t
using(
  Select t.account_no,
  t.ent_dt,
  t.amt,
  rtrim(xmlagg(xmlelement(e, t.check_no || ';')).extract('//text()'),',') as cheque_no
  from (
    Select distinct a.account_no, b.ent_dt, b.amt, a.check_no
    from fcbov.fbtb_ovd_cu@fcrptprd a
         , fcbov.ICTB_ENTRIES_HISTORY@fcrptprd b
    where (1=1)--a.account_no = '50000099676'--
    and a.account_no = b.acc
    and b.prod = 'CRCH'
    and b.ent_dt = a.brn_ovddate
  ) t
  group by account_no, ent_dt, amt
)baza
on(t.ac_no=baza.account_no
  and t.trn_dt=baza.ent_dt
  and t.fcy_amount=baza.amt )
when matched then update
set details1=substr('CHQ NUMBER/S: '||baza.cheque_no,1,255) --modificat 06.12.2019 -> maxim 255 caractere
where trn_code='CQR'
and event_code='ILIQ'
and details1 is null;
commit;

message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'END:Merge1 into STG_TRN_DAILY_LOG'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

--populare account_designation cu ac_desc
merge into STG_TRN_DAILY_LOG trn
USING(
  select cust_ac_no, ac_desc
  from fcbov.sttms_cust_account@fcrptprd
)baza
ON (--trn.trn_code='AAT' and
   trn.other_account=baza.cust_ac_no)
when matched then update
set
account_designation=baza.ac_desc
where (1=1)
and trn.trn_code in (select tmpldet_trn_code from bv_template_details --iau trn_code din template-ul populare details1 cu ac_no sau ac_design
    where tmpldet_status=1 and tmpldet_template_id in (8,9, 26, 27) --adaugat 9 pentru CUAT-333; adaugat 26, 27 pentru CREQ 639 OBPM
    UNION
     select 'TLQ' from dual --pentru CSIT-3845
    UNION
     select 'ITS' from dual) --pentru CSIT-3844
and dont_showin_stmt='N';
commit;


message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'START:Merge2 into STG_TRN_DAILY_LOG'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

--populare account_designation cu other_account
merge into STG_TRN_DAILY_LOG trn --modificat 05.02.2020 -> am adaugat @fcrptprd la tabelul fcbov.sttm_cust_account
USING(
SELECT * FROM ( --actualizat cu PROD - 04.02.2020
  SELECT STBRANCH_CODE, STCUST_AC_NO, drbranch_code , DRCUST_AC_NO, ROW_NUMBER()
  OVER (PARTITION BY STBRANCH_CODE, STCUST_AC_NO, DRCUST_AC_NO ORDER BY drbranch_code) RN
  FROM (
  select distinct --iau conturile din tabela de holderi care au aceeasi holderi
  stanga.branch_code stbranch_code
  ,stanga.cust_ac_no stcust_ac_no
  ,dreapta.branch_code drbranch_code
  ,dreapta.cust_ac_no drcust_ac_no
  from
  (
    select branch_code, cust_ac_no, joint_holder_code, joint_holder_description
    from fcbov.sttm_ac_linked_entities@fcrptprd a
  ) stanga,
  (
    select branch_code, cust_ac_no, joint_holder_code, joint_holder_description
    from fcbov.sttm_ac_linked_entities@fcrptprd a
  ) dreapta
  where stanga.cust_ac_no <> dreapta.cust_ac_no
  and stanga.joint_holder_code=dreapta.joint_holder_code

  UNION

  select distinct --iau conturile cu acelasi cust_no
  conturi_stanga.branch_code stbranch_code
  ,conturi_stanga.cust_ac_no stcust_ac_no
  ,conturi_dreapta.branch_code drbranch_code
  ,conturi_dreapta.cust_ac_no drcust_ac_no
  from
  (
    select branch_code, cust_ac_no, cust_no
    from fcbov.sttm_cust_account@fcrptprd a
  ) conturi_stanga,
  (
    select branch_code, cust_ac_no, cust_no
    from fcbov.sttm_cust_account@fcrptprd a
  ) conturi_dreapta
  where conturi_stanga.cust_ac_no <> conturi_dreapta.cust_ac_no
  and conturi_stanga.cust_no=conturi_dreapta.cust_no

  UNION

  select distinct --iau conturile din tabela de holderi care au ca detinator pe codul de client al contului ac_no
  conturi_stanga.branch_code stbranch_code
  ,conturi_stanga.cust_ac_no stcust_ac_no
  ,conturi_dreapta.branch_code drbranch_code
  ,conturi_dreapta.cust_ac_no drcust_ac_no
  from
  (
    select branch_code, cust_ac_no, cust_no
    from fcbov.sttm_cust_account@fcrptprd a
  ) conturi_stanga,
  (
    select branch_code, cust_ac_no, joint_holder_code, joint_holder_description
    from fcbov.sttm_ac_linked_entities@fcrptprd a
  ) conturi_dreapta
  where conturi_stanga.cust_ac_no <> conturi_dreapta.cust_ac_no
  and conturi_stanga.cust_no=conturi_dreapta.joint_holder_code

  UNION

  select distinct --unul din holderii lui ac_no sunt holderi pt other_acc
  conturi_stanga.branch_code stbranch_code
  ,conturi_stanga.cust_ac_no stcust_ac_no
  ,conturi_dreapta.branch_code drbranch_code
  ,conturi_dreapta.cust_ac_no drcust_ac_no
  from
  (
    select branch_code, cust_ac_no, joint_holder_code, joint_holder_description
    from fcbov.sttm_ac_linked_entities@fcrptprd a
  ) conturi_stanga,
  (
    select branch_code, cust_ac_no, cust_no
    from fcbov.sttm_cust_account@fcrptprd a
  ) conturi_dreapta
  where conturi_stanga.cust_ac_no <> conturi_dreapta.cust_ac_no
  and conturi_dreapta.cust_no=conturi_stanga.joint_holder_code
)
) WHERE RN=1
)baza
ON (--trn.trn_code='AAT' And
  trn.branch_code=baza.stbranch_code
  And trn.ac_no=baza.stcust_ac_no
  And trn.other_account=baza.drcust_ac_no
)
when matched then update
set
trn.account_designation= trn.other_account
where  trn.trn_code in (select tmpldet_trn_code from bv_template_details --iau trn_code din template-ul populare details1 cu ac_no sau ac_design
    where tmpldet_status=1 and tmpldet_template_id in (8,9, 26, 27)--='AAT' si N01 si F01 --adaugat 9 pentru CUAT-333; adaugat 26, 27 pentru CREQ 639 OBPM
    UNION
     select 'TLQ' from dual --pentru CSIT-3845
    UNION
     select 'ITS' from dual) --pentru CSIT-3844
and dont_showin_stmt='N';
commit;


message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'END:Merge2 into STG_TRN_DAILY_LOG'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

--pas 4.2 truncate si populare tabel stg_stmt_utility_details (detalii conturi utility)
sqlstmt:='truncate table STG_STMT_UTILITY_DETAILS';
execute immediate sqlstmt;

sqlstmt:='truncate table STG_OBPM_UTILITY_DETAILS';
execute immediate sqlstmt;

EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML';
EXECUTE IMMEDIATE 'alter session set optimizer_features_enable=''11.2.0.4''';

------------------------------------------------------------------------
message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'START:Insert into STG_OBPM_UTILITY_DETAILS'
,puser
,'batch'
,'');

insert into STG_OBPM_UTILITY_DETAILS
(
TXN_ARCH_DT
,TXN_REF_NO
,FIELD_VAL
,USER_REF_NO
,DATE_CREATED
,PROCESS
,BANK_DATE
)
select /*paralel(8) */ a.txn_arch_dt txn_arch_dt
, to_char(a.txn_ref_no) txn_ref_no
, c.payment_details_1||' '||c.payment_details_2||' '||c.payment_details_3||' '||c.payment_details_4||' '||d.cr_name as field_val
,d.user_ref_no
,sysdate as date_created
,pidproces
,pdate as bank_date
from phbov.PMTB_OUT_TXN@phub a
,phbov.patb_out_txn@phub d
,phbov.patb_out_txn_detail@phub c
,phbov.PATB_OUT_TXN_DRIVER@phub f
where (1=1)
--and a.txn_arch_dt >= pdate -4 --to_date('02/08/2022','dd/mm/yyyy') --
and a.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_daily_log st
where module='PM' and  REGEXP_LIKE(st.TRN_REF_NO, '^[[:digit:]]+$'))
and a.txn_arch_dt =d.txn_arch_dt
and a.txn_arch_dt =c.txn_arch_dt
and a.txn_arch_dt =f.txn_arch_dt
and a.txn_ref_no=d.txn_ref_no
and a.txn_ref_no=c.txn_ref_no
and a.txn_ref_no=f.txn_ref_no
and a.NETWORK_CODE = 'SEPASCT'
and f.TXN_STATUS <> 'V';

commit;

message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'END:Insert into STG_OBPM_UTILITY_DETAILS'
,puser
,'batch'
,'');


message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'START:Insert into STG_STMT_UTILITY_DETAILS'
,puser
,'batch'
,'');

--4/25/2021 added hints (PARALLEL + append nologging) when inserting into the STG_STMT_UTILITY_DETAILS table, because the eod process got stuck.
insert into STG_STMT_UTILITY_DETAILS
(cust_ac_no,
xref,
trn_dt,
txn_amount,
txn_branch,
field_val,
maker_id,
drcr_ind,
field_position,
trn_code,
field_name,
ac_entry_sr_no,
created_by,
date_created
)
select /*+ PARALLEL(8) */
account_number ,
TRN_ref,--xref
trn_date,
amount,
txn_branch,
UTILITY_PAYMENT_FIELDS,--field_val
maker_id,
DRCR_IND,
field_position,--field_position
trn_code,--trn_code
field_name,--field_name
ac_entry_sr_no ,
'admin', --user
sysdate--creat_la


 from(

select distinct p3.cust_ac_no account_number ,
p3.txn_branch txn_branch,
decode(drcr,'D','-','+') DRCR_IND,
p3.trn_date trn_date,
-- txn_amount
trim(to_char(nvl(p3.txn_amount,0),999999999.99)) amount,
 ccy,
 p3.maker_id maker_id,
  --substr(nvl(p3.field_val,' '),1,30) UTILITY_PAYMENT_FIELDS,
  p3.field_val UTILITY_PAYMENT_FIELDS, --modificat 10.04.2020 pentru CPRD-969
   trnref trn_ref,
p3.xref contract ,field_position,field_name, ac_entry_sr_no  , trn_code

from
(
---PC data
select a.cust_ac_no,
b.trn_ref_no xref,
b.trn_dt trn_date,
a.txn_amount txn_amount,
a.branch_of_input txn_branch,
a.payment_details_1||a.payment_details_2||a.payment_details_3||a.payment_details_4||' '||a.cpty_name field_val,
1 field_position,
'' field_name,
a.maker_id,
'' cust_name,
'' fieldtype,
b.trn_ref_no trnref,
b.ac_ccy ccy,
drcr_ind drcr,
b.ac_entry_sr_no,                --13
b.trn_code
from fcbov.pctb_contract_master a, stg_trn_daily_log b
where b.trn_dt=pdate--to_date('10/12/2020','dd/mm/yyyy')
and b.trn_ref_no=a.prod_ref_no
and a.cust_ac_no=b.ac_no
and b.delete_stat<>'D'

UNION ALL

--adaugat 21.07.2022 - CREQ-690 -pentru OBPM
select b.ac_no,
b.trn_ref_no xref,
b.trn_dt trn_date,
b.lcy_amount txn_amount, --a.txn_amount txn_amount,
b.branch_code txn_branch, --a.branch_of_input txn_branch,
a.field_val,
1 field_position,
'' field_name,
a.user_ref_no,
'' cust_name,
'' fieldtype,
b.trn_ref_no trnref,
b.ac_ccy ccy,
b.drcr_ind drcr,
b.ac_entry_sr_no,                --13
b.trn_code
from
stg_trn_daily_log b
inner join STG_OBPM_UTILITY_DETAILS a on (b.trn_ref_no = a.txn_ref_no)
where b.trn_dt=pdate
and b.delete_stat<>'D'

UNION ALL

-- RT data
select  p1.cust_ac_no cust_ac_no,
p1.xref,
p1.trn_date,
casa.txn_amount txn_amount,
casa.branch_code txn_branch,
p1.field_val,
p1.field_position field_position,
field_name,
casa.maker_id,
cust.full_name  ,type_field
,casa.trn_ref_no trnref,casa.txn_ccy ccy, 'C' drcr, e.ac_entry_sr_no , e.trn_code trn_code
                 from
                 (
                 select a.cust_ac_no cust_ac_no,a.xref xref,a.trn_date trn_date,
                 a.num_field_name field_name,to_char(a.num_field_val) field_val,
                 b.template_name template_name,c.field_position field_position,'Num' type_field
                 from fcbov.sttm_template_num_rt_ee_cu a, fcbov.sttm_cust_account_custom b, fcbov.STTM_TEMPLATE_NUM_EE_CU c
                 where a.cust_ac_no=b.cust_ac_no
                 and b.template_name=c.template_name
                 and a.num_field_name=c.field_name
                 union all
                 select a.cust_ac_no cust_ac_no,a.xref xref,a.trn_date trn_date,
                 a.text_field_name field_name,a.text_field_val field_val,
                 b.template_name template_name,c.field_position field_position,'Text' type_field
                 from fcbov.STTM_TEMPLATE_TEXT_RT_EE_CU a, fcbov.sttm_cust_account_custom b, fcbov.STTM_TEMPLATE_text_EE_CU c
                 where a.cust_ac_no=b.cust_ac_no
                 and b.template_name=c.template_name
                 and a.text_field_name=c.field_name
                 union all
                 select a.cust_ac_no cust_ac_no,
                 a.xref xref,
                 a.trn_date trn_date,
                 a.date_field_name field_name,
                 to_char(a.date_field_val,'dd/mm/yyyy') field_val,
                 b.template_name template_name,
                 c.field_position field_position,
                 'Date' type_field
                 from fcbov.STTM_TEMPLATE_DATE_RT_EE_CU a, fcbov.sttm_cust_account_custom b,
                  fcbov.STTM_TEMPLATE_date_EE_CU c
                 where a.cust_ac_no=b.cust_ac_no
                 and b.template_name=c.template_name
                 and a.date_field_name=c.field_name
                 ) p1,
                 fcbov.detb_rtl_teller casa,fcbov.sttm_customer cust,
                 fcbov.sttm_cust_account custacc/*,fcbov.sttm_dates dates*/
                 ,stg_trn_daily_log e --bv_all_ac_entries e
       where e.trn_dt=pdate--to_date('24.12.2019','dd.mm.yyyy')--wproces.pr_bank_date
       and p1.xref=casa.xref
       and casa.record_stat='A'
       AND casa.auth_stat='A'
          and p1.cust_ac_no=custacc.cust_ac_no
          and cust.customer_no=custacc.cust_no
          --and p1.trn_date=pdate --to_date('24.12.2019','dd.mm.yyyy')--wproces.pr_bank_date---dates.today
          --and casa.branch_code=dates.branch_code
          and p1.xref=e.EXTERNAL_REF_NO
          --and p1.cust_ac_no=e.ac_no --comentat pentru CSIT-4538
UNION ALL
--CLEARING DATA
select p1.cust_ac_no,       --1
a.xref,
--e.drcr_ind drcr_ind,         --3
p1.trn_date,                 --4
a.instrument_amt txn_amount,  --5
a.txn_branch txn_branch,    --2
p1.field_val ,                  --8
p1.field_position,             --12
p1.field_name,                 --11
a.maker_id maker_id,           --7
cust.full_name,
type_field,
reference_no,
instrument_ccy,
DRCR_IND DRCR ,
ac_entry_sr_no,                --13
trn_code
FROM
(
  select a.cust_ac_no cust_ac_no,
  a.xref xref,
  a.trn_date trn_date,
  a.num_field_name field_name,
  to_char(a.num_field_val) field_val,
  b.template_name template_name,
  c.field_position field_position,
  'Num' type_field
  from FCBOV.sttm_template_num_rt_ee_cu a, FCBOV.sttm_cust_account_custom b, FCBOV.STTM_TEMPLATE_NUM_EE_CU c
  where a.cust_ac_no=b.cust_ac_no
  and b.template_name=c.template_name
  and a.num_field_name=c.field_name

  union all

  select a.cust_ac_no cust_ac_no,
  a.xref xref,
  a.trn_date trn_date,
  a.text_field_name field_name,
  a.text_field_val field_val,
  b.template_name template_name,
  c.field_position field_position,
  'Text' type_field
  from FCBOV.STTM_TEMPLATE_TEXT_RT_EE_CU a, FCBOV.sttm_cust_account_custom b, FCBOV.STTM_TEMPLATE_text_EE_CU c
  where a.cust_ac_no=b.cust_ac_no
  and b.template_name=c.template_name
  and a.text_field_name=c.field_name

  union all

  select a.cust_ac_no cust_ac_no,
  a.xref xref,
  a.trn_date trn_date,
  a.date_field_name field_name,
  to_char(a.date_field_val,'dd/mm/yyyy') field_val,
  b.template_name template_name,
  c.field_position field_position,
  'Date' type_field
  from FCBOV.STTM_TEMPLATE_DATE_RT_EE_CU a, FCBOV.sttm_cust_account_custom b
  , FCBOV.STTM_TEMPLATE_date_EE_CU c
  where a.cust_ac_no=b.cust_ac_no
  and b.template_name=c.template_name
  and a.date_field_name=c.field_name
) p1, FCBOV.cstb_clearing_master a,
FCBOV.sttm_cust_account c,
stg_trn_daily_log e,
fcbov.sttm_customer cust
where (1=1)
and e.trn_dt=pdate
--and p1.trn_date=pdate
and p1.xref=a.xref
and a.record_stat='O'
AND a.auth_stat='A'
and p1.cust_ac_no=c.cust_ac_no
and p1.xref=e.EXTERNAL_REF_NO
--and p1.cust_ac_no=e.ac_no ----comentat pentru CSIT-4538
and cust.customer_no=c.cust_no


UNION ALL

-- SITB data
select p2.cust_ac_no cust_ac_no,p2.xref,dlog.trn_dt trn_date,
decode(dlog.ac_ccy,'EUR',dlog.lcy_amount,dlog.fcy_amount) txn_amount,
substr(p2.xref,1,3) txn_branch,--p1.field_name,
p2.field_val,--p1.template_name,
p2.field_position,--p1.type_field,
field_name,
dlog.user_id maker_id,
cl.full_name  ,type_field
,dlog.trn_ref_no trnref,dlog.ac_ccy ccy, dlog.drcr_ind drcr, dlog.ac_entry_sr_no  , dlog.trn_code trn_code
from
                 (select a.cust_ac_no cust_ac_no,
                    a.contract_ref_no xref,
                    a.text_field_name field_name,
                    a.text_field_val field_val,
                    b.template_name template_name,
                    c.field_position field_position,
                    'Text' type_field
                 from (select * from (select t.*,row_number() over(partition by contract_ref_no,text_field_name order by event_seq_no desc) rn --cust_ac_no
                 from fcbov.SITB_TEMPLATE_TEXT_EE_CU t) where rn=1) a,
                 fcbov.sttm_cust_account_custom b ,
                 fcbov.STTM_TEMPLATE_text_EE_CU c
                      where a.cust_ac_no=b.cust_ac_no
                      and b.template_name=c.template_name
                      and a.text_field_name=c.field_name

                      union all

                      select a.cust_ac_no cust_ac_no,a.contract_ref_no xref,a.num_field_name field_name,
                      to_char(a.num_field_val) field_val,b.template_name template_name,c.field_position field_position,'Num' type_field
                      from fcbov.SITB_TEMPLATE_NUM_EE_CU a, fcbov.sttm_cust_account_custom b, fcbov.STTM_TEMPLATE_NUM_EE_CU c
                      where a.cust_ac_no=b.cust_ac_no
                      and b.template_name=c.template_name
                      and a.num_field_name=c.field_name
                      and a.event_seq_no=(select max(event_seq_no) from fcbov.SITB_TEMPLATE_NUM_EE_CU where a.contract_ref_no=contract_ref_no and a.num_field_name=num_field_name) -- a.cust_ac_no=cust_ac_no

                      union all

                      select a.cust_ac_no cust_ac_no,a.contract_ref_no xref,a.date_field_name field_name,
                      to_char(a.date_field_val,'dd/mm/yyyy') field_val,b.template_name template_name,c.field_position field_position,'Date' type_field
                      from fcbov.SITB_TEMPLATE_DATE_EE_CU a, fcbov.sttm_cust_account_custom b, fcbov.STTM_TEMPLATE_DATE_EE_CU c
                      where a.cust_ac_no=b.cust_ac_no
                      and b.template_name=c.template_name
                      and a.date_field_name=c.field_name
                      and a.event_seq_no=(select max(event_seq_no)
                      from fcbov.SITB_TEMPLATE_DATE_EE_CU where a.contract_ref_no=contract_ref_no and a.date_field_name=date_field_name) --a.cust_ac_no=cust_ac_no
 ) p2,
                      fcbov.sttm_customer cl,
                      fcbov.sttm_cust_account acc,
                      --bv_all_ac_entries
                      --bv_all_ac_entries
                      stg_trn_daily_log dlog
                      where dlog.trn_dt=pdate --to_date('24.12.2019','dd.mm.yyyy') --wproces.pr_bank_date
                      and p2.xref=dlog.trn_ref_no
                      --and p2.cust_ac_no=dlog.ac_no --comentat pentru CSIT-4538
                      and p2.cust_ac_no=acc.cust_ac_no
                      and cl.customer_no=acc.cust_no
                      --and trn.auth_stat='A'  -- for actb_daily_log



) p3 --- trn util Teo
--where cust_ac_no in (select account_number from  stg_utility_header) --comentat 20.06.2019
--and field_position<=4 --am comentat
);--- tranzactii utilitati
commit;
EXECUTE IMMEDIATE 'ALTER SESSION DISABLE PARALLEL DML';

message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'END:Insert into STG_STMT_UTILITY_DETAILS'
,puser
,'batch'
,'');

--populare coloane detalii
merge into stg_trn_daily_log t
using (
select distinct cust_ac_no,
xref,
trn_dt,
txn_amount,
txn_branch,
t1.field_val as det1,
t2.field_val as det2,
t3.field_val as det3,
t4.field_val as det4,
t5.field_val as det5,
maker_id,
drcr_ind,
--field_position,
trn_code,
--field_name,
t.ac_entry_sr_no
from stg_stmt_utility_details t
left join (select field_val,ac_entry_sr_no from stg_stmt_utility_details where field_position=1 )t1 on (t.ac_entry_sr_no=t1.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from stg_stmt_utility_details where field_position=2 )t2 on (t.ac_entry_sr_no=t2.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from stg_stmt_utility_details where field_position=3 )t3 on (t.ac_entry_sr_no=t3.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from stg_stmt_utility_details where field_position=4 )t4 on (t.ac_entry_sr_no=t4.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from stg_stmt_utility_details where field_position=5 )t5 on (t.ac_entry_sr_no=t5.ac_entry_sr_no)

order by cust_ac_no,t.ac_entry_sr_no
) baza
on(t.ac_no=baza.cust_ac_no
   and t.ac_entry_sr_no=baza.ac_entry_sr_no
   )
when matched then update
set util_details1=baza.det1,
util_details2=baza.det2,
util_details3=baza.det3,
util_details4=baza.det4,
util_details5=baza.det5,
utility_account_flag='Y';
commit;


message_log
(pidproces
,1 --info
,'get_daily_log_step1'
,pdate
,'End'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');


return 'OK';



exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'get_daily_log_step1'
  ,pdate
  ,wmesaj
  ,puser
  ,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
  ,'');

  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'get_daily_log_step1'
  ,pdate
  ,wmesaj
  ,puser
  ,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
  ,'');

  return wmesaj;

end get_daily_trn_step1;
-----------------------------



function get_daily_trn_step2(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2 is

wmesaj varchar2(4000);
exceptie exception;

--sqlstmt varchar2(4000);
wsystemparams bovsecurity.bv_system_parameters%rowtype;
wsttm_dates fcbov.sttm_dates%rowtype;
--wcnt number;

begin


EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML';
if pidproces is null then
 select bv_processes_sq.nextval into pidproces  from dual;
end if;

--verific parametrii de sistem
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

if wsystemparams.fcc_start_date is null then --verific daca data la care incepe sa ruleze pe flex este null
  wmesaj:='bv_system_parameters.FCC_START_DATE is null!';
  raise exceptie;
end if;

--iau data bancara pentru branch-ul specificat sau 301
begin
  select * into wsttm_dates from fcbov.sttm_dates a
   where (1=1)
   and 1= case when wsystemparams.system_type<>'TEST' and branch_code=wsystemparams.ho_branch_code then 1
            when wsystemparams.system_type='TEST' and branch_code=pbranch then 1
            else 0
            end;
  --iau data bancara care s-a schimbat, sa fie la toate procesele la fel
  pdate:=wsttm_dates.prev_working_day; --.today;
exception
  when no_data_found then
    wmesaj:='Banking date not found in fcbov.sttm_dates!';
    raise exceptie;
end;

--pdate:=pdate-1; --doar se afiseaza in bv_run_log, nu se foloseste in alta parte, si este data bancara-1
--(sa fie aceeasi data bancara la toate procesele la o rulare)

message_log
(pidproces
,1 --info
,'get_daily_log_step2'
,pdate
,'Start'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

execute immediate 'truncate table stg_corona_obpm_utils';

--commented for CPRD-12685 --23.05.2025
/*
message_log
(pidproces
,1 --info
,'get_daily_log_step2_1'
,pdate
,'Start'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');


-- CREQ 703 Corona Gozo file, 10.11.2022


insert into stg_corona_obpm_utils(
BENEFICIARY_ACCOUNT,
BENEFICIARY_NAME,
BENEFICIARY_IBAN,
BENEFICIARY_BANK_NAME,
PAYMENT_INSTRUCTION_DATE,
PAYERS_ACCOUNT_NUMBER,
PAYERS_IBAN,
PAYERS_NAME,
CONTRACT_ACTIVATION_DATE,
DETAILS_OF_PAYMENT_FIELD_1,
DETAILS_OF_PAYMENT_FIELD_2,
DETAILS_OF_PAYMENT_FIELD_3,
DETAILS_OF_PAYMENT_FIELD_4,
SOURCE_PMNT_REFERENCE_NUMBER,
AMOUNT_TRANSFERRED,
CURRENCY_OF_AMOUNT_TRANSFERRED,
AMOUNT_DEBIT_DEBTOR_ACCOUNT,
CCY_OF_PAYER_ACCOUNT_DEBITED,
EQUIVALENT_IN_EURO_OF_TRANSFER,
TXN_REF_NO,
BENEFICIARY_BANK_DETAILS,
ORIGINATING_BRANCH,
PAYMENT_NETWORK_CODE,
CHARGING_OPTION,
CUSTOMER_NUMBER,
CONTRACT_DATE,
STATUS_OF_PMNT_AUTH,
AMOUNT_TRANSFERRED_IN_FX_CCY,
STATUS_OF_TRANSACTION,
DEBIT_VALUE_DATE,
BENEFICIARY_BANK_NAME_AWI,
BENEFICIARY_BANK_ADDRESS_L1,
BENEFICIARY_BANK_ADDRESS_L2,
BENEFICIARY_BANK_COUNTRY,
VERSION_NUMBER,
USER_REFERENCE_NUMBER,
SOURCE,
BANK_DATE,
DATE_CREATED)
select
BENEFICIARY_ACCOUNT,
BENEFICIARY_NAME,
BENEFICIARY_IBAN,
BENEFICIARY_BANK_NAME,
PAYMENT_INSTRUCTION_DATE,
PAYERS_ACCOUNT_NUMBER,
PAYERS_IBAN,
PAYERS_NAME,
CONTRACT_ACTIVATION_DATE,
DETAILS_OF_PAYMENT_FIELD_1,
DETAILS_OF_PAYMENT_FIELD_2,
DETAILS_OF_PAYMENT_FIELD_3,
DETAILS_OF_PAYMENT_FIELD_4,
SOURCE_PMNT_REFERENCE_NUMBER,
AMOUNT_TRANSFERRED,
CURRENCY_OF_AMOUNT_TRANSFERRED,
AMOUNT_DEBIT_DEBTOR_ACCOUNT,
CCY_OF_PAYER_ACCOUNT_DEBITED,
EQUIVALENT_IN_EURO_OF_TRANSFER,
to_char(TXN_REF_NO),
BENEFICIARY_BANK_DETAILS,
ORIGINATING_BRANCH,
PAYMENT_NETWORK_CODE,
CHARGING_OPTION,
CUSTOMER_NUMBER,
CONTRACT_DATE,
STATUS_OF_PMNT_AUTH,
AMOUNT_TRANSFERRED_IN_FX_CCY,
STATUS_OF_TRANSACTION,
DEBIT_VALUE_DATE,
BENEFICIARY_BANK_NAME_AWI,
BENEFICIARY_BANK_ADDRESS_L1,
BENEFICIARY_BANK_ADDRESS_L2,
BENEFICIARY_BANK_COUNTRY,
VERSION_NUMBER,
USER_REFERENCE_NUMBER,
SOURCE,
BANK_DATE,
DATE_CREATED
from
(select c.cr_ac_no as beneficiary_account,
       c.cr_name as beneficiary_name,
       c.cr_iban as beneficiary_iban,
       --e.cr_ctry as beneficiary_country,
       'N/A' as beneficiary_bank_name,
       a.instruction_date as payment_instruction_date,
       c.dr_ac_no as payers_account_number,
       c.dr_ac_iban as payers_iban,
       e.dr_name as payers_name,
       a.activation_date as contract_activation_date,
       e.payment_details_1 as details_of_payment_field_1,
       e.payment_details_2 as details_of_payment_field_2,
       e.payment_details_3 as details_of_payment_field_3,
       e.payment_details_4 as details_of_payment_field_4,
       a.source_ref_no as source_pmnt_reference_number,
       a.transfer_amt as amount_transferred,
       a.transfer_ccy as currency_of_amount_transferred,
       c.transfer_amt as amount_debit_debtor_account,
       c.transfer_ccy as ccy_of_payer_account_debited,
       c.lcy_equivalent as equivalent_in_euro_of_transfer,
       a.txn_ref_no as txn_ref_no,
       c.dr_bank_code as beneficiary_bank_details,
       c.txn_branch as originating_branch,
       a.network_code as payment_network_code,
       e.charge_bearer as charging_option,
       c.customer_no as customer_number,
       a.book_date as contract_date,
       --b.network_description as network_description,
       a.auth_status as status_of_pmnt_auth,
       'N/A' as amount_transferred_in_fx_ccy,
       d.txn_status as status_of_transaction,
       d.txn_value_date as debit_value_date,
       'N/A' as beneficiary_bank_name_awi,
       'N/A' as beneficiary_bank_address_l1,
       'N/A' as beneficiary_bank_address_l2,
       'N/A' as beneficiary_bank_country,
       1 as version_number,
       c.user_ref_no as user_reference_number,
       'S1' as Source,
       pdate as bank_date,
       sysdate as date_created
  from phbov.pmtb_in_txn@phub        a,
       phbov.pmtm_network@phub       b,
       phbov.patb_in_txn@phub       c,
       phbov.patb_in_txn_driver@phub d,
       phbov.patb_in_txn_detail@phub e
where (1=1)
   and to_char(a.txn_ref_no) in (select trn.trn_ref_no from  stg_trn_daily_log trn )
   and a.txn_ref_no = c.txn_ref_no
   and a.txn_ref_no = d.txn_ref_no
   and a.txn_ref_no = e.txn_ref_no
   and a.network_code = b.network_code
 );

commit;



--SWIFT
message_log
(pidproces
,1 --info
,'get_daily_log_step2_2'
,pdate
,'SWIFT'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');
insert into stg_corona_obpm_utils(
BENEFICIARY_ACCOUNT,
BENEFICIARY_NAME,
BENEFICIARY_IBAN,
BENEFICIARY_BANK_NAME,
PAYMENT_INSTRUCTION_DATE,
PAYERS_ACCOUNT_NUMBER,
PAYERS_IBAN,
PAYERS_NAME,
CONTRACT_ACTIVATION_DATE,
DETAILS_OF_PAYMENT_FIELD_1,
DETAILS_OF_PAYMENT_FIELD_2,
DETAILS_OF_PAYMENT_FIELD_3,
DETAILS_OF_PAYMENT_FIELD_4,
SOURCE_PMNT_REFERENCE_NUMBER,
AMOUNT_TRANSFERRED,
CURRENCY_OF_AMOUNT_TRANSFERRED,
AMOUNT_DEBIT_DEBTOR_ACCOUNT,
CCY_OF_PAYER_ACCOUNT_DEBITED,
EQUIVALENT_IN_EURO_OF_TRANSFER,
TXN_REF_NO,
BENEFICIARY_BANK_DETAILS,
ORIGINATING_BRANCH,
PAYMENT_NETWORK_CODE,
CHARGING_OPTION,
CUSTOMER_NUMBER,
CONTRACT_DATE,
STATUS_OF_PMNT_AUTH,
AMOUNT_TRANSFERRED_IN_FX_CCY,
STATUS_OF_TRANSACTION,
DEBIT_VALUE_DATE,
BENEFICIARY_BANK_NAME_AWI,
BENEFICIARY_BANK_ADDRESS_L1,
BENEFICIARY_BANK_ADDRESS_L2,
BENEFICIARY_BANK_COUNTRY,
VERSION_NUMBER,
USER_REFERENCE_NUMBER,
SOURCE,
BANK_DATE,
DATE_CREATED)
select
BENEFICIARY_ACCOUNT,
BENEFICIARY_NAME,
BENEFICIARY_IBAN,
BENEFICIARY_BANK_NAME,
PAYMENT_INSTRUCTION_DATE,
PAYERS_ACCOUNT_NUMBER,
PAYERS_IBAN,
PAYERS_NAME,
CONTRACT_ACTIVATION_DATE,
DETAILS_OF_PAYMENT_FIELD_1,
DETAILS_OF_PAYMENT_FIELD_2,
DETAILS_OF_PAYMENT_FIELD_3,
DETAILS_OF_PAYMENT_FIELD_4,
SOURCE_PMNT_REFERENCE_NUMBER,
AMOUNT_TRANSFERRED,
CURRENCY_OF_AMOUNT_TRANSFERRED,
AMOUNT_DEBIT_DEBTOR_ACCOUNT,
CCY_OF_PAYER_ACCOUNT_DEBITED,
EQUIVALENT_IN_EURO_OF_TRANSFER,
to_char(TXN_REF_NO),
BENEFICIARY_BANK_DETAILS,
ORIGINATING_BRANCH,
PAYMENT_NETWORK_CODE,
CHARGING_OPTION,
CUSTOMER_NUMBER,
CONTRACT_DATE,
STATUS_OF_PMNT_AUTH,
AMOUNT_TRANSFERRED_IN_FX_CCY,
STATUS_OF_TRANSACTION,
DEBIT_VALUE_DATE,
BENEFICIARY_BANK_NAME_AWI,
BENEFICIARY_BANK_ADDRESS_L1,
BENEFICIARY_BANK_ADDRESS_L2,
BENEFICIARY_BANK_COUNTRY,
VERSION_NUMBER,
USER_REFERENCE_NUMBER,
SOURCE,
BANK_DATE,
DATE_CREATED
from
(
select c.cr_ac_no as beneficiary_account,
       c.beneficiary2 as beneficiary_name,
       c.beneficiary1 as beneficiary_iban,
       --c.beneficiary_country as beneficiary_country,
       c.beneficiary2 as beneficiary_bank_name,
       a.instruction_date as payment_instruction_date,
       c.ordering_customer2 as payers_account_number,
       c.ordering_customer1 as payers_iban,
       c.ordering_customer2 as payers_name,
       a.activation_date as contract_activation_date,
       c.payment_details1 as details_of_payment_field_1,
       c.payment_details2 as details_of_payment_field_2,
       c.payment_details3 as details_of_payment_field_3,
       c.payment_details4 as details_of_payment_field_4,
       a.source_ref_no as source_pmnt_reference_number,
       a.transfer_amt as amount_transferred,
       a.transfer_ccy as currency_of_amount_transferred,
       c.dr_amount as amount_debit_debtor_account,
       c.dr_ac_ccy as ccy_of_payer_account_debited,
       c.lcy_equivalent as equivalent_in_euro_of_transfer,
       a.txn_ref_no as txn_ref_no,
       c.acc_with_inst1 as beneficiary_bank_details,
       c.branch_code as originating_branch,
       a.network_code as payment_network_code,
       c.charge_whom as charging_option,
       c.customer_no as customer_number,
       a.book_date as contract_date,
       --b.network_description as network_description,
       a.auth_status as status_of_pmnt_auth,
       'N/A' as amount_transferred_in_fx_ccy,
       d.txn_status as status_of_transaction,
       d.txn_value_date as debit_value_date,
       c.acc_with_inst2_code as beneficiary_bank_name_awi,
       c.acc_with_inst3 as beneficiary_bank_address_l1,
       c.acc_with_inst4 as beneficiary_bank_address_l2,
       c.acc_with_inst5 as beneficiary_bank_country,
       1 as version_number,
       'N/A' as user_reference_number,
       'S2' as Source,
       pdate as bank_date,
       sysdate as date_created
  from phbov.pmtb_in_txn@phub a,
  phbov.pmtm_network@phub b,
  phbov.pxtb_in_txn@phub c,
  phbov.pxtb_in_txn_driver@phub d
where (1=1)
   and to_char(a.txn_ref_no) in (select trn.trn_ref_no from  stg_trn_daily_log trn )
   and a.txn_ref_no = c.txn_ref_no
   and a.txn_ref_no = d.txn_ref_no
   and a.network_code = b.network_code
);
---and a.txn_ref_no='2227006337211000'
commit;




--TGT2 MX
message_log
(pidproces
,1 --info
,'get_daily_log_step2_3'
,pdate
,'TGT2 MX'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

insert into stg_corona_obpm_utils(
BENEFICIARY_ACCOUNT,
BENEFICIARY_NAME,
BENEFICIARY_IBAN,
BENEFICIARY_BANK_NAME,
PAYMENT_INSTRUCTION_DATE,
PAYERS_ACCOUNT_NUMBER,
PAYERS_IBAN,
PAYERS_NAME,
CONTRACT_ACTIVATION_DATE,
DETAILS_OF_PAYMENT_FIELD_1,
DETAILS_OF_PAYMENT_FIELD_2,
DETAILS_OF_PAYMENT_FIELD_3,
DETAILS_OF_PAYMENT_FIELD_4,
SOURCE_PMNT_REFERENCE_NUMBER,
AMOUNT_TRANSFERRED,
CURRENCY_OF_AMOUNT_TRANSFERRED,
AMOUNT_DEBIT_DEBTOR_ACCOUNT,
CCY_OF_PAYER_ACCOUNT_DEBITED,
EQUIVALENT_IN_EURO_OF_TRANSFER,
TXN_REF_NO,
BENEFICIARY_BANK_DETAILS,
ORIGINATING_BRANCH,
PAYMENT_NETWORK_CODE,
CHARGING_OPTION,
CUSTOMER_NUMBER,
CONTRACT_DATE,
STATUS_OF_PMNT_AUTH,
AMOUNT_TRANSFERRED_IN_FX_CCY,
STATUS_OF_TRANSACTION,
DEBIT_VALUE_DATE,
BENEFICIARY_BANK_NAME_AWI,
BENEFICIARY_BANK_ADDRESS_L1,
BENEFICIARY_BANK_ADDRESS_L2,
BENEFICIARY_BANK_COUNTRY,
VERSION_NUMBER,
USER_REFERENCE_NUMBER,
SOURCE,
BANK_DATE,
DATE_CREATED)
select
BENEFICIARY_ACCOUNT,
BENEFICIARY_NAME,
BENEFICIARY_IBAN,
BENEFICIARY_BANK_NAME,
PAYMENT_INSTRUCTION_DATE,
PAYERS_ACCOUNT_NUMBER,
PAYERS_IBAN,
PAYERS_NAME,
CONTRACT_ACTIVATION_DATE,
DETAILS_OF_PAYMENT_FIELD_1,
DETAILS_OF_PAYMENT_FIELD_2,
DETAILS_OF_PAYMENT_FIELD_3,
DETAILS_OF_PAYMENT_FIELD_4,
SOURCE_PMNT_REFERENCE_NUMBER,
AMOUNT_TRANSFERRED,
CURRENCY_OF_AMOUNT_TRANSFERRED,
AMOUNT_DEBIT_DEBTOR_ACCOUNT,
CCY_OF_PAYER_ACCOUNT_DEBITED,
EQUIVALENT_IN_EURO_OF_TRANSFER,
to_char(TXN_REF_NO),
BENEFICIARY_BANK_DETAILS,
ORIGINATING_BRANCH,
PAYMENT_NETWORK_CODE,
CHARGING_OPTION,
CUSTOMER_NUMBER,
CONTRACT_DATE,
STATUS_OF_PMNT_AUTH,
AMOUNT_TRANSFERRED_IN_FX_CCY,
STATUS_OF_TRANSACTION,
DEBIT_VALUE_DATE,
BENEFICIARY_BANK_NAME_AWI,
BENEFICIARY_BANK_ADDRESS_L1,
BENEFICIARY_BANK_ADDRESS_L2,
BENEFICIARY_BANK_COUNTRY,
VERSION_NUMBER,
USER_REFERENCE_NUMBER,
SOURCE,
BANK_DATE,
DATE_CREATED
from(
select d.cdtracct_othr_id as beneficiary_account,
       d.cdtr_nm as beneficiary_name,
       d.cdtracct_iban as beneficiary_iban,
      -- d.cdtr_ctryofres as beneficiary_country,
       'N/A' as beneficiary_bank_name,
       g.requested_exec_date as payment_instruction_date,
       g.dr_ac_no as payers_account_number,
       d.dbtracct_iban as payers_iban,
       d.dbtr_nm as payers_name,
       g.activation_date as contract_activation_date,
       f.unstrd_info as details_of_payment_field_1,
       f.unstrd_info as details_of_payment_field_2,
       f.unstrd_info as details_of_payment_field_3,
       f.unstrd_info as details_of_payment_field_4,
       null as source_pmnt_reference_number,
       g.txn_amount as amount_transferred,
       g.txn_ccy as currency_of_amount_transferred,
       g.txn_amount as amount_debit_debtor_account,
       g.txn_ccy as ccy_of_payer_account_debited,
       0 as equivalent_in_euro_of_transfer,
       g.txn_ref_no as txn_ref_no,
       d.cdta_finid_bicfi as beneficiary_bank_details,
       g.txn_branch as originating_branch,
       g.network_code as payment_network_code,
       g.charge_bearer as charging_option,
       g.customer_no as customer_number,
       g.txn_booking_date as contract_date,
       --b.network_description as network_description,
       g.auth_status as status_of_pmnt_auth,
       'N/A' as amount_transferred_in_fx_ccy,
       g.txn_status as status_of_transaction,
       g.dr_value_date as debit_value_date,
       'N/A' as beneficiary_bank_name_awi,
       'N/A' as beneficiary_bank_address_l1,
       'N/A' as beneficiary_bank_address_l2,
       'N/A' as beneficiary_bank_country,
       1 as version_number,
       'N/A' as user_reference_number,
       'S3' as Source,
       pdate as bank_date,
       sysdate as date_created
  from --phbov.pmtm_network_code_maint@phub b,
       phbov.pstb_in_cct_msg@phub         d,
       phbov.pstb_in_cct_unstrd_rem@phub  f,
       phbov.pstb_in_iso_txn@phub         g
where (1=1)
   and to_char(g.txn_ref_no) in (select trn.trn_ref_no from  stg_trn_daily_log trn )
   and g.txn_ref_no = d.txn_ref_no
   and g.txn_ref_no = g.txn_ref_no
   and g.txn_ref_no = f.txn_ref_no(+)
   --and g.network_code = b.network_code
);
commit;


--SEPA IN SDD


message_log
(pidproces
,1 --info
,'get_daily_log_step2_4'
,pdate
,'SEPA IN SDD'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

insert into stg_corona_obpm_utils(
BENEFICIARY_ACCOUNT,
BENEFICIARY_NAME,
BENEFICIARY_IBAN,
BENEFICIARY_BANK_NAME,
PAYMENT_INSTRUCTION_DATE,
PAYERS_ACCOUNT_NUMBER,
PAYERS_IBAN,
PAYERS_NAME,
CONTRACT_ACTIVATION_DATE,
DETAILS_OF_PAYMENT_FIELD_1,
DETAILS_OF_PAYMENT_FIELD_2,
DETAILS_OF_PAYMENT_FIELD_3,
DETAILS_OF_PAYMENT_FIELD_4,
SOURCE_PMNT_REFERENCE_NUMBER,
AMOUNT_TRANSFERRED,
CURRENCY_OF_AMOUNT_TRANSFERRED,
AMOUNT_DEBIT_DEBTOR_ACCOUNT,
CCY_OF_PAYER_ACCOUNT_DEBITED,
EQUIVALENT_IN_EURO_OF_TRANSFER,
TXN_REF_NO,
BENEFICIARY_BANK_DETAILS,
ORIGINATING_BRANCH,
PAYMENT_NETWORK_CODE,
CHARGING_OPTION,
CUSTOMER_NUMBER,
CONTRACT_DATE,
STATUS_OF_PMNT_AUTH,
AMOUNT_TRANSFERRED_IN_FX_CCY,
STATUS_OF_TRANSACTION,
DEBIT_VALUE_DATE,
BENEFICIARY_BANK_NAME_AWI,
BENEFICIARY_BANK_ADDRESS_L1,
BENEFICIARY_BANK_ADDRESS_L2,
BENEFICIARY_BANK_COUNTRY,
VERSION_NUMBER,
USER_REFERENCE_NUMBER,
SOURCE,
BANK_DATE,
DATE_CREATED)
select
BENEFICIARY_ACCOUNT,
BENEFICIARY_NAME,
BENEFICIARY_IBAN,
BENEFICIARY_BANK_NAME,
PAYMENT_INSTRUCTION_DATE,
PAYERS_ACCOUNT_NUMBER,
PAYERS_IBAN,
PAYERS_NAME,
CONTRACT_ACTIVATION_DATE,
DETAILS_OF_PAYMENT_FIELD_1,
DETAILS_OF_PAYMENT_FIELD_2,
DETAILS_OF_PAYMENT_FIELD_3,
DETAILS_OF_PAYMENT_FIELD_4,
SOURCE_PMNT_REFERENCE_NUMBER,
AMOUNT_TRANSFERRED,
CURRENCY_OF_AMOUNT_TRANSFERRED,
AMOUNT_DEBIT_DEBTOR_ACCOUNT,
CCY_OF_PAYER_ACCOUNT_DEBITED,
EQUIVALENT_IN_EURO_OF_TRANSFER,
to_char(TXN_REF_NO),
BENEFICIARY_BANK_DETAILS,
ORIGINATING_BRANCH,
PAYMENT_NETWORK_CODE,
CHARGING_OPTION,
CUSTOMER_NUMBER,
CONTRACT_DATE,
STATUS_OF_PMNT_AUTH,
AMOUNT_TRANSFERRED_IN_FX_CCY,
STATUS_OF_TRANSACTION,
DEBIT_VALUE_DATE,
BENEFICIARY_BANK_NAME_AWI,
BENEFICIARY_BANK_ADDRESS_L1,
BENEFICIARY_BANK_ADDRESS_L2,
BENEFICIARY_BANK_COUNTRY,
VERSION_NUMBER,
USER_REFERENCE_NUMBER,
SOURCE,
BANK_DATE,
DATE_CREATED
from
(select c.cr_ac_no as beneficiary_account,
       c.cr_name as beneficiary_name,
       c.cr_iban as beneficiary_iban,
      -- f.cdtr_pstladr_ctry as beneficiary_country,
       c.cr_bank_code as beneficiary_bank_name,
       c.instr_date as payment_instruction_date,
       'N/A' as payers_account_number,
       c.dr_iban as payers_iban,
       c.dr_name as payers_name,
       c.instr_date as contract_activation_date,
       g.rmt_inf_1 as details_of_payment_field_1,
       g.rmt_inf_2 as details_of_payment_field_2,
       g.rmt_inf_3 as details_of_payment_field_3,
       g.rmt_inf_4 as details_of_payment_field_4,
       'N/A' as source_pmnt_reference_number,
       c.trf_amt as amount_transferred,
       c.trf_ccy as currency_of_amount_transferred,
       c.trf_amt as amount_debit_debtor_account,
       c.trf_ccy as ccy_of_payer_account_debited,
       c.lcy_equivalent as equivalent_in_euro_of_transfer,
       d.txn_ref_no as txn_ref_no,
       'N/A' as beneficiary_bank_details,
       c.txn_branch as originating_branch,
       'SEPASDDC' as payment_network_code,
       c.chrg_br as charging_option,
       c.customer_no as customer_number,
       c.book_date as contract_date,
       --b.network_description as network_description,
       'A' as status_of_pmnt_auth,
       'N/A' as amount_transferred_in_fx_ccy,
       c.txn_status as status_of_transaction,
       c.instr_date as debit_value_date,
       'N/A' as beneficiary_bank_name_awi,
       'N/A' as beneficiary_bank_address_l1,
       'N/A' as beneficiary_bank_address_l2,
       'N/A' as beneficiary_bank_country,
       1 as version_number,
       'N/A' as user_reference_number,
       'S4' as Source,
       pdate as bank_date,
       sysdate as date_created
  from phbov.pmtm_network@phub       b,
       phbov.pctb_dd_in@phub         c,
       phbov.pctb_in_txn@phub        d,
       phbov.pctb_in_txn_driver@phub e,
      -- phbov.PCTB_DD_IN_ADD_DET@phub f,
       phbov.PCTB_DD_IN_RMT_INF@phub g
where (1=1)
   and to_char(c.txn_ref_no) in (select trn.trn_ref_no from  stg_trn_daily_log trn )
   and c.txn_ref_no = d.txn_ref_no
   and c.txn_ref_no = e.txn_ref_no
   ---and c.txn_ref_no = f.txn_ref_no
   and c.txn_ref_no = g.txn_ref_no
   and c.network_code = b.network_code
);
*/

--added for CPRD-12685 --02.06.2025
    message_log
    (pidproces
    ,1  --error
    ,'get_daily_log_step2'
    ,pdate
    ,'START:Insert into STG_CORONA_OBPM_UTILS'
    ,puser
    ,'batch'
    ,''--pcont
    );

begin

insert /*+ APPEND NOLOGGING */ into stg_corona_obpm_utils(
  beneficiary_account,
  beneficiary_name,
  beneficiary_iban,
  beneficiary_bank_name,
  payment_instruction_date,
  payers_account_number,
  payers_iban,
  payers_name,
  contract_activation_date,
  details_of_payment_field_1,
  details_of_payment_field_2,
  details_of_payment_field_3,
  details_of_payment_field_4,
  source_pmnt_reference_number,
  amount_transferred,
  currency_of_amount_transferred,
  amount_debit_debtor_account,
  ccy_of_payer_account_debited,
  equivalent_in_euro_of_transfer,
  txn_ref_no,
  beneficiary_bank_details,
  originating_branch,
  payment_network_code,
  charging_option,
  customer_number,
  contract_date,
  status_of_pmnt_auth,
  amount_transferred_in_fx_ccy,
  status_of_transaction,
  debit_value_date,
  beneficiary_bank_name_awi,
  beneficiary_bank_address_l1,
  beneficiary_bank_address_l2,
  beneficiary_bank_country,
  version_number,
  user_reference_number,
  source,
  bank_date,
  date_created)
select /*+ parallel */  a.beneficiary_account,
  a.beneficiary_name,
  a.beneficiary_iban,
  a.beneficiary_bank_name,
  a.payment_instruction_date,
  a.payers_account_number,
  a.payers_iban,
  a.payers_name,
  a.contract_activation_date,
  a.details_of_payment_field_1,
  a.details_of_payment_field_2,
  a.details_of_payment_field_3,
  a.details_of_payment_field_4,
  a.source_pmnt_reference_number,
  a.amount_transferred,
  a.currency_of_amount_transferred,
  a.amount_debit_debtor_account,
  a.ccy_of_payer_account_debited,
  a.equivalent_in_euro_of_transfer,
  a.txn_ref_no,
  a.beneficiary_bank_details,
  a.originating_branch,
  a.payment_network_code,
  a.charging_option,
  a.customer_number,
  a.contract_date,
  a.status_of_pmnt_auth,
  a.amount_transferred_in_fx_ccy,
  a.status_of_transaction,
  a.debit_value_date,
  a.beneficiary_bank_name_awi,
  a.beneficiary_bank_address_l1,
  a.beneficiary_bank_address_l2,
  a.beneficiary_bank_country,
  a.version_number,
  a.user_reference_number,
  a.source,
  pdate,
  sysdate --date_created
from bovasig_phub.corona_obpm_utils_view@phub a
inner join stg_trn_daily_log b on a.txn_ref_no = b.trn_ref_no;

commit;

exception
when others then
rollback;
wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

    message_log
    (pidproces
    ,2  --error
    ,'get_daily_log_step2'
    ,pdate
    ,wmesaj
    ,puser
    ,'batch'
    ,''--pcont
    );

 end;

    message_log
    (pidproces
    ,1  --error
    ,'get_daily_log_step2'
    ,pdate
    ,'End:Insert STG_CORONA_OBPM_UTILS'
    ,puser
    ,'batch'
    ,''--pcont
    );


EXECUTE IMMEDIATE 'ALTER SESSION DISABLE PARALLEL DML';

message_log
(pidproces
,1 --info
,'get_daily_log_step2'
,pdate
,'MERGE'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

merge into stg_trn_daily_log a
using (select * from(
       select a.*, row_number() over  (partition by txn_ref_no, beneficiary_account order by source) as rn
       from stg_corona_obpm_utils a)
       where rn=1) baza
on (a.trn_ref_no=baza.txn_ref_no and a.ac_no=baza.beneficiary_account)
when matched then update
  set a.util_details1=baza.details_of_payment_field_1,
      a.util_details2=baza.details_of_payment_field_2,
      a.util_details3=baza.details_of_payment_field_3,
      a.util_details4=baza.details_of_payment_field_4
 where (1=1)
 and util_details1 is null
 and util_details2 is null
 and util_details3 is null
 and util_details4 is null;

commit;




-- END CREQ 703
message_log
(pidproces
,1 --info
,'get_daily_log_step2'
,pdate
,'End'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');


return 'OK';


exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'get_daily_log_step2'
  ,pdate
  ,wmesaj
  ,puser
  ,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
  ,'');

  /*begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  --nu am facut insertul in bv_procese
  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces and a.pr_bank_date=pdate;
  commit;
*/
  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'get_daily_log_step2'
  ,pdate
  ,wmesaj
  ,puser
  ,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
  ,'');

 /* begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces and a.pr_bank_date=pdate;
  commit;
*/
  return wmesaj;

end get_daily_trn_step2;
-----------------------------

function get_daily_trn_step3(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2 is

wmesaj varchar2(4000);
exceptie exception;

sqlstmt varchar2(4000);
wsystemparams bovsecurity.bv_system_parameters%rowtype;
wsttm_dates fcbov.sttm_dates%rowtype;
--wcnt number;

begin


EXECUTE IMMEDIATE 'ALTER SESSION DISABLE PARALLEL DML';
if pidproces is null then
 select bv_processes_sq.nextval into pidproces  from dual;
end if;

--verific parametrii de sistem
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

if wsystemparams.fcc_start_date is null then --verific daca data la care incepe sa ruleze pe flex este null
  wmesaj:='bv_system_parameters.FCC_START_DATE is null!';
  raise exceptie;
end if;

--iau data bancara pentru branch-ul specificat sau 301
begin
  select * into wsttm_dates from fcbov.sttm_dates a
   where (1=1)
   and 1= case when wsystemparams.system_type<>'TEST' and branch_code=wsystemparams.ho_branch_code then 1
            when wsystemparams.system_type='TEST' and branch_code=pbranch then 1
            else 0
            end;
  --iau data bancara care s-a schimbat, sa fie la toate procesele la fel
  pdate:=wsttm_dates.prev_working_day; --.today;
exception
  when no_data_found then
    wmesaj:='Banking date not found in fcbov.sttm_dates!';
    raise exceptie;
end;

--pdate:=pdate-1; --doar se afiseaza in bv_run_log, nu se foloseste in alta parte, si este data bancara-1
--(sa fie aceeasi data bancara la toate procesele la o rulare)

message_log
(pidproces
,1 --info
,'get_daily_log_step3'
,pdate
,'Start'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');



---------------------
--update stg_trn_daily_log final_details cu details
update stg_trn_daily_log
set
final_details1=details1,
final_details2=details2,
final_details3=details3,
final_details4=details4,
final_details5=details5,
final_details6=details6,
final_details7=details7,
final_details8=details8;
commit;

--FT = FTDTRONL - funds transafer
--SI = STANDING INSTRUCTION
--populare pe details1 si 2 cu ac_no sau ac_desig daca este aat,n01 sau f01, sa se populeze pentru toate cazurile, chiar daca nu e utility
-- modificari si pe OBPM

update stg_trn_daily_log t
set final_details1= trim(substr(account_designation,1,35)) --pentru CSIT-3621 si 3622
,final_details2 = case when drcr_ind='D' and nvl(exch_rate,1)<>1 and trn_code<>'N02'
    then 'Exchange Rate: '||
      case when substr(to_char(exch_rate),1,1)='.' then '0'||to_char(exch_rate) else to_char(exch_rate) end
      ||' '||ofs_ccy||' '||trim(to_char(ofs_amount,'99,999,999,999,999,990.99')) --pentru CSIT-3621
    else final_details2
    end
where (1=1)
and 1= case when product_code in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE in ('SI','FT') AND RECORD_STAT='O' AND AUTH_STAT ='A'/*pentru SIDTRONL si FTDTRONL*/) then 1
    when product_code='FTRQ' then 1 --pentru AAT ecranul 1006
    when product_code ='24TA' then 1 --pentru CUAT-2296, trn_code=24T
    when product_code ='24PB' then 1 --pentru CUAT-2296, trn_code=24B
    when product_code ='24TP' then 1 --pentru CUAT-2296, trn_code=24A
    when module ='PM' then 1
    else 0
    end
and trn_code in (select tmpldet_trn_code from bv_template_details --iau trn_code din template-ul populare details1 cu ac_no sau ac_design
    where tmpldet_status=1 and tmpldet_template_id in (8,9, 26, 27))--='AAT','N01' --pentru CSIT-4543 --adaugat 9 pentru CUAT-333 (sa imi completeze pe det1/2 pt F09) si FCRC- 1354
--and not exists (select account_number from bv_stmt_utility_except s where status='1' and t.ac_no=s.account_number) --nu este in lista de conturi pentur CSIT-2942
;--am comentat pentru CSIT-4538
commit;

--update pentru CSIT-3845 trn_code=TLQ
update stg_trn_daily_log t
set final_details1= case when account_designation is not null then 'From Term Account '||trim(substr(account_designation,1,35)) else final_details1 end
where trn_code='TLQ'
and drcr_ind='C';
commit;

--update final_details1 pentru CSIT-3844 trn_code=ITS
update stg_trn_daily_log t
set t.final_details1='From Account '||trim(substr(t.account_designation,1,35))
where t.trn_code='ITS'
and t.drcr_ind='C'
and t.account_designation is not null;
commit;

/*
merge into stg_trn_daily_log t
using (
    select a.ac_entry_sr_no, b.cust_no, a.related_account
    from stg_trn_daily_log a inner join bv_casa_account_set b -- left join fcbov.ICTM_ACC  b --poate
    on (a.ac_no=b.cust_ac_no and a.branch_code=b.branch_code)
    where nvl(b.accset_final_stmt_flag,'N')='Y' --categoric gresit!
    and nvl(b.current_status_flag,'N')='Y' --categoric gresit!
    and b.td_maturity_date is null --b.maturity_date is null
    and a.trn_code='ITS'
)baza
on (t.ac_entry_sr_no=baza.ac_entry_sr_no)
when matched then update
set t.final_details1='From Account '||trim(substr(t.account_designation,1,35))
where t.trn_code='ITS'
and t.drcr_ind='C'
and t.account_designation is not null;
commit;
*/

--populare restul detaliile pentru AAT, N01 si drcr_ind='D'
merge into stg_trn_daily_log t
using(
  select * from stg_trn_daily_log
  where drcr_ind='C'
  and trn_code in ('AAT','N01','24A','24B','24T') --adaugat 24A,24B,24T pt cuat-2296
)baza
ON (baza.trn_ref_no=t.trn_ref_no
  and t.module=baza.module
  and t.trn_code=baza.trn_code
  and t.trn_dt=baza.trn_dt
  and t.product_code=baza.product_code
  and t.event_code=baza.event_code
  --and t.fcy_amount=baza.fcy_amount
  and t.event_sr_no=baza.event_sr_no
  )
when matched then update
set
t.final_details3=case
  when nvl(t.utility_account_flag,'N')='N' and nvl(baza.utility_account_flag,'N')='Y' then baza.util_details1
  when nvl(t.utility_account_flag,'N')='Y' and nvl(baza.utility_account_flag,'N')='N' then t.util_details1
  else final_details3
  end
,t.final_details4=case
  when nvl(t.utility_account_flag,'N')='N' and nvl(baza.utility_account_flag,'N')='Y' then baza.util_details2
  when nvl(t.utility_account_flag,'N')='Y' and nvl(baza.utility_account_flag,'N')='N' then t.util_details2
  else final_details4
  end
,t.final_details5=case
  when nvl(t.utility_account_flag,'N')='N' and nvl(baza.utility_account_flag,'N')='Y' then baza.util_details3
  when nvl(t.utility_account_flag,'N')='Y' and nvl(baza.utility_account_flag,'N')='N' then t.util_details3
  else final_details5
  end
,t.final_details6=case
  when nvl(t.utility_account_flag,'N')='N' and nvl(baza.utility_account_flag,'N')='Y' then baza.util_details4
  when nvl(t.utility_account_flag,'N')='Y' and nvl(baza.utility_account_flag,'N')='N' then t.util_details4
  else final_details6
  end
,t.final_details7=case
  when nvl(t.utility_account_flag,'N')='N' and nvl(baza.utility_account_flag,'N')='Y' then baza.util_details5
  when nvl(t.utility_account_flag,'N')='Y' and nvl(baza.utility_account_flag,'N')='N' then t.util_details5
  else final_details7
  end

where t.trn_code in ('AAT','N01','24A','24B','24T') --adaugat 24A,24B,24T pt cuat-2296
and drcr_ind='D'
and 1= case when product_code in (select product_code from fcbov.CSTM_PRODUCT WHERE MODULE = 'SI' AND RECORD_STAT='O' AND AUTH_STAT ='A'/*pentru SIDTRONL*/) then 1
    when product_code='FTRQ' then 1 --pentru AAT ecranul 1006
    when product_code ='24TA' then 1 --pentru CUAT-2296, trn_code=24T
    when product_code ='24PB' then 1 --pentru CUAT-2296, trn_code=24B
    when product_code ='24TP' then 1 --pentru CUAT-2296, trn_code=24A
    else 0
    end
and not exists (select account_number from bv_stmt_utility_except s where status='1' and t.ac_no=s.account_number) --nu este in lista de conturi pentur CSIT-2942
;
commit;


--populare detalii finale cu detaliile de pe utility
merge into stg_trn_daily_log t
using(
select  ac_entry_sr_no from stg_trn_daily_log t1
where  not exists (select account_number from bv_stmt_utility_except s where status='1' and t1.ac_no=s.account_number) --nu este in lista de conturi pentur CSIT-2942
--and  exists (select cust_ac_no from stg_stmt_utility_details s where t1.ac_no=s.cust_ac_no) --este cont utility, are detalii
and nvl(t1.utility_account_flag,'N')='Y'
) baza
ON (t.ac_entry_sr_no=baza.ac_entry_sr_no)
when matched then update
set ---fac update cu detaliile pe utility
final_details1=case when product_code='LOCH' and drcr_ind='C' then util_details1 --pentru CSIT-4507 --ecranul LOCH
  when product_code='CHDP' then util_details1--CSIT-3806 --ecranul 1401
  when product_code='CHWL' then util_details1--CSIT-3609 --ecranul 1001
  when product_code='MSCD' then util_details1--CSIT-3662 --ecranul 1008
  when product_code='MSCC' then util_details1--CSIT-4506 --ecranul 1408
  else final_details1
end ,--as det1
final_details2=case when product_code='LOCH' and drcr_ind='C' then util_details2 --pentru CSIT-4507 --ecranul LOCH
  when product_code='CHDP' then util_details2--CSIT-3806 --ecranul 1401
  when product_code='CHWL' then util_details2--CSIT-3609 --ecranul 1001
  when product_code='MSCD' then util_details2--CSIT-3662 --ecranul 1008
  when product_code='MSCC' then util_details2--CSIT-4506 --ecranul 1408
  when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details1 --pentru CSIT-3622
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details1 --pentru CSIT-2296
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details1 --pentru CSIT-2296
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details1 --pentru CSIT-2296
  else final_details2
end ,--as det2
final_details3=case when product_code='LOCH' and drcr_ind='C' then util_details3 --pentru CSIT-4507 --ecranul LOCH
  when product_code='CHDP' then util_details3--CSIT-3806 --ecranul 1401
  when product_code='CHWL' then util_details3--CSIT-3609 --ecranul 1001
  when product_code='MSCD' then util_details3--CSIT-3662 --ecranul 1008
  when product_code='MSCC' then util_details3--CSIT-4506 --ecranul 1408
  when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details2 --pentru CSIT-3622
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details2 --pentru CSIT-2296
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details2 --pentru CSIT-2296
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details2 --pentru CSIT-2296
  else final_details3
end ,--as det3
final_details4=case when product_code='LOCH' and drcr_ind='C' then util_details4 --pentru CSIT-4507 --ecranul LOCH
  when product_code='CHDP' then util_details4--CSIT-3806 --ecranul 1401
  when product_code='CHWL' then util_details4--CSIT-3609 --ecranul 1001
  when product_code='MSCD' then util_details4--CSIT-3662 --ecranul 1008
  when product_code='MSCC' then util_details4--CSIT-4506 --ecranul 1408
  when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details3 --pentru CSIT-3622
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details3 --pentru CSIT-2296
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details3 --pentru CSIT-2296
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details3 --pentru CSIT-2296
  else final_details4
end ,--as det4
final_details5=case when product_code='LOCH' and drcr_ind='C' then util_details5 --pentru CSIT-4507 --ecranul LOCH
  when product_code='CHDP' then util_details5--CSIT-3806 --ecranul 1401
  when product_code='CHWL' then util_details5--CSIT-3609 --ecranul 1001
  when product_code='MSCD' then util_details5--CSIT-3662 --ecranul 1008
  when product_code='MSCC' then util_details5--CSIT-4506 --ecranul 1408
  when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details4 --pentru CSIT-3622
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details4 --pentru CSIT-2296
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details4 --pentru CSIT-2296
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details4 --pentru CSIT-2296
  else final_details5
end, -- as det5
final_details6 = case when product_code='FTRQ' and drcr_ind='C' and trn_code='AAT' then util_details5 --pentru CSIT-3622
  when product_code='24TA' and drcr_ind='C' and trn_code='24T' then util_details5 --pentru CSIT-2296
  when product_code='24PB' and drcr_ind='C' and trn_code='24B' then util_details5 --pentru CSIT-2296
  when product_code='24TP' and drcr_ind='C' and trn_code='24A' then util_details5 --pentru CSIT-2296
  else final_details6
end --as det6
;
commit;

--populare detalii utility pentru CSIT-3853 , ecran 6501
merge into stg_trn_daily_log t
using (SELECT PRODUCT_CODE FROM fcbov.CSTM_PRODUCT WHERE MODULE = 'CG' AND PRODUCT_TYPE = 'OC' AND RECORD_STAT='O' AND AUTH_STAT ='A')baza
on (t.product_code=baza.product_code)
when matched then update
set
t.final_details1=t.util_details1,
t.final_details2=t.util_details2,
t.final_details3=t.util_details3,
t.final_details4=t.util_details4,
t.final_details5=t.util_details5
where nvl(t.utility_account_flag,'N')='Y' --este cont utility
and not exists (select account_number from bv_stmt_utility_except s where status='1' and t.ac_no=s.account_number)--nu este in tabela din CSIT-2942
;
commit;

--populare detalii pt N01, SIDTRONL si drcr_ind=C ?? --CSIT-4539
merge into stg_trn_daily_log t
using (SELECT PRODUCT_CODE FROM fcbov.CSTM_PRODUCT WHERE MODULE = 'SI' AND RECORD_STAT='O' AND AUTH_STAT ='A')baza --????
on (t.product_code=baza.product_code)
when matched then update
set
t.final_details2=t.util_details1,
t.final_details3=t.util_details2,
t.final_details4=t.util_details3,
t.final_details5=t.util_details4,
t.final_details6=t.util_details5
where nvl(t.utility_account_flag,'N')='Y' --este cont utility
and t.drcr_ind='C'
and t.trn_code='N01'
and not exists (select account_number from bv_stmt_utility_except s where status='1' and t.ac_no=s.account_number)--nu este in tabela din CSIT-2942
;
commit;


--pas5: insertul in bv_all_ac_entries
/*insert into bv_all_ac_entries
(process_number,
ac_no,
branch_code,
module,
trn_ref_no,
ac_entry_sr_no,
ac_ccy,
trn_code,
trn_dt,
value_dt,
fcy_amount,
lcy_amount,
drcr_ind,
external_ref_no,
txn_acc,
txn_ccy,
txn_amount,
ofs_acc,
ofs_ccy,
ofs_amount,
exch_rate,
narrative,
trn_desc,
cheque_number,
other_account,
account_designation,
related_account,
related_customer,
event_code,
details1,
details2,
details3,
details4,
details5,
details6,
details7,
details8,
dont_showin_stmt,
IC_BAL_INCLUSION,
bank_date,
date_created,
created_by,
delete_stat,
balance_upd,
util_details1,
util_details2,
util_details3,
util_details4,
util_details5,
final_details1,
final_details2,
final_details3,
final_details4,
final_details5,
final_details6,
final_details7,
final_details8,
user_id,
product_code,
utility_account_flag)
 select process_number,
    ac_no,
    branch_code,
    module,
    trn_ref_no,
    ac_entry_sr_no,
    ac_ccy,
    trn_code,
    trn_dt,
    value_dt,
    fcy_amount,
    lcy_amount,
    drcr_ind,
    external_ref_no,
    txn_acc,
    txn_ccy,
    txn_amount,
    ofs_acc,
    ofs_ccy,
    ofs_amount,
    exch_rate,
    narrative,
    trn_desc,
    cheque_number,
    other_account,
    account_designation,
    related_account,
    related_customer,
    event_code,
    details1,
    details2,
    details3,
    details4,
    details5,
    details6,
    details7,
    details8,
    dont_showin_stmt,
    IC_BAL_INCLUSION,
    pdate,--bank_date,
    sysdate,--date_created,
    nvl(puser,'admin'),--created_by
    delete_stat,
    balance_upd,
    util_details1,
    util_details2,
    util_details3,
    util_details4,
    util_details5,
    final_details1,
    final_details2,
    final_details3,
    final_details4,
    final_details5,
    final_details6,
    final_details7,
    final_details8,
    user_id,
    product_code,
    utility_account_flag
  from stg_trn_daily_log
  where delete_stat<>'D'
  and balance_upd='U'
  --and balance_upd<>'T'
  --and balance_upd<>'Q'
  and branch_code<>341--ignoram tranzactiile din branch-ul 341 ---trebuie eliminata conditia aceasta pe productie!.
  and branch_code<>008;--ignoram si 008*/

merge into bv_all_ac_entries b
using (
 select process_number,
    ac_no,
    branch_code,
    module,
    trn_ref_no,
    ac_entry_sr_no,
    ac_ccy,
    trn_code,
    trn_dt,
    value_dt,
    fcy_amount,
    lcy_amount,
    drcr_ind,
    external_ref_no,
    txn_acc,
    txn_ccy,
    txn_amount,
    ofs_acc,
    ofs_ccy,
    ofs_amount,
    exch_rate,
    narrative,
    trn_desc,
    cheque_number,
    other_account,
    account_designation,
    related_account,
    related_customer,
    event_code,
    details1,
    details2,
    details3,
    details4,
    details5,
    details6,
    details7,
    details8,
    dont_showin_stmt,
    IC_BAL_INCLUSION,
    --pdate,--bank_date,
    --sysdate,--date_created,
    --nvl(puser,'admin'),--created_by
    delete_stat,
    balance_upd,
    util_details1,
    util_details2,
    util_details3,
    util_details4,
    util_details5,
    final_details1,
    final_details2,
    final_details3,
    final_details4,
    final_details5,
    final_details6,
    final_details7,
    final_details8,
    user_id,
    product_code,
    utility_account_flag,
    amount_tag,
    FT_PAYMENT_DETAILS1,
    addl_text,
    event_sr_no, --adaugat 17.03.2020
    save_timestamp, auth_timestamp --adaugat 10.04.2020
  from stg_trn_daily_log
  where nvl(delete_stat,'N')<>'D'
  and nvl(balance_upd,'N')='U'
  --and balance_upd<>'T'
  --and balance_upd<>'Q'
  --and branch_code<>341--ignoram tranzactiile din branch-ul 341 ---trebuie eliminata conditia aceasta pe productie!.
  --and branch_code<>008--ignoram si 008
)baza
on (b.ac_entry_sr_no=baza.ac_entry_sr_no)
when matched then update
set
b.process_number = baza.process_number,
b.ac_no = baza.ac_no,
b.branch_code = baza.branch_code,
b.module = baza.module,
b.trn_ref_no = baza.trn_ref_no,
--b.ac_entry_sr_no = baza.ac_entry_sr_no,
b.ac_ccy = baza.ac_ccy,
b.trn_code = baza.trn_code,
b.trn_dt = baza.trn_dt,
b.value_dt = baza.value_dt,
b.fcy_amount = baza.fcy_amount,
b.lcy_amount = baza.lcy_amount,
b.drcr_ind = baza.drcr_ind,
b.external_ref_no = baza.external_ref_no,
b.txn_acc = baza.txn_acc,
b.txn_ccy = baza.txn_ccy,
b.txn_amount = baza.txn_amount,
b.ofs_acc = baza.ofs_acc,
b.ofs_ccy = baza.ofs_ccy,
b.ofs_amount = baza.ofs_amount,
b.exch_rate = baza.exch_rate,
b.narrative = baza.narrative,
b.trn_desc = baza.trn_desc,
b.cheque_number = baza.cheque_number,
b.other_account = baza.other_account,
b.account_designation = baza.account_designation,
b.related_account = baza.related_account,
b.related_customer = baza.related_customer,
b.event_code = baza.event_code,
b.details1 = baza.details1,
b.details2 = baza.details2,
b.details3 = baza.details3,
b.details4 = baza.details4,
b.details5 = baza.details5,
b.details6 = baza.details6,
b.details7 = baza.details7,
b.details8 = baza.details8,
b.dont_showin_stmt = baza.dont_showin_stmt,
b.IC_BAL_INCLUSION = baza.IC_BAL_INCLUSION,
b.bank_date = pdate,
b.date_created = sysdate,
b.created_by = nvl(puser,'admin'),
b.delete_stat = baza.delete_stat,
b.balance_upd = baza.balance_upd,
b.util_details1 = baza.util_details1,
b.util_details2 = baza.util_details2,
b.util_details3 = baza.util_details3,
b.util_details4 = baza.util_details4,
b.util_details5 = baza.util_details5,
b.final_details1 = baza.final_details1,
b.final_details2 = baza.final_details2,
b.final_details3 = baza.final_details3,
b.final_details4 = baza.final_details4,
b.final_details5 = baza.final_details5,
b.final_details6 = baza.final_details6,
b.final_details7 = baza.final_details7,
b.final_details8 = baza.final_details8,
b.user_id = baza.user_id,
b.product_code = baza.product_code,
b.utility_account_flag = baza.utility_account_flag,
b.amount_tag = baza.amount_tag,
b.FT_PAYMENT_DETAILS1 = baza.FT_PAYMENT_DETAILS1,
b.addl_text = baza.addl_text,
b.event_sr_no = baza.event_sr_no,
b.save_timestamp = baza.save_timestamp,
b.auth_timestamp = baza.auth_timestamp

when not matched then
insert (

b.process_number,
b.ac_no,
b.branch_code,
b.module,
b.trn_ref_no,
b.ac_entry_sr_no,
b.ac_ccy,
b.trn_code,
b.trn_dt,
b.value_dt,
b.fcy_amount,
b.lcy_amount,
b.drcr_ind,
b.external_ref_no,
b.txn_acc,
b.txn_ccy,
b.txn_amount,
b.ofs_acc,
b.ofs_ccy,
b.ofs_amount,
b.exch_rate,
b.narrative,
b.trn_desc,
b.cheque_number,
b.other_account,
b.account_designation,
b.related_account,
b.related_customer,
b.event_code,
b.details1,
b.details2,
b.details3,
b.details4,
b.details5,
b.details6,
b.details7,
b.details8,
b.dont_showin_stmt,
b.IC_BAL_INCLUSION,
b.bank_date,
b.date_created,
b.created_by,
b.delete_stat,
b.balance_upd,
b.util_details1,
b.util_details2,
b.util_details3,
b.util_details4,
b.util_details5,
b.final_details1,
b.final_details2,
b.final_details3,
b.final_details4,
b.final_details5,
b.final_details6,
b.final_details7,
b.final_details8,
b.user_id,
b.product_code,
b.utility_account_flag,
b.amount_tag,
b.FT_PAYMENT_DETAILS1,
b.addl_text,
b.event_sr_no,
b.save_timestamp,
b.auth_timestamp
)
values
(
    baza.process_number,
    baza.ac_no,
    baza.branch_code,
    baza.module,
    baza.trn_ref_no,
    baza.ac_entry_sr_no,
    baza.ac_ccy,
    baza.trn_code,
    baza.trn_dt,
    baza.value_dt,
    baza.fcy_amount,
    baza.lcy_amount,
    baza.drcr_ind,
    baza.external_ref_no,
    baza.txn_acc,
    baza.txn_ccy,
    baza.txn_amount,
    baza.ofs_acc,
    baza.ofs_ccy,
    baza.ofs_amount,
    baza.exch_rate,
    baza.narrative,
    baza.trn_desc,
    baza.cheque_number,
    baza.other_account,
    baza.account_designation,
    baza.related_account,
    baza.related_customer,
    baza.event_code,
    baza.details1,
    baza.details2,
    baza.details3,
    baza.details4,
    baza.details5,
    baza.details6,
    baza.details7,
    baza.details8,
    baza.dont_showin_stmt,
    baza.IC_BAL_INCLUSION,
    pdate,--bank_date,
    sysdate,--date_created,
    nvl(puser,'admin'),--created_by
    baza.delete_stat,
    baza.balance_upd,
    baza.util_details1,
    baza.util_details2,
    baza.util_details3,
    baza.util_details4,
    baza.util_details5,
    baza.final_details1,
    baza.final_details2,
    baza.final_details3,
    baza.final_details4,
    baza.final_details5,
    baza.final_details6,
    baza.final_details7,
    baza.final_details8,
    baza.user_id,
    baza.product_code,
    baza.utility_account_flag,
    baza.amount_tag,
    baza.FT_PAYMENT_DETAILS1,
    baza.addl_text,
    baza.event_sr_no,
    baza.save_timestamp,
    baza.auth_timestamp
);
commit;


message_log
(pidproces
,1 --info
,'get_daily_log_step3'
,pdate
,'End'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');


return 'OK';


exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'get_daily_log_step3'
  ,pdate
  ,wmesaj
  ,puser
  ,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
  ,'');

  /*begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  --nu am facut insertul in bv_procese
  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces and a.pr_bank_date=pdate;
  commit;
*/
  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'get_daily_log_step3'
  ,pdate
  ,wmesaj
  ,puser
  ,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
  ,'');

 /* begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces and a.pr_bank_date=pdate;
  commit;
*/
  return wmesaj;

end get_daily_trn_step3;
-----------------------------

function insert_fcbov(puser in out varchar2)
RETURN varchar2 is

wmesaj varchar2(4000);--nu stiu daca mai trebuie
exceptie exception;
pdate date;

--wbovasig_hr fcbov.bovasig_handoff_readiness%rowtype;

begin
/*
creat de: carmen
data: 09.04.2019
scop: se face insert-ul pe tabela fcbov.bovasig_handoff_readiness din fcbov
      (se marcheaza ca am terminat de incarcat tranzactiile si se poate trece la urmatoarea data bancara)
*/

--iau data bancara
begin
  select prev_working_day into pdate from bv_sttm_dates;
exception
  when no_data_found then
  wmesaj:='Error no_data_found prev_working_date!';
  raise exceptie;
end;

--verificare daca s-a pus data bancara
/*
begin
  select * into wbovasig_hr from fcbov.bovasig_handoff_readiness
  where system_date = pdate;
exception
  when no_data_found then
  --insert cu data bancara
  insert into fcbov.bovasig_handoff_readiness(SYSTEM_DATE, READY) values(pdate,'Y');
  commit;
end;

if wbovasig_hr.system_date=pdate and wbovasig_hr.ready<>'Y' then
  --update cu ready=Y
  update fcbov.bovasig_handoff_readiness
  set ready='Y'
  where system_date=pdate;
  commit;
end if;
*/
--fcc_orion.bptb_dw_progress
--insertul cu ce tabele se pot lua de la noi

insert into fcbov.bov_handoff_readiness(system_name,system_date, ready, created_date)
values ('BOVASIG',pdate,'Y', sysdate);
commit;

/*
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.BV_CASA_ACCOUNT_SET','P');--tabelul de conturi pt statements
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.BV_FEES_ACCOUNT_SET','P');--tabelul de conturi pt fee
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.BV_FEES_STATEMENTS','P');--tabelul de extrase pt fee
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.BV_LOAN_ACCOUNT_SET','P');--tabelul de conturi pt loan
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.BV_LOAN_STATEMENTS','P');--tabelul de extrase pt loan
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.BV_STATEMENTS','P');--tabelul de extrase pt statements
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.BV_STTM_CHARGES','P');--tabelul de taxe
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.STG_CLTB_EVENT_ENTRIES','P');--tabelul de tranzactii pt loan cu detalii
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.STG_FEES_TRANSACTIONS','P');--tabelul de tranzactii pt fee
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.STG_LOAN_STATEMENTS','P');--tabelul de tranzactii pt loan
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.STG_TRANSACTIONS','P');--tabelul de tranzactii pt statements
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.CORONA_ACCOUNT_SET','P');
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.CORONA_STATEMENTS','P');
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.CUSTUTILDAT','P');
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.STG_CORONA_TRANSACTIONS','P');
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.STG_FTR_BANK','P');
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.STG_FW_CUST','P');
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.STG_FW_COLLAT','P');
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.STG_FW_MARKET_TO_MARKET','P');
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.STG_FW_NEWUTILISED','P');
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.STG_UTILITY_HEADER','P');
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.STG_UTILITY_TRANSACTIONS','P');
commit;
insert into fcc_orion.bptb_dw_progress(app_date,table_name,process_status) values(pdate,'BOVASIG.STG_CORONA_UTILITY','P');
commit;
*/


return 'OK';
---------
exception
  when exceptie then
  rollback;

  return wmesaj;

when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  return wmesaj;

end insert_fcbov;
-------------------------------------------------------------------------------------------------------------------




end statementgen_adhoc_OLD;

/
