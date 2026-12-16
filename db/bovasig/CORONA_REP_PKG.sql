--------------------------------------------------------
--  DDL for Package Body CORONA_REP_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."CORONA_REP_PKG" is

/*
modificat 03.06.2022 pentru CREQ-695 si CREQ-703
-am adaugat un left join cu phbov.PXTB_OUT_TXN@phub la popularea tabelei stg_corona_transactions
*/

function corona_set(pidproces in number)--### Totimpu o sa i se dea id, si daca e manual sau automat
RETURN varchar2 is
--### Automat se face la EOD,cu pdate=prev_working_day
--### Manual se face la orice PDATE din interfata web
--### Generarea are loc BATCH la EOD si acum si manual
--###Clasa java ruleaza daca i se da un id, daca nu cauta ea un proces de executat, ii ia id-ul si il da pachetului

wmesaj varchar2(4000);
exceptie exception;
sqlstmt varchar2(4000);
wbranch varchar2(10);

wsttm_dates fcbov.sttm_dates%rowtype;
wdataprec date;

wdata date;
ii number;
wcnt number;

wproces bv_processes%rowtype;--### Tabel cu toate procesele (toate programele)
wsystemparams bovsecurity.bv_system_parameters%rowtype;

begin

--## DATE PROCES
begin
   select * into wproces from bv_processes a
   where a.pr_id=pidproces;
   exception
   when no_data_found then
        wmesaj:='Process does not exist:'||pidproces||'!';
   raise exceptie;
end;
----wproces.pr_bank_date;
--### Doar aici se face 2, pachet apelat de clasa daca nu mai e alt proces cu status 2
update bv_processes set pr_started=sysdate,pr_status=2 where pr_id=pidproces;
commit;
--### Se face 3 cand da eroare in pachet sau cand se termina pachetul sau eroare in java

begin
  select * into wsystemparams from bovsecurity.bv_system_parameters a;
  exception
   when no_data_found then
        wmesaj:='System parameters do not exist!';
   raise exceptie;
end;
if wsystemparams.system_type<>'DEV' then
  if wsystemparams.system_type<>'TEST' and wsystemparams.system_type<>'PROD' and wsystemparams.system_type<>'UAT'
    and wsystemparams.system_type<>'DEV' then
     wmesaj:='System type is not TEST,PROD,UAT,DEV!';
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
end if;


--### La fiecare rulare sterge tabele, cand e inserat un proces se verifica asta
execute immediate  'truncate table corona_account_set';
message_log
(pidproces
,1  --info
,'corona_rep_pkg.corona_set'
,wproces.pr_bank_date
,'Start with parameters pidproces='||to_char(pidproces) ||' and pdate='||to_char(wproces.pr_bank_date,'dd/mm/yyyy')
,wproces.pr_created_by
,'batch'
,null);


sqlstmt:='truncate table STG_CORONA_FTR_DATE';
execute immediate sqlstmt;

/*insert into stg_corona_ftr_date(ac_no, branch_code, trn_ftr_date, created_by, date_created, process_number)
(select ac_no, branch_code, min(trn_dt) as ftr_date, wproces.pr_created_by, sysdate, pidproces  from
bv_ALL_AC_ENTRIES trn
where (1=1)
and dont_showin_stmt='N'
--and ACVW_ALL_AC_ENTRIES.IC_BAL_INCLUSION='Y'
and --and  ac_branch=wbranch--conditie wbranch
(1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end)
group by ac_no, branch_code);
commit;*/

--### INSERT IN CORONA_ACCOUNT_SET ( ESTE GOL)
merge into corona_account_set a
using
(select ac.BRANCH_CODE
, cor.account_number
, cor.export_type
, ac.AC_DESC
, ac.CUST_NO
, ac.CCY
, ac.RECORD_STAT
, nvl(ac.ACY_CURR_BALANCE,0) as ACY_CURR_BALANCE
, wproces.pr_bank_date  as data_bancara --accset_bank_date
, ac.ac_open_date
--DIANA 02.09.2019, nvl(ftr.trn_ftr_date,d.prev_working_day-1) as trn_ftr_date
,wproces.pr_bank_date as trn_ftr_date
, cor.file_name  file_name--### daca vor business day atasat la nume ||'_'||pdate
,ac.account_class
,wproces.pr_bank_date
from CORONA_PARAM_FILES cor --### DIN UPLOAD--conditie w branch
inner join fcbov.sttm_cust_account@fcrptprd ac on (--ac.branch_code=wbranch
(1=case when wbranch is null then 1
            when wbranch is not null and ac.branch_code=wbranch then 1
            else 0 end)--(wbranch is null or (ac.branch_code=wbranch))--###New
and ac.cust_ac_no=cor.account_number)
--inner join fcbov.sttm_dates d on d.branch_code=ac.BRANCH_CODE --fcbov.sttm_dates@fcrptprd
----DIANA 02.09.2019-left join stg_corona_ftr_date ftr on ftr.ac_no=ac.cust_ac_no
--Requirement:It also needs to cater for additional accounts/files that might be required in the future.
--### ruleaza si pentru ce a fost uploadat (Additional accounts/files that may be defined in the future on a parameterical basis)
)baza
on (baza.account_number=a.cust_ac_no)
when matched then update --### NU O SA SE INTAMPLE NICIODATA CA DAM TRUNCATE?
set
--branch_code=baza.branch_code,
--cust_ac_no=baza.account_number,
export_type=baza.export_type,
ac_desc=baza.ac_desc,
cust_no=baza.cust_no,
ccy=baza.ccy,
record_stat=baza.RECORD_STAT,
--accset_initial_balance=,
acy_curr_balance=baza.acy_curr_balance,
accset_last_stmt_date=case when baza.ac_open_date>=baza.data_bancara-1 --data precedenta
  and accset_last_stmt_date=baza.data_bancara-1
  then baza.ac_open_date-1
  else accset_last_stmt_date end, --accset_last_stmt_date
