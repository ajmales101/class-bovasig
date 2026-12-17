--------------------------------------------------------
--  DDL for Package Body VAT_REP_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."VAT_REP_PKG" is

function PREPARE_STATEMENTS(pidproces in number) return varchar2
is

wmesaj varchar2(4000);
wproces BV_PROCESSES%rowtype;
exceptie exception;
--plsql_block VARCHAR2(4000);

begin

/*
modificat 16.05.2022 - CREQ-700 - am adaugat @fcrptprd
modificat 14.07.2022 - am adaugat parallel + am scris in log
*/

--Get date process
begin
 select * into wproces from BV_PROCESSES a
 where a.pr_id=pidproces;
 exception
 when no_data_found then
      wmesaj:='Process does not exist:'||pidproces||'!';
 raise exceptie;
end;

message_log
(pidproces
,1  --info
,'VAT_REP_PKG.prepare_statements'
,wproces.pr_bank_date
,'Start'
,wproces.pr_created_by
,wproces.pr_run_type
,null);

--## Update Process
update BV_PROCESSES set pr_started=sysdate,pr_status=2 where pr_id=pidproces;
commit;

--## Stergere, daca se reruleaza procesul
delete from VAT_TRANSACTION_STATEMENT where id_proces=pidproces;
commit;
delete from STG_VAT_TRANSACTIONS where PROCESS_ID=pidproces;
commit;
delete from VAT_STATEMENTS where process_id=pidproces;
commit;

execute immediate 'truncate table bovasig.STG_VAT_BV_ALL_AC_ENTRIES';

execute immediate 'alter session enable parallel dml';



--## Inserare tranzactiile VAT din BV_ALL_AC_ENTRIES_V  (ce se regasesc in FCUBS.VATB_DAILY_LOG@fcrptprd)
insert into STG_VAT_BV_ALL_AC_ENTRIES( --CPRD-7505
 trn_ref_no
,process_id
,ac_entry_sr_no
,event_sr_no
,event
,ac_branch
,ac_no
,ac_ccy
,category
,drcr_ind
,trn_code
,fcy_amount
,exch_rate
,lcy_amount
,trn_dt
,value_dt
,txn_init_date
,amount_tag
,related_account
,related_customer
,related_reference
,mis_head
,mis_flag
,instrument_code
,bank_code
,balance_upd
,auth_stat
,module
,cust_gl
,dly_hist
,financial_cycle
,period_code
,batch_no
,user_id
,curr_no
,print_stat
,auth_id
,glmis_val_upd_flag
,external_ref_no
,dont_showin_stmt
,ic_bal_inclusion
,aml_exception
,ib
,glmis_update_flag
,product_accrual
,orig_pnl_gl
,stmt_dt
,entry_seq_no
,virtual_ac_no
,claim_amount
,grp_ref_no
,save_timestamp
,auth_timestamp
,product_processor
,related_ac_entry_sr_no
,dont_showin_stmt_fee
,product
,date_created
)
select /*+ PARALLEL */
 trn_ref_no
,pidproces
,ac_entry_sr_no
,event_sr_no
,event
,ac_branch
,ac_no
,ac_ccy
,category
,drcr_ind
,trn_code
,fcy_amount
,exch_rate
,lcy_amount
,trn_dt
,value_dt
,txn_init_date
,amount_tag
,related_account
,related_customer
,related_reference
,mis_head
,mis_flag
,instrument_code
,bank_code
,balance_upd
,auth_stat
,module
,cust_gl
,dly_hist
,financial_cycle
,period_code
,batch_no
,user_id
,curr_no
,print_stat
,auth_id
,glmis_val_upd_flag
,external_ref_no
,dont_showin_stmt
,ic_bal_inclusion
,aml_exception
,ib
,glmis_update_flag
,product_accrual
,orig_pnl_gl
,stmt_dt
,entry_seq_no
,virtual_ac_no
,claim_amount
,grp_ref_no
,save_timestamp
,auth_timestamp
,product_processor
,related_ac_entry_sr_no
,dont_showin_stmt_fee
,product
,sysdate
from  BV_ALL_AC_ENTRIES_V
where trn_ref_no in (select trn_ref_no from FCUBS.VATB_DAILY_LOG@fcrptprd);
commit;

