--------------------------------------------------------
--  DDL for Function OSB_LOAN_EVENT_ENTRIES_BY_RN
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."OSB_LOAN_EVENT_ENTRIES_BY_RN" (pac_no IN varchar2,  pdate_from in date, pdate_to IN DATE,ptrnno in Number )
    RETURN tbl_osb_loan_record PIPELINED
    IS
exceptie EXCEPTION;
wmesaj       VARCHAR2(4000);
tabel        tbl_osb_loan_record;--tabel returnat
wsystemparams bovsecurity.bv_system_parameters%rowtype;
wdate_from date; 
wdate_to date;
wmax number;
--Created by: Doru Marian Pop
--date:22/04/2024 for CREQ-912 Exposing loan statement query for OSB

    begin
      
     wdate_from:= pdate_from;
     wdate_to:=pdate_to;
    
/*if wdate_from is null then
       begin
       select * into wsystemparams from bovsecurity.bv_system_parameters a;
       wdate_from:=wsystemparams.fcc_start_date;
       exception
       when no_data_found then null;
end;
end if;

if wdate_to is null then
       begin
       select today into wdate_to from fcbov.sttm_dates a
       where branch_code='301';
       exception
       when no_data_found then null;
end;
end if;*/



with fcbov_CLTB_EVENT_ENTRIES as (

select
row_number()  over (partition by t.ACCOUNT_NUMBER order by t.event_entry_sr_no) as rn
        ,t.ACCOUNT_NUMBER  Account_number
        ,t.DRCR DRCR
        ,t.Save_Timestamp Save_Timestamp
        ,t.Auth_Timestamp Auth_Timestamp
        ,t.Transaction_Date
        ,t.VALUE_DATE
        ,t.Amount_Tag
        ,t.Customer_ID
        ,t.Credit_Account
        ,t.Debit_Account
        ,t.Credit_Account_Currency
        ,t.Debit_Account_Currency
        ,t.EVENT_CODE
        ,t.Transaction_Details
        ,t.Amount Transaction_Amount
        ,t.event_seq_no
        ,t.event_entry_sr_no
        ,t.balance_impact_sign
        ,t.trn_ref_no
        from (
        Select
         row_number() over(partition  by ev.ACCOUNT_NUMBER, ev.amount_tag, ev.value_date ,ev.event_code,ev.amount order by auth_timestamp desc) as rn2
        ,EV.ACCOUNT_NUMBER   Account_number
        ,ev.incr_decr_flag DRCR--DRCR - D = Debit; C = Credit
        ,nvl(acvw.save_timestamp,'') Save_Timestamp 
        ,nvl(acvw.Auth_Timestamp,'') Auth_Timestamp 
        ,coalesce(liq.execution_date,c.execution_date,ev.value_date) Transaction_Date
        --,nvl(liq.execution_date,c.execution_date)  Transaction_Date--Transaction Date
        ,EV.VALUE_DATE   VALUE_DATE
        ,ev.AMOUNT_TAG   Amount_Tag
        ,ACC.CUSTOMER_ID Customer_ID 
        ,ev.cr_acc Credit_Account 
        ,ev.dr_acc Debit_Account 
        ,ev.cr_ccy Credit_Account_Currency
        ,ev.dr_ccy Debit_Account_Currency
        ,EV.EVENT_CODE EVENT_CODE
        , nvl(m.transaction_desc,ev.amount_tag) Transaction_Details
        ,ev.AMOUNT   Amount
        ,ev.DRTRNREFNO DRTRNREFNO --DR_Transaction_Ref_No
        ,ev.CRTRNREFNO CRTRNREFNO --CR_Transaction_Ref_No
        ,case when ev.incr_decr_flag = 'D' then ev.DRTRNREFNO else ev.CRTRNREFNO end as trn_ref_no
        ,SYSDATE   DATE_CREATED     --DATE_CREATED
        ,'admin'   PUSER   --PUSER
        ,EV.AMOUNT_SETTLED AMOUNT_SETTLED
        ,EV.LCY_AMOUNT LCY_AMOUNT
        ,case when m.component_desc is not null then m.component_desc
              when ev.component_name='PRINCIPAL' then 'Capital' --Residual Amount
              when ev.component_name='MAIN_INT' then 'Interest' --Interest Portion
              when ev.component_name='PEN_PRIN' then 'Interest' 
              when ev.component_name='COVID_19' then 'Interest' 
              else replace(initcap(comp.component_desc),' ','') end as component_desc --elimin spatiile si las doar primele litere mari
        ,case
              when ev.amount_tag like '%_WAVD' then 'WAVD'
              when ev.amount_tag like '%_LIQD' then 'LIQD'
              else 'N' end rnog_trn_component_type

        ,ev.event_seq_no
        ,ev.event_entry_sr_no
        ,m.balance_impact_sign
        FROM fcbov.CLTB_EVENT_ENTRIES EV
        inner join BV_LOAN_ACCOUNT_SET ACC ON (EV.ACCOUNT_NUMBER=ACC.ACCOUNT_NUMBER)
        inner join bv_loan_events_mapping m on (ev.event_code=m.event_code and ev.amount_tag = m.amount_tag and nvl(m.showin_stmt_flag,'N')='Y')
        inner join (select * from  BV_LOAN_COMPONENTS comp where
                    1=case when comp.component_name='PRINCIPAL' then 1
                           when comp.rep_type='Interest' then 1
                           when comp.component_name='COVID_19' then 1
                           else 0
                    end) comp on (ev.component_name=comp.component_name)
        inner join (select event_code, max(event_descr) as event_descr
            from fcbov.Cstb_event
            where (1=1)
            and module='CL'
            group by event_code) evdesc on (ev.event_code=evdesc.event_code)
        left join
          (select * from
            (select row_number() over (partition by  t.ACCOUNT_NUMBER, t.COMPONENT_NAME, t.EVENT_CODE, t.EVENT_SEQ_NO
                                                 order by t.EXECUTION_DATE) as rn
                , t.*
                from FCBOV.CLTB_ACCOUNT_EVENTS_DIARY t 
                where t.account_number=pac_no
            )where rn=1
          ) c
             on (ev.account_number=c.account_number
                  and ev.event_code=c.event_code
                  and ev.event_seq_no=c.event_seq_no
                  and ev.component_name = case when c.component_name='ALL' then ev.component_name else c.component_name end
                  )

        left join fcbov.cltbs_liq liq on (liq.account_number=ev.account_number
                                          and liq.event_seq_no=ev.event_seq_no
                                          and liq.branch_code=ev.branch_code)


        left join fcbov.acvw_all_ac_entries acvw on  (  acvw.related_account= ev.account_number -- pentru timestamp
                                                    and acvw.amount_tag     = ev.amount_tag
                                                    and acvw.value_dt       = ev.value_date
                                                    and acvw.event          = ev.event_code
                                                    and (acvw.LCY_AMOUNT=ev.amount or acvw.FCY_AMOUNT=ev.amount)
                                                    )

        WHERE  (1=1)
        and ev.account_number=pac_no
        --and coalesce(liq.execution_date,c.execution_date,ev.value_date) between wdate_from and wdate_to
        and ev.component_name not like '%FEE%'
        and nvl(acc.current_status_flag,'N')='Y'
        and 1= case
                    when ev.event_code='MLIQ' and ev.DR_ACC='44.03.930' then 0
                    when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='Y' and substr(nvl(ev.STTL_ACC,'N'),1,3)<>'16.'  then 1
                    when m.take_drcr_leg='DR' and trim(ev.drtrnrefno) is not null and nvl(m.condition,'N')='N' then 1
                    when m.take_drcr_leg='CR' and trim(ev.crtrnrefno) is not null then 1
               else 0 end
) t where rn2=1 order by auth_timestamp asc
),

 balanta_initiala_sql as (

select 
nvl(init_bal.past_cr,0) - nvl(init_bal.past_dr,0) as initial_balance
,init_bal.account_number
from (
  select 
    account_number
    ,sum(case when crdr_flag='DR' then amount else 0 end) past_dr 
    ,sum(case when crdr_flag='CR' then amount else 0 end) past_cr 
  from(
    select  tr.account_number
      ,case when tr.CCY='EUR' then tr.LCY_AMOUNT else tr.AMOUNT end as amount
      ,case 
            when m.balance_impact_sign='+' then 'CR'
            when m.balance_impact_sign='-' then 'DR'
            else null end as CRDR_FLAG
      ,tr.value_date
    from fcbov.CLTB_EVENT_ENTRIES tr
    left join bv_loan_events_mapping m on (tr.event_code=m.event_code and tr.amount_tag = m.amount_tag and nvl(m.showin_stmt_flag,'N')='Y')
            left join fcbov.cltbs_liq liq on (liq.account_number=tr.account_number 
                                          and liq.event_seq_no=tr.event_seq_no
                                          and liq.branch_code=tr.branch_code)

     left join 
          (select * from
            (select row_number() over (partition by  t.ACCOUNT_NUMBER, t.COMPONENT_NAME, t.EVENT_CODE, t.EVENT_SEQ_NO
                                                 order by t.EXECUTION_DATE) as rn 
                , t.*
                from FCBOV.CLTB_ACCOUNT_EVENTS_DIARY t 
                where t.account_number =pac_no    
            )where rn=1
          ) c
             on (tr.account_number=c.account_number
                  and tr.event_code=c.event_code
                  and tr.event_seq_no=c.event_seq_no
                  and tr.component_name = case when c.component_name='ALL' then tr.component_name else c.component_name end 
                  )                                                                                            
    where tr.account_number = pac_no
     --and coalesce(liq.execution_date,c.execution_date,tr.value_date) < wdate_from      
)
  group by account_number  ) init_bal  

  )
  select osb_loan_record(
          a.rn
          ,a.Account_number
          ,a.DRCR
          ,a.Save_Timestamp
          ,a.Auth_Timestamp
          ,a.Transaction_Date
          ,a.VALUE_DATE
          ,a.Amount_Tag
          ,a.Customer_ID
          ,a.Credit_Account
          ,a.Debit_Account
          ,a.Credit_Account_Currency
          ,a.Debit_Account_Currency
          ,a.EVENT_CODE
          ,a.Transaction_Details
          ,a.Transaction_Amount
          ,a.trn_ref_no
          ,b.initial_balance
                     + sum (case when a.balance_impact_sign='-' then -a.Transaction_Amount
                                  when a.balance_impact_sign='+' then a.Transaction_Amount else 0 end )
                        over (partition by a.account_number order by a.event_entry_sr_no))bulk collect
        into tabel
  from fcbov_CLTB_EVENT_ENTRIES a,balanta_initiala_sql b
  order by a.rn asc;


