--------------------------------------------------------
--  DDL for Procedure IS_EOD
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "BOVASIG"."IS_EOD" is

exceptie exception;
wmesaj varchar2(4000);
wsystemparams bovsecurity.bv_system_parameters%rowtype;
who_branch_code varchar2(3);
wbv_sttm_dates bv_sttm_dates%rowtype;
result varchar2(4000);
wid number;
wdata date;
wbranch varchar2(3);
wcont varchar2(30);
wmotiv varchar2(255);
wbanking_date date;
wprevbanking_date date; --data bancara care s-a schimbat (!!! Data bancara pentru care se insereaza procese)

wnext_working_day date;
--wprocess bv_processes%rowtype;
wnr number;
widproces number;
weod varchar2(255);
wtoday_raportare date;
wtoday_bv_sttm_dates date;
wjob_ln varchar2(30);--nou
wcnt    number;--nou


begin
--return;
/*
creat de:carmen
data: martie 2019
modificat: 02.05.2019 (am apelat add_manual_process cu bank_date-1)
scop: verifica daca s-a schimbat data bancara in fcbov.sttm_dates,
      si daca avem statusul P pe tabela fcc_orion.bptb_dw_progress
      atunci: face update in tabela bv_sttm_dates cu noua data bancara
              si apeleaza pachetele pentru generarea extraselor/rapoartelor.

modificat 12.09.2019
am adaugat verificarea datei bancare din raportare cu today de la noi si cu prev de la fcbov

modificat 25.11.2019
nu se punea today pe bv_sttm_dates, ramanea null si nu pleca is_eod
am creat coloanele date_updated si updated_by pe bv_system_parameters si le-am populat cand fac update cu fcc_start_date

modificat 21.02.2020
am inlocuit functia insert_utility_COR83 cu insert_utility_COR83_EOD (mail: Bovasig running times)

modificat 06.08.2020
am scos pcont si pmotiv din parametrii functiei statementgen_adhoc.accounts_set

modificat 13.05.2021
pentru CREQ-541 - am adaugat 3 inserturi in fcbov.bov_handoff_readiness (BOVASIG_EOD_STARTED, BOVASIG_DAILY_TRN_END, BOVASIG_EOD_DATA_END)

08.09.2023, victor, CPRD 8392 EOD blocked on 01.08.2023, split get_daily_log in 3 different steps

12.02.2024, Doru, --truncate DAILY_TRN_ONLINE --CPRD-8257 Doru

12.11.2024, Victor CPRD-11599 No response from OBPM database.to prevent for the future data damage at EOD

04.02.2026, Andreea --truncate daily_obpm_online_trn ---NCHR-15806
06.05.2026 Victor move truncate daily_obpm_online_trn after date change in bv_sttm_dates NCHR-15806
---------------------------
pr_status poate fi:
1 ->Initiat, s-a inserat procesul
2->Incepe pachetul
3->S-a terminat pachetul
4->Incepe clasa
10->Finalizat3

pr_type poate fi:
1->pachetul statementgen_adhoc cu batch
2->pachetul statementgen_adhoc cu adhoc
3->pachetul loan_statements
4->corona_rep_pkg
5->fw_contracts_pkg.FW_NEWContracts_Bank
6->fw_contracts_pkg.FW_NEWContracts_Customer
7->fw_contracts_pkg.FW_Contracts_MKtoMK
8->fw_contracts_pkg.FW_NEWContracts_Utilised
9->fw_contracts_pkg.FW_Collat
10->fee_statement_pkg
11->utility_rep_pkg.insert_utility_COR83
12->audit_rep_pkg.insert_audit_si_activity
14->VAT_REP_PKG.prepare_statements
*/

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
--trebuie pe prod !!!!
if wsystemparams.system_type='TEST' then
  wmesaj:='System type is TEST';
  raise exceptie;
end if;


--de adus tranzactiile din daily_log
--insertul in bv_sttm_dates
--insert into bv_sttm_dates select t.*, 'carmen',sysdate from fcbov.sttm_dates t where branch_code=301

