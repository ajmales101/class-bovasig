--------------------------------------------------------
--  DDL for Function DAILY_TRN_STEP1_ENRICH
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."DAILY_TRN_STEP1_ENRICH" (pidproces in out number, pdate in date, puser in varchar2, pbranch in varchar2)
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


--pdate:=pdate-1; --doar se afiseaza in bv_run_log, nu se foloseste in alta parte, si este data bancara-1
--(sa fie aceeasi data bancara la toate procesele la o rulare)

message_log
(pidproces
,1 --info
,'daily_trn_step1_enrich'
,pdate
,'Start'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');



--pas3: truncate STG_TRN_DAILY_LOG_enrich (structura ca stg_transactions, contine tranzactiile din ziua curenta)
sqlstmt:='truncate table STG_TRN_DAILY_LOG_enrich';
execute immediate sqlstmt;

sqlstmt:='truncate table STG_TRN_DAILY_NONUQ_enrich';
execute immediate sqlstmt;

sqlstmt:='truncate table stg_distinct_trn_ref_no';
execute immediate sqlstmt;


insert into stg_distinct_trn_ref_no
select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_actb_trn_log_enriched
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$');

commit;

message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'START:Insert into STG_TRN_DAILY_NONUQ_enrich'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

--pas4: insertul in STG_TRN_DAILY_LOG_enrich
--INSERT INTO STG_TRN_DAILY_LOG_enrich modificat Victor CREQ- 639 removed the Unique Key. than insert back in stg_trn_daily_log
INSERT /*+ APPEND NOLOGGING */ INTO STG_TRN_DAILY_NONUQ_enrich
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
  where ude_id='INTEREST_RATE'),  --adaugat 10.10.2019 pentru CUAT-608 si 1801
 --am creat o noua coloana cu urmatoare ude_eff_dt si cand iau linia din tabel, trebuie ca value_dt sa fie intre ude_eff_dt si urm valoare
 --dar strict mai mare decat ude_eff_dt (linia cu cea mai mare ude_eff_dt, dar ude_eff_dt < value_date!)
prd_code as (select product_code from fcbov.CSTM_PRODUCT
         WHERE MODULE in ('SI') AND RECORD_STAT='O' AND AUTH_STAT ='A'),

prd_code_2 as (SELECT PRODUCT_CODE FROM fcbov.CSTM_PRODUCT
         WHERE MODULE = 'CG' AND PRODUCT_TYPE = 'OC' AND RECORD_STAT='O' AND AUTH_STAT ='A'),

prd_code_3 as (select product_code from fcbov.CSTM_PRODUCT
         WHERE MODULE in ('FT') AND RECORD_STAT='O' AND AUTH_STAT ='A')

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
       when dl.product in (select product_code from prd_code) and dl.trn_code='N01'
            then nvl(ISTBS_CONTRACTIS_ex.ex_rate, rtl.EXCH_RATE) --pentru CUAT-792
       when dl.product in (select product_code from prd_code)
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
    when dl.product in (SELECT PRODUCT_CODE FROM prd_code_2) and dl.drcr_ind='C'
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
and exists( select 1 from stg_actb_trn_log_enriched pp -- fcbov.actb_daily_log@fcrptprd pp
    where dl.ac_no=pp.ac_no
    and pp.value_dt<>ictm.int_start_date
    AND TO_CHAR(pp.value_dt,'DD/MM/YYYY')=TO_CHAR(dl.value_dt,'DD/MM/YYYY')
    and pp.trn_code='ITS'
    and dl.lcy_amount=pp.lcy_amount
    and pp.drcr_ind='C')
    /* Anna-Maria*/
and not exists (select 1 from stg_actb_trn_log_enriched pp -- fcbov.actb_daily_log@fcrptprd pp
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
    AND   exists (SELECT a.ac_no FROM stg_actb_trn_log_enriched a --fcbov.actb_daily_log@ a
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
  when dl.product in (select product_code from prd_code_3)
       and  drcr_ind='D' then FTTBS_CONTRACT_MASTER.cr_account --pentru CUAT-333
  when dl.product in (select product_code from prd_code_3)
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
FROM stg_actb_trn_log_enriched dl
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
and PSTB_OUT_TXN.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PSTB_OUT_TXN.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PSTB_IN_ISO_TXN.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PSTB_IN_ISO_TXN.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PATB_OUT_TXN.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PCTB_IN_TXN.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and TX.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PXTB_IN_TXN.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PATB_IN_TXN.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
 and PXTB_OUT_TXN.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PBTB_TXN.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PBTB_TXN.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PATB_OUT_RETURN_TXN.return_txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PATB_IN_RETURN_TXN.RETURN_TXN_REF_NO in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PCTB_IN_RETURN_TXN.RETURN_REF_NO in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PCTB_OUT_REVERSE.REVERSE_REF_NO  in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PCTB_IN_REFUND.REFUND_REF_NO  in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
and PCTB_OUT_REFUND.REFUND_REF_NO  in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
  and PCTB_OUT_REJECT_TXN.reject_ref_no in   (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
     AND pftb_in_txn.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )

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
    AND pftb_out_txn.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
    AND a.return_txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
    AND a.return_txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
,'END:Insert into STG_TRN_DAILY_NONUQ_enrich'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

-- unicity

insert into STG_TRN_DAILY_LOG_enrich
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
from STG_TRN_DAILY_NONUQ_enrich a
) where rn=1;

commit;


message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'START:Merge1 into STG_TRN_DAILY_LOG_enrich'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

merge into STG_TRN_DAILY_LOG_enrich t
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
,'END:Merge1 into STG_TRN_DAILY_LOG_enrich'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

--populare account_designation cu ac_desc
merge into STG_TRN_DAILY_LOG_enrich trn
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
,'START:Merge2 into STG_TRN_DAILY_LOG_enrich'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

--populare account_designation cu other_account
merge into STG_TRN_DAILY_LOG_enrich trn --modificat 05.02.2020 -> am adaugat @fcrptprd la tabelul fcbov.sttm_cust_account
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
,'END:Merge2 into STG_TRN_DAILY_LOG_enrich'
,puser
,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
,'');