message_log
(pidproces
,1  --info
,'VAT_REP_PKG.prepare_statements'
,wproces.pr_bank_date
,'End insert STG_VAT_BV_ALL_AC_ENTRIES'
,wproces.pr_created_by
,wproces.pr_run_type
,null);


--## Inserare toate tranzactiile din VATB_DAILY_LOG la aceasta rulare
insert into STG_VAT_TRANSACTIONS(
TRN_ID,--cheie
PROCESS_ID,--indx
CUST_NO,--indx
INV_TYPE,--indx
INV_RECPT_NO,--indx, Tranzactia este pentru statementul CUST_NO,INV_TYPE,INV_RECPT_NO
AC_ENTRY_SR_NO,
LCY_AMT_EX_VAT,
LCY_AMT_INC_VAT,
LCY_VAT_AMT,
QUANTITY,
TRN_REF_NO,
VAT_RATE,
SERVICE_DATE,
BRANCH_NAME,
CATEGORY_OF_SERVICE,
SERVICE_DESCRIPTION,
CREATED_BY,
DATE_CREATED
)
select /*+ PARALLEL */
VAT_TRN_SQ.NEXTVAL,
pidproces,
t.CUST_NO,
t.INV_TYPE,
t.INV_RECPT_NO,
t.TRN_SERIAL,
t.LCY_AMT_EX_VAT*case when t.INV_TYPE='C' then -1 else 1 end,
t.LCY_AMT_INC_VAT*case when t.INV_TYPE='C' then -1 else 1 end,
t.LCY_VAT_AMT*case when t.INV_TYPE='C' then -1 else 1 end,
t.QUANTITY,
t.TRN_REF_NO,
case when t.LCY_AMT_EX_VAT<>0 then round((t.LCY_VAT_AMT/t.LCY_AMT_EX_VAT),2)*100 else 100 end ||'%' as VAT_RATE,
to_char(t1.TRN_DT,'DD-MM-YYYY') as SERVICE_DATE,
t2.BRANCH_NAME as BRANCH_NAME,--Branch Name
t3.PRODUCT_CODE as CATEGORY_OF_SERVICE,
t3.PRODUCT_DESCRIPTION as DESCRIPTION_OF_SERVICE,
'admin',
sysdate
from FCUBS.VATB_DAILY_LOG@fcrptprd t--Tabel tranzactii vat in momentul rulari
LEFT JOIN STG_VAT_BV_ALL_AC_ENTRIES t1 ON t1.AC_ENTRY_SR_NO=t.TRN_SERIAL--ziua de azi+history
LEFT JOIN FCUBS.STTM_BRANCH@fcrptprd t2 ON t1.AC_BRANCH=t2.BRANCH_CODE--pt branch
LEFT JOIN FCUBS.cstm_product@fcrptprd t3 on t1.PRODUCT=t3.product_code--pt category of service si service description
where
t.INV_STATUS  in ('N','C')
and t.CUST_NO is not null and t.INV_TYPE is not null and t.INV_RECPT_NO is not null;
commit;

message_log
(pidproces
,1  --info
,'VAT_REP_PKG.prepare_statements'
,wproces.pr_bank_date
,'End insert STG_VAT_TRANSACTIONS'
,wproces.pr_created_by
,wproces.pr_run_type
,null);


--### DACA PRODUCT DESCRIPTION A RAMAS NULL ( ASA A ZIS UN INDIAN SA FAC )
merge /*+ PARALLEL */ into STG_VAT_TRANSACTIONS a
using(
SELECT A.ADDL_TEXT,A.REFERENCE_NO FROM FCUBS.CSTB_ADDL_TEXT@fcrptprd A --CPRD-7505
inner join STG_VAT_BV_ALL_AC_ENTRIES B on (A.EVNT_SEQ_NO = B.EVENT_SR_NO and A.REFERENCE_NO =B.TRN_REF_NO )
   where B.AUTH_STAT = 'A'
   AND B.BALANCE_UPD <>'T'
   AND B.IB <>'Y' AND B.AC_NO = '41.06.010' and rownum=1
) b
on(b.REFERENCE_NO=a.TRN_REF_NO)
when matched then
  update set a.SERVICE_DESCRIPTION=b.ADDL_TEXT where a.SERVICE_DESCRIPTION is null;
commit;