--accset_last_stmt_number,
accset_bank_date=baza.data_bancara,--data bancara
accset_date_created=sysdate,
accset_created_by=wproces.pr_created_by,
--accset_date_updated,
--accset_updated_by,
current_status_flag='Y',
future_trn_flag='N',
a.file_name=baza.file_name,
a.current_banking_date=wproces.pr_bank_date
when not matched then
insert (--### Insert Corona acc set
branch_code,
cust_ac_no,
export_type,
ac_desc,
cust_no,
ccy,
record_stat,
--accset_initial_balance,
acy_curr_balance,
accset_last_stmt_date,
accset_last_stmt_number,
accset_bank_date,
accset_date_created,
accset_created_by,
--accset_date_updated,
--accset_updated_by,
current_status_flag,
future_trn_flag,
file_name,
account_class,
CURRENT_BANKING_DATE
)
values
(
baza.branch_code,
baza.account_number,
baza.export_type,
baza.ac_desc,
baza.cust_no,
baza.ccy,
baza.RECORD_STAT,
baza.acy_curr_balance,
baza.data_bancara,
/*case when baza.ac_open_date>=baza.data_bancara-1 then baza.ac_open_date-1
else baza.trn_ftr_date-1 end, --accset_last_stmt_date*/
0, --accset_last_stmt_number
baza.data_bancara, --accset_bank_date
sysdate,
wproces.pr_created_by,
'Y', -- current_status_flag
'N', -- future_trn_flag
baza.file_name,
baza.account_class,
wproces.pr_bank_date
);
commit;

-------------------------------------
 merge into corona_account_set a
    using(
    select ac_no, count(*) nrtrn/*,branch_code*/ from (--@@@Modificare1.3 Am scos branch code de peste tot din select
    select ac_no, trn_dt/*, stm.branch_code*/ from--@@@Modificare1.3 Am scos branch code de peste tot din select
    (select cust_ac_no, accset_last_stmt_date/*, branch_code*/--@@@ ?--@@@Modificare1.3 Am scos branch code de peste tot din select
    from bv_casa_account_set ) acc,
    (select ac_no, /*branch_code,*/ TRN_DT--@@@Modificare1.3 Am scos branch code de peste tot din select
    from bv_all_ac_entries a
    where (1=1)
    --and deleted_stat='D'
    and dont_showin_stmt='N' ) stm
    where (1=1)
    and acc.cust_ac_no=stm.ac_no--@@@Modificare1 2/3/2020: and acc.branch_code=stm.branch_code
    and stm.trn_dt > acc.accset_last_stmt_date
    ) group by ac_no--@@@Modificare1.1 , branch_code
    ) baza
    on (a.cust_ac_no=baza.ac_no /*@@@Modificare1.2 and a.branch_code=baza.branch_code*/ and a.current_status_flag='Y')
    when matched then update
    set a.future_trn_flag='Y';

    commit;