begin
  select ho_branch_code into who_branch_code from bovsecurity.bv_system_parameters where type='FCUBE';
exception
  when no_data_found then
  wmesaj:='No data found - head office branch code!';
  raise exceptie;
end;

if wsystemparams.fcc_start_date is null then --verific daca data la care incepe sa ruleze pe flex este null
  --fac update cu data primei tranzactii
  update bovsecurity.bv_system_parameters
  set fcc_start_date = (select min(trn_dt) from fcbov.acvw_all_ac_entries)
  , date_updated = sysdate -- sa stim cand s-a inserat fcc_start_date
  , updated_by = 'admin' --sau sa pun is_eod?
  where ho_branch_code=who_branch_code;
  commit;

  begin --iau iar datele din bv_system_parameters (fcc_start_date a fost actualizat)
      select * into wsystemparams from bovsecurity.bv_system_parameters a; --wsystemparams modificat
  exception
   when no_data_found then
        wmesaj:='System parameters do not exist!';
   raise exceptie;
   end;
end if;


if wsystemparams.fcc_start_date is null then --daca ramane null dupa update,
  return; --  atunci return sa nu imi faca insert pe bv_sttm_dates cu null pe today
end if;

--verific daca am date pe tabelul bv_sttm_dates
begin
  select * into wbv_sttm_dates from bv_sttm_dates;
  exception
    when no_data_found then --pun data din parametrii de sistem
    insert into bv_sttm_dates (branch_code,today,date_created,created_by)
    values (wsystemparams.ho_branch_code, wsystemparams.fcc_start_date, sysdate,'admin');
    commit;
    --wmesaj:='Error, no data found - banking date!';--dau eroare sau inserez in tabelul nostru???
    --raise exceptie;
end;

begin--verific daca s-a schimbat data bancara si daca avem P pe fcc_orion
  select case when f.today<>b.today then 'OK' else 'not EOD' end,f.today,f.next_working_day,f.PREV_WORKING_DAY,b.today
  into weod, wbanking_date,wnext_working_day,wprevbanking_date--data bancara
  ,wtoday_bv_sttm_dates
  from fcbov.sttm_dates f
  inner join bv_sttm_dates b on b.branch_code=f.branch_code
  inner join fcbov.bov_handoff_readiness fcc on (b.today=fcc.system_date)
  --inner join fcc_orion.BPTB_DW_TABLES b on (fcc.table_id=b.table_id and fcc.table_name=b.table_name)
  where (1=1)
  and  b.branch_code=who_branch_code
 -- and fcc.table_name='ACTB_DAILY_LOG'
  and fcc.ready='Y'
  and fcc.system_name='FCUBS'
  and rownum=1; --nu cred ca mai trebuie
 -- and b.target_schema='FCC_ORION';
exception
  when no_data_found then
  return;--ma opresc
end;


if weod<>'OK' then
   return;
end if;

begin
  select count(*) into wnr
  from bv_processes
  where pr_status<>10 and pr_type in (1,2,3,4,5,6,7,8,9,10,11,12,14);
  if wnr>0 then
     weod:='Processes already running!';
     wmesaj:='Processes already running!';
     raise exceptie;
  end if;
exception
  when no_data_found then
  null;
end;

begin --verific baza de date de raportare
  select a.today into wtoday_raportare from fcbov.sttm_dates@fcrptprd a
  where a.branch_code=who_branch_code;

  if (wtoday_raportare<>wprevbanking_date) then
    wmesaj:='today (from sttm_dates@fcrptprd) <> prev_working_day (from fcbov.sttm_dates)!';
    raise exceptie;
  end if;

  if (wtoday_raportare<>wtoday_bv_sttm_dates) then
    wmesaj:='today (from sttm_dates@fcrptprd) <> today (from bv_sttm_dates)!';
    raise exceptie;
  end if;

exception
  when no_data_found then
  wmesaj:='today - no data found from fcbov.sttm_dates@fcrptprd!';
  raise exceptie;
