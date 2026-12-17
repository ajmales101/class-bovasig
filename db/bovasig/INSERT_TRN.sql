--------------------------------------------------------
--  DDL for Function INSERT_TRN
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."INSERT_TRN" (puser in varchar2) return varchar2 is

exceptie exception;
wmesaj varchar2(4000);

wmin_data date;
wmax_data date;
idata date;
pidproces number;
sqlstmt varchar2(4000);
wbank_date date;

begin
/*
creat de: carmen
data:05.04.2019
modificat:27.05.2019
scop: populare initiala pe tabelul bv_all_ac_entries (sa avem tranzactii pentru prima rulare)
*/

pidproces:=bv_processes_sq.nextval;

/*
begin--iau min si max de data din tabelul de tranzactii
  select min(trn_dt),max(trn_dt) into wmin_data,wmax_data from FCUBS.acvw_all_ac_entries a
  inner join FCUBS.sttm_cust_account b on a.ac_no=b.cust_ac_no and a.ac_branch=b.branch_code;
exception
  when no_data_found then
  wmesaj:='Error, no_data_found select count(distinct trn_dt)!';
  raise exceptie;
end;
*/

begin
     select today into wbank_date from bv_sttm_dates where branch_code=301;
exception
when no_data_found then
     wmesaj:='No banking date into bv_sttm_dates';
     raise exceptie;
end;

wmin_data:=to_date('14/02/2020','dd/mm/yyyy');--'01/10/2018'
wmax_data:=to_date('14/02/2020','dd/mm/yyyy');--26/10/2019--adaugate din history

idata:=wmin_data;