---------------------------------------------
---------CORONA utilities
/*
execute immediate 'truncate table stg_corona_utility';

INSERT INTO stg_corona_utility(account_number,

branch_code,
drcr_ind,
trn_dt,
amount,
ccy,
maker_id,
utility_payment_fields,
trn_ref,
created_by,
date_created,
contract
)

select
account_number ,

txn_branch,
DRCR_IND,
trn_date,
amount,
ccy,
maker_id,
substr(LISTAGG(UTILITY_PAYMENT_FIELDS) WITHIN GROUP (ORDER BY field_position ASC) ,1,400)--OVER (TRN_SR_NO)
,trn_ref  TRN_ref,
nvl(wproces.pr_created_by,'admin'),sysdate,contract

 from(

select distinct p3.cust_ac_no account_number ,
p3.txn_branch txn_branch,
decode(drcr,'D','-','+') DRCR_IND,
p3.trn_date trn_date,
-- txn_amount
trim(to_char(nvl(p3.txn_amount,0),999999999.99)) amount,
 ccy,
 p3.maker_id maker_id,
  RPAD(substr(nvl(p3.field_val,' '),1,100),100,' ') UTILITY_PAYMENT_FIELDS,
   trnref trn_ref,
p3.xref contract ,field_position

from
(  -- RT data
select  p1.cust_ac_no,
p1.xref,
p1.trn_date,
casa.txn_amount txn_amount,
casa.txn_branch txn_branch,
p1.field_val,
p1.field_position field_position,
field_name,
casa.maker_id,
cust.full_name  ,type_field
,casa.trn_ref_no trnref,casa.txn_ccy ccy, 'C' drcr
                 from
                 (
                 select a.cust_ac_no cust_ac_no,a.xref xref,a.trn_date trn_date,
                 a.num_field_name field_name,to_char(a.num_field_val) field_val,
                 b.template_name template_name,c.field_position field_position,'Num' type_field
                 from fcbov.sttm_template_num_rt_ee_cu@fcrptprd a
                     , fcbov.sttm_cust_account_custom@fcrptprd b
                     , fcbov.STTM_TEMPLATE_NUM_EE_CU@fcrptprd c
                 where a.cust_ac_no=b.cust_ac_no
                 and b.template_name=c.template_name
                 and a.num_field_name=c.field_name
                 union all
                 select a.cust_ac_no cust_ac_no,a.xref xref,a.trn_date trn_date,
                 a.text_field_name field_name,a.text_field_val field_val,
                 b.template_name template_name,c.field_position field_position,'Text' type_field
                 from fcbov.STTM_TEMPLATE_TEXT_RT_EE_CU@fcrptprd a
                 , fcbov.sttm_cust_account_custom@fcrptprd b
                 , fcbov.STTM_TEMPLATE_text_EE_CU@fcrptprd c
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
                 from fcbov.STTM_TEMPLATE_DATE_RT_EE_CU@fcrptprd a
                 , fcbov.sttm_cust_account_custom@fcrptprd b
                 , fcbov.STTM_TEMPLATE_date_EE_CU@fcrptprd c
                 where a.cust_ac_no=b.cust_ac_no
                 and b.template_name=c.template_name
                 and a.date_field_name=c.field_name
                 ) p1,
                 fcbov.detb_rtl_teller@fcrptprd casa
                 ,fcbov.sttm_customer@fcrptprd cust
                 ,fcbov.sttm_cust_account@fcrptprd custacc
                 ,fcbov.sttm_dates@fcrptprd dates

       where p1.xref=casa.xref and casa.record_stat='A' AND casa.auth_stat='A'
          and p1.cust_ac_no=custacc.cust_ac_no and cust.customer_no=custacc.cust_no and p1.trn_date=dates.today
          and casa.txn_branch=dates.branch_code

UNION ALL

-- SITB data
select p2.cust_ac_no,p2.xref,dlog.trn_dt trn_date,
decode(dlog.ac_ccy,'EUR',dlog.lcy_amount,dlog.fcy_amount) txn_amount,
substr(p2.xref,1,3) txn_branch,--p1.field_name,
p2.field_val,--p1.template_name,
p2.field_position,--p1.type_field,
field_name,
dlog.user_id maker_id,cl.full_name  ,type_field
,dlog.trn_ref_no trnref,dlog.ac_ccy ccy, dlog.drcr_ind drcr
from
                 (select a.cust_ac_no cust_ac_no,a.contract_ref_no xref,a.text_field_name field_name,
                 a.text_field_val field_val,b.template_name template_name,c.field_position field_position,'Text' type_field
                 from fcbov.SITB_TEMPLATE_TEXT_EE_CU@fcrptprd a
                 , fcbov.sttm_cust_account_custom@fcrptprd b
                 , fcbov.STTM_TEMPLATE_text_EE_CU@fcrptprd c
                      where a.cust_ac_no=b.cust_ac_no
                      and b.template_name=c.template_name
                      and a.text_field_name=c.field_name
                      and a.event_seq_no=(select max(event_seq_no) from fcbov.SITB_TEMPLATE_TEXT_EE_CU where a.cust_ac_no=cust_ac_no and a.text_field_name=text_field_name)
                      union all
                      select a.cust_ac_no cust_ac_no,a.contract_ref_no xref,a.num_field_name field_name,
                      to_char(a.num_field_val) field_val,b.template_name template_name,c.field_position field_position,'Num' type_field
                      from fcbov.SITB_TEMPLATE_NUM_EE_CU@fcrptprd a
                      , fcbov.sttm_cust_account_custom@fcrptprd b
                      , fcbov.STTM_TEMPLATE_NUM_EE_CU@fcrptprd c
                      where a.cust_ac_no=b.cust_ac_no
                      and b.template_name=c.template_name
                      and a.num_field_name=c.field_name
                      and a.event_seq_no=(select max(event_seq_no)
                      from fcbov.SITB_TEMPLATE_NUM_EE_CU@fcrptprd where a.cust_ac_no=cust_ac_no and a.num_field_name=num_field_name)
                      union all
                      select a.cust_ac_no cust_ac_no,a.contract_ref_no xref,a.date_field_name field_name,
                      to_char(a.date_field_val,'dd/mm/yyyy') field_val,b.template_name template_name,c.field_position field_position,'Date' type_field
                      from fcbov.SITB_TEMPLATE_DATE_EE_CU@fcrptprd a
                      , fcbov.sttm_cust_account_custom@fcrptprd b
                      , fcbov.STTM_TEMPLATE_DATE_EE_CU@fcrptprd c
                      where a.cust_ac_no=b.cust_ac_no
                      and b.template_name=c.template_name
                      and a.date_field_name=c.field_name
                      and a.event_seq_no=(select max(event_seq_no)
                      from fcbov.SITB_TEMPLATE_DATE_EE_CU@fcrptprd where a.cust_ac_no=cust_ac_no and a.date_field_name=date_field_name)
                      ) p2,
                      fcbov.sttm_customer cl,
                      fcbov.sttm_cust_account acc,
                      fcbov.actb_daily_log dlog
                      where p2.xref=dlog.trn_ref_no
                      and p2.cust_ac_no=dlog.ac_no
                      and p2.cust_ac_no=acc.cust_ac_no
                      and cl.customer_no=acc.cust_no
                      and dlog.auth_stat='A'  -- for actb_daily_log



) p3
where field_position<=4
) group by account_number ,
txn_branch,
DRCR_IND,
trn_date,
amount,
ccy,
maker_id
,TRN_REF,
nvl(wproces.pr_created_by,'admin'),sysdate,contract

;
  commit;

*/
---------------------------------------
execute immediate 'truncate table bovasig.stg_corona_transactions';

INSERT INTO bovasig.stg_corona_transactions(ac_no, --trebuie verificat pe proceste nr de cont, sa nu vina acelasi cont de 2 ori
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
by_order_of2
--payment_details1,
--by_order_of1,
--ult_beneficiary1,
--payment_details2,
--by_order_of2,
--ult_beneficiary2,
--payment_details3,
--by_order_of3,
--ult_beneficiary3,
--payment_details4,
--by_order_of4,
--ult_beneficiary4,
,util_details1
,util_details2
,util_details3
,util_details4,
created_by,
date_created,
process_number,
cheque_number,
future_trn_flag,
user_id,
benef_name,
details2, --CPRD-12473 28.02.2025 Doru 
details3, --CPRD-12473 28.02.2025 Doru
details4  --CPRD-12473 28.02.2025 Doru
)
select ALL_AC_ENTRIES.ac_no
, corona_account_set.Branch_Code
, ALL_AC_ENTRIES.module
, ALL_AC_ENTRIES.TRN_REF_NO
, ALL_AC_ENTRIES.AC_ENTRY_SR_NO
, ALL_AC_ENTRIES.AC_CCY
, ALL_AC_ENTRIES.TRN_CODE
, ALL_AC_ENTRIES.TRN_DT
, ALL_AC_ENTRIES.VALUE_DT
, case when ALL_AC_ENTRIES.AC_CCY='EUR' then ALL_AC_ENTRIES.LCY_AMOUNT
       else  ALL_AC_ENTRIES.FCY_AMOUNT end