end;

if weod='OK' then --este EOD

  widproces:=bv_processes_sq.nextval; --iau un id de proces pentru is_eod

  message_log
  (widproces
  ,1  --info
  ,'is_eod'
  ,wprevbanking_date
  ,'Start'
  ,'admin'
  ,'batch'
  ,null);

  --adaugat 13.05.2021 CREQ-541
  insert into fcbov.bov_handoff_readiness(system_name,system_date, ready, created_date)
  values ('BOVASIG_EOD_STARTED',wprevbanking_date,'Y', sysdate);
  commit;
  --13.05.2021


  --truncate DAILY_TRN_ONLINE --CPRD-8257 Doru

  execute immediate 'truncate table bovasig.DAILY_TRN_ONLINE';



  --apelul la statementgen_adhoc.get_daily_trn
  if wsystemparams.system_type<>'TEST' then
    -----------------------------------------------------------------------------------------
       wjob_ln := 'EOD_LOANS_'||to_char(wprevbanking_date,'yyyymmdd');
        dbms_scheduler.create_job(
          job_name   => wjob_ln,
          job_type   => 'PLSQL_BLOCK',
          job_action => 'declare
                           wid number; 
                           wdata date; 
                           wbranch varchar2(3);
                           wcont varchar2(30); 
                           wmotiv varchar2(255);
                           result varchar2(4000);
                         begin
                           result:=loan_statements.loan_accounts_set(wid,wdata,''admin'',wbranch,''batch'',wcont,wmotiv);
                         exception
                           when others then
                             message_log('||widproces||',
                                         2,
                                         ''is_eod'',
                                         to_date('''||to_char(wprevbanking_date,'yyyymmdd')||''',''yyyymmdd''),
                                         substr(''Error in loans: ''||DBMS_UTILITY.format_error_backtrace||sqlerrm,1,255),
                                         ''admin'',
                                         ''batch'',
                                         null);
                         end;',
          enabled    => true,
          auto_drop  => true);
          -----------------------------------------------------------------------------------
     wid:=null;wdata:=null;wbranch:=null; --parametrii null din apelul functiei

     result:=statementgen_adhoc.get_daily_trn_step1(wid,wdata,'admin',wbranch);

     if result='OK' then
       wdata:=null;wbranch:=null;
       result:=statementgen_adhoc.get_daily_trn_step2(wid,wdata,'admin',wbranch); -- corona
       if result='OK' then
         wdata:=null;wbranch:=null;
         result:=statementgen_adhoc.get_daily_trn_step3(wid,wdata,'admin',wbranch); -- corona
          if result='OK' then --daca apare o eroare in get_daily_log, nu apelez pachetul.

    --truncate daily_obpm_online_trn --NCHR-15806 Andreea
    --execute immediate 'truncate table bovasig.daily_obpm_online_trn'; moved after bank date change; moved by Victor
    --on 06.05.2026 NCHR - 15806

     --adaugat 13.05.2021 CREQ-541
     insert into fcbov.bov_handoff_readiness(system_name,system_date, ready, created_date)
     values ('BOVASIG_DAILY_TRN_END',wprevbanking_date,'Y', sysdate);
     commit;
     insert into fcbov.bov_handoff_readiness(system_name,system_date, ready, created_date)
     values ('BOVASIG',wprevbanking_date,'Y', sysdate);--am lasat si asta --dupa linia asta se uita orion
     commit;
     --13.05.2021

       --fac insert in bv_sttm_dates_hist
       insert into bv_sttm_dates_hist(branch_code,
          today,
          prev_working_day,
          next_working_day,
          record_stat,
          auth_stat,
          mod_no,
          maker_id,
          maker_dt_stamp,
          checker_id,
          checker_dt_stamp,
          once_auth,
          created_by,
          date_created
          --updated_by,
          --date_updated
          )
       select branch_code,
          today,
          prev_working_day,
          next_working_day,
          record_stat,
          auth_stat,
          mod_no,
          maker_id,
          maker_dt_stamp,
          checker_id,
          checker_dt_stamp,
          once_auth,
          created_by,
          sysdate--date_created,
          --updated_by,
          --date_updated
       from bv_sttm_dates;
       commit;

       --fac update-ul cu noua data bancara daca reuseste sa ia tranzactiile
        update bv_sttm_dates--update pe tabelul bv_sttm_dates
        set prev_working_day=today,
        today=wbanking_date, --in caz ca se shimba data bancara intre timp
        next_working_day=wnext_working_day,
        updated_by='admin',
        date_updated=sysdate;
        commit;

    execute immediate 'truncate table bovasig.daily_obpm_online_trn';
    --moved after bank date change; moved by Victor
    --on 06.05.2026 NCHR - 15806

        wid:=null;
        wdata:=null;
        wbranch:=null;
        --wcont:=null;
        --wmotiv:=null;
        result:=statementgen_adhoc.accounts_set(wid,wdata,'admin',wbranch,'batch');
        if result='OK' then
              --corona depinde de account set
              --apelez tipul 4->corona_rep_pkg
              wid:=null;
              wbranch:=null; --pe test trebuie specificat , pe prod va fi null;
              wcont:=null;
              --inserez procesul
              wmesaj:=actualizari.add_manual_process(wid,4,TO_CHAR(wprevbanking_date,'dd/mm/yyyy'),'admin','EOD','EN',wbranch,'automatic',wcont,'new');
              --apelez pachetele
              if wmesaj='OK' then
                  commit;
                  result:=corona_rep_pkg.corona_set(wid);
                  result:=corona_rep_pkg.corona_files(wid);
              else --mesaj ca nu a putut sa insereze procesul pentru tipul 4
                message_log
                (widproces
                ,2  --error
                ,'is_eod'
                ,wbanking_date-1
                ,'Error in add_manual_process for ptype=4 (corona): '||wmesaj
                ,'admin'
                ,'automatic'
                ,null);
              end if;
        end if;
     else
          return;--sa nu treaca mai departe
     end if;
  else
     /* 12.11.2024 Comentat for CPRD-11599
      --apelez tipul 1->statementgen_adhoc
      wid:=null;
      wdata:=null;
      wbranch:=null;
      --wcont:=null;
      --wmotiv:=null;
      result:=statementgen_adhoc.accounts_set(wid,wdata,'admin',wbranch,'batch');
      --erorile sunt tratate in pachete!*/
    return; --12.11.2024  CPRD-11599
  end if;