message_log
(pidproces
,1  --info
,'VAT_REP_PKG.prepare_statements'
,wproces.pr_bank_date
,'End merge 1 STG_VAT_TRANSACTIONS'
,wproces.pr_created_by
,wproces.pr_run_type
,null);

--########## 2. Inserare Statements pentru main holders (Cust_No)
--(1 statement per CUST_NO,INV_TYPE,INV_NO)
--########## MODIFICARE: 1 STATEMENT PER TRANZACTIE #############
insert into VAT_STATEMENTS(
STMT_ID
,PROCESS_ID
,STATUS
,NR_TRANSACTIONS
,CUST_NO
,INV_TYPE
,INV_RECPT_NO
,TOTAL
,VAT
,SUB_TOTAL
,CLIENT_NAME
,CLIENT_ADR_1
,CLIENT_ADR_2
,CLIENT_ADR_3
,CLIENT_ADR_4
,CLIENT_COUNTRY
,VAT_NO
,CREATED_BY,
DATE_CREATED
)
--1 Statement per tranzactie
select VAT_STMT_SQ.nextval,wproces.PR_ID,1,t.*,'admin',sysdate from (
select /*+ PARALLEL */
       1 as NR_Transactions,t.CUST_NO,t.INV_TYPE,t.INV_RECPT_NO,
       nvl(t.LCY_AMT_INC_VAT,0)*nvl(t.QUANTITY,1)*case when t.INV_TYPE='C' then -1 else 1 end as TOTAL,
       nvl(t.LCY_VAT_AMT,0)*nvl(t.QUANTITY,1)*case when t.INV_TYPE='C' then -1 else 1 end as VAT,
       nvl(t.LCY_AMT_EX_VAT,0)*nvl(t.QUANTITY,1)*case when t.INV_TYPE='C' then -1 else 1 end as SUB_TOTAL,
       CUST_NAME,CUST_ADDR1,CUST_ADDR2,CUST_ADDR3,CUST_ADDR4,nvl(cc.description,COUNTRY),VAT_NO
from FCUBS.VATB_DAILY_LOG@fcrptprd t
LEFT JOIN  FCUBS.sttm_country@fcrptprd cc ON t.country=cc.country_code
where
t.INV_STATUS  in ('N','C')
and t.CUST_NO is not null
and t.INV_TYPE is not null
and t.INV_RECPT_NO is not null
) t;
commit;

message_log
(pidproces
,1  --info
,'VAT_REP_PKG.prepare_statements'
,wproces.pr_bank_date
,'End insert VAT_STATEMENTS'
,wproces.pr_created_by
,wproces.pr_run_type
,null);

--## sa pun branch_code pe statement
update VAT_STATEMENTS t set t.BRANCH_NAME=(Select t1.BRANCH_NAME FROM STG_VAT_TRANSACTIONS t1
Where t1.CUST_NO=t.CUST_NO and t1.INV_TYPE=t.INV_TYPE and t1.INV_RECPT_NO=t.INV_RECPT_NO and t1.process_id=pidproces and rownum=1)
where t.PROCESS_ID=wproces.PR_ID;
commit;

message_log
(pidproces
,1  --info
,'VAT_REP_PKG.prepare_statements'
,wproces.pr_bank_date
,'End update branch_name - VAT_STATEMENTS'
,wproces.pr_created_by
,wproces.pr_run_type
,null);

--## update pt statements in tabelu de legaturi
insert into VAT_TRANSACTION_STATEMENT(ID_TRN,ID_STMT,ID_PROCES,DATE_CREATED,CREATED_BY)
select b.trn_id,a.stmt_id,pidproces,sysdate,'admin' from VAT_STATEMENTS a INNER JOIN
STG_VAT_TRANSACTIONS b
on a.cust_no=b.cust_no and b.inv_type=a.inv_type and a.inv_recpt_no=b.inv_recpt_no
--asa se face legatura dintre statement si tranzactie
and a.process_id=pidproces and b.process_id=pidproces;
commit;

message_log
(pidproces
,1  --info
,'VAT_REP_PKG.prepare_statements'
,wproces.pr_bank_date
,'End insert VAT_TRANSACTION_STATEMENTS'
,wproces.pr_created_by
,wproces.pr_run_type
,null);


