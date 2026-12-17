--------------------------------------------------------
--  DDL for Package Body UTILITY_REP_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."UTILITY_REP_PKG" is

function insert_utility_COR83(pidproces in number) return varchar2
is
wmesaj varchar2(4000);
--wdata_bancara date;
wproces BV_PROCESSES%rowtype;
wcnt number;
exceptie exception;

begin
  /*begin
  SELECT MAX(today) INTO wdata_bancara FROM fcbov.sttm_dates;
  exception
  when no_data_found then
  wmesaj:='Banking date not found in sttm_dates!';
  raise exceptie;
  end;*/
   begin
     select * into wproces from BV_PROCESSES a
     where a.pr_id=pidproces;
     exception
     when no_data_found then
          wmesaj:='Process does not exist:'||pidproces||'!';
     raise exceptie;
   end;

   update BV_PROCESSES set pr_started=sysdate,pr_status=2 where pr_id=pidproces;
   commit;

  message_log
  (pidproces
  ,1  --info
  ,'insert_utility_COR83'
  ,wproces.pr_bank_date
  ,'Start'
  ,wproces.pr_created_by
  ,wproces.pr_run_type
  ,wproces.pr_cont_adhoc);

   --wdata_bancara:=wproces.pr_bank_date;


--wdata_bancara:=to_date('03/02/2018','mm/dd/yyyy');---to_date('2019-12-12','yyyy-mm-dd');

EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML'; --CPRD-12357 31.03.2025

--sterg si adaug tranzactiile din data bancara pt care se ruleaza manual procesul
execute immediate 'truncate table stg_utility_all_ac_entries';

insert /*+ APPEND NOLOGGING */ into stg_utility_all_ac_entries
select /*+ PARALLEL(8) */ process_number,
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
ic_bal_inclusion,
bank_date,
sysdate,--date_created,
wproces.pr_created_by,--created_by,
delete_stat,
balance_upd,
product_code,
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
utility_account_flag,
event_sr_no,
amount_tag,
ft_payment_details1,
addl_text,
save_timestamp,
auth_timestamp
from bv_all_ac_entries
where trn_dt=wproces.pr_bank_date;
commit;

  execute immediate 'truncate table stg_utility_header';
  INSERT INTO stg_utility_header(
account_number,
ac_desc,
cust_no,
cust_file_name,customer_type,date_inserted,user_inserted)
  SELECT DISTINCT
  a.cust_ac_no,
  a.ac_desc ,
  c.customer_no,
  replace(replace(replace(substr(c.customer_name1,1,25),' ','_'),'&',''),'.','') name,customer_type,
  sysdate,   wproces.pr_created_by

  FROM   fcbov.sttm_customer c,
  (/*select distinct b.cust_ac_no  cust_ac_no
  from fcbov.STTM_TEMPLATE_EE_CU a
      ,fcbov.sttm_cust_account_custom b
      ,fcbov. sttm_cust_account c
      where a.template_name=b.template_name
      and a.auth_stat='A'
      AND a.record_stat='O'
      and b.cust_ac_no=c.cust_ac_no
      and c.auth_stat='A'
      AND c.record_stat='O' */ ----- VECHI
      select --a.type_name,
      distinct b.cust_ac_no cust_ac_no
from fcbov.STTM_STATIC_TYPE a, fcbov.sttm_cust_account b
where a.TYPE = 'UTILPAYDAT'
and substr(b.cust_ac_no,1,10)=a.type_name
and a.record_stat='O'
and a.auth_stat='A'
and b.record_stat='O'
) cl,
  fcbov.sttm_cust_account a
  WHERE 1=1
  --c.lutility_provider='Y'  --and c.customer_no='26130381'    AND Account_type='U'
  and a.cust_ac_no=cl.cust_ac_no
  AND c.customer_no=a.cust_no --and customer_type='C'
  ;
commit;

  execute immediate 'truncate table stg_utility_obpm_trn_det'; --adaugat 16.08.2022
  insert into stg_utility_obpm_trn_det
  select to_char(a.txn_ref_no) txn_ref_no
    ,a.txn_arch_dt
    ,c.payment_details_1||' '||c.payment_details_2||' '||c.payment_details_3||' '||c.payment_details_4||' '||d.cr_name field_val
    ,d.user_ref_no
    ,sysdate date_created
    ,pidproces proces_id
    ,wproces.pr_bank_date bank_date
    ,'PMTB_OUT_TXN' source_name
  from phbov.PMTB_OUT_TXN@phub a
  inner join phbov.patb_out_txn_detail@phub c on (c.txn_ref_no=a.txn_ref_no and a.TXN_ARCH_DT=c.TXN_ARCH_DT)
  inner join phbov.patb_out_txn@phub d on (a.txn_ref_no = d.txn_ref_no and a.TXN_ARCH_DT=d.TXN_ARCH_DT)
  inner join phbov.PATB_OUT_TXN_DRIVER@phub f on (f.txn_ref_no=a.txn_ref_no and f.TXN_ARCH_DT=a.TXN_ARCH_DT and f.TXN_STATUS <> 'V')
  where (1=1)
  and a.NETWORK_CODE = 'SEPASCT'
  and a.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num
                       from stg_utility_all_ac_entries st
                       where module='PM' and  REGEXP_LIKE(st.TRN_REF_NO, '^[[:digit:]]+$'))

UNION ALL

    select --select adaugat pentru pentru CPRD-7830 D. 19.01.2023
to_char(PATB_IN_TXN.txn_ref_no) txn_ref_no
,PATB_IN_TXN.txn_arch_dt
,PATB_IN_TXN_DETAIL.PAYMENT_DETAILS_1||' '||PATB_IN_TXN_DETAIL.PAYMENT_DETAILS_2||' '||PATB_IN_TXN_DETAIL.PAYMENT_DETAILS_3||' '||PATB_IN_TXN_DETAIL.PAYMENT_DETAILS_4 || ' ' || PATB_IN_TXN.CR_NAME  field_val
,null as user_ref_no
,sysdate date_created
,pidproces proces_id
,wproces.pr_bank_date bank_date
,'PATB_IN_TXN' source_name
from phbov.PATB_IN_TXN@PHUB PATB_IN_TXN
,phbov.PATB_IN_TXN_DETAIL@PHUB PATB_IN_TXN_DETAIL
where (1=1)
and PATB_IN_TXN.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num
                               from stg_utility_all_ac_entries
                               where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
                               and PATB_IN_TXN.txn_arch_dt=PATB_IN_TXN_DETAIL.txn_arch_dt
                               and PATB_IN_TXN.txn_ref_no=PATB_IN_TXN_DETAIL.txn_ref_no;

