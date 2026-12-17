--------------------------------------------------------
--  DDL for Function ACCOUNTS_SET_03012024
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."ACCOUNTS_SET_03012024" (pidproces in out number --trebuie 202537
                      , pdate in out date--null
                      , puser in varchar2--admin
                      , pbranch in varchar2--null
                      , prun_type in varchar2--batch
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

if pidproces is null then
 select bv_processes_sq.nextval into pidproces  from dual;
end if;
pidproces:=202537;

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

if prun_type='batch' then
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

------------------------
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


EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML' ;


if prun_type='batch' then

    --###### CHECK
    --Merge de la 2013
    merge /*+ parallel */ into bv_casa_account_set a
    using(
        select * from (
              select brn,acc,cont.prod, cond_key, ccy, ude_id, ude_eff_dt, amt, rate, rate_code, ude_dt, rate_dt, ude_variance,row_number() over (partition by brn,acc,cond_key order by ude_eff_dt desc) as r--last rate order by eff dt desc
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


--##### CHECK NU STIU CUM A MERS PROCESUL DE CHARGE....NU MAI TREBUIE IAR??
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

--#### CHECK LA FINAL PUNE 0 SI STATUS 3, SA INCEAPA CLASA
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

end accounts_set_03012024;

/