/*  --apelez tipul 3->loan_statements
  wid:=null;
  wdata:=null;
  wbranch:=null;
  wcont:=null;
  wmotiv:=null;
  result:=loan_statements.loan_accounts_set(wid,wdata,'admin',wbranch,'batch',wcont,wmotiv);*/


  loop
    select count(*) into wcnt
    from user_scheduler_jobs
    where job_name = wjob_ln;
    exit when wcnt = 0;
    dbms_session.sleep(10);
  end loop; --nou

  --apelez tipul 5->fw_contracts_pkg.FW_NEWContracts_Bank
  wid:=null;
  wbranch:=null;
  wcont:=null;
  wmesaj:=actualizari.add_manual_process(wid,5,TO_CHAR(wprevbanking_date,'dd/mm/yyyy'),'admin','EOD','EN',wbranch,'automatic',wcont,'new');
  if wmesaj='OK' then
    commit;
    result:=fw_contracts_pkg.FW_NEWContracts_Bank(wid);
  else --mesaj ca nu a putut sa insereze procesul pentru tipul 5
    message_log
    (widproces
    ,2  --error
    ,'is_eod'
    ,wbanking_date-1
    ,'Error in add_manual_process for ptype=5 (FW_NEWContracts_Bank): '||wmesaj
    ,'admin'
    ,'automatic'
    ,null);
  end if;

  --apelez tipul 6->fw_contracts_pkg.FW_NEWContracts_Customer
  wid:=null;
  wbranch:=null;
  wcont:=null;
  wmesaj:=actualizari.add_manual_process(wid,6,TO_CHAR(wprevbanking_date,'dd/mm/yyyy'),'admin','EOD','EN',wbranch,'automatic',wcont,'new');
  if wmesaj='OK' then
    commit;
    result:=fw_contracts_pkg.FW_NEWContracts_Customer(wid);
  else --mesaj ca nu a putut sa insereze procesul pentru tipul 6
    message_log
    (widproces
    ,2  --error
    ,'is_eod'
    ,wbanking_date-1
    ,'Error in add_manual_process for ptype=6 (FW_NEWContracts_Customer): '||wmesaj
    ,'admin'
    ,'automatic'
    ,null);
  end if;

  --apelez tipul 7->fw_contracts_pkg.FW_Contracts_MKtoMK
  wid:=null;
  wbranch:=null;
  wcont:=null;
  wmesaj:=actualizari.add_manual_process(wid,7,TO_CHAR(wprevbanking_date,'dd/mm/yyyy'),'admin','EOD','EN',wbranch,'automatic',wcont,'new');
  if wmesaj='OK' then
    commit;
    result:=fw_contracts_pkg.FW_Contracts_MKtoMK(wid);
  else --mesaj ca nu a putut sa insereze procesul pentru tipul 7
    message_log
    (widproces
    ,2  --error
    ,'is_eod'
    ,wbanking_date-1
    ,'Error in add_manual_process for ptype=7 (FW_Contracts_MKtoMK): '||wmesaj
    ,'admin'
    ,'automatic'
    ,null);
  end if;

  --apelez tipul 8->fw_contracts_pkg.FW_NEWContracts_Utilised
  wid:=null;
  wbranch:=null;
  wcont:=null;
  wmesaj:=actualizari.add_manual_process(wid,8,TO_CHAR(wprevbanking_date,'dd/mm/yyyy'),'admin','EOD','EN',wbranch,'automatic',wcont,'new');
  if wmesaj='OK' then
    commit;
    result:=fw_contracts_pkg.FW_NEWContracts_Utilised(wid);
  else --mesaj ca nu a putut sa insereze procesul pentru tipul 8
    message_log
    (widproces
    ,2  --error
    ,'is_eod'
    ,wbanking_date-1
    ,'Error in add_manual_process for ptype=8 (FW_NEWContracts_Utilised): '||wmesaj
    ,'admin'
    ,'automatic'
    ,null);
  end if;

  --apelez tipul 9->fw_contracts_pkg.FW_Collat
  wid:=null;
  wbranch:=null;
  wcont:=null;
  wmesaj:=actualizari.add_manual_process(wid,9,TO_CHAR(wprevbanking_date,'dd/mm/yyyy'),'admin','EOD','EN',wbranch,'automatic',wcont,'new');
  if wmesaj='OK' then
    commit;
    result:=fw_contracts_pkg.FW_Collat(wid);
  else --mesaj ca nu a putut sa insereze procesul pentru tipul 9
    message_log
    (widproces
    ,2  --error
    ,'is_eod'
    ,wbanking_date-1
    ,'Error in add_manual_process for ptype=9 (FW_Collat): '||wmesaj
    ,'admin'
    ,'automatic'
    ,null);
  end if;

  --apelez tipul 10->fee_statements_pkg
  wid:=null;
  wbranch:=null;
  wcont:=null;
  wmesaj:=actualizari.add_manual_process(wid,10,TO_CHAR(wprevbanking_date,'dd/mm/yyyy'),'admin','EOD','EN',wbranch,'automatic',wcont,'new');
  if wmesaj='OK' then
    commit;
    result:=fee_statements_pkg.accounts_set(wid);
  else --mesaj ca nu a putut sa insereze procesul pentru tipul 10
    message_log
    (widproces
    ,2  --error
    ,'is_eod'
    ,wbanking_date-1
    ,'Error in add_manual_process for ptype=10 (fee_statements_pkg): '||wmesaj
    ,'admin'
    ,'automatic'
    ,null);
  end if;


  --apelez tipul 11->utility_rep_pkg.insert_utility_COR83
  wid:=null;
  wbranch:=null;
  wcont:=null;
  wmesaj:=actualizari.add_manual_process(wid,11,TO_CHAR(wprevbanking_date,'dd/mm/yyyy'),'admin','EOD','EN',wbranch,'automatic',wcont,'new');
  if wmesaj='OK' then
    commit;
    result:=utility_rep_pkg.insert_utility_COR83_EOD(wid); --modificat 21.02.2020
  else --mesaj ca nu a putut sa insereze procesul pentru tipul 11
    message_log
    (widproces
    ,2  --error
    ,'is_eod'
    ,wbanking_date-1
    ,'Error in add_manual_process for ptype=11 (insert_utility_COR83): '||wmesaj
    ,'admin'
    ,'automatic'
    ,null);
  end if;

  --apelez tipul 12->audit_rep_pkg.insert_audit_si_activity
  wid:=null;
  wbranch:=null;
  wcont:=null;
  wmesaj:=actualizari.add_manual_process(wid,12,TO_CHAR(wprevbanking_date,'dd/mm/yyyy'),'admin','EOD','EN',wbranch,'automatic',wcont,'new');
  if wmesaj='OK' then
    commit;
    result:=audit_rep_pkg.insert_audit_si_activity(wid);
  else --mesaj ca nu a putut sa insereze procesul pentru tipul 12
    message_log
    (widproces
    ,2  --error
    ,'is_eod'
    ,wbanking_date-1
    ,'Error in add_manual_process for ptype=12 (insert_audit_si_activity): '||wmesaj
    ,'admin'
    ,'automatic'
    ,null);
  end if;


  --fac insert in procese cu tipul 14 (VAT)
  wid:=bv_processes_sq.nextval;
  insert into bv_processes(pr_id,
    pr_type,
    pr_status,
    pr_bank_date,
    pr_errors,
    pr_started,
    pr_date_created,
    pr_created_by,
    pr_reason,
    pr_run_type)
   values(wid,14,1,wprevbanking_date,0,sysdate,sysdate,'admin','EOD','automatic');
   commit;

   result:=vat_rep_pkg.prepare_statements(wid);



  message_log
  (widproces
  ,1  --info
  ,'is_eod'
  ,wprevbanking_date
  ,'End'
  ,'admin'
  ,'batch'
  ,null);

  result:=audit_rep_pkg.insert_audit_col_schedule(to_char(wprevbanking_date,'dd/mm/yyyy'),'admin'); --mutat mai jos 26.03.2020 -> daca da eroare sa se faca extrasele
   --adaugat 13.05.2021 CREQ-541
   insert into fcbov.bov_handoff_readiness(system_name,system_date, ready, created_date)
   values ('BOVASIG_EOD_DATA_END',wprevbanking_date,'Y', sysdate);
   commit;
   --DE SCOS DIN EOD_PROCESS_HANDLER.JAVA INSERTUL IN BOV HANDOFF READYNESS
   --13.05.2021
end if;
end if;
end if;



--wmesaj:=weod; --'OK';
--return wmesaj;
-----------------------
exception
  when exceptie then
  rollback;

  if widproces is null then
     widproces:=bv_processes_sq.nextval;
  end if;

   message_log
  (widproces
  ,2  --error
  ,'is_eod'
  ,nvl(wbanking_date-1,sysdate)
  ,wmesaj
  ,'admin'
  ,'batch'
  ,null);

  --return wmesaj;
when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  if widproces is null then
    widproces:=bv_processes_sq.nextval;
  end if;

  message_log
  (widproces
  ,2  --error
  ,'is_eod'
  ,nvl(wbanking_date-1,sysdate)
  ,wmesaj
  ,'admin'
  ,'batch'
  ,null);

  --return wmesaj;
end is_eod;

/