commit;

    
  --add 03.04.2025 - CPRD-12357  
  execute immediate 'truncate table stg_utility_trn_union';
  
  --insert 1 -- PC module
  INSERT /*+ APPEND NOLOGGING */ INTO stg_utility_trn_union(account_number,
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
                                        contract,
                                        field_position
                                       )
      select /*+ PARALLEL(8) */ distinct p3.cust_ac_no                                 account_number
                  , p3.txn_branch                                        txn_branch
                  , decode(drcr, 'D', '-', '+')                          DRCR_IND
                  , p3.trn_date                                          trn_date
                  -- txn_amount
                  , trim(to_char(nvl(p3.txn_amount, 0), 999999999.99))   amount
                  , ccy
                  , p3.maker_id                                          maker_id
                  , RPAD(substr(nvl(p3.field_val, ' '), 1, 30), 30, ' ') UTILITY_PAYMENT_FIELDS
                  , trnref                                               trn_ref
                  , nvl(wproces.pr_created_by, 'admin')
                  , sysdate
                  , p3.xref                                              contract
                  , nvl(field_position,1)                                field_position --am adaugat nvl in caz ca se pune null din left join-uri --17.07.2020
           from (
                  --modulul PC ############# --adaugat 17.07.2020
                  select a.cust_ac_no
                        --, substr(a.cust_ac_no,1,10) cust_ac
                        , b.trn_ref_no xref
                        , b.trn_dt trn_date
                        , a.txn_amount txn_amount
                        , a.branch_of_input txn_branch
                        , a.payment_details_1||' '||a.payment_details_2||' '||a.payment_details_3||' '||a.payment_details_4||' '||a.cpty_name field_val
                        , 1 field_position
                        , '' field_name --nu se foloseste
                        , a.maker_id
                        , '' type_field --nu se foloseste
                        , b.trn_ref_no trnref --l-am luat din tabela de tranzactii
                        , b.ac_ccy ccy
                        , b.drcr_ind drcr
                  from fcbov.pctb_contract_master a
                  , stg_utility_all_ac_entries b --stg_trn_daily_log b --fcbov.actb_daily_log b
                  , fcbov.STTM_STATIC_TYPE F
                  where  f.TYPE = 'UTILTRNSCT'
                  and f.record_stat='O'
                  AND f.auth_stat='A'
                  and f.type_name=substr(a.cust_ac_no,1,10)
                  and a.product_code like ('SC%')
                  and b.trn_ref_no=a.prod_ref_no
                  and a.cust_ac_no=b.ac_no
                  and b.delete_stat<>'D'
                  AND A.CONTRACT_STATUS<>'V'
                  and b.amount_tag='AMT_EQUIV'
                  --END modulul PC #########
           ) p3 --- trn util Teo
           where exists(select 1 from stg_utility_header uh where uh.account_number = p3.cust_ac_no) --cust_ac_no in (select account_number from  stg_utility_header)
           and nvl(field_position,1) <= 4; --am adaugat nvl --17.07.2020                               
  commit;
  
  -- insert 2 -- obpm
  INSERT /*+ APPEND NOLOGGING */ INTO stg_utility_trn_union(account_number,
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
                                        contract,
                                        field_position
                                       )
      select /*+ PARALLEL(8) */ distinct p3.cust_ac_no                                 account_number
                  , p3.txn_branch                                        txn_branch
                  , decode(drcr, 'D', '-', '+')                          DRCR_IND
                  , p3.trn_date                                          trn_date
                  -- txn_amount
                  , trim(to_char(nvl(p3.txn_amount, 0), 999999999.99))   amount
                  , ccy
                  , p3.maker_id                                          maker_id
                  , RPAD(substr(nvl(p3.field_val, ' '), 1, 30), 30, ' ') UTILITY_PAYMENT_FIELDS
                  , trnref                                               trn_ref
                  , nvl(wproces.pr_created_by, 'admin')
                  , sysdate
                  , p3.xref                                              contract
                  , nvl(field_position,1)                                field_position --am adaugat nvl in caz ca se pune null din left join-uri --17.07.2020
           from (
                 select b.ac_no cust_ac_no--e.txn_account
                  , b.trn_ref_no xref
                  , b.trn_dt trn_date
                  , b.lcy_amount txn_amount --e.txn_amount txn_amount
                  , b.branch_code txn_branch --e.txn_branch txn_branch
                  , c.field_val
                  , 1 field_position
                  , ''  field_name --nu se foloseste
                  , c.user_ref_no  maker_id
                  , '' type_field --nu se foloseste
                  , b.trn_ref_no trnref --l-am luat din tabela de tranzactii
                  , b.ac_ccy ccy
                  , b.drcr_ind drcr
                  from stg_utility_all_ac_entries b
                  inner join stg_utility_obpm_trn_det c on (b.trn_ref_no = c.txn_ref_no and c.source_name = 'PMTB_OUT_TXN')
                  inner join fcbov.STTM_STATIC_TYPE p on (p.type_name=substr(b.ac_no,1,10))
                  where  p.TYPE = 'UTILTRNSCT'
                  and p.record_stat='O'
                  AND p.auth_stat='A'
                  and b.delete_stat<>'D'
                  and b.amount_tag='AMT_EQUIV'
                  --end detalii OBPM 
           ) p3 --- trn util Teo
           where exists(select 1 from stg_utility_header uh where uh.account_number = p3.cust_ac_no) --cust_ac_no in (select account_number from  stg_utility_header)
           and nvl(field_position,1) <= 4; --am adaugat nvl --17.07.2020                               
  commit;
  
  --insert 3
  INSERT /*+ APPEND NOLOGGING */ INTO stg_utility_trn_union(account_number,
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
                                        contract,
                                        field_position
                                       )
      select /*+ PARALLEL(8) */ distinct p3.cust_ac_no                                 account_number
                  , p3.txn_branch                                        txn_branch
                  , decode(drcr, 'D', '-', '+')                          DRCR_IND
                  , p3.trn_date                                          trn_date
                  -- txn_amount
                  , trim(to_char(nvl(p3.txn_amount, 0), 999999999.99))   amount
                  , ccy
                  , p3.maker_id                                          maker_id
                  , RPAD(substr(nvl(p3.field_val, ' '), 1, 30), 30, ' ') UTILITY_PAYMENT_FIELDS
                  , trnref                                               trn_ref
                  , nvl(wproces.pr_created_by, 'admin')
                  , sysdate
                  , p3.xref                                              contract
                  , nvl(field_position,1)                                field_position --am adaugat nvl in caz ca se pune null din left join-uri --17.07.2020
           from (
                 select b.ac_no cust_ac_no--select adaugat pentru pentru CPRD-7830 D. 19.01.2023
                  , b.trn_ref_no xref
                  , b.trn_dt trn_date
                  , b.lcy_amount txn_amount --e.txn_amount txn_amount
                  , b.branch_code txn_branch --e.txn_branch txn_branch
                  , c.field_val
                  , 1 field_position
                  , ''  field_name --nu se foloseste
                  , c.user_ref_no maker_id
                  , '' type_field --nu se foloseste
                  , b.trn_ref_no trnref --l-am luat din tabela de tranzactii
                  , b.ac_ccy ccy
                  , b.drcr_ind drcr
                  from stg_utility_all_ac_entries b
                  inner join stg_utility_obpm_trn_det c on (b.trn_ref_no = c.txn_ref_no and c.source_name = 'PATB_IN_TXN')
                  inner join fcbov.STTM_STATIC_TYPE p on (p.type_name=substr(b.ac_no,1,10))
                  inner join bv_parametrii prm on (prm.pr_nume='THIRDPARTY' and prm.pr_valoare1_ro = b.ac_no) --CPRD-7830 D. 19.01.2023
                  where p.TYPE = 'UTILTRNSCT'
                  and p.record_stat='O'
                  AND p.auth_stat='A'
                  and b.delete_stat<>'D'
                  and b.amount_tag='XFER_AMT'
           ) p3 --- trn util Teo
           where exists(select 1 from stg_utility_header uh where uh.account_number = p3.cust_ac_no) --cust_ac_no in (select account_number from  stg_utility_header)
           and nvl(field_position,1) <= 4; --am adaugat nvl --17.07.2020                               
  commit;
  
  --insert 4 --Cheque data
  INSERT /*+ APPEND NOLOGGING */ INTO stg_utility_trn_union(account_number,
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
                                        contract,
                                        field_position
                                       )
      select /*+ PARALLEL(8) */ distinct p3.cust_ac_no                                 account_number
                  , p3.txn_branch                                        txn_branch
                  , decode(drcr, 'D', '-', '+')                          DRCR_IND
                  , p3.trn_date                                          trn_date
                  -- txn_amount
                  , trim(to_char(nvl(p3.txn_amount, 0), 999999999.99))   amount
                  , ccy
                  , p3.maker_id                                          maker_id
                  , RPAD(substr(nvl(p3.field_val, ' '), 1, 30), 30, ' ') UTILITY_PAYMENT_FIELDS
                  , trnref                                               trn_ref
                  , nvl(wproces.pr_created_by, 'admin')
                  , sysdate
                  , p3.xref                                              contract
                  , nvl(field_position,1)                                field_position --am adaugat nvl in caz ca se pune null din left join-uri --17.07.2020
           from (
                 -- Cheque data ########################
                  select  p1.cust_ac_no cust_ac_no
                          , p1.xref
                          , p1.trn_date
                          , decode(e.ac_ccy,'EUR',e.lcy_amount,e.fcy_amount) txn_amount
                          , clr.branch_code txn_branch
                          , p1.field_val
                          , nvl(p1.field_position,1) field_position --am adaugat si aici nvl --17.07.2020
                          , field_name
                          , clr.maker_id
                          , type_field
                          , clr.reference_no trnref
                          , e.ac_ccy ccy
                          , 'C' drcr

                  from ( --modificat 17.07.2020 -> inner join in left join
                      select a.cust_ac_no cust_ac_no
                           , a.xref xref
                           , a.trn_date trn_date
                           , a.num_field_name field_name
                           , to_char(a.num_field_val) field_val
                           , b.template_name template_name
                           , c.field_position field_position --poate fi null
                           , 'Num' type_field
                      from fcbov.sttm_template_num_rt_ee_cu a
                      left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no=b.cust_ac_no)
                      left join fcbov.STTM_TEMPLATE_NUM_EE_CU c on (b.template_name=c.template_name and a.num_field_name=c.field_name)

                      union all

                      select a.cust_ac_no cust_ac_no
                           , a.xref xref
                           , a.trn_date trn_date
                           , a.text_field_name field_name
                           , a.text_field_val field_val
                           , b.template_name template_name
                           , c.field_position field_position --poate fi null
                           , 'Text' type_field
                      from fcbov.STTM_TEMPLATE_TEXT_RT_EE_CU a
                      left join fcbov.sttm_cust_account_custom b on(a.cust_ac_no=b.cust_ac_no)
                      left join fcbov.STTM_TEMPLATE_text_EE_CU c on (b.template_name=c.template_name and a.text_field_name=c.field_name)

                      union all

                      select a.cust_ac_no cust_ac_no
                           , a.xref xref
                           , a.trn_date trn_date
                           , a.date_field_name field_name
                           , to_char(a.date_field_val,'dd/mm/yyyy') field_val
                           , b.template_name template_name
                           , c.field_position field_position --poate fi null
                           , 'Date' type_field
                      from fcbov.STTM_TEMPLATE_DATE_RT_EE_CU a
                      left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no=b.cust_ac_no)
                      left join fcbov.STTM_TEMPLATE_date_EE_CU c on (b.template_name=c.template_name and a.date_field_name=c.field_name)

                  ) p1,
                  fcbov.cstb_clearing_master clr
                  , stg_utility_all_ac_entries e --stg_trn_daily_log e--bv_all_ac_entries e --2/21/2020 e incet
                  where (1 = 1)
                  and e.trn_dt = wproces.pr_bank_date
                  and p1.xref = clr.xref
                  and clr.record_stat = 'O'
                  AND clr.auth_stat = 'A'
                  and p1.xref = e.EXTERNAL_REF_NO
                  and p1.cust_ac_no = e.ac_no
                  --2/21/2020 COnditii noi pt ca stg_trn_daily_log
                  and nvl(e.delete_stat,'N') <> 'D' and nvl(e.balance_upd,'N')='U'
                  ----### END CHEC DATA
           ) p3 --- trn util Teo
           where exists(select 1 from stg_utility_header uh where uh.account_number = p3.cust_ac_no) --cust_ac_no in (select account_number from  stg_utility_header)
           and nvl(field_position,1) <= 4; --am adaugat nvl --17.07.2020                               
  commit;
  
  --insert 5 --RT
  INSERT /*+ APPEND NOLOGGING */ INTO stg_utility_trn_union(account_number,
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
                                        contract,
                                        field_position
                                       )
      select /*+ PARALLEL(8) */ distinct p3.cust_ac_no                                 account_number
                  , p3.txn_branch                                        txn_branch
                  , decode(drcr, 'D', '-', '+')                          DRCR_IND
                  , p3.trn_date                                          trn_date
                  -- txn_amount
                  , trim(to_char(nvl(p3.txn_amount, 0), 999999999.99))   amount
                  , ccy
                  , p3.maker_id                                          maker_id
                  , RPAD(substr(nvl(p3.field_val, ' '), 1, 30), 30, ' ') UTILITY_PAYMENT_FIELDS
                  , trnref                                               trn_ref
                  , nvl(wproces.pr_created_by, 'admin')
                  , sysdate
                  , p3.xref                                              contract
                  , nvl(field_position,1)                                field_position --am adaugat nvl in caz ca se pune null din left join-uri --17.07.2020
           from (
                 -- RT data ############
                  select p1.cust_ac_no cust_ac_no
                        , p1.xref
                        , p1.trn_date
                        , decode(e.ac_ccy, 'EUR', e.lcy_amount, e.fcy_amount) txn_amount
                        , casa.branch_code txn_branch
                        , p1.field_val
                        , nvl(p1.field_position,1) field_position --am adaugat si aici nvl --17.07.2020
                        , field_name
                        , casa.maker_id
                        , type_field
                        , casa.trn_ref_no trnref
                        , e.ac_ccy ccy
                        , 'C' drcr
                  from (--modificat 17.07.2020 -> inner join in left join
                         select a.cust_ac_no             cust_ac_no
                                , a.xref                   xref
                                , a.trn_date               trn_date
                                , a.num_field_name         field_name
                                , to_char(a.num_field_val) field_val
                                , b.template_name          template_name
                                , c.field_position         field_position --poate fi null
                                , 'Num'                    type_field
                          from fcbov.sttm_template_num_rt_ee_cu a
                          left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                          left join fcbov.STTM_TEMPLATE_NUM_EE_CU c on (b.template_name = c.template_name and a.num_field_name = c.field_name)

                          union all

                          select a.cust_ac_no      cust_ac_no
                                , a.xref            xref
                                , a.trn_date        trn_date
                                , a.text_field_name field_name
                                , a.text_field_val  field_val
                                , b.template_name   template_name
                                , c.field_position  field_position --poate fi null
                                , 'Text'            type_field
                          from fcbov.STTM_TEMPLATE_TEXT_RT_EE_CU a
                          left join  fcbov.sttm_cust_account_custom b on a.cust_ac_no=b.cust_ac_no
                          left join  fcbov.STTM_TEMPLATE_text_EE_CU c on b.template_name=c.template_name and a.text_field_name=c.field_name

                          union all

                          select a.cust_ac_no                            cust_ac_no
                                , a.xref                                  xref
                                , a.trn_date                              trn_date
                                , a.date_field_name                       field_name
                                , to_char(a.date_field_val, 'dd/mm/yyyy') field_val
                                , b.template_name                         template_name
                                , c.field_position                        field_position --poate fi null
                                , 'Date'                                  type_field
                          from fcbov.STTM_TEMPLATE_DATE_RT_EE_CU a
                          left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                          left join fcbov.STTM_TEMPLATE_date_EE_CU c on (b.template_name = c.template_name and a.date_field_name = c.field_name)

                  ) p1
                  , fcbov.detb_rtl_teller casa
                  , stg_utility_all_ac_entries e --stg_trn_daily_log e
                  where e.trn_dt = wproces.pr_bank_date
                  and p1.xref = casa.xref
                  and casa.record_stat = 'A'
                  AND casa.auth_stat = 'A'
                  and p1.xref = e.EXTERNAL_REF_NO
                  and p1.cust_ac_no = e.ac_no
                  --2/21/2020 COnditii noi pt ca stg_trn_daily_log
                  and nvl(e.delete_stat,'N') <> 'D' and nvl(e.balance_upd,'N')='U'
                  -- END RT data ########
           ) p3 --- trn util Teo
           where exists(select 1 from stg_utility_header uh where uh.account_number = p3.cust_ac_no) --cust_ac_no in (select account_number from  stg_utility_header)
           and nvl(field_position,1) <= 4; --am adaugat nvl --17.07.2020                               
  commit;
  
  --insert 6 --SITB data
  INSERT /*+ APPEND NOLOGGING */ INTO stg_utility_trn_union(account_number,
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
                                        contract,
                                        field_position
                                       )
      select /*+ PARALLEL(8) */ distinct p3.cust_ac_no                                 account_number
                  , p3.txn_branch                                        txn_branch
                  , decode(drcr, 'D', '-', '+')                          DRCR_IND
                  , p3.trn_date                                          trn_date
                  -- txn_amount
                  , trim(to_char(nvl(p3.txn_amount, 0), 999999999.99))   amount
                  , ccy
                  , p3.maker_id                                          maker_id
                  , RPAD(substr(nvl(p3.field_val, ' '), 1, 30), 30, ' ') UTILITY_PAYMENT_FIELDS
                  , trnref                                               trn_ref
                  , nvl(wproces.pr_created_by, 'admin')
                  , sysdate
                  , p3.xref                                              contract
                  , nvl(field_position,1)                                field_position --am adaugat nvl in caz ca se pune null din left join-uri --17.07.2020
           from (
                 -- SITB data #########
                  select p2.cust_ac_no                                                cust_ac_no
                          , p2.xref
                          , dlog.trn_dt                                                  trn_date
                          , decode(dlog.ac_ccy, 'EUR', dlog.lcy_amount, dlog.fcy_amount) txn_amount
                          , substr(p2.xref, 1, 3)                                        txn_branch
                          , p2.field_val
                          , nvl(p2.field_position,1)                                     field_position --am adaugat si aici nvl --17.07.2020
                          , field_name
                          , dlog.user_id                                                 maker_id
                          , type_field
                          , dlog.trn_ref_no                                              trnref
                          , dlog.ac_ccy                                                  ccy
                          , dlog.drcr_ind                                                drcr
                  from (--modificat 17.07.2020 -> inner join in left join
                       select a.cust_ac_no      cust_ac_no
                              , a.contract_ref_no xref
                              , a.text_field_name field_name
                              , a.text_field_val  field_val
                              , b.template_name   template_name
                              , c.field_position  field_position --poate fi null
                              , 'Text'            type_field
                       from (select *
                             from (select t.*,
                                          row_number() over (partition by CONTRACT_REF_NO, text_field_name order by event_seq_no desc) rn
                                   from fcbov.SITB_TEMPLATE_TEXT_EE_CU t)
                             where rn = 1) a
                       left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                       left join fcbov.STTM_TEMPLATE_text_EE_CU c on (b.template_name = c.template_name and a.text_field_name = c.field_name)

                       union all

                       select a.cust_ac_no             cust_ac_no
                              , a.contract_ref_no        xref
                              , a.num_field_name         field_name
                              , to_char(a.num_field_val) field_val
                              , b.template_name          template_name
                              , c.field_position         field_position --poate fi null
                              , 'Num'                    type_field
                       from fcbov.SITB_TEMPLATE_NUM_EE_CU a
                       left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                       left join fcbov.STTM_TEMPLATE_NUM_EE_CU c on (b.template_name = c.template_name and a.num_field_name = c.field_name)
                       where a.event_seq_no = (select max(event_seq_no)
                                               from fcbov.SITB_TEMPLATE_NUM_EE_CU
                                               where a.CONTRACT_REF_NO = CONTRACT_REF_NO and a.num_field_name = num_field_name)

                       union all

                       select a.cust_ac_no                            cust_ac_no
                              , a.contract_ref_no                       xref
                              , a.date_field_name                       field_name
                              , to_char(a.date_field_val, 'dd/mm/yyyy') field_val
                              , b.template_name                         template_name
                              , c.field_position                        field_position --poate fi null
                              , 'Date'                                  type_field
                       from fcbov.SITB_TEMPLATE_DATE_EE_CU a
                       left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                       left join fcbov.STTM_TEMPLATE_DATE_EE_CU c on (b.template_name = c.template_name and a.date_field_name = c.field_name)
                       where a.event_seq_no = (select max(event_seq_no)
                                               from fcbov.SITB_TEMPLATE_DATE_EE_CU
                                               where  a.CONTRACT_REF_NO = CONTRACT_REF_NO and a.date_field_name = date_field_name)
                  ) p2
                  , stg_utility_all_ac_entries dlog --stg_trn_daily_log dlog
                  where dlog.trn_dt = wproces.pr_bank_date
                  and p2.xref = dlog.trn_ref_no
                  and p2.cust_ac_no = dlog.ac_no
                  --2/21/2020 COnditii noi pt ca stg_trn_daily_log
                  and nvl(dlog.delete_stat,'N') <> 'D' and nvl(dlog.balance_upd,'N')='U'
                  -- END SITB data #####
           ) p3 --- trn util Teo
           where exists(select 1 from stg_utility_header uh where uh.account_number = p3.cust_ac_no) --cust_ac_no in (select account_number from  stg_utility_header)
           and nvl(field_position,1) <= 4; --am adaugat nvl --17.07.2020                               
  commit;
  
  
  ----end changes 03.04.2025 

  execute immediate 'truncate table stg_utility_transactions';
  
  --changed on 03.04.2025
  INSERT /*+ APPEND NOLOGGING */ INTO stg_utility_transactions(account_number,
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
      select /*+ PARALLEL(8) */ account_number --CPRD-12357 31.03.2025
             , branch_code
             , DRCR_IND
             , trn_dt
             , amount
             , ccy
             , maker_id
             , 'D' || substr(LISTAGG(UTILITY_PAYMENT_FIELDS) WITHIN GROUP (ORDER BY field_position ASC), 1, 120) UTILITY_PAYMENT_FIELDS
             , substr(trn_ref, 1, 3) || to_char(wproces.pr_bank_date, 'YYYYMMDD') || substr(trn_ref, 4, 16) ||'*' TRN_ref
             , created_by --nvl(wproces.pr_created_by, 'admin')
             , sysdate ---aici vreau sa scot, sa pun pe tabel default value 'admin', sysdate, nu are rost sa punem in group by
             , contract
      from stg_utility_trn_union
      group by account_number,
               branch_code,
               DRCR_IND,
               trn_dt,
               amount,
               ccy,
               maker_id, TRN_REF,
               created_by, --nvl(wproces.pr_created_by, 'admin'),
               sysdate,
               contract;
  commit;
      
      
--moved up on 03.04.2025 and divided into several inserts          
/*
  INSERT /*+ APPEND NOLOGGING * / INTO stg_utility_transactions(account_number,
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
      select /*+ PARALLEL(8) * / account_number --CPRD-12357 31.03.2025
             , txn_branch
             , DRCR_IND
             , trn_date
             , amount
             , ccy
             , maker_id
             , 'D' || substr(LISTAGG(UTILITY_PAYMENT_FIELDS) WITHIN GROUP (ORDER BY field_position ASC), 1, 120) UTILITY_PAYMENT_FIELDS
             , substr(trn_ref, 1, 3) || to_char(wproces.pr_bank_date, 'YYYYMMDD') || substr(trn_ref, 4, 16) ||'*' TRN_ref
             , nvl(wproces.pr_created_by, 'admin')
             , sysdate ---aici vreau sa scot, sa pun pe tabel default value 'admin', sysdate, nu are rost sa punem in group by
             , contract
      from (
           select distinct p3.cust_ac_no                                 account_number
                  , p3.txn_branch                                        txn_branch
                  , decode(drcr, 'D', '-', '+')                          DRCR_IND
                  , p3.trn_date                                          trn_date
                  -- txn_amount
                  , trim(to_char(nvl(p3.txn_amount, 0), 999999999.99))   amount
                  , ccy
                  , p3.maker_id                                          maker_id
                  , RPAD(substr(nvl(p3.field_val, ' '), 1, 30), 30, ' ') UTILITY_PAYMENT_FIELDS
                  , trnref                                               trn_ref
                  , p3.xref                                              contract
                  , nvl(field_position,1)                                field_position --am adaugat nvl in caz ca se pune null din left join-uri --17.07.2020
           from (
                  --modulul PC ############# --adaugat 17.07.2020
                  select a.cust_ac_no
                        --, substr(a.cust_ac_no,1,10) cust_ac
                        , b.trn_ref_no xref
                        , b.trn_dt trn_date
                        , a.txn_amount txn_amount
                        , a.branch_of_input txn_branch
                        , a.payment_details_1||' '||a.payment_details_2||' '||a.payment_details_3||' '||a.payment_details_4||' '||a.cpty_name field_val
                        , 1 field_position
                        , '' field_name --nu se foloseste
                        , a.maker_id
                        , '' type_field --nu se foloseste
                        , b.trn_ref_no trnref --l-am luat din tabela de tranzactii
                        , b.ac_ccy ccy
                        , b.drcr_ind drcr
                  from fcbov.pctb_contract_master a
                  , stg_utility_all_ac_entries b --stg_trn_daily_log b --fcbov.actb_daily_log b
                  , fcbov.STTM_STATIC_TYPE F
                  where  f.TYPE = 'UTILTRNSCT'
                  and f.record_stat='O'
                  AND f.auth_stat='A'
                  and f.type_name=substr(a.cust_ac_no,1,10)
                  and a.product_code like ('SC%')
                  and b.trn_ref_no=a.prod_ref_no
                  and a.cust_ac_no=b.ac_no
                  and b.delete_stat<>'D'
                  AND A.CONTRACT_STATUS<>'V'
                  and b.amount_tag='AMT_EQUIV'
                  --END modulul PC #########

                  UNION ALL

                  --detalii OBPM --adaugt 21.07.2022 - CREQ-690
                  /*select b.ac_no --e.txn_account
                  , b.trn_ref_no xref
                  , b.trn_dt trn_date
                  , b.lcy_amount txn_amount --e.txn_amount txn_amount
                  , b.branch_code txn_branch --e.txn_branch txn_branch
                  , c.payment_details_1||' '||c.payment_details_2||' '||c.payment_details_3||' '||c.payment_details_4||' '||d.cr_name field_val
                  , 1 field_position
                  , '' field_name --nu se foloseste
                  , d.user_ref_no
                  , '' type_field --nu se foloseste
                  , b.trn_ref_no trnref --l-am luat din tabela de tranzactii
                  , b.ac_ccy ccy
                  , b.drcr_ind drcr
                  from stg_utility_all_ac_entries b -- stg_trn_daily_log b
                  inner join phbov.PMTB_OUT_TXN@phub a on (b.trn_ref_no = to_char(a.txn_ref_no) and a.NETWORK_CODE = 'SEPASCT')
                  inner join phbov.patb_out_txn_detail@phub c on (c.txn_ref_no=a.txn_ref_no and a.TXN_ARCH_DT=c.TXN_ARCH_DT)
                  inner join phbov.patb_out_txn@phub d on (a.txn_ref_no = d.txn_ref_no and a.TXN_ARCH_DT=d.TXN_ARCH_DT)
                  inner join phbov.PATB_OUT_TXN_DRIVER@phub f on (f.txn_ref_no=a.txn_ref_no and f.TXN_ARCH_DT=a.TXN_ARCH_DT and f.TXN_STATUS <> 'V')
                  --inner join phbov.pmtb_accounting_entries@phub e
                   --on e.txn_account=b.ac_no and e.txn_branch=b.branch_code and e.trn_dt=b.trn_dt and e.reference_no=b.trn_ref_no
                  inner join fcbov.STTM_STATIC_TYPE p on (p.type_name=substr(b.ac_no,1,10))
                  where  p.TYPE = 'UTILTRNSCT'
                  and p.record_stat='O'
                  AND p.auth_stat='A'
                  and b.delete_stat<>'D'
                  and b.amount_tag='AMT_EQUIV'* / ---modificat 16.08.2022

                  select b.ac_no --e.txn_account
                  , b.trn_ref_no xref
                  , b.trn_dt trn_date
                  , b.lcy_amount txn_amount --e.txn_amount txn_amount
                  , b.branch_code txn_branch --e.txn_branch txn_branch
                  , c.field_val
                  , 1 field_position
                  , ''  field_name --nu se foloseste
                  , c.user_ref_no
                  , '' type_field --nu se foloseste
                  , b.trn_ref_no trnref --l-am luat din tabela de tranzactii
                  , b.ac_ccy ccy
                  , b.drcr_ind drcr
                  from stg_utility_all_ac_entries b
                  inner join stg_utility_obpm_trn_det c on (b.trn_ref_no = c.txn_ref_no and c.source_name = 'PMTB_OUT_TXN')
                  inner join fcbov.STTM_STATIC_TYPE p on (p.type_name=substr(b.ac_no,1,10))
                  where  p.TYPE = 'UTILTRNSCT'
                  and p.record_stat='O'
                  AND p.auth_stat='A'
                  and b.delete_stat<>'D'
                  and b.amount_tag='AMT_EQUIV'
                  --end detalii OBPM

                  UNION ALL

                   select b.ac_no --select adaugat pentru pentru CPRD-7830 D. 19.01.2023
                  , b.trn_ref_no xref
                  , b.trn_dt trn_date
                  , b.lcy_amount txn_amount --e.txn_amount txn_amount
                  , b.branch_code txn_branch --e.txn_branch txn_branch
                  , c.field_val
                  , 1 field_position
                  , ''  field_name --nu se foloseste
                  , c.user_ref_no
                  , '' type_field --nu se foloseste
                  , b.trn_ref_no trnref --l-am luat din tabela de tranzactii
                  , b.ac_ccy ccy
                  , b.drcr_ind drcr
                  from stg_utility_all_ac_entries b
                  inner join stg_utility_obpm_trn_det c on (b.trn_ref_no = c.txn_ref_no and c.source_name = 'PATB_IN_TXN')
                  inner join fcbov.STTM_STATIC_TYPE p on (p.type_name=substr(b.ac_no,1,10))
                  inner join bv_parametrii prm on (prm.pr_nume='THIRDPARTY' and prm.pr_valoare1_ro = b.ac_no) --CPRD-7830 D. 19.01.2023
                  where p.TYPE = 'UTILTRNSCT'
                  and p.record_stat='O'
                  AND p.auth_stat='A'
                  and b.delete_stat<>'D'
                  and b.amount_tag='XFER_AMT'



                  UNION ALL


                  -- Cheque data ########################
                  select  p1.cust_ac_no cust_ac_no
                          , p1.xref
                          , p1.trn_date
                          , decode(e.ac_ccy,'EUR',e.lcy_amount,e.fcy_amount) txn_amount
                          , clr.branch_code txn_branch
                          , p1.field_val
                          , nvl(p1.field_position,1) field_position --am adaugat si aici nvl --17.07.2020
                          , field_name
                          , clr.maker_id
                          , type_field
                          , clr.reference_no trnref
                          , e.ac_ccy ccy
                          , 'C' drcr

                  from ( --modificat 17.07.2020 -> inner join in left join
                      select a.cust_ac_no cust_ac_no
                           , a.xref xref
                           , a.trn_date trn_date
                           , a.num_field_name field_name
                           , to_char(a.num_field_val) field_val
                           , b.template_name template_name
                           , c.field_position field_position --poate fi null
                           , 'Num' type_field
                      from fcbov.sttm_template_num_rt_ee_cu a
                      left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no=b.cust_ac_no)
                      left join fcbov.STTM_TEMPLATE_NUM_EE_CU c on (b.template_name=c.template_name and a.num_field_name=c.field_name)

                      union all

                      select a.cust_ac_no cust_ac_no
                           , a.xref xref
                           , a.trn_date trn_date
                           , a.text_field_name field_name
                           , a.text_field_val field_val
                           , b.template_name template_name
                           , c.field_position field_position --poate fi null
                           , 'Text' type_field
                      from fcbov.STTM_TEMPLATE_TEXT_RT_EE_CU a
                      left join fcbov.sttm_cust_account_custom b on(a.cust_ac_no=b.cust_ac_no)
                      left join fcbov.STTM_TEMPLATE_text_EE_CU c on (b.template_name=c.template_name and a.text_field_name=c.field_name)

                      union all

                      select a.cust_ac_no cust_ac_no
                           , a.xref xref
                           , a.trn_date trn_date
                           , a.date_field_name field_name
                           , to_char(a.date_field_val,'dd/mm/yyyy') field_val
                           , b.template_name template_name
                           , c.field_position field_position --poate fi null
                           , 'Date' type_field
                      from fcbov.STTM_TEMPLATE_DATE_RT_EE_CU a
                      left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no=b.cust_ac_no)
                      left join fcbov.STTM_TEMPLATE_date_EE_CU c on (b.template_name=c.template_name and a.date_field_name=c.field_name)

                  ) p1,
                  fcbov.cstb_clearing_master clr
                  , stg_utility_all_ac_entries e --stg_trn_daily_log e--bv_all_ac_entries e --2/21/2020 e incet
                  where (1 = 1)
                  and e.trn_dt = wproces.pr_bank_date
                  and p1.xref = clr.xref
                  and clr.record_stat = 'O'
                  AND clr.auth_stat = 'A'
                  and p1.xref = e.EXTERNAL_REF_NO
                  and p1.cust_ac_no = e.ac_no
                  --2/21/2020 COnditii noi pt ca stg_trn_daily_log
                  and nvl(e.delete_stat,'N') <> 'D' and nvl(e.balance_upd,'N')='U'
                  ----### END CHEC DATA

                  UNION ALL

                  -- RT data ############
                  select p1.cust_ac_no cust_ac_no
                        , p1.xref
                        , p1.trn_date
                        , decode(e.ac_ccy, 'EUR', e.lcy_amount, e.fcy_amount) txn_amount
                        , casa.branch_code txn_branch
                        , p1.field_val
                        , nvl(p1.field_position,1) field_position --am adaugat si aici nvl --17.07.2020
                        , field_name
                        , casa.maker_id
                        , type_field
                        , casa.trn_ref_no trnref
                        , e.ac_ccy
                        , 'C' drcr
                  from (--modificat 17.07.2020 -> inner join in left join
                         select a.cust_ac_no             cust_ac_no
                                , a.xref                   xref
                                , a.trn_date               trn_date
                                , a.num_field_name         field_name
                                , to_char(a.num_field_val) field_val
                                , b.template_name          template_name
                                , c.field_position         field_position --poate fi null
                                , 'Num'                    type_field
                          from fcbov.sttm_template_num_rt_ee_cu a
                          left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                          left join fcbov.STTM_TEMPLATE_NUM_EE_CU c on (b.template_name = c.template_name and a.num_field_name = c.field_name)

                          union all

                          select a.cust_ac_no      cust_ac_no
                                , a.xref            xref
                                , a.trn_date        trn_date
                                , a.text_field_name field_name
                                , a.text_field_val  field_val
                                , b.template_name   template_name
                                , c.field_position  field_position --poate fi null
                                , 'Text'            type_field
                          from fcbov.STTM_TEMPLATE_TEXT_RT_EE_CU a
                          left join  fcbov.sttm_cust_account_custom b on a.cust_ac_no=b.cust_ac_no
                          left join  fcbov.STTM_TEMPLATE_text_EE_CU c on b.template_name=c.template_name and a.text_field_name=c.field_name

                          union all

                          select a.cust_ac_no                            cust_ac_no
                                , a.xref                                  xref
                                , a.trn_date                              trn_date
                                , a.date_field_name                       field_name
                                , to_char(a.date_field_val, 'dd/mm/yyyy') field_val
                                , b.template_name                         template_name
                                , c.field_position                        field_position --poate fi null
                                , 'Date'                                  type_field
                          from fcbov.STTM_TEMPLATE_DATE_RT_EE_CU a
                          left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                          left join fcbov.STTM_TEMPLATE_date_EE_CU c on (b.template_name = c.template_name and a.date_field_name = c.field_name)

                  ) p1
                  , fcbov.detb_rtl_teller casa
                  , stg_utility_all_ac_entries e --stg_trn_daily_log e
                  where e.trn_dt = wproces.pr_bank_date
                  and p1.xref = casa.xref
                  and casa.record_stat = 'A'
                  AND casa.auth_stat = 'A'
                  and p1.xref = e.EXTERNAL_REF_NO
                  and p1.cust_ac_no = e.ac_no
                  --2/21/2020 COnditii noi pt ca stg_trn_daily_log
                  and nvl(e.delete_stat,'N') <> 'D' and nvl(e.balance_upd,'N')='U'
                  -- END RT data ########

                  UNION ALL

                  -- SITB data #########
                  select p2.cust_ac_no                                                cust_ac_no
                          , p2.xref
                          , dlog.trn_dt                                                  trn_date
                          , decode(dlog.ac_ccy, 'EUR', dlog.lcy_amount, dlog.fcy_amount) txn_amount
                          , substr(p2.xref, 1, 3)                                        txn_branch
                          , p2.field_val
                          , nvl(p2.field_position,1)                                     field_position --am adaugat si aici nvl --17.07.2020
                          , field_name
                          , dlog.user_id                                                 maker_id
                          , type_field
                          , dlog.trn_ref_no                                              trnref
                          , dlog.ac_ccy                                                  ccy
                          , dlog.drcr_ind                                                drcr
                  from (--modificat 17.07.2020 -> inner join in left join
                       select a.cust_ac_no      cust_ac_no
                              , a.contract_ref_no xref
                              , a.text_field_name field_name
                              , a.text_field_val  field_val
                              , b.template_name   template_name
                              , c.field_position  field_position --poate fi null
                              , 'Text'            type_field
                       from (select *
                             from (select t.*,
                                          row_number() over (partition by CONTRACT_REF_NO, text_field_name order by event_seq_no desc) rn
                                   from fcbov.SITB_TEMPLATE_TEXT_EE_CU t)
                             where rn = 1) a
                       left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                       left join fcbov.STTM_TEMPLATE_text_EE_CU c on (b.template_name = c.template_name and a.text_field_name = c.field_name)

                       union all

                       select a.cust_ac_no             cust_ac_no
                              , a.contract_ref_no        xref
                              , a.num_field_name         field_name
                              , to_char(a.num_field_val) field_val
                              , b.template_name          template_name
                              , c.field_position         field_position --poate fi null
                              , 'Num'                    type_field
                       from fcbov.SITB_TEMPLATE_NUM_EE_CU a
                       left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                       left join fcbov.STTM_TEMPLATE_NUM_EE_CU c on (b.template_name = c.template_name and a.num_field_name = c.field_name)
                       where a.event_seq_no = (select max(event_seq_no)
                                               from fcbov.SITB_TEMPLATE_NUM_EE_CU
                                               where a.CONTRACT_REF_NO = CONTRACT_REF_NO and a.num_field_name = num_field_name)

                       union all

                       select a.cust_ac_no                            cust_ac_no
                              , a.contract_ref_no                       xref
                              , a.date_field_name                       field_name
                              , to_char(a.date_field_val, 'dd/mm/yyyy') field_val
                              , b.template_name                         template_name
                              , c.field_position                        field_position --poate fi null
                              , 'Date'                                  type_field
                       from fcbov.SITB_TEMPLATE_DATE_EE_CU a
                       left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                       left join fcbov.STTM_TEMPLATE_DATE_EE_CU c on (b.template_name = c.template_name and a.date_field_name = c.field_name)
                       where a.event_seq_no = (select max(event_seq_no)
                                               from fcbov.SITB_TEMPLATE_DATE_EE_CU
                                               where  a.CONTRACT_REF_NO = CONTRACT_REF_NO and a.date_field_name = date_field_name)
                  ) p2
                  , stg_utility_all_ac_entries dlog --stg_trn_daily_log dlog
                  where dlog.trn_dt = wproces.pr_bank_date
                  and p2.xref = dlog.trn_ref_no
                  and p2.cust_ac_no = dlog.ac_no
                  --2/21/2020 COnditii noi pt ca stg_trn_daily_log
                  and nvl(dlog.delete_stat,'N') <> 'D' and nvl(dlog.balance_upd,'N')='U'
                  -- END SITB data #####

           ) p3 --- trn util Teo
           where exists(select 1 from stg_utility_header uh where uh.account_number = p3.cust_ac_no) --cust_ac_no in (select account_number from  stg_utility_header)
           and nvl(field_position,1) <= 4 --am adaugat nvl --17.07.2020

      )--- tranzactii utilitati
      group by account_number,
               txn_branch,
               DRCR_IND,
               trn_date,
               amount,
               ccy,
               maker_id, TRN_REF,
               nvl(wproces.pr_created_by, 'admin'),
               sysdate,
               contract;

  commit;
  */ --changed 03.04.2025

 update BV_PROCESSES set pr_status=3 where pr_id=pidproces; --finalizat cu succes
commit;

message_log
(pidproces
,1  --info
,'insert_utility_COR83'
,wproces.pr_bank_date
,'End'
,wproces.pr_created_by
,wproces.pr_run_type
,wproces.pr_cont_adhoc);

wmesaj:='OK';
return wmesaj;
--
exception
  when exceptie then
  rollback;

  message_log
  (pidproces
  ,2  --error
  ,'insert_utility_COR83'
  ,wproces.pr_bank_date
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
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
  ,'insert_utility_COR83'
  ,wproces.pr_bank_date
  ,wmesaj
  ,wproces.pr_created_by
  ,wproces.pr_run_type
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
end insert_utility_COR83;
--------------------------------------------------------
function insert_utility_COR83_EOD(pidproces in number)
    return varchar2
  is
    wmesaj  varchar2(4000);
    wproces BV_PROCESSES%rowtype;
    wcnt    number;
      exceptie exception;

    /*
    modificat 20.02.2020 -> la eod ruleaza mult, se lega cu bv_all_ac_entries
    -> am scos join-ul cu bv_all_ac_entries, pt ca se iau doar tranzactiile de la ultimul eod, asa ca am legat cu stg_trn_daily_log
    -> am scos join-urile cu fcbov.sttm_cust_account si sttm_customer pt ca nu se ia nimic din ele
    , iar in tabela noastra (stg) ajung doar tranzactii ce au ac_no in sttm_cust_account (la populare se face inner join cu sttm_cust_account)

    modificat 17.07.2020 (pe dev)
    am inlocuit inner join cu left join pe insertul pe stg_utility_tranzactions
    am adaugat un union all pentru modulul PC (pe stg_utility_transactions)

    modificat 21.07.2022
    pentru CREQ-690 -> pentru OBPM

    modificat 16.08.2022 -> pentru OBPM am inlocuit selectul din union
    */

    begin
      begin
        select * into wproces from BV_PROCESSES a where a.pr_id = pidproces;
        exception
        when no_data_found
        then
          wmesaj := 'Process does not exist:' || pidproces || '!';
          raise exceptie;
      end;

      update BV_PROCESSES
      set pr_started = sysdate,
          pr_status  = 2
      where pr_id = pidproces;
      commit;

      message_log
      (pidproces
      , 1
      , 'insert_utility_COR83_EOD'
      , wproces.pr_bank_date
      , 'Start'
      , wproces.pr_created_by
      , wproces.pr_run_type
      , wproces.pr_cont_adhoc);

      execute immediate 'truncate table stg_utility_header';
      INSERT INTO stg_utility_header (account_number,
                                      ac_desc,
                                      cust_no,
                                      cust_file_name,
                                      customer_type,
                                      date_inserted,
                                      user_inserted)
      SELECT DISTINCT a.cust_ac_no,
                      a.ac_desc,
                      c.customer_no,
                      replace(replace(replace(substr(c.customer_name1, 1, 25), ' ', '_'), '&', ''), '.', '') name,
                      customer_type,
                      sysdate,
                      wproces.pr_created_by

      FROM fcbov.sttm_customer c,
           (select
                   distinct b.cust_ac_no cust_ac_no
            from fcbov.STTM_STATIC_TYPE a,
                 fcbov.sttm_cust_account b
            where a.TYPE = 'UTILPAYDAT'
              and substr(b.cust_ac_no, 1, 10) = a.type_name
              and a.record_stat = 'O'
              and a.auth_stat = 'A'
              and b.record_stat = 'O') cl,
           fcbov.sttm_cust_account a
      WHERE 1 = 1
        and a.cust_ac_no = cl.cust_ac_no
        AND c.customer_no = a.cust_no;

      execute immediate 'truncate table stg_utility_transactions';

    --04072021
    EXECUTE IMMEDIATE 'ALTER SESSION ENABLE PARALLEL DML';
    EXECUTE IMMEDIATE 'alter session set optimizer_features_enable=''11.2.0.4''';
    --04072021
    --04072021 added append and parallel hint

    execute immediate 'truncate table stg_utility_obpm_trn_det'; --adaugat 16.08.2022
    insert into stg_utility_obpm_trn_det
    select to_char(a.txn_ref_no) txn_ref_no
      ,a.txn_arch_dt
      ,c.payment_details_1||' '||c.payment_details_2||' '||c.payment_details_3||' '||c.payment_details_4||' '||d.cr_name field_val
      ,d.user_ref_no
      ,sysdate date_created
      ,pidproces proces_id
      ,wproces.pr_bank_date bank_date
      ,'PMTB_OUT_TXN' source_name
    from phbov.PMTB_OUT_TXN@phub a
    inner join phbov.patb_out_txn_detail@phub c on (c.txn_ref_no=a.txn_ref_no and a.TXN_ARCH_DT=c.TXN_ARCH_DT)
    inner join phbov.patb_out_txn@phub d on (a.txn_ref_no = d.txn_ref_no and a.TXN_ARCH_DT=d.TXN_ARCH_DT)
    inner join phbov.PATB_OUT_TXN_DRIVER@phub f on (f.txn_ref_no=a.txn_ref_no and f.TXN_ARCH_DT=a.TXN_ARCH_DT and f.TXN_STATUS <> 'V')
    where (1=1)
    and a.NETWORK_CODE = 'SEPASCT'
    --and a.txn_arch_dt>=wproces.pr_bank_date-4;
    and a.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
                         stg_trn_daily_log st
                         where module='PM' and  REGEXP_LIKE(st.TRN_REF_NO, '^[[:digit:]]+$'))

    UNION ALL

    select
to_char(PATB_IN_TXN.txn_ref_no) txn_ref_no
,PATB_IN_TXN.txn_arch_dt
,PATB_IN_TXN_DETAIL.PAYMENT_DETAILS_1||' '||PATB_IN_TXN_DETAIL.PAYMENT_DETAILS_2||' '||PATB_IN_TXN_DETAIL.PAYMENT_DETAILS_3||' '||PATB_IN_TXN_DETAIL.PAYMENT_DETAILS_4 field_val
,null as user_ref_no
,sysdate date_created
,pidproces proces_id
,wproces.pr_bank_date bank_date
,'PATB_IN_TXN' source_name
from phbov.PATB_IN_TXN@PHUB PATB_IN_TXN
,phbov.PATB_IN_TXN_DETAIL@PHUB PATB_IN_TXN_DETAIL
where (1=1)
and PATB_IN_TXN.txn_ref_no in (select distinct to_number(trn_ref_no) trn_ref_no_num from
stg_trn_daily_log
where module='PM' and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$'))
and PATB_IN_TXN.txn_arch_dt=PATB_IN_TXN_DETAIL.txn_arch_dt
and PATB_IN_TXN.txn_ref_no=PATB_IN_TXN_DETAIL.txn_ref_no;

    commit;


      --02/21/2020 AM INLOCUIT BV_ALL_AC_ENTRIES CU STG_TRN DAILY_LOG
      INSERT /*+ APPEND NOLOGGING */ INTO stg_utility_transactions (account_number,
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
                                            contract)
      select /*+ PARALLEL(8) */ account_number
             , txn_branch
             , DRCR_IND
             , trn_date
             , amount
             , ccy
             , maker_id
             , 'D' || substr(LISTAGG(UTILITY_PAYMENT_FIELDS) WITHIN GROUP (ORDER BY field_position ASC), 1, 120) UTILITY_PAYMENT_FIELDS
             , substr(trn_ref, 1, 3) || to_char(wproces.pr_bank_date, 'YYYYMMDD') || substr(trn_ref, 4, 16) ||'*' TRN_ref
             , nvl(wproces.pr_created_by, 'admin')
             , sysdate ---aici vreau sa scot, sa pun pe tabel default value 'admin', sysdate, nu are rost sa punem in group by
             , contract
      from (
           select distinct p3.cust_ac_no                                 account_number
                  , p3.txn_branch                                        txn_branch
                  , decode(drcr, 'D', '-', '+')                          DRCR_IND
                  , p3.trn_date                                          trn_date
                  -- txn_amount
                  , trim(to_char(nvl(p3.txn_amount, 0), 999999999.99))   amount
                  , ccy
                  , p3.maker_id                                          maker_id
                  , RPAD(substr(nvl(p3.field_val, ' '), 1, 30), 30, ' ') UTILITY_PAYMENT_FIELDS
                  , trnref                                               trn_ref
                  , p3.xref                                              contract
                  , nvl(field_position,1)                                field_position --am adaugat nvl in caz ca se pune null din left join-uri --17.07.2020
           from (
                  --modulul PC ############# --adaugat 17.07.2020
                  select a.cust_ac_no
                        --, substr(a.cust_ac_no,1,10) cust_ac
                        , b.trn_ref_no xref
                        , b.trn_dt trn_date
                        , a.txn_amount txn_amount
                        , a.branch_of_input txn_branch
                        , a.payment_details_1||' '||a.payment_details_2||' '||a.payment_details_3||' '||a.payment_details_4||' '||a.cpty_name field_val
                        , 1 field_position
                        , '' field_name --nu se foloseste
                        , a.maker_id
                        , '' type_field --nu se foloseste
                        , b.trn_ref_no trnref --l-am luat din tabela de tranzactii
                        , b.ac_ccy ccy
                        , b.drcr_ind drcr
                  from fcbov.pctb_contract_master a
                  , stg_trn_daily_log b --fcbov.actb_daily_log b
                  , fcbov.STTM_STATIC_TYPE F
                  where  f.TYPE = 'UTILTRNSCT'
                  and f.record_stat='O'
                  AND f.auth_stat='A'
                  and f.type_name=substr(a.cust_ac_no,1,10)
                  and a.product_code like ('SC%')
                  and b.trn_ref_no=a.prod_ref_no
                  and a.cust_ac_no=b.ac_no
                  and b.delete_stat<>'D'
                  AND A.CONTRACT_STATUS<>'V'
                  and b.amount_tag='AMT_EQUIV'
                  --END modulul PC #########

                  UNION ALL

                  --detalii OBPM - adaugat 21.07.2022 - CREQ-690
                  /*select b.ac_no --e.txn_account
                  , b.trn_ref_no xref
                  , b.trn_dt trn_date
                  , b.lcy_amount txn_amount --e.txn_amount txn_amount
                  , b.branch_code txn_branch --e.txn_branch txn_branch
                  , c.payment_details_1||' '||c.payment_details_2||' '||c.payment_details_3||' '||c.payment_details_4||' '||d.cr_name field_val
                  , 1 field_position
                  , '' field_name --nu se foloseste
                  , d.user_ref_no
                  , '' type_field --nu se foloseste
                  , b.trn_ref_no trnref --l-am luat din tabela de tranzactii
                  , b.ac_ccy ccy
                  , b.drcr_ind drcr
                  from stg_trn_daily_log b
                  inner join phbov.PMTB_OUT_TXN@phub a on (b.trn_ref_no = to_char(a.txn_ref_no) and a.NETWORK_CODE = 'SEPASCT')
                  inner join phbov.patb_out_txn_detail@phub c on (c.txn_ref_no=a.txn_ref_no and a.TXN_ARCH_DT=c.TXN_ARCH_DT)
                  inner join phbov.patb_out_txn@phub d on (a.txn_ref_no = d.txn_ref_no and a.TXN_ARCH_DT=d.TXN_ARCH_DT)
                  inner join phbov.PATB_OUT_TXN_DRIVER@phub f on (f.txn_ref_no=a.txn_ref_no and f.TXN_ARCH_DT=a.TXN_ARCH_DT and f.TXN_STATUS <> 'V')
                  --inner join phbov.pmtb_accounting_entries@phub e
                   --on e.txn_account=b.ac_no and e.txn_branch=b.branch_code and e.trn_dt=b.trn_dt and e.reference_no=b.trn_ref_no
                  inner join fcbov.STTM_STATIC_TYPE p on (p.type_name=substr(b.ac_no,1,10))
                  where  p.TYPE = 'UTILTRNSCT'
                  and p.record_stat='O'
                  AND p.auth_stat='A'
                  and b.delete_stat<>'D'
                  and b.amount_tag='AMT_EQUIV'*/ ---modificat 16.08.2022

                  select b.ac_no --e.txn_account
                  , b.trn_ref_no xref
                  , b.trn_dt trn_date
                  , b.lcy_amount txn_amount --e.txn_amount txn_amount
                  , b.branch_code txn_branch --e.txn_branch txn_branch
                  , c.field_val
                  , 1 field_position
                  , ''  field_name --nu se foloseste
                  , c.user_ref_no
                  , '' type_field --nu se foloseste
                  , b.trn_ref_no trnref --l-am luat din tabela de tranzactii
                  , b.ac_ccy ccy
                  , b.drcr_ind drcr
                  from stg_trn_daily_log b
                  inner join stg_utility_obpm_trn_det c on (b.trn_ref_no = c.txn_ref_no and c.source_name = 'PMTB_OUT_TXN')
                  inner join fcbov.STTM_STATIC_TYPE p on (p.type_name=substr(b.ac_no,1,10))
                  where  p.TYPE = 'UTILTRNSCT'
                  and p.record_stat='O'
                  AND p.auth_stat='A'
                  and b.delete_stat<>'D'
                  and b.amount_tag='AMT_EQUIV'
                  --end detalii OBPM

                  UNION ALL


                   select b.ac_no -- select adaugat pentru pentru CPRD-7830 D. 19.01.2023
                  , b.trn_ref_no xref
                  , b.trn_dt trn_date
                  , b.lcy_amount txn_amount --e.txn_amount txn_amount
                  , b.branch_code txn_branch --e.txn_branch txn_branch
                  , c.field_val
                  , 1 field_position
                  , ''  field_name --nu se foloseste
                  , c.user_ref_no
                  , '' type_field --nu se foloseste
                  , b.trn_ref_no trnref --l-am luat din tabela de tranzactii
                  , b.ac_ccy ccy
                  , b.drcr_ind drcr
                  from stg_trn_daily_log b
                  inner join stg_utility_obpm_trn_det c on (b.trn_ref_no = c.txn_ref_no and c.source_name = 'PATB_IN_TXN')
                  inner join fcbov.STTM_STATIC_TYPE p on (p.type_name=substr(b.ac_no,1,10))
                  inner join bv_parametrii prm on (prm.pr_nume='THIRDPARTY' and prm.pr_valoare1_ro = b.ac_no) --CPRD-7830 D. 19.01.2023
                  where p.TYPE = 'UTILTRNSCT'
                  and p.record_stat='O'
                  AND p.auth_stat='A'
                  and b.delete_stat<>'D'
                  and b.amount_tag='XFER_AMT'

                  UNION ALL

                  -- Cheque data ########################
                  select  p1.cust_ac_no cust_ac_no
                          , p1.xref
                          , p1.trn_date
                          , decode(e.ac_ccy,'EUR',e.lcy_amount,e.fcy_amount) txn_amount
                          , clr.branch_code txn_branch
                          , p1.field_val
                          , nvl(p1.field_position,1) field_position --am adaugat si aici nvl --17.07.2020
                          , field_name
                          , clr.maker_id
                          , type_field
                          , clr.reference_no trnref
                          , e.ac_ccy ccy
                          , 'C' drcr

                  from ( --modificat 17.07.2020 -> inner join in left join
                      select a.cust_ac_no cust_ac_no
                           , a.xref xref
                           , a.trn_date trn_date
                           , a.num_field_name field_name
                           , to_char(a.num_field_val) field_val
                           , b.template_name template_name
                           , c.field_position field_position --poate fi null
                           , 'Num' type_field
                      from fcbov.sttm_template_num_rt_ee_cu a
                      left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no=b.cust_ac_no)
                      left join fcbov.STTM_TEMPLATE_NUM_EE_CU c on (b.template_name=c.template_name and a.num_field_name=c.field_name)

                      union all

                      select a.cust_ac_no cust_ac_no
                           , a.xref xref
                           , a.trn_date trn_date
                           , a.text_field_name field_name
                           , a.text_field_val field_val
                           , b.template_name template_name
                           , c.field_position field_position --poate fi null
                           , 'Text' type_field
                      from fcbov.STTM_TEMPLATE_TEXT_RT_EE_CU a
                      left join fcbov.sttm_cust_account_custom b on(a.cust_ac_no=b.cust_ac_no)
                      left join fcbov.STTM_TEMPLATE_text_EE_CU c on (b.template_name=c.template_name and a.text_field_name=c.field_name)

                      union all

                      select a.cust_ac_no cust_ac_no
                           , a.xref xref
                           , a.trn_date trn_date
                           , a.date_field_name field_name
                           , to_char(a.date_field_val,'dd/mm/yyyy') field_val
                           , b.template_name template_name
                           , c.field_position field_position --poate fi null
                           , 'Date' type_field
                      from fcbov.STTM_TEMPLATE_DATE_RT_EE_CU a
                      left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no=b.cust_ac_no)
                      left join fcbov.STTM_TEMPLATE_date_EE_CU c on (b.template_name=c.template_name and a.date_field_name=c.field_name)

                  ) p1,
                  fcbov.cstb_clearing_master clr
                  , stg_trn_daily_log e--bv_all_ac_entries e --2/21/2020 e incet
                  where (1 = 1)
                  and e.trn_dt = wproces.pr_bank_date
                  and p1.xref = clr.xref
                  and clr.record_stat = 'O'
                  AND clr.auth_stat = 'A'
                  and p1.xref = e.EXTERNAL_REF_NO
                  and p1.cust_ac_no = e.ac_no
                  --2/21/2020 COnditii noi pt ca stg_trn_daily_log
                  and nvl(e.delete_stat,'N') <> 'D' and nvl(e.balance_upd,'N')='U'
                  ----### END CHEC DATA

                  UNION ALL

                  -- RT data ############
                  select p1.cust_ac_no cust_ac_no
                        , p1.xref
                        , p1.trn_date
                        , decode(e.ac_ccy, 'EUR', e.lcy_amount, e.fcy_amount) txn_amount
                        , casa.branch_code txn_branch
                        , p1.field_val
                        , nvl(p1.field_position,1) field_position --am adaugat si aici nvl --17.07.2020
                        , field_name
                        , casa.maker_id
                        , type_field
                        , casa.trn_ref_no trnref
                        , e.ac_ccy
                        , 'C' drcr
                  from (--modificat 17.07.2020 -> inner join in left join
                         select a.cust_ac_no             cust_ac_no
                                , a.xref                   xref
                                , a.trn_date               trn_date
                                , a.num_field_name         field_name
                                , to_char(a.num_field_val) field_val
                                , b.template_name          template_name
                                , c.field_position         field_position --poate fi null
                                , 'Num'                    type_field
                          from fcbov.sttm_template_num_rt_ee_cu a
                          left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                          left join fcbov.STTM_TEMPLATE_NUM_EE_CU c on (b.template_name = c.template_name and a.num_field_name = c.field_name)

                          union all

                          select a.cust_ac_no      cust_ac_no
                                , a.xref            xref
                                , a.trn_date        trn_date
                                , a.text_field_name field_name
                                , a.text_field_val  field_val
                                , b.template_name   template_name
                                , c.field_position  field_position --poate fi null
                                , 'Text'            type_field
                          from fcbov.STTM_TEMPLATE_TEXT_RT_EE_CU a
                          left join  fcbov.sttm_cust_account_custom b on a.cust_ac_no=b.cust_ac_no
                          left join  fcbov.STTM_TEMPLATE_text_EE_CU c on b.template_name=c.template_name and a.text_field_name=c.field_name

                          union all

                          select a.cust_ac_no                            cust_ac_no
                                , a.xref                                  xref
                                , a.trn_date                              trn_date
                                , a.date_field_name                       field_name
                                , to_char(a.date_field_val, 'dd/mm/yyyy') field_val
                                , b.template_name                         template_name
                                , c.field_position                        field_position --poate fi null
                                , 'Date'                                  type_field
                          from fcbov.STTM_TEMPLATE_DATE_RT_EE_CU a
                          left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                          left join fcbov.STTM_TEMPLATE_date_EE_CU c on (b.template_name = c.template_name and a.date_field_name = c.field_name)

                  ) p1
                  , fcbov.detb_rtl_teller casa
                  , stg_trn_daily_log e
                  where e.trn_dt = wproces.pr_bank_date
                  and p1.xref = casa.xref
                  and casa.record_stat = 'A'
                  AND casa.auth_stat = 'A'
                  and p1.xref = e.EXTERNAL_REF_NO
                  and p1.cust_ac_no = e.ac_no
                  --2/21/2020 COnditii noi pt ca stg_trn_daily_log
                  and nvl(e.delete_stat,'N') <> 'D' and nvl(e.balance_upd,'N')='U'
                  -- END RT data ########

                  UNION ALL

                  -- SITB data #########
                  select p2.cust_ac_no                                                cust_ac_no
                          , p2.xref
                          , dlog.trn_dt                                                  trn_date
                          , decode(dlog.ac_ccy, 'EUR', dlog.lcy_amount, dlog.fcy_amount) txn_amount
                          , substr(p2.xref, 1, 3)                                        txn_branch
                          , p2.field_val
                          , nvl(p2.field_position,1)                                     field_position --am adaugat si aici nvl --17.07.2020
                          , field_name
                          , dlog.user_id                                                 maker_id
                          , type_field
                          , dlog.trn_ref_no                                              trnref
                          , dlog.ac_ccy                                                  ccy
                          , dlog.drcr_ind                                                drcr
                  from (--modificat 17.07.2020 -> inner join in left join
                       select a.cust_ac_no      cust_ac_no
                              , a.contract_ref_no xref
                              , a.text_field_name field_name
                              , a.text_field_val  field_val
                              , b.template_name   template_name
                              , c.field_position  field_position --poate fi null
                              , 'Text'            type_field
                       from (select *
                             from (select t.*,
                                          row_number() over (partition by CONTRACT_REF_NO, text_field_name order by event_seq_no desc) rn
                                   from fcbov.SITB_TEMPLATE_TEXT_EE_CU t)
                             where rn = 1) a
                       left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                       left join fcbov.STTM_TEMPLATE_text_EE_CU c on (b.template_name = c.template_name and a.text_field_name = c.field_name)

                       union all

                       select a.cust_ac_no             cust_ac_no
                              , a.contract_ref_no        xref
                              , a.num_field_name         field_name
                              , to_char(a.num_field_val) field_val
                              , b.template_name          template_name
                              , c.field_position         field_position --poate fi null
                              , 'Num'                    type_field
                       from fcbov.SITB_TEMPLATE_NUM_EE_CU a
                       left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                       left join fcbov.STTM_TEMPLATE_NUM_EE_CU c on (b.template_name = c.template_name and a.num_field_name = c.field_name)
                       where a.event_seq_no = (select max(event_seq_no)
                                               from fcbov.SITB_TEMPLATE_NUM_EE_CU
                                               where a.CONTRACT_REF_NO = CONTRACT_REF_NO and a.num_field_name = num_field_name)

                       union all

                       select a.cust_ac_no                            cust_ac_no
                              , a.contract_ref_no                       xref
                              , a.date_field_name                       field_name
                              , to_char(a.date_field_val, 'dd/mm/yyyy') field_val
                              , b.template_name                         template_name
                              , c.field_position                        field_position --poate fi null
                              , 'Date'                                  type_field
                       from fcbov.SITB_TEMPLATE_DATE_EE_CU a
                       left join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                       left join fcbov.STTM_TEMPLATE_DATE_EE_CU c on (b.template_name = c.template_name and a.date_field_name = c.field_name)
                       where a.event_seq_no = (select max(event_seq_no)
                                               from fcbov.SITB_TEMPLATE_DATE_EE_CU
                                               where  a.CONTRACT_REF_NO = CONTRACT_REF_NO and a.date_field_name = date_field_name)
                  ) p2
                  , stg_trn_daily_log dlog
                  where dlog.trn_dt = wproces.pr_bank_date
                  and p2.xref = dlog.trn_ref_no
                  and p2.cust_ac_no = dlog.ac_no
                  --2/21/2020 COnditii noi pt ca stg_trn_daily_log
                  and nvl(dlog.delete_stat,'N') <> 'D' and nvl(dlog.balance_upd,'N')='U'
                  -- END SITB data #####

           ) p3 --- trn util Teo
           where exists(select 1 from stg_utility_header uh where uh.account_number = p3.cust_ac_no) --cust_ac_no in (select account_number from  stg_utility_header)
           and nvl(field_position,1) <= 4 --am adaugat nvl --17.07.2020

      )--- tranzactii utilitati
      group by account_number,
               txn_branch,
               DRCR_IND,
               trn_date,
               amount,
               ccy,
               maker_id, TRN_REF,
               nvl(wproces.pr_created_by, 'admin'),
               sysdate,
               contract;

      commit;

      update BV_PROCESSES set pr_status = 3 where pr_id = pidproces; --finalizat cu succes
      commit;

      message_log
      (pidproces
      , 1  --info
      , 'insert_utility_COR83_EOD'
      , wproces.pr_bank_date
      , 'End'
      , wproces.pr_created_by
      , wproces.pr_run_type
      , wproces.pr_cont_adhoc);

      wmesaj := 'OK';
      return wmesaj;
      --
      exception
      when exceptie
      then
        rollback;

        message_log
        (pidproces
        , 2  --error
        , 'insert_utility_COR83_EOD'
        , wproces.pr_bank_date
        , wmesaj
        , wproces.pr_created_by
        , wproces.pr_run_type
        , wproces.pr_cont_adhoc);

        begin
          select count(*) into wcnt from bv_run_log a where (1 = 1)
                                                        and a.lg_proces = pidproces
                                                        and a.lg_type = 2;
          exception
          when others
          then null;
        end;

        update bv_processes a
        set a.pr_errors = wcnt,
            a.pr_ended  = sysdate,
            a.pr_status = 10
        where a.pr_id = pidproces; -- and a.pr_bank_date=pdate;
        commit;

        return wmesaj;

      when others
      then
        rollback;
        wmesaj := substr(DBMS_UTILITY.format_error_backtrace || sqlerrm, 1, 255);

        message_log
        (pidproces
        , 2  --error
        , 'insert_utility_COR83_EOD'
        , wproces.pr_bank_date
        , wmesaj
        , wproces.pr_created_by
        , wproces.pr_run_type
        , wproces.pr_cont_adhoc);

        begin
          select count(*) into wcnt from bv_run_log a where (1 = 1)
                                                        and a.lg_proces = pidproces
                                                        and a.lg_type = 2;
          exception
          when others
          then null;
        end;

        update bv_processes a
        set a.pr_errors = wcnt,
            a.pr_ended  = sysdate,
            a.pr_status = 10
        where a.pr_id = pidproces; -- and a.pr_bank_date=pdate;
        commit;

        return wmesaj;
    end insert_utility_COR83_EOD;
end UTILITY_REP_PKG;

/