, ALL_AC_ENTRIES.LCY_AMOUNT
, ALL_AC_ENTRIES.DRCR_IND
, ALL_AC_ENTRIES.EXTERNAL_REF_NO
, ALL_AC_ENTRIES.TXN_ACC
, ALL_AC_ENTRIES.TXN_CCY
, ALL_AC_ENTRIES.TXN_AMOUNT
, ALL_AC_ENTRIES.OFS_ACC
, ALL_AC_ENTRIES.OFS_CCY
, ALL_AC_ENTRIES.OFS_AMOUNT
, ALL_AC_ENTRIES.EXCH_RATE
, REPLACE(REPLACE( ---t.narrative
case when ALL_AC_ENTRIES.module='DE' and corona_account_set.account_class='OFF566'
  then nvl(text.addl_text,ALL_AC_ENTRIES.NARRATIVE)
else ALL_AC_ENTRIES.NARRATIVE end , CHR(10) ), CHR(13)) narrative
, ALL_AC_ENTRIES.TRN_DESC
--, nvl(ALL_AC_ENTRIES.ft_payment_details1, p.PAYMENT_DETAILS1) --modificat 03.06.2022
, nvl(p.PAYMENT_DETAILS1, ALL_AC_ENTRIES.final_details3) --modificat 19.04.2023 CPRD-7583
--, FTTBS_CONTRACT_MASTER.payment_details1
--, FTTBS_CONTRACT_MASTER.by_order_of1
--, FTTBS_CONTRACT_MASTER.ult_beneficiary1
--, FTTBS_CONTRACT_MASTER.payment_details2
, nvl(FTTBS_CONTRACT_MASTER.by_order_of2, p.ORDERING_CUSTOMER2) --modificat 03.06.2022
--, FTTBS_CONTRACT_MASTER.ult_beneficiary2
--, FTTBS_CONTRACT_MASTER.payment_details3
--, FTTBS_CONTRACT_MASTER.by_order_of3
--, FTTBS_CONTRACT_MASTER.ult_beneficiary3
--, FTTBS_CONTRACT_MASTER.payment_details4
--, FTTBS_CONTRACT_MASTER.by_order_of4
--, FTTBS_CONTRACT_MASTER.ult_beneficiary4
,util_details1
,util_details2
,util_details3
,util_details4
, wproces.pr_created_by
, sysdate
, pidproces
, ALL_AC_ENTRIES.cheque_number --chq number
, case when ALL_AC_ENTRIES.trn_dt> corona_account_set.accset_bank_date then 'Y' else 'N' end as future_trn_flag
,user_id
,substr(benef.benef_name,1,250)
,ALL_AC_ENTRIES.details2 --CPRD-12473 28.02.2025 Doru
,ALL_AC_ENTRIES.details3 --CPRD-12473 28.02.2025 Doru
,ALL_AC_ENTRIES.details4 --CPRD-12473 28.02.2025 Doru
FROM bv_all_ac_entries ALL_AC_ENTRIES
----Left join FCBOV.STTM_TRN_CODE@fcrptprd  ON (STTM_TRN_CODE.TRN_CODE=ALL_AC_ENTRIES.TRN_CODE)
----Left join FCBOV.DETB_RTL_TELLER@fcrptprd ON (ALL_AC_ENTRIES.TRN_REF_NO=DETB_RTL_TELLER.TRN_REF_NO)
Left join (select * from (select c.*,row_number() over (partition by contract_ref_no order by event_seq_no desc) rn
      from FCBOV.FTTBS_CONTRACT_MASTER  c) where rn=1
      )FTTBS_CONTRACT_MASTER on (FTTBS_CONTRACT_MASTER.contract_ref_no=ALL_AC_ENTRIES.TRN_REF_NO
      and ALL_AC_ENTRIES.module='FT')
inner join corona_account_set ON ALL_AC_ENTRIES.ac_no=corona_account_set.cust_ac_no
--@@@Modificare2 and corona_account_set.branch_code=ALL_AC_ENTRIES.branch_code
left join phbov.PXTB_OUT_TXN@phub p on (all_ac_entries.trn_ref_no = to_char(p.txn_ref_no) and all_ac_entries.ac_no=p.DR_AC_NO
          and all_ac_entries.branch_code=p.DR_AC_BRN) --adaugat 03.06.2022 - pentru CREQ-695 si CREQ-703
---17.03.2020 - CPRD181
/*Left join (select reference_no,ac_gl_no,amount,ccy,dr_cr,addl_text
          from (select reference_no,ac_gl_no,amount,ccy,dr_cr,addl_text, row_number()
                       over (partition by reference_no,ac_gl_no,amount,ccy,dr_cr order by serial_no desc) as rn
                   from FCBOV.DETB_JRNL_TXN_DETAIL
              ) where rn=1
          ) de on (ALL_AC_ENTRIES.trn_ref_no=de.reference_no and ALL_AC_ENTRIES.ac_no=de.ac_gl_no
                   and ALL_AC_ENTRIES.drcr_ind=de.dr_cr
                   and ALL_AC_ENTRIES.fcy_amount=de.amount and ALL_AC_ENTRIES.ac_ccy=de.ccy )*/