--### Merge care aduce AC DESC pt toate extrasele --CPRD-8039 Doru
merge /*+ PARALLEL */ into  STG_VAT_TRANSACTIONS t
using(
  --returneaza pt fiecare tranzactie contul care a fost taxat (sper)
  select t.TRN_ID,t.AC_DESC,t.TXN_ACCOUNT from (
   select row_number() over(partition by t2.trn_ref_no order by t2.value_dt) as rn,--nu prea are sens sa fie 2 conturi cu TXN_AMOUNT, ar fi alta tranzactie pt celalalt cont nu?
          t1.trn_id,t2.AC_NO as TXN_ACCOUNT,t3.Ac_Desc
        from STG_VAT_TRANSACTIONS t1--Toate tranzactiile de pe procesul asta
               INNER JOIN STG_VAT_BV_ALL_AC_ENTRIES t2 ON t1.TRN_REF_NO = t2.TRN_REF_NO--Pasi tranzactiie , vreo 5-10 pe tranzactie
               INNER JOIN FCUBS.sttm_cust_account@fcrptprd t3 ON t3.CUST_AC_NO=t2.AC_NO--Client curent
        where t2.DRCR_IND = 'D'
        --and t2.AMOUNT_TAG <> 'TXN_AMT'
        AND T2.CUST_GL = 'A'
        and  ABS(t2.LCY_AMOUNT)=ABS(t1.LCY_AMT_INC_VAT)
        and t1.process_id=pidproces
  ) t where rn=1
) baza
on (baza.trn_id = t.trn_id)
when matched then
update set t.AC_DESC=baza.AC_DESC, t.TXN_ACCOUNT=baza.TXN_ACCOUNT;


/* comentat la cprd -8039 doru
--## MERGE CU ACCOUNT TAXAT PER TRANZACTIEI
merge  into STG_VAT_TRANSACTIONS t
using(
  --returneaza pt fiecare tranzactie contul care a fost taxat (sper)
  select t.TRN_ID,t.TXN_ACCOUNT ,t.AC_DESC from (
   select row_number() over(partition by trn_id order by trn_id) as rn,--nu prea are sens sa fie 2 conturi cu TXN_AMOUNT, ar fi alta tranzactie pt celalalt cont nu?
          t1.trn_id,t2.AC_NO as TXN_ACCOUNT--,t3.Ac_Desc
        from STG_VAT_TRANSACTIONS t1--Toate tranzactiile de pe procesul asta
               INNER JOIN STG_VAT_BV_ALL_AC_ENTRIES t2 ON t1.TRN_REF_NO = t2.TRN_REF_NO--Pasi tranzactiie , vreo 5-10 pe tranzactie
               INNER JOIN FCUBS.sttm_cust_account@fcrptprd t3 ON t3.CUST_AC_NO=t2.AC_NO--Client curent
        where t2.DRCR_IND = 'D'
        and t2.AMOUNT_TAG='TXN_AMT'
        and t1.process_id=pidproces
  ) t where rn=1
) baza
on (baza.trn_id = t.trn_id)
when matched then
update set t.TXN_ACCOUNT=baza.TXN_ACCOUNT;
--t.AC_DESC=baza.AC_DESC; --CPRD-8039
commit;*/


message_log
(pidproces
,1  --info
,'VAT_REP_PKG.prepare_statements'
,wproces.pr_bank_date
,'End merge 2 STG_VAT_TRANSACTIONS'
,wproces.pr_created_by
,wproces.pr_run_type
,null);


 ------ modificat pentru CPRD-8039 Doru ----------
 --## Merge care seteaza Client_Name cu AC DESC pt toate extrasele ce nu au ac_desc null
merge /*+ PARALLEL */ into VAT_STATEMENTS t
using(
  select id_stmt,ac_desc from(
  select row_number() over(partition by id_stmt order by id_stmt) rn,
  id_stmt,ac_desc from VAT_TRANSACTION_STATEMENT t1
  INNER JOIN VAT_STATEMENTS t2 ON t1.id_stmt=t2.stmt_id
  INNER JOIN STG_VAT_TRANSACTIONS t3 on t3.trn_id=t1.id_trn
  where t2.process_id=pidproces
  )t where rn=1
) baza
on (baza.id_stmt=t.stmt_id)
when matched then
  update  set t.client_name=nvl(baza.AC_DESC,t.client_name);
commit;