--pas 4.2 truncate si populare tabel stg_stmt_utility_details (detalii conturi utility)
sqlstmt:='truncate table STG_STMT_UTILITY_DETAILS_enrich';
execute immediate sqlstmt;

sqlstmt:='truncate table STG_OBPM_UTILITY_DETAILS_enrich';
execute immediate sqlstmt;

EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML';
EXECUTE IMMEDIATE 'alter session set optimizer_features_enable=''11.2.0.4''';

------------------------------------------------------------------------
message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'START:Insert into STG_OBPM_UTILITY_DETAILS_enrich'
,puser
,'batch'
,'');

insert into STG_OBPM_UTILITY_DETAILS_enrich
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
and a.txn_ref_no in (select trn_ref_no_num from stg_distinct_trn_ref_no )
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
,'END:Insert into STG_OBPM_UTILITY_DETAILS_enrich'
,puser
,'batch'
,'');


message_log
(pidproces
,1 --info
,'get_daily_log'
,pdate
,'START:Insert into STG_STMT_UTILITY_DETAILS_enrich'
,puser
,'batch'
,'');

--4/25/2021 added hints (PARALLEL + append nologging) when inserting into the STG_STMT_UTILITY_DETAILS table, because the eod process got stuck.
insert into STG_STMT_UTILITY_DETAILS_enrich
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
from fcbov.pctb_contract_master a, STG_TRN_DAILY_LOG_enrich b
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
STG_TRN_DAILY_LOG_enrich b
inner join STG_OBPM_UTILITY_DETAILS_enrich a on (b.trn_ref_no = a.txn_ref_no)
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
                 from STG_TRN_DAILY_LOG_enrich e,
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
                 fcbov.detb_rtl_teller casa,
                 fcbov.sttm_cust_account custacc,
                 fcbov.sttm_customer cust
       where e.trn_dt=pdate
       and p1.xref=e.EXTERNAL_REF_NO
       and casa.xref=e.EXTERNAL_REF_NO
       and casa.record_stat='A'
       AND casa.auth_stat='A'
       and p1.cust_ac_no=custacc.cust_ac_no
       and cust.customer_no=custacc.cust_no
       and p1.xref=e.EXTERNAL_REF_NO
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
STG_TRN_DAILY_LOG_enrich e,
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
fcbov.sttm_customer cust
where (1=1)
and e.trn_dt=pdate
and p1.xref=e.EXTERNAL_REF_NO
and a.xref=e.EXTERNAL_REF_NO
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
                      STG_TRN_DAILY_LOG_enrich dlog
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
,'END:Insert into STG_STMT_UTILITY_DETAILS_enrich'
,puser
,'batch'
,'');

--populare coloane detalii
merge into STG_TRN_DAILY_LOG_enrich t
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
from STG_STMT_UTILITY_DETAILS_enrich t
left join (select field_val,ac_entry_sr_no from STG_STMT_UTILITY_DETAILS_enrich where field_position=1 )t1 on (t.ac_entry_sr_no=t1.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from STG_STMT_UTILITY_DETAILS_enrich where field_position=2 )t2 on (t.ac_entry_sr_no=t2.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from STG_STMT_UTILITY_DETAILS_enrich where field_position=3 )t3 on (t.ac_entry_sr_no=t3.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from STG_STMT_UTILITY_DETAILS_enrich where field_position=4 )t4 on (t.ac_entry_sr_no=t4.ac_entry_sr_no)
left join (select field_val,ac_entry_sr_no from STG_STMT_UTILITY_DETAILS_enrich where field_position=5 )t5 on (t.ac_entry_sr_no=t5.ac_entry_sr_no)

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
,'daily_trn_step1_enrich'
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
  ,'daily_trn_step1_enrich'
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
  ,'daily_trn_step1_enrich'
  ,pdate
  ,wmesaj
  ,puser
  ,'batch' --run_type -- adaugat 24.05.2021 pt CREQ-541
  ,'');

  return wmesaj;

end daily_trn_step1_enrich;
-----------------------------

/