left join (select reference_no,evnt_seq_no,addl_text from FCBOV.cstb_addl_text  ) text
                              on (ALL_AC_ENTRIES.trn_ref_no=text.reference_no
                                  and ALL_AC_ENTRIES.event_sr_no=text.evnt_seq_no )
Left join  (select contract_ref_no,benef_name
          from (select contract_ref_no,benef_name, row_number()
                       over (partition by contract_ref_no,benef_name order by version_no,event_seq_no desc) as rn
                   from fcbov.ISTM_INSTR_TXN
              ) where rn=1) benef
              on (ALL_AC_ENTRIES.trn_ref_no=benef.contract_ref_no)
WHERE  (1=1)
and dont_showin_stmt='N' and ALL_AC_ENTRIES.event_code<>'REVL'
and (ALL_AC_ENTRIES.trn_dt >= corona_account_set.accset_last_stmt_date)
and corona_account_set.current_status_flag='Y'
;

commit;



--populare coloana coloane total_cr total_dr
update corona_account_set bv
set total_cr=0,
total_dr=0,
total_ftr_dr=0,
total_ftr_cr=0
where (1=1)
and (1=case when wbranch is null then 1
            when wbranch is not null and branch_code=wbranch then 1
            else 0 end)--(wbranch is null or (branch_code=wbranch))
and current_status_flag='Y';
commit;

merge into corona_account_set bv
using(
select ac_no
,sum(case when future_trn_flag='N' then case when drcr_ind='D'
     then 0 else nvl(fcy_amount,lcy_amount) end else 0 end ) totalCR
,sum(case when future_trn_flag='N' then case when drcr_ind='C'
     then 0 else nvl(fcy_amount,lcy_amount) end else 0 end ) totalDR
,sum(case when future_trn_flag='Y' then case when drcr_ind='D'
     then 0 else nvl(fcy_amount,lcy_amount) end else 0 end ) totalFutureCR
,sum(case when future_trn_flag='Y' then case when drcr_ind='C'
     then 0 else nvl(fcy_amount,lcy_amount) end else 0 end ) totalFutureDR
--,branch_code --@@@Modificare3
from stg_corona_transactions tr
where (1=1)
group by tr.ac_no/*, tr.branch_code*/) baza
on (bv.cust_ac_no=baza.ac_no /*and bv.branch_code=baza.branch_code*/ and bv.current_status_flag='Y')
when matched then update
set
bv.total_cr=nvl(baza.totalCR,0),
bv.total_dr=nvl(baza.totalDR,0),
bv.total_ftr_cr=nvl(totalFutureCR,0),
bv.total_ftr_dr=nvl(totalFutureDR,0);
commit;
--

update corona_account_set a
set a.accset_initial_balance=nvl(a.acy_curr_balance,0) - nvl(a.total_cr,0) + nvl(a.total_dr,0) - nvl(a.total_ftr_cr,0)
                                                       +nvl(a.total_ftr_dr,0)
where (1=1)
and current_status_flag='Y';
commit;

--### Sterge si insereaza in CORONA_STATEMENTS
execute immediate 'truncate table corona_statements';

insert into corona_statements(
COR_ID
,COR_PROCESS
,COR_ACCOUNT_NUMBER
,COR_EXPORT_TYPE
,COR_BRANCH
,COR_STMT_NUMBER
,COR_FILE_NAME
,COR_STATUS
,COR_DATE_FROM
,COR_DATE_TO
,COR_INITIAL_BALANCE
,COR_TOTAL_DR
,COR_TOTAL_CR
,COR_FINAL_BALANCE
,COR_AC_DESC
,IBAN_AC_NO
,CUST_NO
,CCY
,COR_CREATED_BY
,COR_DATE_CREATED
,cor_banking_date--### modificat poate
)
select corona_statements_sq.nextval
,pidproces
,b.cust_ac_no
,b.export_type
,b.branch_code
,nvl(b.accset_last_stmt_number,0) + 1/*cor_stmt_number,*/
,b.file_name||'_'||to_char(accset_bank_date,'yyyymmdd') as file_name--### Aici construieste numele fisierului
,1/*cor_status,*/
,accset_last_stmt_date--+1
, accset_bank_date
,nvl(ACCSET_INITIAL_BALANCE,0) as cor_initial_balance
,nvl(total_dr,0)
,nvl(total_cr,0)
,ACY_CURR_BALANCE -nvl(b.total_ftr_cr,0) + nvl(b.total_ftr_dr,0) as cor_final_balance
,ac_desc
,iban_ac_no
,cust_no
,ccy
,wproces.pr_created_by
,sysdate
,current_banking_date--### poate trebuie pdate
from corona_account_set b where  b.current_status_flag='Y';

commit;

message_log
(pidproces
,1  --info
,'Corona accounts_set'
,wproces.pr_bank_date
,'End'
,wproces.pr_created_by
,'batch'
,null);

------------------------------------------------------------------------------------------

return 'OK';--A DAT BINE

exception
 when exceptie then
 rollback;
 message_log
 (pidproces
 ,2  --error
 ,'corona accounts_set'
 ,wproces.pr_bank_date
 ,wmesaj
 ,wproces.pr_created_by
 ,'batch'
 ,null);

  begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

--### S-A TERMINAT CU ERROARE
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
 ,'corona accounts_set'
 ,wproces.pr_bank_date
 ,wmesaj
 ,wproces.pr_created_by
 ,'batch'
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
return wmesaj;
end corona_set;

--------------------------------------------### Insereaza rand cu rand ce trebuie scris
function corona_files(pidproces in number)
RETURN varchar2 is
--### Si automat si manual dau id,pdate si user

wmesaj varchar2(4000);
exceptie exception;
sqlstmt varchar2(4000);

wsttm_dates fcbov.sttm_dates%rowtype;
wdataprec date;
--wbranch varchar2(10);--###Hardcodat, scoatem branch, nu se mai introduce ;a manual