message_log
(pidproces
,1  --info
,'VAT_REP_PKG.prepare_statements'
,wproces.pr_bank_date
,'End merge VAT_STATEMENTS'
,wproces.pr_created_by
,wproces.pr_run_type
,null);


merge /*+ PARALLEL */ into VAT_STATEMENTS c using(
  select * from (--Dc fac rownumber? Daca pt o tranzactie imi da doua conturi, adresa de pe care o aleg?
  select c.stmt_id,ROW_NUMBER() over (partition by c.stmt_id order by t1.ac_no) as rn, t1.AC_NO,a.ADDRESS1,a.ADDRESS2,a.ADDRESS3,a.ADDRESS4,a.country_code,
  nvl(cc.description,a.country_code) as country,t.trn_id,t.process_id
  from STG_VAT_TRANSACTIONS t
  inner join STG_VAT_BV_ALL_AC_ENTRIES t1 ON t1.trn_ref_no=t.trn_ref_no--join pe trn_ref_no (multe tranzactii)
  inner join FCUBS.sttm_cust_account@fcrptprd a on a.cust_no=t.cust_no and a.cust_ac_no=t1.ac_no--elimina conturile care nu-s ale customer
  inner join VAT_TRANSACTION_STATEMENT b on b.id_trn=t.trn_id and b.id_proces=t.process_id--ca sa ia stmt_id
  inner join VAT_STATEMENTS c on b.id_stmt=c.stmt_id and b.id_proces=c.process_id--ca sa ia stmt_id
  LEFT JOIN  FCUBS.sttm_country@fcrptprd cc ON a.country_code=cc.country_code
  where t.process_id=pidproces
  and t.lcy_amt_inc_vat=t1.lcy_amount
  ) where rn=1
) baza on (baza.stmt_id=c.stmt_id)
when matched then
  update set c.client_adr_1=baza.ADDRESS1,
  c.client_adr_2=baza.ADDRESS2,
  c.client_adr_3=baza.ADDRESS3,
  c.client_adr_4=baza.ADDRESS4,
  c.client_country=baza.country;
commit;


update BV_PROCESSES set pr_status=3 where pr_id=pidproces; --pachet finalizat cu success
commit;

message_log
(pidproces
,1  --info
,'VAT_REP_PKG.prepare_statements'
,wproces.pr_bank_date
,'End'
,wproces.pr_created_by
,wproces.pr_run_type
,null);

wmesaj:='OK';
commit;
return wmesaj;
/*
 select a.ID_STMT as STMT_ID,c.cust_no,c.Inv_Type,c.inv_recpt_no,c.client_name,c.client_adr_1
 ,c.client_adr_2,c.client_adr_3,c.client_adr_4,c.client_country,c.branch_name,c.Vat_No,c.sub_total,c.total,c.vat
 ,d.ac_entry_sr_no,d.trn_ref_no,d.service_date,d.service_description,d.category_of_service,d.LCY_AMT_INC_VAT*d.QUANTITY as LCY_AMT_INC_VAT
 ,d.LCY_AMT_EX_VAT*d.QUANTITY as LCY_AMT_EX_VAT,d.LCY_VAT_AMT*d.QUANTITY as LCY_VAT_AMT ,d.QUANTITY,d.VAT_RATE
  from VAT_TRANSACTION_STATEMENT1 a INNER JOIN VAT_STATEMENTS1 c on a.id_stmt=c.stmt_id INNER JOIN
 STG_VAT_TRANSACTIONS1 d ON a.id_trn=d.trn_id
 where c.process_id=99 and c.status=1 order by id_stmt asc
*/

exception
when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --info
  ,'VAT_REP_PKG.prepare_statements'
  ,wproces.pr_bank_date
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
  ,null);

  update bv_processes a set a.pr_errors=nvl(a.PR_ERRORS,0)+1, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces;
  commit;

  return wmesaj;

when others then

  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --info
  ,'VAT_REP_PKG.prepare_statements'
  ,wproces.pr_bank_date
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
  ,null);

  update bv_processes a set a.pr_errors=nvl(a.PR_ERRORS,0)+1, a.pr_ended=sysdate, a.pr_status=10
  where a.pr_id=pidproces;
  commit;

  return wmesaj;

end PREPARE_STATEMENTS;
----------------------------------------------------------------------------------------------------------------
end VAT_REP_PKG;

/
