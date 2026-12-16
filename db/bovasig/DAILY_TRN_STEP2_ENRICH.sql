--------------------------------------------------------
--  DDL for Function DAILY_TRN_STEP2_ENRICH
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."DAILY_TRN_STEP2_ENRICH" (pidproces in out number, pdate in date, puser in varchar2, pbranch in varchar2)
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

--pdate:=pdate-1; --doar se afiseaza in bv_run_log, nu se foloseste in alta parte, si este data bancara-1
--(sa fie aceeasi data bancara la toate procesele la o rulare)

message_log
(pidproces
,1 --info
,'daily_trn_step2_enrich'
,pdate
,'Start'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

execute immediate 'truncate table stg_corona_obpm_utils_enrich';


--added for CPRD-12685 --02.06.2025
    message_log
    (pidproces
    ,1  --error
    ,'daily_trn_step2_enrich'
    ,pdate
    ,'START:Insert into stg_corona_obpm_utils_enrich'
    ,puser
    ,'batch'
    ,''--pcont
    );

begin

insert /*+ APPEND NOLOGGING */ into stg_corona_obpm_utils_enrich(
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
inner join STG_TRN_DAILY_LOG_enrich b on a.txn_ref_no = b.trn_ref_no;

commit;

exception
when others then
rollback;
wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

    message_log
    (pidproces
    ,2  --error
    ,'daily_trn_step2_enrich'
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
    ,'daily_trn_step2_enrich'
    ,pdate
    ,'End:Insert stg_corona_obpm_utils_enrich'
    ,puser
    ,'batch'
    ,''--pcont
    );


EXECUTE IMMEDIATE 'ALTER SESSION DISABLE PARALLEL DML';

message_log
(pidproces
,1 --info
,'daily_trn_step2_enrich'
,pdate
,'MERGE'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

merge into STG_TRN_DAILY_LOG_enrich a
using (select * from(
       select a.*, row_number() over  (partition by txn_ref_no, beneficiary_account order by source) as rn
       from stg_corona_obpm_utils_enrich a)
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
,'daily_trn_step2_enrich'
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
  ,'daily_trn_step2_enrich'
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
  ,'daily_trn_step2_enrich'
  ,pdate
  ,wmesaj
  ,puser
  ,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
  ,'');

  return wmesaj;

end daily_trn_step2_enrich;
-----------------------------

/