wdata date;
ii number;
wcnt number;

wproces bv_processes%rowtype;
begin
--wbranch:='300';--### Hardcodat temporar , pt ca am scos branch de la corona

begin
   select * into wproces from bv_processes a
   where a.pr_id=pidproces;
   exception
   when no_data_found then
        wmesaj:='Process does not exist:'||pidproces||'!';
   raise exceptie;
end;



execute immediate 'truncate table stg_corona_trn';
--execute immediate 'truncate table stg_corona_trn_type1';
--execute immediate 'truncate table stg_corona_trn_type3';
--execute immediate 'truncate table stg_corona_trn_type4';


insert into stg_corona_trn
(account_number,
ccy,
statement_date,
amount,
sign,
value_date,
booking_date,
our_reference_1,
thr_reference_1,
our_reference_2,
thr_reference_2,
transaction_type,
user_transaction_type,
funds_code,
department_id,
booking_text_1,
booking_text_2,
trncomment,
category_code_1,
category_code_2,
category_code_3,
ac_entry_sr_no,
export_type
)

select ---TYPE 0
ac_no account_number,
ac_ccy ccy,
to_char(trn_dt,'YYYYMMDD') statement_date,
abs(nvl(ctrn.fcy_amount,0)) amount,
case when nvl(ctrn.fcy_amount,0)>=0 then ctrn.drcr_ind else decode(ctrn.drcr_ind,'D','C','C','D') end sign,
---fcy_amount amount,
---drcr_ind sign,
to_char(trn_dt,'YYYYMMDD') value_date,
to_char(trn_dt,'YYYYMMDD') booking_date,
substrb(nvl(cheque_number,REPLACE(REPLACE( narrative, CHR(10) ), CHR(13) )),1,16) our_reference_1,
substrb(nvl(cheque_number,REPLACE(REPLACE( narrative, CHR(10) ), CHR(13) )),17,16) thr_reference_1,
'' our_reference_2,
'' thr_reference_2,
'' transaction_type,
'' user_transaction_type,
'' funds_code,
branch_code department_id,
substrb(ctrn.branch_code||'-'||ctrn.user_id||'-'||trn_ref_no,1,41) booking_text_1,
substrb(REPLACE(REPLACE( narrative, CHR(10) ), CHR(13) ),1,400) booking_text_2,
benef_name trncomment,
'' category_code_1,
'' category_code_2,
'' category_code_3,
ac_entry_sr_no,'0'
from stg_corona_transactions ctrn,CORONA_STATEMENTS c
where ctrn.ac_no=c.cor_account_number
----de facut data sau process status
and c.cor_export_type=0
and ctrn.future_trn_flag='N'
union all
select ---TYPE 1
ac_no account_number,
ac_ccy ccy,
to_char(ctrn.trn_dt,'YYYYMMDD') statement_date,
abs(nvl(ctrn.fcy_amount,0)) amount,
case when nvl(ctrn.fcy_amount,0)>=0 then ctrn.drcr_ind else decode(ctrn.drcr_ind,'D','C','C','D') end sign,
to_char(ctrn.trn_dt,'YYYYMMDD') value_date,
to_char(ctrn.trn_dt,'YYYYMMDD') booking_date,
substrb(nvl(util_details3,''),1,16) our_reference_1, ---TPP Field 3
'' thr_reference_1,
UPPER(substrb(details1,1,16)) our_reference_2,
'' thr_reference_2,
'' transaction_type,
'' user_transaction_type,
'' funds_code,
'' department_id,
/* comentat CPRD-7583
UPPER(case when module='FT' then substrb(details1,1,41)
  else substrb(nvl(util_details1,''),1,41) end) booking_text_1,-----TPP Field 1
*/
UPPER(case when module='FT' then substrb(details1,1,41)
           when module='PM' and trn_code='F01' then substrb(details1,1,41)
else substrb(nvl(util_details1,''),1,41) end) booking_text_1,-----TPP Field 1 CPRD-7583

substrb(case when ctrn.drcr_ind='D' then 'WITHDRAWAL' else 'DEPOSIT' end ----trn_desc
||'||'
||case when cheque_number is not null then 'CHEQUE'||nvl(cheque_number,'') else '' end
,1,400) booking_text_2,
'' trncomment,
'' category_code_1,
'' category_code_2,
'' category_code_3 ,
ac_entry_sr_no,'1'
from stg_corona_transactions ctrn,CORONA_STATEMENTS c---, stg_corona_utility ut
where ctrn.ac_no=c.cor_account_number
----de facut data sau process status
and c.cor_export_type=1
and ctrn.future_trn_flag='N'
---and ut.trn_ref(+)=ctrn.external_ref_no


---TRN TYPE 3
union all
select
ac_no account_number,
ac_ccy ccy,
to_char(ctrn.trn_dt,'YYYYMMDD') statement_date,
abs(nvl(ctrn.fcy_amount,0)) amount,
case when nvl(ctrn.fcy_amount,0)>=0 then ctrn.drcr_ind else decode(ctrn.drcr_ind,'D','C','C','D') end sign,
---ctrn.fcy_amount amount,
---ctrn.drcr_ind sign,
to_char(ctrn.trn_dt,'YYYYMMDD') value_date,
to_char(ctrn.trn_dt,'YYYYMMDD') booking_date,
substrb(nvl(util_details2,''),1,16)  our_reference_1, --'TPP Field 2'
substrb(nvl(util_details1,''),1,16)  thr_reference_1, --'TPP Field 1'
substrb(nvl(util_details3,''),1,16)  our_reference_2, --'TPP Field 3'
substrb(ctrn.branch_code||ctrn.user_id||trn_ref_no,1,16) thr_reference_2,
'' transaction_type,
'' user_transaction_type,
'' funds_code,
'' department_id,
substrb(nvl(util_details4,''),1,16) booking_text_1, --'TPP Field 4'
substrb(trn_desc||'||'||
nvl(util_details1,'') ||'||'||--- thr_reference_1 --'TPP Field 1'
nvl(util_details2,'') ||'||'|| --- our_reference_1, --'TPP Field 2'
nvl(util_details3,'') ||'||'|| ---our_reference_2, --'TPP Field 3'
nvl(util_details4,'')  --- booking_text_1  --'TPP Field 4'
,1,400) booking_text_2,
substrb(REPLACE(REPLACE( narrative, CHR(10) ), CHR(13) ),250) trncomment,
'' category_code_1,
'' category_code_2,
'' category_code_3 ,
ac_entry_sr_no,'3'
from stg_corona_transactions ctrn,CORONA_STATEMENTS c---, stg_corona_utility ut
where ctrn.ac_no=c.cor_account_number
----de facut data sau process status
and c.cor_export_type=3
and ctrn.future_trn_flag='N'
---and ut.trn_ref(+)=ctrn.external_ref_no
union all---TRN TYPE 4