while (idata<=wmax_data) loop

    sqlstmt:='truncate table STG_TRN_DAILY_LOG';--sterg tabelul daily_log
    execute immediate sqlstmt;

    --populez tabelul daily_log pentru fiecare data din tabelul de tranzactii
    insert into STG_TRN_DAILY_LOG(ac_no,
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
    other_account,
    related_account,
    related_customer,
    event_code,
    dont_showin_stmt,
    bank_date,
    IC_BAL_INCLUSION,
    delete_stat,
    BALANCE_UPD,
    user_id,
    product_code
    )
    select dl.ac_no
    , dl.ac_branch --casa.Branch_Code
    , dl.module
    , dl.TRN_REF_NO
    , dl.AC_ENTRY_SR_NO
    , dl.AC_CCY
    , dl.TRN_CODE
    , dl.TRN_DT
    ,case when dl.module='RT' then rtl.VALUE_DT
      else dl.VALUE_DT
      end --value_date
    , case when dl.AC_CCY='EUR' then dl.LCY_AMOUNT
      else  dl.FCY_AMOUNT end
    , dl.LCY_AMOUNT
    , dl.DRCR_IND
    , dl.EXTERNAL_REF_NO
    , rtl.TXN_ACC
    , rtl.TXN_CCY
    , rtl.TXN_AMOUNT
    , rtl.OFS_ACC
    , rtl.OFS_CCY
    , rtl.OFS_AMOUNT
    , rtl.EXCH_RATE
    , case when dl.TRN_CODE='TDO'  then ''
        when dl.TRN_CODE='DDF' then ''
        when dl.TRN_CODE='CHC' then ''
        when dl.TRN_CODE='CHP' then ''
        when dl.TRN_CODE='F50' then  ''
        when dl.TRN_CODE='S01' then ''
        when dl.TRN_CODE='AAT' and dl.DRCR_IND='D' then rtl.NARRATIVE||
            case when rtl.EXCH_RATE is null then ''
                 when rtl.EXCH_RATE=1 then ''
                 else  ' Exchange Rate: '|| --trim(to_char(rtl.EXCH_RATE,'99,999,999,999,999,990.9999'))
                 (case when substr(to_char(rtl.EXCH_RATE),1,1)='.' then '0'||to_char(rtl.EXCH_RATE) else to_char(rtl.EXCH_RATE) end)--sa afisez toate zecimalele
                 || ' '|| rtl.OFS_CCY|| ' '|| trim(to_char(rtl.OFS_AMOUNT,'99,999,999,999,999,990.99'))
            end
        when dl.TRN_CODE='ITS'  and s.cust_ac_no=dl.related_customer and ictm.maturity_date is null then 'From Term Account '||dl.related_account --pentru CSIT-3843
        when dl.TRN_CODE='ITS' and s.cust_no<>dl.related_customer and ictm.maturity_date is null then 'From Account '||s.ac_desc --pentru CSIT-3844
        when dl.TRN_CODE='CQW' and dl.DRCR_IND='D' then '' --pentru CSIT-3810
        when dl.TRN_CODE='EAC' then '' --pentru CSIT-4011
        when dl.TRN_CODE='BCC' then '' --pentru CSIT-3665
        when rtl.product_code='DDSA' then '' -- pentru CSIT-3665, pentru toate trn_code din ecranul 1014 sa nu se completeze narrative
        else rtl.NARRATIVE
      end --Narrative
    , case when dl.TRN_CODE='ITS' and dl.DRCR_IND='D' then 'INTEREST TRANSFERRED TO ACCOUNT'
          when dl.TRN_CODE='ITS' and dl.DRCR_IND='C' then 'INTEREST EARNED'
          else STTM_TRN_CODE.TRN_DESC end --STTM_TRN_CODE.TRN_DESC
    ,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
    	case when bv_template_details.tmpldet_template_id=1 then cm.txn_ccy||' '||trim(to_char(cm.actual_amount,'99,999,999,999,999,990.99'))||
    		case when cm.exch_rate<>1 and cm.exch_rate is not null then 'Exchange Rate '||--trim(to_char(cm.exch_rate,'99,999,999,999,999,990.9999'))
             (case when substr(to_char(cm.exch_rate),1,1)='.' then '0'||to_char(cm.exch_rate) else to_char(cm.exch_rate) end)--sa afisez toate zecimalele
    			   else ''
    		end
    		when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
             then FCUBS.ISTBS_CONTRACTIS.ORDERING_CUSTOMER2
    		when bv_template_details.tmpldet_template_id=3 then cm.cpty_name
    		when bv_template_details.tmpldet_template_id=4 then substr(to_char(t.cr_card_no),1,4)
    			||case when length(substr(to_char(t.cr_card_no),5,8))>0 then ' **** **** ' end
          			||substr(to_char(t.cr_card_no),13)
    		when bv_template_details.tmpldet_template_id=5 and c.start_check_no is not null then  'CHEQUE(S) '||c.start_check_no|| case when c.start_check_no<>c.end_check_no then ' - '||c.end_check_no end
        when bv_template_details.tmpldet_template_id=6 then FTTBS_CONTRACT_MASTER.ULT_BENEFICIARY2
        when bv_template_details.tmpldet_template_id=7 then 'Exchange Rate '||--trim(to_char(rtl.EXCH_RATE,'99,999,999,999,999,990.9999'))
             (case when substr(to_char(rtl.EXCH_RATE),1,1)='.' then '0'||to_char(rtl.EXCH_RATE) else to_char(rtl.EXCH_RATE) end)--sa afisez toate zecimalele
    	end
    else ''
    end --as details1
    --
    ,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
      case when bv_template_details.tmpldet_template_id=1 then cm.PAYMENT_DETAILS_1
        when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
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
       when  dl.trn_code='CQR' then 'Value date - '||to_char(dl.value_dt,'dd.mm.yyyy')--CHG 24 7 2020
       else ''
    end --as details2
    --
    ,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
      case when bv_template_details.tmpldet_template_id=1 then cm.PAYMENT_DETAILS_2
        when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
             then 'Received Amt: '||FTTBS_CONTRACT_MASTER.cr_ccy||' '||trim(to_char(FTTBS_CONTRACT_MASTER.cr_amount,'99,999,999,999,999,990.99'))
        when bv_template_details.tmpldet_template_id=3 then cm.PAYMENT_DETAILS_1
        when bv_template_details.tmpldet_template_id=6 then FTTBS_CONTRACT_MASTER.payment_details1
       end
       else ''
    end --as details3
    --
    ,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
      case when bv_template_details.tmpldet_template_id=1 then cm.PAYMENT_DETAILS_3
        when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
             then case when FTTBS_CONTRACT_MASTER.exchange_rate<>1 and FTTBS_CONTRACT_MASTER.exchange_rate is not null then  'Rate: '||--trim(to_char(FTTBS_CONTRACT_MASTER.exchange_rate,'99,999,999,999,999,990.9999'))
             (case when substr(to_char(FTTBS_CONTRACT_MASTER.exchange_rate),1,1)='.' then '0'||to_char(FTTBS_CONTRACT_MASTER.exchange_rate) else to_char(FTTBS_CONTRACT_MASTER.exchange_rate) end)--sa afisez toate zecimalele
             else '' end
        when bv_template_details.tmpldet_template_id=3 then cm.PAYMENT_DETAILS_2
        when bv_template_details.tmpldet_template_id=6 then FTTBS_CONTRACT_MASTER.payment_details2
       end
       else ''
    end --as details4
    --
    ,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
      case when bv_template_details.tmpldet_template_id=1 then cm.PAYMENT_DETAILS_4
        when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
             then FTTBS_CONTRACT_MASTER.payment_details1
        when bv_template_details.tmpldet_template_id=3 then cm.PAYMENT_DETAILS_3
        when bv_template_details.tmpldet_template_id=6 then FTTBS_CONTRACT_MASTER.payment_details3
       end
       else ''
    end --as details5
    --
    ,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code then
      case when bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
                then FTTBS_CONTRACT_MASTER.payment_details2
        when bv_template_details.tmpldet_template_id=3 then cm.PAYMENT_DETAILS_4
        when bv_template_details.tmpldet_template_id=6 then FTTBS_CONTRACT_MASTER.payment_details4
       end
       else ''
    end --as details6
    --
    ,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code
          and bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
                then FTTBS_CONTRACT_MASTER.payment_details3
       else ''
    end --as details7
    --
    ,case when dl.TRN_CODE=bv_template_details.tmpldet_trn_code
          and bv_template_details.tmpldet_template_id=2 and dl.DRCR_IND='C'-- and-ul pentru CSIT-3637
                 then FTTBS_CONTRACT_MASTER.payment_details4
       else ''
    end --as details8
    , nvl(puser,'admin')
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
          when dl.TRN_CODE='CQF' and rtl.product_code='CQWL' then rtl.dr_instrument_code--pentru CSIT-3778
          when dl.TRN_CODE='BCC' then ISTM_INSTR_TXN.instr_no --pentru CSIT-3665
          end --chq number
    , Case When drcr_ind='D' then rtl.ofs_acc
      When drcr_ind='C' then rtl.txn_acc
      Else null
      End as other_account --other account
    ,dl.related_account
    ,dl.related_customer
    ,dl.event --event_code
    ,dont_showin_stmt
    ,idata--bank_date
    ,dl.IC_BAL_INCLUSION
    ,' ' --delete_stat
    ,dl.balance_upd --balance_upd --trebuie sa fie <>'T'
    ,dl.user_id
    ,rtl.product_code
    FROM FCUBS.acvw_all_ac_entries dl
    inner join FCUBS.sttm_cust_account s on(dl.ac_no=s.cust_ac_no and s.branch_code=dl.ac_branch)
    Left join FCUBS.STTM_TRN_CODE  ON (STTM_TRN_CODE.TRN_CODE=dl.TRN_CODE)
    Left join FCUBS.DETB_RTL_TELLER rtl ON (dl.TRN_REF_NO=rtl.TRN_REF_NO)
    Left join (select * from (select c.*,row_number() over (partition by contract_ref_no order by event_seq_no desc) rn
      from FCUBS.FTTBS_CONTRACT_MASTER  c) where rn=1
      )FTTBS_CONTRACT_MASTER on (FTTBS_CONTRACT_MASTER.contract_ref_no=dl.TRN_REF_NO and dl.module='FT')
    Left join FCUBS.ICTMS_ACC ictm on (dl.ac_no=ictm.acc and dl.ac_branch=ictm.brn)
    Left join (select * from (select c.*,row_number() over (partition by contract_ref_no order by version_no desc) rn
      from FCUBS.ISTM_INSTR_TXN  c) where rn=1
      )ISTM_INSTR_TXN on (ISTM_INSTR_TXN.contract_ref_no=dl.TRN_REF_NO)
    Left join FCUBS.PCTB_CONTRACT_MASTER cm ON (dl.TRN_REF_NO=cm.AC_ENTRY_REF_NO
          and dl.ac_no=cm.cust_ac_no
          and dl.ac_branch =cm.cust_ac_brn
          and dl.fcy_amount=cm.fcy_amount)
    Left join FCUBS.CSTB_CC_PAYMENT_DTLS t ON (dl.TRN_REF_NO=t.trn_ref_no)
    Left join FCUBS.CATM_STOP_PAYMENTS c on(dl.TRN_REF_NO=c.trn_ref_no
          and dl.ac_no=c.account
          and dl.ac_branch =c.branch)
    Left join bv_template_details on (dl.TRN_CODE=bv_template_details.tmpldet_trn_code and bv_template_details.tmpldet_status='1')
    Left join FCUBS.ISTBS_CONTRACTIS on(ISTBS_CONTRACTIS.contract_ref_no=dl.TRN_REF_NO
              and ISTBS_CONTRACTIS.event_seq_no=dl.event_sr_no
              and ISTBS_CONTRACTIS.account=dl.ac_no
              and ISTBS_CONTRACTIS.amount_tag=dl.amount_tag)
    where dl.TRN_DT=idata;
    commit;



    merge into STG_TRN_DAILY_LOG t
    using(
    select  listagg(cheque_number,'-') within group(order by cheque_number) as cheque_no, ac_no, trn_dt
    from (select distinct cheque_number ,ac_no,trn_dt from STG_TRN_DAILY_LOG -- bv_all_ac_entries
    where (1=1)
    and trn_code='CQW'
    and drcr_ind='D'
    and event_code in ('REVR' , 'INIT')
    and delete_stat<>'D' --trebuiesc adaugate conditiile acestea
    and balance_upd<>'T')
    group by ac_no,trn_dt
    )baza
    on(t.ac_no=baza.ac_no and t.trn_dt=baza.trn_dt )
    when matched then update
    set details1='CHQ NUMBER/S: '||baza.cheque_no--cheque_number=baza.cheque_no
    where trn_code='CQR'
    and event_code='ILIQ'
    and details1 is null; --cheque_number is null;
    commit;

    --populare account_designation cu ac_desc
    merge into STG_TRN_DAILY_LOG trn
    USING(
    select cust_ac_no, ac_desc
    from FCUBS.sttms_cust_account )baza
    ON (trn.trn_code='AAT' and trn.other_account=baza.cust_ac_no)
    when matched then update
    set
    account_designation=baza.ac_desc
    where (1=1)
    and trn.trn_code='AAT'
    and dont_showin_stmt='N';--and IC_BAL_INCLUSION='Y'; ????
    commit;


    --populare account_designation cu other_account
    merge into STG_TRN_DAILY_LOG trn
    USING(
    select distinct
    stanga.branch_code stbranch_code
    ,stanga.cust_ac_no stcust_ac_no
    ,dreapta.branch_code drbranch_code
    ,dreapta.cust_ac_no drcust_ac_no
    from
    (
    select branch_code, cust_ac_no, joint_holder_code, joint_holder_description
    from FCUBS.sttm_ac_linked_entities a) stanga,
    (
    select branch_code, cust_ac_no, joint_holder_code, joint_holder_description
    from FCUBS.sttm_ac_linked_entities a) dreapta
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
    and dont_showin_stmt='N'; --and IC_BAL_INCLUSION='Y'; ????
    commit;

    --pas 4.2 truncate si populare tabel stg_stmt_utility_details (detalii conturi utility)
sqlstmt:='truncate table STG_STMT_UTILITY_DETAILS';
execute immediate sqlstmt;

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
select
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
  RPAD(substr(nvl(p3.field_val,' '),1,30),30,' ') UTILITY_PAYMENT_FIELDS,
   trnref trn_ref,
p3.xref contract ,field_position,field_name, ac_entry_sr_no  , trn_code

from
(  -- RT data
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
                 from FCUBS.sttm_template_num_rt_ee_cu a, FCUBS.sttm_cust_account_custom b, FCUBS.STTM_TEMPLATE_NUM_EE_CU c
                 where a.cust_ac_no=b.cust_ac_no
                 and b.template_name=c.template_name
                 and a.num_field_name=c.field_name
                 union all
                 select a.cust_ac_no cust_ac_no,a.xref xref,a.trn_date trn_date,
                 a.text_field_name field_name,a.text_field_val field_val,
                 b.template_name template_name,c.field_position field_position,'Text' type_field
                 from FCUBS.STTM_TEMPLATE_TEXT_RT_EE_CU a, FCUBS.sttm_cust_account_custom b, FCUBS.STTM_TEMPLATE_text_EE_CU c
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
                 from FCUBS.STTM_TEMPLATE_DATE_RT_EE_CU a, FCUBS.sttm_cust_account_custom b,
                  FCUBS.STTM_TEMPLATE_date_EE_CU c
                 where a.cust_ac_no=b.cust_ac_no
                 and b.template_name=c.template_name
                 and a.date_field_name=c.field_name
                 ) p1,
                 FCUBS.detb_rtl_teller casa,FCUBS.sttm_customer cust,
                 FCUBS.sttm_cust_account custacc/*,FCUBS.sttm_dates dates*/
                 ,stg_trn_daily_log e --bv_all_ac_entries e
       where e.trn_dt=wbank_date--to_date('24.12.2019','dd.mm.yyyy')--wproces.pr_bank_date
       and p1.xref=casa.xref
       and casa.record_stat='A'
       AND casa.auth_stat='A'
          and p1.cust_ac_no=custacc.cust_ac_no
          and cust.customer_no=custacc.cust_no
          and p1.trn_date=wbank_date --to_date('24.12.2019','dd.mm.yyyy')--wproces.pr_bank_date---dates.today
          --and casa.branch_code=dates.branch_code
          and p1.xref=e.EXTERNAL_REF_NO
          and p1.cust_ac_no=e.ac_no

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
                 from (select * from (select t.*,row_number() over(partition by cust_ac_no,text_field_name order by event_seq_no desc) rn
                 from FCUBS.SITB_TEMPLATE_TEXT_EE_CU t) where rn=1) a,
                 FCUBS.sttm_cust_account_custom b ,
                 FCUBS.STTM_TEMPLATE_text_EE_CU c
                      where a.cust_ac_no=b.cust_ac_no
                      and b.template_name=c.template_name
                      and a.text_field_name=c.field_name
                      union all
                      select a.cust_ac_no cust_ac_no,a.contract_ref_no xref,a.num_field_name field_name,
                      to_char(a.num_field_val) field_val,b.template_name template_name,c.field_position field_position,'Num' type_field
                      from FCUBS.SITB_TEMPLATE_NUM_EE_CU a, FCUBS.sttm_cust_account_custom b, FCUBS.STTM_TEMPLATE_NUM_EE_CU c
                      where a.cust_ac_no=b.cust_ac_no
                      and b.template_name=c.template_name
                      and a.num_field_name=c.field_name
                      and a.event_seq_no=(select max(event_seq_no) from FCUBS.SITB_TEMPLATE_NUM_EE_CU where a.cust_ac_no=cust_ac_no and a.num_field_name=num_field_name)
                      union all
                      select a.cust_ac_no cust_ac_no,a.contract_ref_no xref,a.date_field_name field_name,
                      to_char(a.date_field_val,'dd/mm/yyyy') field_val,b.template_name template_name,c.field_position field_position,'Date' type_field
                      from FCUBS.SITB_TEMPLATE_DATE_EE_CU a, FCUBS.sttm_cust_account_custom b, FCUBS.STTM_TEMPLATE_DATE_EE_CU c
                      where a.cust_ac_no=b.cust_ac_no
                      and b.template_name=c.template_name
                      and a.date_field_name=c.field_name
                      and a.event_seq_no=(select max(event_seq_no)
                      from FCUBS.SITB_TEMPLATE_DATE_EE_CU where a.cust_ac_no=cust_ac_no and a.date_field_name=date_field_name)
 ) p2,
                      FCUBS.sttm_customer cl,
                      FCUBS.sttm_cust_account acc,
                      --bv_all_ac_entries
                      --bv_all_ac_entries
                      stg_trn_daily_log dlog
                      where dlog.trn_dt=wbank_date --to_date('24.12.2019','dd.mm.yyyy') --wproces.pr_bank_date
                      and p2.xref=dlog.trn_ref_no
                      and p2.cust_ac_no=dlog.ac_no
                      and p2.cust_ac_no=acc.cust_ac_no
                      and cl.customer_no=acc.cust_no
                      --and trn.auth_stat='A'  -- for actb_daily_log



) p3 --- trn util Teo
where cust_ac_no in (select account_number from  stg_utility_header)
--and field_position<=4 --am comentat
)--- tranzactii utilitati