wmax:=0;
FOR indx IN 1..tabel.COUNT
Loop
    if tabel(indx).rn > wmax then
      wmax:=tabel(indx).rn;
    end if;
end loop;


FOR indx IN 1..tabel.COUNT LOOP
    IF wdate_from IS NOT NULL AND wdate_to IS NOT NULL THEN
       IF tabel(indx).Transaction_Date BETWEEN wdate_from AND wdate_to THEN
             IF ptrnno IS NULL OR (ptrnno IS NOT NULL AND tabel(indx).rn > wmax - ptrnno) THEN
                 PIPE ROW (tabel(indx));
             END IF;
       END IF;
    ELSE
       IF ptrnno IS NOT NULL THEN
           IF tabel(indx).rn > wmax - ptrnno THEN
                 PIPE ROW (tabel(indx));
           END IF;
       ELSE
           PIPE ROW (tabel(indx));
       END IF;
    END IF; 
END LOOP;



      return;

EXCEPTION
    WHEN exceptie
        THEN
            DBMS_OUTPUT.put_line('select_OSB_loan_event_entries Err:' || wmesaj);
            RETURN;
    WHEN OTHERS
        THEN
            wmesaj :=
                    SUBSTR(DBMS_UTILITY.format_error_backtrace || SQLERRM,
                           1,
                           255);
            DBMS_OUTPUT.put_line('select_OSB_loan_event_entries Err:' || wmesaj);
            RETURN;

END OSB_loan_event_entries_by_rn;

/