select
ac_no account_number,
ac_ccy ccy,
to_char(ctrn.trn_dt,'YYYYMMDD') statement_date,
abs(nvl(ctrn.fcy_amount,0)) amount,
case when nvl(ctrn.fcy_amount,0)>=0 then ctrn.drcr_ind else decode(ctrn.drcr_ind,'D','C','C','D') end sign,
to_char(ctrn.trn_dt,'YYYYMMDD') value_date,
to_char(ctrn.trn_dt,'YYYYMMDD') booking_date,
substrb(ctrn.trn_desc,1,16) our_reference_1,
substrb(ctrn.branch_code||ctrn.user_id||trn_ref_no,1,16) thr_reference_1,
'' our_reference_2,
'' thr_reference_2,
'' transaction_type,
'' user_transaction_type,
'' funds_code,
'' department_id,
case when by_order_of2 is not null then
substrb(ctrn.trn_ref_no||REPLACE(REPLACE( by_order_of2, CHR(10) ), CHR(13) ),1,41) --CREQ-289
else substrb(REPLACE(REPLACE( narrative, CHR(10) ), CHR(13) ),1,41) end booking_text_1,
substrb(nvl(custac.cust_no,c.cust_no)||'||'|| ----CIF ---17.03.2020 - CPRD181
coalesce(util_details1,details1,'') ||'||'||--CPRD-12473 28.02.2025 Doru--- thr_reference_1 --'TPP Field 1'
coalesce(util_details2,details2,'') ||'||'||--CPRD-12473 28.02.2025 Doru -- our_reference_1,--'TPP Field 2'
coalesce(util_details3,details3,'') ||'||'||--CPRD-12473 28.02.2025 Doru ---our_reference_2, --'TPP Field 3'
coalesce(util_details4,details4,'') --CPRD-12473 28.02.2025 Doru -- booking_text_1 --'TPP Field 4'
,1,400) booking_text_2,
substrb(REPLACE(REPLACE( narrative, CHR(10) ), CHR(13) ),1,250) trncomment,
'' category_code_1,
'' category_code_2,
'' category_code_3 ,
ac_entry_sr_no,'4'
from stg_corona_transactions ctrn,CORONA_STATEMENTS c---, stg_corona_utility ut
,fcbov.sttm_cust_account custac
where ctrn.ac_no=c.cor_account_number
----de facut data sau process status
and c.cor_export_type=4
and ctrn.future_trn_flag='N'
and custac.cust_ac_no(+)=substr(RPAD(nvl(narrative,'0'),11,' '),1,11)
---and ut.trn_ref(+)=ctrn.external_ref_no

;
commit;






----FISIERE CORONA--------

execute immediate 'truncate table stg_CORONA_OUTPUT_FILES';

insert into stg_CORONA_OUTPUT_FILES(
export_type,
line_type,
banking_date,
account_number,
date_created,
processid_number,
ac_entry_sr_no,
file_line)
select 9999 export_type,
'HEADER' line_type,
wproces.pr_bank_date  banking_date,
'HEADER' account_number,
sysdate date_created,
pidproces processid_number,
0 ac_entry_sr_no,
'CO'||  ----Filler 2
'0'||----Record Id 0 1
'O'|| ---Origin   1
RPAD(' ',60,' ')|| ----Filler  Spaces  60
RPAD('0',22,'0')|| ----Filler  Zeros 22
'0'||  ----Record Id  1
RPAD('CORONA',10,' ')||   -----Application CORONA  10 (value is right-padded with spaces)
RPAD('CS',10,' ')||  -----Platform  CS  10 (value is right-padded with spaces)
'07'||  ---Version 07  2
'00'||  ---Release 00  2
' '|| ---Operation Mode  Space 1
to_char(sysdate,'YYYYMMDD')||  ----Creation Date Current date in the following format:
to_char(sysdate,'HHmiSS')||'00'||
RPAD(' ',896,' ')  file_line
from dual
union all   -----Statement Opening Balance
select 9999 export_type,
'1OPENBAL' line_type,
cor_date_to  banking_date,
cor_account_number account_number,
sysdate date_created,
pidproces processid_number,
0 ac_entry_sr_no,
'CO'|| ---Filler  CO  2
'1'||  ---Record Id 1 1
'O'|| ---Origin  O 1
RPAD('VALLMTMT',11,' ')|| ---Destination Bank ID VALLMTMT  11 (value is right padded with spaces)
RPAD('VALLMTMT',11,' ')|| ----Sender Bank ID  VALLMTMT  11 (value is right padded with spaces)
RPAD(cor_account_number,35,' ')||
RPAD(ccy,3,' ')||
to_char(cor_date_to,'YYYYMMDD')||   -----Statement Date  Current working date in format : YYYYMMDD 8
'00001'||   ----Statement No.
'00001'||  ----Statement Page No.
'0000'||  ---Statement Counter
'1'||  ---Record Id 1 1
to_char(cor_date_to,'YYYYMMDD')||  ---Opening Balance Date  Current working date in format : YYYYMMDD 8
LPAD(trim(to_char(trunc(abs(cor_initial_balance)),'99999999999999')),14,'0')||substr(trim(to_char(abs(cor_initial_balance)-trunc(abs(cor_initial_balance)),'9.9999')),2,4)||----Open bal
case when cor_initial_balance >=0 then RPAD('C',1,' ') else RPAD('D',1,' ') end ||
RPAD(' ',910,' ')  ----Filler  Spaces  910
file_line
from corona_statements cstm


