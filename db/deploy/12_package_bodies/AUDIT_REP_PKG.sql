--------------------------------------------------------
--  DDL for Package Body AUDIT_REP_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."AUDIT_REP_PKG" is
function insert_audit_si_activity(pidproces in number) return varchar2
is
wmesaj varchar2(4000);
wdata_bancara date;
wproces BV_PROCESSES%rowtype;--### Tabel cu toate procesele (toate programele)
exceptie exception;
---wnumetabela varchar2(100);
plsql_block VARCHAR2(4000);
--test
wcnt number;

cursor modificate is
select cl.contract_ref_no
, cl.event_seq_no event_new
,m.version_no version_new
,null version_old
,cl.contract_status, cl.auth_status
,'' template_status
,'' product_type
,'' trigger_action
,cl.module
---,''
,
maker_id,
sysdate,
null event_seq_no_old
,m.instruction_no
,maker_dt_stamp
from fcbov.cstb_contract_event_log cl
 ,fcbov.sitb_contract_master   m
where cl.event_date = wdata_bancara
and cl.module ='SI'
and cl.new_version_indicator='Y'
---and cl.event_code<>'CLOS'
and cl.event_seq_no>1
and cl.contract_ref_no=m.contract_ref_no
and cl.event_seq_no=m.event_seq_no
--and cl.contract_ref_no='007SI01180600001'

;

cursor c_setdate is
select s.contract_ref_no contract_ref_no,
latest_event_seq_no_new,
latest_version_no_new,
latest_version_no_old,
contract_status,
auth_status,
template_status,
product_type,
module_code,
trigger_action,
inserted_by,
inserted_date,
latest_event_seq_no_old,
instruction_no,
maker_dt_stamp,
maker_id
from audit_si_contract_set s--, fcbov.sitb_contract_master   m
WHERE 1=1
 --and s.CONTRACT_REF_NO=m.CONTRACT_REF_NO
 --and s.latest_version_no_new=m.version_no
 ;

wcontractmodif modificate%rowtype;
wcontractset audit_si_contract_set%rowtype;
--weroare bv_errors%rowtype;

cursor c_cols---(wtabela in varchar2)----(wCONTRACT_REF_NO in varchar,wlatest_version_no_new in number)
is
select table_name,column_name
from AUDIT_COLUMNS ac
where 1=1
--and ac.table_name=UPPER('sitb_contract_master')
and ac.reporting_flag='Y'
order by table_name,column_name ;
wtab AUDIT_COLUMNS.table_name%type;
wcol AUDIT_COLUMNS.column_name%type;

begin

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
,'audit_rep_pkg.insert_audit_si_activity'
,wproces.pr_bank_date
,'Start'
,wproces.pr_created_by
,wproces.pr_run_type
,null);

--PACHETUL MARCHEAZA PROCESUL IFNALZIAT ,NU ARE CLASA
update BV_PROCESSES set pr_started=sysdate,pr_status=2 where pr_id=pidproces;
commit;

wdata_bancara:=wproces.pr_bank_date;

  /*begin
  SELECT MAX(today) INTO wdata_bancara FROM fcbov.sttm_dates;
  exception
  when no_data_found then
  wmesaj:='Banking date not found in sttm_dates!';
  raise exceptie;
  end;*/

  --wdata_bancara:=to_date('05/31/2018','mm/dd/yyyy');

 execute immediate 'TRUNCATE TABLE audit_si_contract_set';

 open modificate;
 LOOP
   FETCH  modificate into wcontractmodif;
    EXIT WHEN modificate%notfound;

insert into audit_si_contract_set(contract_ref_no,
latest_event_seq_no_new,
latest_version_no_new,
latest_version_no_old,
contract_status,
auth_status,
template_status,
product_type,
module_code,
trigger_action,
inserted_by,
inserted_date,
latest_event_seq_no_old,
instruction_no,
maker_dt_stamp,
maker_id)
select wcontractmodif.contract_ref_no
, wcontractmodif.event_new
,wcontractmodif.version_new
,wcontractmodif.version_new-1,
wcontractmodif.contract_status, wcontractmodif.auth_status, '',''
,wcontractmodif.module,'',
'admin',
sysdate,
cl.event_seq_no event_seq_no_old,
wcontractmodif.instruction_no,
--to_date(to_char(cl.maker_dt_stamp, 'mm/dd/yyyy hh:mi:ss'),'mm/dd/yyyy hh:mi:ss') ,
cl.maker_dt_stamp,
cl.maker_id

from fcbov.cstb_contract_event_log cl--@fcrptprd cl