/*--nu mai trebuie, se folosea la utility_rep_pkg pentru ca se facea listagg
group by account_number ,
txn_branch,
DRCR_IND,
trn_date,
amount,
maker_id
,TRN_REF,
'admin',sysdate

,field_name,UTILITY_PAYMENT_FIELDS,field_position*/

/*select p3.cust_ac_no,
p3.xref,
p3.trn_date trn_date, --to_char(p3.trn_date,'dd/mm/yyyy') trn_date,
p3.txn_amount txn_amount,
p3.txn_branch txn_branch,
p3.field_val,
p3.maker_id,
p3.drcr_ind
--p3.txn_amount||p3.xref indic
,p3.field_position
,p3.trn_code trn_code
,p3.field_name
,p3.ac_entry_sr_no
,puser --'admin'
,sysdate
from
(

    -- RT data
    select p1.cust_ac_no,
    p1.xref,
    p1.trn_date,
    a.txn_amount txn_amount,
    a.branch_code txn_branch,
    p1.field_name,
    p1.field_val,
    p1.field_position,
    a.maker_id,
    e.drcr_ind
    ,e.ac_entry_sr_no ac_entry_sr_no
    ,e.trn_code trn_code


    from

    (
        select a.cust_ac_no cust_ac_no,
        a.xref xref,
        a.trn_date trn_date,
        a.num_field_name field_name,
        to_char(a.num_field_val) field_val,
        b.template_name template_name,
        c.field_position field_position,
        'Num' type_field
        from FCUBS.sttm_template_num_rt_ee_cu a, FCUBS.sttm_cust_account_custom b, FCUBS.STTM_TEMPLATE_NUM_EE_CU c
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
        from FCUBS.STTM_TEMPLATE_TEXT_RT_EE_CU a, FCUBS.sttm_cust_account_custom b, FCUBS.STTM_TEMPLATE_text_EE_CU c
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
        from FCUBS.STTM_TEMPLATE_DATE_RT_EE_CU a, FCUBS.sttm_cust_account_custom b, FCUBS.STTM_TEMPLATE_date_EE_CU c
        where a.cust_ac_no=b.cust_ac_no
        and b.template_name=c.template_name
        and a.date_field_name=c.field_name

    ) p1
      ,FCUBS.detb_rtl_teller@fcrptprd a
      ,FCUBS.sttm_cust_account@fcrptprd c
      ,FCUBS.sttm_dates@fcrptprd d  -- aici este bine, ca vrem ziua bancara precedenta
      ,FCUBS.ACTB_DAILY_LOG@fcrptprd e --FCUBS.ACTB_DAILY_LOG
    where p1.xref=a.xref
    and a.record_stat='A'
    AND a.auth_stat='A'
    and p1.cust_ac_no=c.cust_ac_no
    and p1.trn_date=d.today
    and a.branch_code=d.branch_code
    and p1.xref=e.EXTERNAL_REF_NO
    and p1.cust_ac_no=e.ac_no



    UNION ALL

    -- SITB data
    select
    p2.cust_ac_no,
    p2.xref,
    d.trn_dt trn_date,
    decode(d.ac_ccy,'EUR',d.lcy_amount,d.fcy_amount) txn_amount,
    substr(p2.xref,1,3) txn_branch,
    field_name,
    p2.field_val,
    p2.field_position,
    d.user_id maker_id,
    d.drcr_ind
    ,d.ac_entry_sr_no ac_entry_sr_no
     ,d.trn_code trn_code

    from

    (
      select a.cust_ac_no cust_ac_no,
      a.contract_ref_no xref,
      a.text_field_name field_name,
      a.text_field_val field_val,
      b.template_name template_name,
      c.field_position field_position,
      'Text' type_field
      from FCUBS.SITB_TEMPLATE_TEXT_EE_CU@fcrptprd a
      , FCUBS.sttm_cust_account_custom@fcrptprd b
      , FCUBS.STTM_TEMPLATE_text_EE_CU@fcrptprd c
      where a.cust_ac_no=b.cust_ac_no
      and b.template_name=c.template_name
      and a.text_field_name=c.field_name
      and a.event_seq_no=(select max(event_seq_no)
      from FCUBS.SITB_TEMPLATE_TEXT_EE_CU@fcrptprd where a.cust_ac_no=cust_ac_no and a.text_field_name=text_field_name)

      union all

      select a.cust_ac_no cust_ac_no,
      a.contract_ref_no xref,
      a.num_field_name field_name,
      to_char(a.num_field_val) field_val,
      b.template_name template_name,
      c.field_position field_position,
      'Num' type_field
      from FCUBS.SITB_TEMPLATE_NUM_EE_CU@fcrptprd a
      , FCUBS.sttm_cust_account_custom@fcrptprd b
      , FCUBS.STTM_TEMPLATE_NUM_EE_CU@fcrptprd c
      where a.cust_ac_no=b.cust_ac_no
      and b.template_name=c.template_name
      and a.num_field_name=c.field_name
      and a.event_seq_no=(select max(event_seq_no)
      from FCUBS.SITB_TEMPLATE_NUM_EE_CU@fcrptprd where a.cust_ac_no=cust_ac_no and a.num_field_name=num_field_name)

      union all

      select a.cust_ac_no cust_ac_no,
      a.contract_ref_no xref,
      a.date_field_name field_name,
      to_char(a.date_field_val,'dd/mm/yyyy') field_val,
      b.template_name template_name,
      c.field_position field_position,
      'Date' type_field
      from FCUBS.SITB_TEMPLATE_DATE_EE_CU@fcrptprd a
      , FCUBS.sttm_cust_account_custom@fcrptprd b
      , FCUBS.STTM_TEMPLATE_DATE_EE_CU@fcrptprd c
      where a.cust_ac_no=b.cust_ac_no
      and b.template_name=c.template_name
      and a.date_field_name=c.field_name
      and a.event_seq_no=(select max(event_seq_no) from FCUBS.SITB_TEMPLATE_DATE_EE_CU where a.cust_ac_no=cust_ac_no and a.date_field_name=date_field_name)

    ) p2
     ,FCUBS.sttm_cust_account@fcrptprd c
     ,FCUBS.actb_daily_log@fcrptprd d --FCUBS.actb_daily_log
    where p2.xref=d.trn_ref_no
    and p2.cust_ac_no=d.ac_no
    and p2.cust_ac_no=c.cust_ac_no
    and d.auth_stat='A'  -- for actb_daily_log
    and d.event<>'REVL'


)p3;
--order by p3.txn_amount,p3.field_position
*/
commit;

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
util_details5=baza.det5;
commit;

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

    --insertul in tabelul all_ac_entries
    insert into bv_all_ac_entries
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
product_code)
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
        idata,--pdate,--bank_date,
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
    product_code
      from STG_TRN_DAILY_LOG
  where delete_stat<>'D'
  and balance_upd='U'
  --and balance_upd<>'T'
  --and balance_upd<>'Q'
  and branch_code<>341;--ignoram tranzactiile din branch-ul 341 ---trebuie eliminata conditia aceasta pe productie!.
    commit;

    idata:=idata+1;

end loop;


return 'OK';

exception
 when exceptie then
 rollback;
 return wmesaj;
when others then
 rollback;
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return wmesaj;
end insert_trn;

/