union all  ----- TYPE0,1,3,4
select
export_type,
'2STM' line_type,
to_date(booking_date,'YYYYMMDD')  banking_date,
account_number account_number,
sysdate date_created,
pidproces processid_number,
ac_entry_sr_no,
REPLACE(REPLACE('CO'||
'2'||
'O'||
RPAD('VALLMTMT',11,' ')||
RPAD('VALLMTMT',11,' ')||
RPAD(account_number,35,' ')||
RPAD(ccy,3,' ')||
statement_date||
'00001'||  ---Statement No.
'00001'||  ---Statement Page No.
'0000'||  ---Statement Counter
'2'|| --Record ID
LPAD(trim(to_char(trunc(amount),'99999999999999')),14,'0')||substr(trim(to_char(amount-trunc(amount),'9.9999')),2,4)||----amount
RPAD(sign,2,' ')||
value_date||
booking_date||
RPAD(nvl(our_reference_1,' '),16,' ')||
RPAD(nvl(thr_reference_1,' '),16,' ')||
RPAD(nvl(our_reference_2,' '),16,' ')||
RPAD(nvl(thr_reference_2,' '),16,' ')||
RPAD(nvl(transaction_type,' '),4,' ')||
RPAD(nvl(user_transaction_type,' '),4,' ')||
RPAD(nvl(funds_code,' '),1,' ')||
RPAD(nvl(department_id,' '),5,' ')||
RPAD(nvl(booking_text_1,' '),41,' ')||
RPAD(nvl(booking_text_2,' '),400,' ')||
RPAD(nvl(trncomment,' '),250,' ')||
RPAD(nvl(category_code_1,' '),8,' ')||
RPAD(nvl(category_code_2,' '),8,' ')||
RPAD(nvl(category_code_3,' '),8,' ')||
RPAD(' ',108,' ')
, CHR(10) ), CHR(13) )
file_line
from stg_corona_trn


union all ---Closing balance
select
9999 export_type,
'3CLOSEBAL' line_type,
cor_date_to  banking_date,
cor_account_number account_number,
sysdate date_created,
pidproces processid_number,
0,
'CO'|| --Filler  CO  2
'3'|| --Record Id 3 1
'O'||  ---Origin  O 1
RPAD('VALLMTMT',11,' ')|| --Destination Bank ID VALLMTMT  11 (value is right padded with spaces)
RPAD('VALLMTMT',11,' ')|| ---Sender Bank ID  VALLMTMT  11 (value is right padded with spaces)
RPAD(cor_account_number,35,' ')||
RPAD(ccy,3,' ')||
to_char(cor_date_to,'YYYYMMDD')||  ---Statement Date  Current working date in format : YYYYMMDD 8
'00001'||  ---Statement No. 00001 5
'00001'||  ---Statement Page No.  00001 5
'0000'|| ---Statement Counter 0000  4
'3'||  --Record Id 3 1
to_char(cor_date_to,'YYYYMMDD')|| ----Closing Balance Date  Current working date in format : YYYYMMDD 8
LPAD(trim(to_char(trunc(abs(cor_final_balance)),'99999999999999')),14,'0')||substr(trim(to_char(abs(cor_final_balance)-trunc(abs(cor_final_balance)),'9.9999')),2,4)||----amount
case when cor_final_balance >=0 then RPAD('C',1,' ') else RPAD('D',1,' ') end ||
'00000000'|| ---Closing Available balance date    8
LPAD('0',18,'0')|| --Closing Available Balance Amount  00000000000000  Number (14,4)
' '||--Closing Available Balance Sign  Space 1
LPAD('0',26,'0')||' '||LPAD('0',26,'0')||' '||LPAD('0',26,'0')||' '||LPAD('0',26,'0')||' '||LPAD('0',26,'0')||' '|| ---Filler
RPAD(' ',390,' ')||  ---Account owner information   Spaces  390
RPAD(' ',252,' ')||  ---Message Trailer Spaces  252
RPAD(' ',106,' ') --Filler  Spaces  106
 from corona_statements cstm
;

commit;

update bv_processes a set  a.pr_status=3
where a.pr_id=pidproces;
commit;

wmesaj:='OK';
return wmesaj;

exception
 when exceptie then
 rollback;
 message_log
 (pidproces
 ,2  --error
 ,'corona export type split'
 ,wproces.pr_bank_date
 ,wmesaj
 ,wproces.pr_created_by
 ,'batch'
 ,null);

   begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

 --### UPDATE STATUS 3 LA PROCES DACA EROARE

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
 ,'corona export type split'
 ,wproces.pr_bank_date
 ,wmesaj
 ,wproces.pr_created_by
 ,'batch'
 ,null);

   begin
    select count(*) into wcnt from bv_run_log a
    where (1=1)
    and a.lg_proces=pidproces
    and a.lg_type=2;
  exception
    when others then null;
  end;

  --### UPDATE EROARE
  update bv_processes a set a.pr_errors=wcnt, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces;-- and a.pr_bank_date=pdate;
commit;
return wmesaj;

end corona_files;

----------------------------------------------------------
end CORONA_REP_PKG;

/