where module ='SI'
and new_version_indicator='Y'
and wcontractmodif.contract_ref_no=cl.contract_ref_no
and wcontractmodif.event_new>cl.event_seq_no
and rownum=1
order by cl.event_seq_no desc
;

 END LOOP;
 CLOSE modificate;
 commit;

  execute immediate 'TRUNCATE TABLE stg_audit_si_activity';

  --wnumetabela:='sitb_contract_master';

 open c_setdate ;
 LOOP
   FETCH c_setdate into wcontractset;
    EXIT WHEN c_setdate%notfound;
   dbms_output.put_line(wcontractset.maker_dt_stamp);
         OPEN c_cols;
         LOOP
         FETCH c_cols into wtab, wcol;
         EXIT WHEN c_cols%notfound;

         plsql_block :=' insert into stg_audit_si_activity(id,
         column_name,
         table_name,
         column_value,
         contract,
         version_no,
         latest_event_seq_no,
         bank_date,
         created_by,
         date_created,
         maker_dt_stamp,
         maker_id)
         select '||wcontractset.latest_version_no_new
         ||','''||wcol||''','''||wtab||''','||wcol
         ||','''||wcontractset.contract_ref_no
         ||''','''||wcontractset.latest_version_no_new
         ||''','''||wcontractset.latest_event_seq_no_new
         ||''','''||wdata_bancara
         ||''','''||wproces.pr_created_by
         ||''','''||sysdate
         --||''','''||wcontractset.maker_dt_stamp
         ||''','''||to_char(wcontractset.maker_dt_stamp, 'mm/dd/yyyy hh:mi:ss')
         ||''','''||wcontractset.maker_id
         ||''' from fcbov.'||wtab
         ---in functie de tabela se face join cu contractul si versiunea
         ||case wtab when UPPER('sitb_contract_master') then ' where contract_ref_no='''||wcontractset.contract_ref_no
         ||''' and version_no='''||wcontractset.latest_version_no_new||''''
                     when UPPER('istb_contractis') then ' where contract_ref_no='''||wcontractset.contract_ref_no
         ||''' and event_seq_no='''||wcontractset.latest_event_seq_no_new ||''''
          ||' and amount_tag='||'''AMT_EQV'''
          when UPPER('sitb_instruction') then ' where instruction_no='''||wcontractset.instruction_no
         ||''' and inst_version_no='''||wcontractset.latest_version_no_new ||''''
         when UPPER('SITB_CONTRACT_MASTER_EE_CU') then ' where contract_ref_no='''||wcontractset.contract_ref_no
         ||''' and version_no='''||wcontractset.latest_version_no_new ||''''
         --when UPPER('CSTM_CONTRACT_USERDEF_FIELDS') then ' where contract_ref_no='''||wcontractset.instruction_no
         --||''' and version_no='''||wcontractset.latest_version_no_new ||''''
           end

         ||' UNION '||--versiunea veche

         ' select '||wcontractset.latest_version_no_new
         ||','''||wcol||''','''||wtab||''','||wcol
         ||','''||wcontractset.contract_ref_no
         ||''','''||wcontractset.latest_version_no_old
         ||''','''||wcontractset.latest_event_seq_no_old
         ||''','''||wdata_bancara
         ||''','''||wproces.pr_created_by
         ||''','''||sysdate
         --||''','''||wcontractset.maker_dt_stamp
         ||''','''||to_char(wcontractset.maker_dt_stamp, 'mm/dd/yyyy hh:mi:ss')
         ||''','''||wcontractset.maker_id
         ||''' from fcbov.'||wtab--||'@fcrptprd'
         ||case wtab when UPPER('sitb_contract_master') then' where contract_ref_no='''||wcontractset.contract_ref_no
         ||''' and version_no='''||wcontractset.latest_version_no_old||''''
                    when UPPER('istb_contractis') then ' where contract_ref_no='''||wcontractset.contract_ref_no
         ||''' and event_seq_no='''||wcontractset.latest_event_seq_no_old||''''
         ||' and amount_tag='||'''AMT_EQV'''
         when UPPER('sitb_instruction') then ' where instruction_no='''||wcontractset.instruction_no
         ||''' and inst_version_no='''||wcontractset.latest_version_no_old ||''''
          when UPPER('SITB_CONTRACT_MASTER_EE_CU') then ' where contract_ref_no='''||wcontractset.contract_ref_no
         ||''' and version_no='''||wcontractset.latest_version_no_old ||''''
         -- when UPPER('CSTM_CONTRACT_USERDEF_FIELDS') then ' where contract_ref_no='''||wcontractset.instruction_no
        -- ||''' and version_no='''||wcontractset.latest_version_no_old ||''''
           end
         
         ;

          ---dbms_output.put_line(plsql_block);
         EXECUTE IMMEDIATE plsql_block;




   END LOOP;
   CLOSE c_cols;
END LOOP;
CLOSE c_setdate;

 commit;
--TEMPLATE TEXT
insert into stg_audit_si_activity(id,
         column_name,
         table_name,
         column_value,
         contract,
         version_no,
         latest_event_seq_no,
         bank_date,
         created_by,
         date_created,
         maker_dt_stamp,
         maker_id)
         select s.latest_version_no_new
          ,text_field_name,'SITB_TEMPLATE_TEXT_EE_CU',text_field_val
         ,s.contract_ref_no
         ,s.latest_version_no_new
         ,s.latest_event_seq_no_new
         ,wdata_bancara
         ,wproces.pr_created_by
         ,sysdate
         --||''','''||wcontractset.maker_dt_stamp
         ,to_char(s.maker_dt_stamp, 'mm/dd/yyyy hh:mi:ss')
         ,s.maker_id
          from fcbov.SITB_TEMPLATE_TEXT_EE_CU cu
          ,audit_si_contract_set s
          where cu.contract_ref_no=s.contract_ref_no
          and cu.event_seq_no=s.latest_event_seq_no_new 
          UNION all
          select s.latest_version_no_new
          ,text_field_name,'SITB_TEMPLATE_TEXT_EE_CU',text_field_val
         ,s.contract_ref_no
         ,s.latest_version_no_old
         ,s.latest_event_seq_no_old
         ,wdata_bancara
         ,wproces.pr_created_by
         ,sysdate
         --||''','''||wcontractset.maker_dt_stamp
         ,to_char(s.maker_dt_stamp, 'mm/dd/yyyy hh:mi:ss')
         ,s.maker_id
          from fcbov.SITB_TEMPLATE_TEXT_EE_CU cu
          ,audit_si_contract_set s
          where cu.contract_ref_no=s.contract_ref_no
          and cu.event_seq_no=s.latest_event_seq_no_old;
commit;
--TEMPLATE NUM
insert into stg_audit_si_activity(id,
         column_name,
         table_name,
         column_value,
         contract,
         version_no,
         latest_event_seq_no,
         bank_date,
         created_by,
         date_created,
         maker_dt_stamp,
         maker_id)
         select s.latest_version_no_new
          ,num_field_name,'SITB_TEMPLATE_NUM_EE_CU',num_field_val
         ,s.contract_ref_no
         ,s.latest_version_no_new
         ,s.latest_event_seq_no_new
         ,wdata_bancara
         ,wproces.pr_created_by
         ,sysdate
         --||''','''||wcontractset.maker_dt_stamp
         ,to_char(s.maker_dt_stamp, 'mm/dd/yyyy hh:mi:ss')
         ,s.maker_id
          from fcbov.SITB_TEMPLATE_NUM_EE_CU cu
          ,audit_si_contract_set s
          where cu.contract_ref_no=s.contract_ref_no
          and cu.event_seq_no=s.latest_event_seq_no_new 
          UNION all
          select s.latest_version_no_new
          ,num_field_name,'SITB_TEMPLATE_NUM_EE_CU',num_field_val
         ,s.contract_ref_no
         ,s.latest_version_no_old
         ,s.latest_event_seq_no_old
         ,wdata_bancara
         ,wproces.pr_created_by
         ,sysdate
         --||''','''||wcontractset.maker_dt_stamp
         ,to_char(s.maker_dt_stamp, 'mm/dd/yyyy hh:mi:ss')
         ,s.maker_id
          from fcbov.SITB_TEMPLATE_NUM_EE_CU cu
          ,audit_si_contract_set s
          where cu.contract_ref_no=s.contract_ref_no
          and cu.event_seq_no=s.latest_event_seq_no_old;
commit;
--TEMPLATE DATE
insert into stg_audit_si_activity(id,
         column_name,
         table_name,
         column_value,
         contract,
         version_no,
         latest_event_seq_no,
         bank_date,
         created_by,
         date_created,
         maker_dt_stamp,
         maker_id)
         select s.latest_version_no_new
          ,date_field_name,'SITB_TEMPLATE_DATE_EE_CU',to_char(date_field_val,'mm/dd/yyyy')
         ,s.contract_ref_no
         ,s.latest_version_no_new
         ,s.latest_event_seq_no_new
         ,wdata_bancara
         ,wproces.pr_created_by
         ,sysdate
         --||''','''||wcontractset.maker_dt_stamp
         ,to_char(s.maker_dt_stamp, 'mm/dd/yyyy hh:mi:ss')
         ,s.maker_id
          from fcbov.SITB_TEMPLATE_DATE_EE_CU cu
          ,audit_si_contract_set s
          where cu.contract_ref_no=s.contract_ref_no
          and cu.event_seq_no=s.latest_event_seq_no_new 
          UNION all
          select s.latest_version_no_new
          ,date_field_name,'SITB_TEMPLATE_DATE_EE_CU',to_char(date_field_val,'mm/dd/yyyy')
         ,s.contract_ref_no
         ,s.latest_version_no_old
         ,s.latest_event_seq_no_old
         ,wdata_bancara
         ,wproces.pr_created_by
         ,sysdate
         --||''','''||wcontractset.maker_dt_stamp
         ,to_char(s.maker_dt_stamp, 'mm/dd/yyyy hh:mi:ss')
         ,s.maker_id
          from fcbov.SITB_TEMPLATE_DATE_EE_CU cu
          ,audit_si_contract_set s
          where cu.contract_ref_no=s.contract_ref_no
          and cu.event_seq_no=s.latest_event_seq_no_old;
commit;


  execute immediate 'TRUNCATE TABLE audit_si_activity';

 --insert into audit_si_activity
--OPEN c_cols;
         --LOOP
        -- FETCH c_cols into wtab, wcol;
         --EXIT WHEN c_cols%notfound;
         
 
  INSERT INTO audit_si_activity(id, column_name, table_name, old_value, new_value,
  contract, version_no, event_seq_no, created_by, date_created, bank_date, labeldesc,
  maker_dt_stamp,maker_id)
  SELECT audit_si_activity_sq.nextval,new.column_name, new.table_name,  old.column_value,new.column_value
       ,new.contract, new.version_no, new.latest_event_seq_no,nvl(wproces.pr_created_by,'admin')
       ,sysdate,new.bank_date,nvl(a.label,a.column_name),
      to_date(new.maker_dt_stamp, 'mm/dd/yyyy hh:mi:ss')


      ,new.maker_id
  FROM stg_audit_si_activity old, stg_audit_si_activity new,audit_columns a
  WHERE (1=1)
  --and a.table_name=wtab
  and a.table_name=new.table_name and a.column_name=new.column_name
  and a.reporting_flag='Y'
  and old.table_name=new.table_name
  and old.column_name=new.column_name
  and old.contract=new.contract
  and old.id=new.id
  and old.id<>old.version_no  --- determinare vechi
  and new.id=new.version_no   --- pentru valori noi  
  AND nvl(old.column_value,'NIMIC') <> nvl(new.column_value,'NIMIC');
  
  commit;
  
  --END LOOP;
   --CLOSE c_cols;
   ---se termina insert audit activity   din cursor
   
   ----insert din SITB_TEMPLATE_TEXT_EE_CU--separat pentru ca nu e in audit_columns
 INSERT INTO audit_si_activity(id, column_name, table_name, old_value, new_value,
  contract, version_no, event_seq_no, created_by, date_created, bank_date, labeldesc,
  maker_dt_stamp,maker_id)
  SELECT audit_si_activity_sq.nextval
       ,new.column_name
       , new.table_name
       ,old.column_value
       ,new.column_value,new.contract
       , new.version_no
       , new.latest_event_seq_no
       ,nvl(wproces.pr_created_by,'admin')
       ,sysdate,new.bank_date,new.column_name
       ,to_date(new.maker_dt_stamp, 'mm/dd/yyyy hh:mi:ss')
      ,new.maker_id
  FROM stg_audit_si_activity old, stg_audit_si_activity new---,audit_columns a
  WHERE (1=1)
  and new.table_name in ('SITB_TEMPLATE_TEXT_EE_CU','SITB_TEMPLATE_NUM_EE_CU','SITB_TEMPLATE_DATE_EE_CU')
  --and a.table_name=new.table_name and a.column_name=new.column_name
  --and a.reporting_flag='Y'
  and old.table_name=new.table_name
  and old.column_name=new.column_name
  and old.contract=new.contract
  and old.id=new.id
  and old.id<>old.version_no  --- determinare vechi
  and new.id=new.version_no   --- pentru valori noi  
  AND nvl(old.column_value,'NIMIC') <> nvl(new.column_value,'NIMIC')
  ;
  commit;

  update BV_PROCESSES set pr_status=10,pr_ended=sysdate where pr_id=pidproces; --pachet finalizat cu success
commit;

  message_log
(pidproces
,1  --info
,'audit_rep_pkg.insert_audit_si_activity'
,wproces.pr_bank_date
,'End'
,wproces.pr_created_by
,wproces.pr_run_type
,null);

  wmesaj:='OK';
return wmesaj;


exception
when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --info
  ,'audit_rep_pkg.insert_audit_si_activity'
  ,wproces.pr_bank_date
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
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

  return wmesaj;

when others then

  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --info
  ,'audit_rep_pkg.insert_audit_si_activity'
  ,wproces.pr_bank_date
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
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

  return wmesaj;

end insert_audit_si_activity;
----------------------------------------------------------------------------------------------------------------

function eroare(pcoderoare in varchar2,plang in varchar2) return varchar2
is
wmesaj varchar2(4000);
begin

begin
select a.mesaj into wmesaj from bovsecurity.h_erori a
 where a.cod_eroare=pcoderoare and a.limba=plang;
exception
 when no_data_found then
 wmesaj:=pcoderoare;
end;

return wmesaj;

exception
when others then
wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
return wmesaj;
end eroare;

----------------------------------------------------------------------------------------
--MODIFICAT 12/20/19 asa vrea teo cica si amount_due sa fie luat in considerare gen
function insert_audit_col_schedule(pdata in varchar2,puser in varchar2) return varchar2
is

wmesaj varchar2(4000);
wdatabancara date;
exceptie exception;
plsql_block VARCHAR2(4000);
wPayments NUMBER:=0;
widproces number;

begin

widproces:=bv_processes_sq.nextval;  

  message_log
  (widproces
  ,1  --info
  ,'insert_audit_col_schedule'
  , case when pdata is null then sysdate else to_date(pdata,'dd/mm/yyyy') end
  ,'Start'
  , puser
  ,'batch'
  ,null);
--### Acest raport o sa captureze modificarile intr-un grafic de rambursare a unui loan
--### Modificari pe grafic de rambursare de la o zi la alta
--### UN fisier per branch
--### Conturile cu modificari pe grafic de rambursare sunt grupate : Monitored by CC , Other accs
--### Conturile din anumite branchuri ( Recoveries Unit ) sunt excluse.

wdatabancara:=to_date(pdata,'dd/mm/yyyy');
execute immediate 'TRUNCATE TABLE AUDIT_COLLECTION_SCHEDULE';--### Contine modificariile de ieri pana azi
--### Contine Data to be spooled in the report
--### Tabelul AUDIT_COLUMNS = toate coloanele care sa fie afisate for audit purposes

--##INSEREAZA MODIFICARIILE (COMPARA STG_CLTB_ACCOUNT_SCHEDULES cu CLTB_ACCOUNT_SCHEDULES)
insert into AUDIT_COLLECTION_SCHEDULE(ACCOUNT_NUMBER,BRANCH_CODE,COMPONENT_NAME,SCHEDULE_NO,EVENT_SEQ_NO,SCHEDULE_DUE_DATE,SCHEDULE_ST_DATE,CHANGE,OLD_AMOUNT,NEW_AMOUNT,/*DATE_FROM*/CREATED_BY,DATE_CREATED,BANK_DATE)
select t.* from (
                with product_codes_check as (
                  select  DISTINCT a.product_code
                  from fcbov.CLTM_PRODUCT_COMP_FRM a, fcbov.cltm_product b
                  WHERE a.COMPONENT_NAME = 'MAIN_INT' AND a.FORMULA_NAME = 'MAIN_INT_FRM_1'
                  and a.AMORTIZED='N' and a.product_code=b.product_code and b.product_category<>'COMMITMENT'
                  group by a.product_code,a.COMPONENT_NAME
                  having count(1)=1)--distincte
                ,account_nr_prod_cod as (
                SELECT account_number,branch_code,product_code from fcbov.cltb_account_master)--distincte
                SELECT
                  --azi vs ieri (s1=azi , s2=ieri)
                  COALESCE(s1.account_number, s2.account_number)       as ACCOUNT_NUMBER,--returns first non null expresion
                  COALESCE(s1.branch_code, s2.branch_code)             as BRANCH_CODE,
                  COALESCE(s1.component_name, s2.component_name)       as COMPONENT_NAME,
                  COALESCE(s1.schedule_no, s2.schedule_no)             as SCHEDULE_NO,
                  COALESCE(s1.event_seq_no, s2.event_seq_no)           as EVENT_SEQ_NO,
                  COALESCE(s1.schedule_due_date, s2.schedule_due_date) as SCHEDULE_DUE_DATE,
                  COALESCE(s1.schedule_st_date, s2.schedule_st_date)   as SCHEDULE_ST_DATE,
                    case
                       when s1.account_number = s2.account_number and pc.product_code is not null and
                         (nvl(s1.EMI_AMOUNT, 0) <> nvl(s2.EMI_AMOUNT, 0)) then 'UPDATE'
                       when s1.account_number = s2.account_number and pc.product_code is not null and
                         (nvl(s1.AMOUNT_DUE, 0) <> nvl(s2.AMOUNT_DUE, 0)) then 'UPDATE'
                       when s1.account_number = s2.account_number and pc.product_code is null and
                         s1.component_name ='MAIN_INT' and (nvl(s1.EMI_AMOUNT, 0) <> nvl(s2.EMI_AMOUNT, 0)) then 'UPDATE'
                       when s1.account_number = s2.account_number and pc.product_code is null and
                         s1.component_name ='SUBSIDY_INT' and (nvl(s1.AMOUNT_DUE, 0) <> nvl(s2.AMOUNT_DUE, 0)) then 'UPDATE'
                       when s1.account_number is null then 'DELETE'
                       when s2.account_number is null then 'INSERT'
                       else null
                    end as CHANGE,
                    --Old amount
                   case
                      --update
                      when s1.account_number = s2.account_number and pc.product_code is not null and
                         (nvl(s1.EMI_AMOUNT, 0) <> nvl(s2.EMI_AMOUNT, 0)) then s2.EMI_AMOUNT
                       when s1.account_number = s2.account_number and pc.product_code is not null and
                         (nvl(s1.AMOUNT_DUE, 0) <> nvl(s2.AMOUNT_DUE, 0)) then s2.AMOUNT_DUE
                       when s1.account_number = s2.account_number and pc.product_code is null and
                         s1.component_name ='MAIN_INT' and (nvl(s1.EMI_AMOUNT, 0) <> nvl(s2.EMI_AMOUNT, 0)) then s2.EMI_AMOUNT
                       when s1.account_number = s2.account_number and pc.product_code is null and
                         s1.component_name ='SUBSIDY_INT' and (nvl(s1.AMOUNT_DUE, 0) <> nvl(s2.AMOUNT_DUE, 0)) then s2.AMOUNT_DUE
                      --delete
                      when s1.account_number is null then
                        case
                          when s2.component_name='MAIN_INT' and  pc.product_code is null then s2.EMI_AMOUNT
                          when s2.component_name='SUBSIDY_INT' and pc.product_code is null then s2.AMOUNT_DUE
                          else COALESCE(s2.EMI_AMOUNT,S2.Amount_Due)
                        end
                       --insert
                      when s2.account_number is null then null
                    end as OLD_AMOUNT,
                  --new amount
                  case
                     --update
                      when s1.account_number = s2.account_number and pc.product_code is not null and
                         (nvl(s1.EMI_AMOUNT, 0) <> nvl(s2.EMI_AMOUNT, 0)) then s1.EMI_AMOUNT
                       when s1.account_number = s2.account_number and pc.product_code is not null and
                         (nvl(s1.AMOUNT_DUE, 0) <> nvl(s2.AMOUNT_DUE, 0)) then s1.AMOUNT_DUE
                       when s1.account_number = s2.account_number and pc.product_code is null and
                         s1.component_name ='MAIN_INT' and (nvl(s1.EMI_AMOUNT, 0) <> nvl(s2.EMI_AMOUNT, 0)) then s1.EMI_AMOUNT
                       when s1.account_number = s2.account_number and pc.product_code is null and
                         s1.component_name ='SUBSIDY_INT' and (nvl(s1.AMOUNT_DUE, 0) <> nvl(s2.AMOUNT_DUE, 0)) then s1.AMOUNT_DUE
                     --insert
                        when s2.account_number is null then
                            case
                              when s1.component_name='MAIN_INT' and  pc.product_code is null then s1.EMI_AMOUNT
                              when s1.component_name='SUBSIDY_INT' and pc.product_code is null then s1.AMOUNT_DUE
                              else COALESCE(s1.EMI_AMOUNT,s1.Amount_Due)
                            end
                     --delete
                      when s1.account_number is null then null
                  end as NEW_AMOUNT
                    
                    ,puser as CREATED_BY
                    ,sysdate as DATE_CREATED
                    ,wdatabancara as BANK_DATE
                    
                FROM FCBOV.CLTB_ACCOUNT_SCHEDULES@fcrptprd s1--azi
                       FULL OUTER JOIN STG_CLTB_ACCOUNT_SCHEDULES s2--ieri
                                       ON s1.account_number = s2.account_number
                                         and s1.branch_code = s2.branch_code
                                         and s1.component_name = s2.component_name
                                         and nvl(s1.schedule_due_date,to_date('01/01/1900','dd/mm/yyyy')) = nvl(s2.schedule_due_date,to_date('01/01/1900','dd/mm/yyyy'))
                                         and nvl(s1.schedule_st_date,to_date('01/01/1900','dd/mm/yyyy'))=nvl(s2.schedule_st_date,to_date('01/01/1900','dd/mm/yyyy'))
                                         and nvl(s1.event_seq_no, -1) = nvl(s2.event_seq_no, -1)
                                         /*and s1.schedule_due_date = s2.schedule_due_date
                                         and s1.schedule_st_date = s2.schedule_st_date
                                         and nvl(s1.event_seq_no, -1) = nvl(s2.event_seq_no, -1)*/--cheie (index unic in abele tabele)
                         LEFT  JOIN account_nr_prod_cod p on (COALESCE(s1.account_number,s2.account_number)=p.account_number
                                                              and coalesce(s1.branch_code,s2.branch_code)=p.branch_code) --product code
                         LEFT  JOIN product_codes_check pc on p.product_code=pc.product_code
                         --where COALESCE(s1.component_name,s2.component_name) <> 'PRINCIPAL' --1/9/2020 Teo: Pentru componenta Principal nu ne intereseaza modificarile
              )t where t.change is not null
              and exists(select 1 from STG_CLTB_ACCOUNT_SCHEDULES where ACCOUNT_NUMBER=t.ACCOUNT_NUMBER);
/*select t.* from (
                SELECT
                  --azi vs ieri (s1=azi , s2=ieri)
                  COALESCE(s1.account_number, s2.account_number)       as ACCOUNT_NUMBER,--returns first non null expresion
                  COALESCE(s1.branch_code, s2.branch_code)             as BRANCH_CODE,
                  COALESCE(s1.component_name, s2.component_name)       as COMPONENT_NAME,
                  COALESCE(s1.schedule_no, s2.schedule_no)             as SCHEDULE_NO,
                  COALESCE(s1.event_seq_no, s2.event_seq_no)           as EVENT_SEQ_NO,
                  COALESCE(s1.schedule_due_date, s2.schedule_due_date) as SCHEDULE_DUE_DATE,
                  COALESCE(s1.schedule_st_date, s2.schedule_st_date)   as SCHEDULE_ST_DATE,
                  
                  --modificarea (change nu are cum sa fie null)
                  case
                    when s1.account_number = s2.account_number and (nvl(s1.EMI_AMOUNT, 0) <> nvl(s2.EMI_AMOUNT, 0)) then 'UPDATE'
                    when s1.account_number = s2.account_number and (nvl(s1.AMOUNT_DUE, 0) <> nvl(s2.AMOUNT_DUE, 0)) then 'UPDATE'
                    when s1.account_number is null then 'DELETE'
                    when s2.account_number is null then 'INSERT'
                    end as CHANGE,
                  --old amount
                  case
                    when s1.account_number is null then COALESCE(s2.EMI_AMOUNT,S2.Amount_Due)--delete
                    when s2.account_number is null then null--insert
                    when s1.account_number = s2.account_number and (nvl(s1.EMI_AMOUNT, 0) <> nvl(s2.EMI_AMOUNT, 0))
                      then s2.EMI_AMOUNT--update
                    when s1.account_number = s2.account_number and (nvl(s1.AMOUNT_DUE, 0) <> nvl(s2.AMOUNT_DUE, 0))
                      then s2.AMOUNT_DUE--update
                    end as OLD_AMOUNT,
                  --new amount
                  case
                    when s1.account_number is null then null--delete
                    when s2.account_number is null then COALESCE(s1.EMI_AMOUNT,s1.Amount_Due)--insert
                    when s1.account_number = s2.account_number and (nvl(s1.EMI_AMOUNT, 0) <> nvl(s2.EMI_AMOUNT, 0))
                       then s1.EMI_AMOUNT
                    when s1.account_number = s2.account_number and (nvl(s1.AMOUNT_DUE, 0) <> nvl(s2.AMOUNT_DUE, 0))
                       then s1.AMOUNT_DUE
                    end as NEW_AMOUNT
                    
                    ,puser as CREATED_BY
                    ,sysdate as DATE_CREATED
                    ,wdatabancara as BANK_DATE
--ACCOUNT_NUMBER, BRANCH_CODE, COMPONENT_NAME, SCHEDULE_DUE_DATE, SCHEDULE_ST_DATE, EVENT_SEQ_NO
                FROM FCBOV.CLTB_ACCOUNT_SCHEDULES@fcrptprd s1--azi
                       FULL OUTER JOIN STG_CLTB_ACCOUNT_SCHEDULES s2--ieri
                                       ON s1.account_number = s2.account_number
                                         and s1.branch_code = s2.branch_code
                                         and s1.component_name = s2.component_name
                                         and s1.schedule_due_date = s2.schedule_due_date
                                         and s1.schedule_st_date = s2.schedule_st_date
                                         and nvl(s1.event_seq_no, -1) = nvl(s2.event_seq_no, -1)--cheie (index unic in abele tabele)
              )t where t.change is not null
              and exists(select 1 from STG_CLTB_ACCOUNT_SCHEDULES where ACCOUNT_NUMBER=t.ACCOUNT_NUMBER);*/
              --##### doar pt conturile care au existat ieri(adki nu tp ocnurti   nouui))))))))
              --and ACCOUNT_NUMBER IN (select DISTINCT account_number from STG_CLTB_ACCOUNT_SCHEDULES);
              --SA FI EXISTAT ACCOUNT_NUMBERU IERI
              ----Full outer join (TOT DIN STANGA, TOT DIN ON, TOT DIN DREAPTA)
              --If collection details are inserted, update or deleted and EMI not updated manually this field remains empty.>>
commit;
--### Seteaza coloanele lu teo
execute immediate 'TRUNCATE TABLE AUDIT_COLLECTION_SCHEDULE_HD';

--overdue
merge into AUDIT_COLLECTION_SCHEDULE_HD a
using
(
  select account_number,
  nvl(sum(NVL(d.AMOUNT_DUE,0) - NVL(d.AMOUNT_SETTLED,0) - NVL(d.ADJ_AMOUNT,0)),0) overd
  from fcbov.cltb_account_schedules@fcrptprd d,fcbov.sttm_dates@fcrptprd c
  where d.schedule_due_date<c.today and d.branch_code=c.branch_code and
        d.component_name in ('PRINCIPAL','MAIN_INT')
  group by account_number
)baza
on (baza.ACCOUNT_NUMBER=a.ACCOUNT_NUMBER)
when matched then
   update set a.overdue=baza.overd
when not matched then
  INSERT(ACCOUNT_NUMBER,OVERDUE,OUTSTANDING,COLLECTION,DATE_CREATED,CREATED_BY)
  VALUES(baza.ACCOUNT_NUMBER,baza.overd,0,0,sysdate,'admin');
commit;

--collection
merge into AUDIT_COLLECTION_SCHEDULE_HD a
using
(
   select account_number,
          nvl(sum(NVL(d.AMOUNT_DUE, 0) - NVL(d.AMOUNT_SETTLED, 0) - NVL(d.ADJ_AMOUNT, 0)), 0) coll
   from fcbov.cltb_account_schedules@fcrptprd d
   where d.component_name in ('PRINCIPAL', 'MAIN_INT')
   group by account_number
)baza
on (baza.ACCOUNT_NUMBER=a.ACCOUNT_NUMBER)
when matched then
   update set a.collection=baza.coll
when not matched then
  INSERT(ACCOUNT_NUMBER,OVERDUE,OUTSTANDING,COLLECTION,DATE_CREATED,CREATED_BY)
  VALUES(baza.ACCOUNT_NUMBER,0,0,baza.coll,sysdate,'admin');
commit;

--outstanding
merge into AUDIT_COLLECTION_SCHEDULE_HD a
using
(
     select
     COALESCE(a.account_number,b.account_number) as account_number,
     nvl(a.s1,0)-nvl(b.s2,0) as outstanding
     from
      (select account_number,nvl(sum(amount_recd),0) as s1
      from fcbov.cltb_amount_recd@fcrptprd group by account_number) a--SUMA 1 PENTRU FIECARE CONT
     FULL OUTER JOIN
      (select account_number,nvl(sum(amount_paid),0) as s2
      from fcbov.cltb_amount_paid@fcrptprd where component_name='PRINCIPAL'
      group by account_number) b--SUMA 2
     ON a.account_number=b.account_number
)baza
on (baza.ACCOUNT_NUMBER=a.ACCOUNT_NUMBER)
when matched then
   update set a.outstanding=baza.outstanding
when not matched then
  INSERT(ACCOUNT_NUMBER,OVERDUE,OUTSTANDING,COLLECTION,DATE_CREATED,CREATED_BY)
  VALUES(baza.ACCOUNT_NUMBER,0,baza.outstanding,0,sysdate,'admin');
commit;


--### SALVARE GRAFICE DE RAMBURSARE DIN ZIUA DE AZI, CA SA FIE FOLOSITE LA EXTRASUL DE MAINE
INSERT_STG_AUDIT_COL_SCHEDULE(wdatabancara);

--### Resetare sequence (Daca o sa folosesc)
--reset_seq('TEMP_SQ');

commit;


   message_log
  (widproces
  ,1  --info
  ,'insert_audit_col_schedule'
  ,  case when pdata is null then sysdate else to_date(pdata,'dd/mm/yyyy') end
  ,'End'
  , puser
  ,'batch'
  ,null);

wmesaj:='OK';
return wmesaj;

 exception
 when exceptie then
 rollback;
 
 message_log
  (widproces
  ,2  --eroare
  ,'insert_audit_col_schedule'
  ,case when pdata is null then sysdate else to_date(pdata,'dd/mm/yyyy') end
  ,wmesaj
  , puser
  ,'batch'
  ,null);
 
 return wmesaj;
when others then
 rollback;
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 
 message_log
  (widproces
  ,2  --eroare
  ,'insert_audit_col_schedule'
  ,  case when pdata is null then sysdate else to_date(pdata,'dd/mm/yyyy') end
  ,wmesaj
  , puser
  ,'batch'
  ,null);
 
 return wmesaj;
end insert_audit_col_schedule;

end AUDIT_REP_PKG;

/
