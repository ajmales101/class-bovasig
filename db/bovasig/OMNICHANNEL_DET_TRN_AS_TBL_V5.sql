--------------------------------------------------------
--  DDL for Function OMNICHANNEL_DET_TRN_AS_TBL_V5
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."OMNICHANNEL_DET_TRN_AS_TBL_V5" ---(pac_no IN fcbov.actb_daily_log.ac_no%TYPE, pdata IN DATE)
(pac_no IN fcbov.actb_daily_log.ac_no%TYPE,  pdata_from in date, pdate_to IN DATE,ptrnno in Number)
    RETURN omnichannel_tbl_trn_det_record PIPELINED
    IS
    exceptie EXCEPTION;
    wmesaj       VARCHAR2(4000);
    tabel        omnichannel_tbl_trn_det_record;--tabel returnat
    tabel2       omnichannel_tbl_trn_det_record;--tabel returnat
    windx2 number;
    tabel_ordonat omnichannel_tbl_trn_det_record;
    wcust_no     fcbov.sttm_cust_account.cust_no%TYPE;
    wdata_mig    bovsecurity.bv_system_parameters.fcc_start_date%TYPE;
    wdatabancara fcbov.sttm_dates.today%TYPE;
    wtemplateid  number;--calcul template id
    wtransfer_type varchar2(50);--calcul transfer type
    wdetails1 varchar2(4000);--calcul detalii
    wdetails2 varchar2(4000);
    wdetails3 varchar2(4000);
    wdetails4 varchar2(4000);
    wdetails5 varchar2(4000);
    wdetails6 varchar2(4000);
    wdetails7 varchar2(4000);
    wdetails8 varchar2(4000);
    wac_no_current_balance number;
    pdata date;

    --Rows, facem selectul o singura data pentru template 20 de exemplu
    wPATB_OUT_TXN phbov.PATB_OUT_TXN@PHUB%ROWTYPE;

    wPATB_OUT_TXN_detail phbov.PATB_OUT_TXN_detail@PHUB%ROWTYPE;

-- added by victor

    tab_obpm_cont tbl_obpm_det_record;
    /*wobpm_TXN_ARCH_DT date;
    wobpm_JOIN_REF_NO varchar2(150);
    wobpm_TMPL_ID integer;
    wobpm_SCREEN  varchar2(50);
    wobpm_DB_CR   varchar2(1);
    wobpm_TRANSFER_TYPE varchar2(1);
    wobpm_CL_NAME varchar2(250);
    wobpm_DETAILS1   varchar2(4000);
    wobpm_DETAILS2   varchar2(4000);
    wobpm_DETAILS3   varchar2(4000);
    wobpm_DETAILS4   varchar2(4000);
    wobpm_DETAILS5   varchar2(4000);
    wobpm_DETAILS6   varchar2(4000);
    wobpm_DETAILS7   varchar2(4000);
    wobpm_DETAILS8   varchar2(4000);*/
-- 28.09.2022 added and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$')) for
-- FCRC-1498 EOD on UAT2 finished with errors. ORA-6512: at BOVASIG.STATMENTGEN_ADHOC
-- 07.10.2022 FCRC- 1493 added save_timestamp and auth_timestamp
-- 21.10.2022 FCRC-1515 - D02 debit missing transaction details, changed the data source from PCTB_DD_IN to pctb_in_txn
-- 15.11.2022  change details3 for template 29, Issue1... Issue5]
-- 12.01.2023 FCRC-1547 different Issues from Romina, Issue 1, 3 and 5 account designation for template 26 and 27
-- 18.01.2023, Victor FCRC-1481 new template 39 OBPM SDD Reject PCDORJVW screen
-- 02.03.2023, Victor FCRC-1624 Template 20 PADOVIEW missing details, the code block foe template 20 was commented since version 13, by mistake
-- 02.06.2023, Doru CPRD-7930 -> adaugare coloane detalii template 39
-- 15.06.2023, Victor CPRD-7398 --> schimbari template 26 si 27 pentru account number or account designation. problema vine din faptul
-- ca pe Flex nu se mai salveaza other_account in actb_daily_log
-- 29.06.2023 am adus blocul de sus de detalii tranzactii de pe PROD, s-a stricat cu modificarile de la CPRD-7398
-- 30.06.2023, Victor am corectat pentru CPRD-7930 template 39, e2e_id
-- 12.09.2024  Doru CREQ-938   -> parametrizare functie, adaugare running balance
-- 07.11.2024  Doru NCHR-6548  -> am corectat sa aduca si tranzactiile daily. Am eliminat folosirea tabelului DAILY_TRN_ONLINE.
-- 21.11.2024  Doru NCHR-11331 -> Added conditions to not have reevaluation transactions anymore from history.
-- 25.11.2024  Doru NCHR-8003  -> Fixed running balance of the accounts which have only one transaction.
-- 26.03.2025, Doru, CPRD-12282: DB Slowness when OSB was trying to reach FCUBS and OBPM. Inactivate OBPM part
-- 26.03.2025  Doru NCHR-12280 -> Fixed the narrative to be the same when extracting from daily transactions table as is in eod process(history table)
   wmaxentrysr number;
   --runselect varchar2(1);
   wtrnno number;
   date_to date;
   row_count NUMBER := 0;
   run_obpm varchar2(1):='Y';

   ------


BEGIN

    windx2:=1; --CREQ-938
    tabel2:=omnichannel_tbl_trn_det_record();--initializare --CREQ-938

    --1. isi ia parametrii de care are nevoie pt view
    BEGIN
        SELECT cust_no
        INTO wcust_no
        FROM fcbov.sttm_cust_account
        WHERE cust_ac_no = pac_no
          AND ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND
            THEN
                wmesaj :=
                            ' Couldnt get CUST_NO for ac_no: '
                            || pac_no;
                RAISE exceptie;
    END;
    BEGIN
        SELECT fcc_start_date
        INTO wdata_mig
        FROM bovsecurity.bv_system_parameters
        WHERE ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND
            THEN
                wmesaj := ' Couldnt get FCC_START_DATE';
                RAISE exceptie;
    END;
    BEGIN
        SELECT t.today
        INTO wdatabancara
        FROM fcbov.sttm_dates t
        WHERE t.branch_code = '301'
          AND ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND
            THEN
                wmesaj := 'set_trn_attr_ctx: Couldnt get BANK DATE';
                RAISE exceptie;
    END;

pdata:=nvl(pdata_from,to_date('01/01/2000','dd/mm/yyyy')); --CREQ-938
date_to:= NVL(pdate_to, wdatabancara);                     --CREQ-938

    begin --calculam trn_before   ####--CREQ-938
          wtrnno:=1;
          select count(*)
          into wtrnno
          from bovasig.bv_all_ac_entries
          where ac_no=pac_no
          AND trn_dt <= nvl(pdata,wdatabancara);
        EXCEPTION
          WHEN NO_DATA_FOUND then
               wtrnno:=1;
     end;



---  CPRD-12282

    begin
      select type_value into run_obpm
      from fcbov.sttm_static_type
      where type_name = 'BOVASIG-24X7-OBPM-INTERROGATION'
      order by checker_dt_stamp;
    exception
      when no_data_found then
         run_obpm:='Y';
    when too_many_rows then
      null;
    end;
---  CPRD-12282


    --##### NEW
    /*wmaxentrysr:=null;
    BEGIN
            SELECT NVL(MAX(ac_entry_sr_no),0) INTO wmaxentrysr FROM DAILY_TRN_ONLINE WHERE AC_NO=pac_no;--conditie pe ac_no
    END;
    if wmaxentrysr IS NULL then
      wmaxentrysr:=0;
    end if;*/

    wmaxentrysr:=0; --07.11.2024 Doru eliminam citirea din daily_trn_online

    --runselect:='N';
    /*BEGIN

        select case
            when exists (select 1
                           from  fcbov.actb_daily_log
                           where ac_no = pac_no--ac no
                           and trn_code <> 'MGR'
                           and nvl(delete_stat, 'N') <> 'D'
                           and nvl(balance_upd, 'N') = 'U'
                           and 1 = case
                                       when ac_ccy <> 'EUR' and fcy_amount is null
                                           then 0
                                       else 1 end
                           and 1 = case when module = 'FT' and auth_stat = 'U' then 0 else 1 end
                           and AC_ENTRY_SR_NO > wmaxentrysr--VERIFICA DACA EXISTA TRANZACTII PT CONT DUPA ULTIMA RULARE DE JOB
                         )
            then 'Y'
            else 'N'
        end as rec_exists INTO runselect
        from dual;
    END;*/
    --#####


    --IF runselect='Y' THEN--##### NEW
      --2. Select ca pe prod care merge bine, fara detalii pe modulul pm (modificat putin sa nu dubleze randuri la tmpl_det)
      WITH
         --### GOOD COST 2
          w_tmpl_det AS (SELECT tmpldet_trn_code, tmpldet_template_id, tmpl_db_cr, like_module, not_like_module
                         FROM bv_template_details
                         WHERE tmpldet_status = '1'
                           and like_module <> 'PM' --sa nu ia template-urile pentru PM, pt ca dubleaza randurile
          )
         --### GOOD COST 3
         ,
          w_linked_entries AS (SELECT /*+ INLINE */ cust_ac_no, joint_holder_code, joint_holder_description
                               from fcbov.sttm_ac_linked_entities
                              -- where joint_holder_code = wcust_no --NCHR-12280
          )
         --### GOOD COST 3
         ,
          w_cust_account AS (SELECT /*+ INLINE */ cust_ac_no, cust_no, record_stat, account_type
                             FROM fcbov.sttm_cust_account
                            -- where cust_no = wcust_no --NCHR-12280
          )
         --### GOOD COST 11
         ,
          w_holderi AS (
              select DISTINCT STCUST_AC_NO, DRCUST_AC_NO
              FROM (SELECT --iau conturile din tabela de holderi care au aceeasi holderi
                           stanga.cust_ac_no  stcust_ac_no,
                           dreapta.cust_ac_no drcust_ac_no
                    FROM w_linked_entries stanga,
                         w_linked_entries dreapta
                    WHERE stanga.cust_ac_no <> dreapta.cust_ac_no
                      AND stanga.joint_holder_code = dreapta.joint_holder_code
                    UNION ALL
                    SELECT --iau conturile cu acelasi cust_no
                           conturi_stanga.cust_ac_no  stcust_ac_no,
                           conturi_dreapta.cust_ac_no drcust_ac_no
                    FROM w_cust_account conturi_stanga,
                         w_cust_account conturi_dreapta
                    WHERE conturi_stanga.cust_ac_no <> conturi_dreapta.cust_ac_no
                      AND conturi_stanga.cust_no = conturi_dreapta.cust_no
                    UNION ALL
                    SELECT --iau conturile din tabela de holderi care au ca detinator pe codul de client al contului ac_no
                           conturi_stanga.cust_ac_no  stcust_ac_no,
                           conturi_dreapta.cust_ac_no drcust_ac_no
                    FROM w_cust_account conturi_stanga,
                         w_linked_entries conturi_dreapta
                    WHERE conturi_stanga.cust_ac_no <> conturi_dreapta.cust_ac_no
                      AND conturi_stanga.cust_no = conturi_dreapta.joint_holder_code
                    UNION ALL
                    SELECT --unul din holderii lui ac_no sunt holderi pt other_acc
                           conturi_stanga.cust_ac_no  stcust_ac_no,
                           conturi_dreapta.cust_ac_no drcust_ac_no
                    FROM w_linked_entries conturi_stanga,
                         w_cust_account conturi_dreapta
                    WHERE conturi_stanga.cust_ac_no <> conturi_dreapta.cust_ac_no
                      AND conturi_dreapta.cust_no = conturi_stanga.joint_holder_code))
         --### GOOD COST 14
         ,
          w_chq_numbers AS (SELECT t.account_no,
                                   t.ent_dt,
                                   t.amt,
                                   RTRIM(XMLAGG(XMLELEMENT(e, t.check_no || ';')).extract('//text()'), ',') AS cheque_no
                            FROM (SELECT DISTINCT a.account_no, b.ent_dt, b.amt, a.check_no
                                  FROM fcbov.ICTB_ENTRIES_HISTORY b
                                           inner join fcbov.fbtb_ovd_cu a
                                                      on (b.acc = a.account_no AND b.prod = 'CRCH' AND b.ent_dt = a.brn_ovddate)
                                  where b.acc = pac_no
                                 ) t
                            GROUP BY account_no, ent_dt, amt)
         --### GOOD COST 11
         ,
          w_daily_log as (select /*+ MATERIALIZED */ dl.ac_entry_sr_no,
                                                     dl.drcr_ind,
                                                     dl.user_id,
                                                     dl.trn_code,
                                                     dl.fcy_amount,
                                                     dl.lcy_amount,
                                                     dl.EXTERNAL_REF_NO,
                                                     dl.ac_no,
                                                     dl.trn_dt,
                                                     dl.trn_ref_no,
                                                     dl.ac_ccy,
                                                     dl.delete_stat,
                                                     dl.module,
                                                     dl.product,
                                                     dl.event,
                                                     dl.event_sr_no
                          from fcbov.actb_daily_log dl
                          where dl.trn_dt = wdatabancara
                           and ac_entry_sr_no > wmaxentrysr--##### NEW --NU SUNT SIGUR DACA TREBUIE CONDITIA ASTA...
                            and exists(select 1
                                       from fcbov.actb_daily_log t
                                       where t.ac_no = pac_no
                                       and ac_entry_sr_no > wmaxentrysr--##### NEW
                                       and t.trn_ref_no = dl.trn_ref_no)--### cost 12
          )
         , max_event_num as (select max(event_seq_no) max_event, contract_ref_no, num_field_name
                             from fcbov.SITB_TEMPLATE_NUM_EE_CU
                             group by contract_ref_no, num_field_name
      )
         , max_event_text as (select max(event_seq_no) max_event, contract_ref_no, text_field_name
                              from fcbov.SITB_TEMPLATE_TEXT_EE_CU
                              group by contract_ref_no, text_field_name)
         , max_event_date as (select max(event_seq_no) max_event, contract_ref_no, date_field_name
                              from fcbov.SITB_TEMPLATE_DATE_EE_CU
                              group by contract_ref_no, date_field_name)
         --### GOOD COST 26
         --@@@ DETALII UTILITI
         ,
          w_util_det AS (
              --PC data
              select a.cust_ac_no cust_ac_no,
                     --substr(nvl(a.payment_details_1 || a.payment_details_2 || a.payment_details_3 || a.payment_details_4 || ' ' ||a.cpty_name, ' '), 1, 30) field_val,
                     a.payment_details_1 || a.payment_details_2 || a.payment_details_3 || a.payment_details_4 || ' ' ||
                     a.cpty_name  field_val, --modificat 10.04.2020
                     1            field_position,
                     b.ac_entry_sr_no
              from fcbov.pctb_contract_master a
                       inner join w_daily_log b on (a.cust_ac_no = b.ac_no and b.trn_ref_no = a.prod_ref_no)
              where b.delete_stat <> 'D'
              UNION ALL
              --RT data
              select a.cust_ac_no             cust_ac_no,
                     --substr(nvl(to_char(a.num_field_val), ' '), 1, 30) field_val,
                     to_char(a.num_field_val) field_val, --modificat 10.04.2020
                     c.field_position,
                     e.ac_entry_sr_no
              from fcbov.sttm_template_num_rt_ee_cu a
                       inner join fcbov.STTM_TEMPLATE_NUM_EE_CU c on a.num_field_name = c.field_name
                       inner join w_daily_log e on a.xref = e.EXTERNAL_REF_NO
                       inner join fcbov.detb_rtl_teller casa
                                  on (casa.xref = a.xref and casa.record_stat = 'A' and casa.auth_stat = 'A')
                       inner join fcbov.sttm_cust_account_custom b
                                  on (b.cust_ac_no = a.cust_ac_no and b.template_name = c.template_name)
              union all
              select a.cust_ac_no     cust_ac_no,
                     --substr(nvl(a.text_field_val, ' '), 1, 30) field_val,
                     a.text_field_val field_val, --modificat 10.04.2020
                     c.field_position,
                     e.ac_entry_sr_no
              from fcbov.STTM_TEMPLATE_TEXT_RT_EE_CU a
                       inner join fcbov.STTM_TEMPLATE_text_EE_CU c on a.text_field_name = c.field_name
                       inner join w_daily_log e on a.xref = e.EXTERNAL_REF_NO
                       inner join fcbov.detb_rtl_teller casa
                                  on (casa.xref = a.xref and casa.record_stat = 'A' and casa.auth_stat = 'A')
                       inner join fcbov.sttm_cust_account_custom b
                                  on (b.cust_ac_no = a.cust_ac_no and b.template_name = c.template_name)
              union all
              select a.cust_ac_no                            cust_ac_no,
                     --substr(nvl(to_char(a.date_field_val, 'dd/mm/yyyy'), ' '), 1, 30) field_val,
                     to_char(a.date_field_val, 'dd/mm/yyyy') field_val, --modificat 10.04.2020
                     c.field_position,
                     e.ac_entry_sr_no
              from fcbov.STTM_TEMPLATE_DATE_RT_EE_CU a
                       inner join fcbov.STTM_TEMPLATE_date_EE_CU c on a.date_field_name = c.field_name
                       inner join w_daily_log e on a.xref = e.EXTERNAL_REF_NO
                       inner join fcbov.detb_rtl_teller casa
                                  on (casa.xref = a.xref and casa.record_stat = 'A' and casa.auth_stat = 'A')
                       inner join fcbov.sttm_cust_account_custom b
                                  on (b.cust_ac_no = a.cust_ac_no and b.template_name = c.template_name)--### COST 25
              UNION ALL
              --CLEARING DATA
              select a.cust_ac_no             cust_ac_no,
                     --substr(nvl(to_char(a.num_field_val), ' '), 1, 30) field_val,
                     to_char(a.num_field_val) field_val, --modificat 10.04.2020
                     c.field_position,
                     e.ac_entry_sr_no
              from fcbov.sttm_template_num_rt_ee_cu a
                       inner join fcbov.STTM_TEMPLATE_NUM_EE_CU c on a.num_field_name = c.field_name
                       inner join w_daily_log e on a.xref = e.EXTERNAL_REF_NO
                       inner join fcbov.cstb_clearing_master casa
                                  on (casa.xref = a.xref and casa.record_stat = 'O' and casa.auth_stat = 'A')
                       inner join fcbov.sttm_cust_account_custom b
                                  on (b.cust_ac_no = a.cust_ac_no and b.template_name = c.template_name)
              union all
              select a.cust_ac_no     cust_ac_no,
                     --substr(nvl(a.text_field_val, ' '), 1, 30) field_val,
                     a.text_field_val field_val, --modificat 10.04.2020
                     c.field_position,
                     e.ac_entry_sr_no
              from fcbov.STTM_TEMPLATE_TEXT_RT_EE_CU a
                       inner join fcbov.STTM_TEMPLATE_text_EE_CU c on a.text_field_name = c.field_name
                       inner join w_daily_log e on a.xref = e.EXTERNAL_REF_NO
                       inner join fcbov.cstb_clearing_master casa
                                  on (casa.xref = a.xref and casa.record_stat = 'O' and casa.auth_stat = 'A')
                       inner join fcbov.sttm_cust_account_custom b
                                  on (b.cust_ac_no = a.cust_ac_no and b.template_name = c.template_name)
              union all
              select a.cust_ac_no                            cust_ac_no,
                     --substr(nvl(to_char(a.date_field_val, 'dd/mm/yyyy'), ' '), 1, 30) field_val,
                     to_char(a.date_field_val, 'dd/mm/yyyy') field_val, --modificat 10.04.2020
                     c.field_position,
                     e.ac_entry_sr_no
              from fcbov.STTM_TEMPLATE_DATE_RT_EE_CU a
                       inner join fcbov.STTM_TEMPLATE_date_EE_CU c on a.date_field_name = c.field_name
                       inner join w_daily_log e on a.xref = e.EXTERNAL_REF_NO
                       inner join fcbov.cstb_clearing_master casa
                                  on (casa.xref = a.xref and casa.record_stat = 'O' and casa.auth_stat = 'A')
                       inner join fcbov.sttm_cust_account_custom b
                                  on (b.cust_ac_no = a.cust_ac_no and b.template_name = c.template_name)--### COST 25
                   ----pana aici avem costul 61
              UNION ALL
              -- SITB data
              select a.cust_ac_no     cust_ac_no,
                     --substr(nvl(to_char(a.text_field_val), ' '), 1, 30) field_val,
                     a.text_field_val field_val, --modificat 10.04.2020
                     c.field_position field_position,
                     dlog.ac_entry_sr_no
              from fcbov.SITB_TEMPLATE_TEXT_EE_CU a
                       INNER JOIN fcbov.sttm_cust_account_custom b ON (a.cust_ac_no = b.cust_ac_no)
                       INNER JOIN fcbov.STTM_TEMPLATE_text_EE_CU c
                                  ON (b.template_name = c.template_name and a.text_field_name = c.field_name)
                       INNER JOIN w_daily_log dlog on (a.contract_ref_no = dlog.trn_ref_no)
                       INNER JOIN max_event_text ON (a.contract_ref_no = max_event_text.contract_ref_no and
                                                     a.text_field_name = max_event_text.text_field_name and
                                                     a.event_seq_no = max_event_text.max_event)
              UNION ALL
              select a.cust_ac_no             cust_ac_no,
                     --substr(nvl(to_char(a.num_field_val), ' '), 1, 30) field_val,
                     to_char(a.num_field_val) field_val, --modificat 10.04.2020
                     c.field_position         field_position,
                     dlog.ac_entry_sr_no
              from fcbov.SITB_TEMPLATE_NUM_EE_CU a
                       INNER JOIN fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                       INNER JOIN fcbov.STTM_TEMPLATE_NUM_EE_CU c
                                  on (b.template_name = c.template_name and a.num_field_name = c.field_name)
                       INNER JOIN w_daily_log dlog ON (a.contract_ref_no = dlog.trn_ref_no)
                       INNER JOIN max_event_num ON (a.contract_ref_no = max_event_num.contract_ref_no and
                                                    a.num_field_name = max_event_num.num_field_name and
                                                    a.event_seq_no = max_event_num.max_event)
              UNION ALL
              select a.cust_ac_no                            cust_ac_no,
                     --substr(nvl(to_char(a.date_field_val, 'dd/mm/yyyy'), ' '), 1, 30) field_val,
                     to_char(a.date_field_val, 'dd/mm/yyyy') field_val, --modificat 10.04.2020
                     c.field_position                        field_position,
                     dlog.ac_entry_sr_no
              from fcbov.SITB_TEMPLATE_DATE_EE_CU a
                       inner join fcbov.sttm_cust_account_custom b on (a.cust_ac_no = b.cust_ac_no)
                       inner join fcbov.STTM_TEMPLATE_DATE_EE_CU c
                                  on (b.template_name = c.template_name and a.date_field_name = c.field_name)
                       inner join w_daily_log dlog on (a.contract_ref_no = dlog.trn_ref_no)
                       inner join max_event_date on (a.contract_ref_no = max_event_date.contract_ref_no
                  and a.date_field_name = max_event_date.date_field_name
                  and a.event_seq_no = max_event_date.max_event)
          )--------------END UTILITY DETALII
         --### GOOD COST 40
         ,
          w_utility_det AS (SELECT ac_entry_sr_no,
                                   cust_ac_no,
                                   MAX(det1) AS det1,
                                   MAX(det2) AS det2,
                                   MAX(det3) AS det3,
                                   MAX(det4) AS det4,
                                   MAX(det5) AS det5
                            FROM (SELECT cust_ac_no,
                                         CASE WHEN field_position = 1 THEN field_val ELSE '' END AS det1,
                                         CASE WHEN field_position = 2 THEN field_val ELSE '' END AS det2,
                                         CASE WHEN field_position = 3 THEN field_val ELSE '' END AS det3,
                                         CASE WHEN field_position = 4 THEN field_val ELSE '' END AS det4,
                                         CASE WHEN field_position = 5 THEN field_val ELSE '' END AS det5,
                                         ac_entry_sr_no
                                  FROM w_util_det)
                            GROUP BY ac_entry_sr_no, cust_ac_no)
         --### GOOD COST 3
         ,
          w_utility_except AS (SELECT account_number
                               FROM bv_stmt_utility_except s
                               WHERE status = '1'
                                 and account_number = pac_no
          ) --conturi pt care nu trebuie sa se afiseze detaliile pe utility
         --### GOOD COST 40
         ,
          w_trn_det AS (SELECT actb.trn_ref_no,
                               actb.module,
                               actb.trn_code,
                               actb.trn_dt,
                               actb.product,
                               actb.event,
                               actb.event_sr_no, --- actb.* --am modificat
                               w_utility_det.det1,
                               w_utility_det.det2,
                               w_utility_det.det3,
                               w_utility_det.det4,
                               w_utility_det.det5,
                               'Y' AS utility_account_flag
                        FROM w_daily_log actb --fcbov.actb_daily_log actb
                                 INNER JOIN w_utility_det ON (actb.ac_entry_sr_no = w_utility_det.ac_entry_sr_no and
                                                              actb.ac_no = w_utility_det.cust_ac_no)
                        WHERE actb.drcr_ind = 'C'
                          AND (1 = CASE actb.trn_code
                                       WHEN 'AAT' THEN 1
                                       WHEN 'N01' THEN 1
                                       WHEN '24A' THEN 1
                                       WHEN '24B' THEN 1
                                       WHEN '24T' THEN 1
                                       ELSE 0 END)--### COST 40
          )
         --###  PRETTY BAD COST 1633 (INDEX NU E BUN)
         ,
          udevals as (select nvl(rate, 0) + nvl(amt, 0)                                      as suma,
                             cond_key,
                             ude_eff_dt,
                             prod,
                             lead(ude_eff_dt, 1,
                                  to_date('01.01.3000', 'dd.mm.yyyy'))
                                  over (partition by cond_key, prod order by ude_eff_dt asc) as next_dt
                      from fcbov.ictb_udevals
                      where ude_id = 'INTEREST_RATE')
         --, w_system_params as (select fcc_start_date from bovsecurity.bv_system_parameters where ho_branch_code = '301')
         --@@@ SELECT TRANZACTII
         --### GOOD
         ,
          w_tranzactii as (select case
                                      when s.account_type = 'Y' then case
                                                                         when dl.TRN_CODE = 'ITS' and dl.DRCR_IND = 'D'
                                                                             and exists(select 1
                                                                                        from fcbov.actb_daily_log pp
                                                                                        where dl.ac_no = pp.ac_no
                                                                                          and pp.value_dt <> ictm.int_start_date
                                                                                          AND pp.value_dt = dl.value_dt
                                                                                          and pp.trn_code = 'ITS'
                                                                                          and dl.lcy_amount = pp.lcy_amount
                                                                                          and pp.drcr_ind = 'C')
                                                                             and not exists(select 1
                                                                                            from fcbov.actb_daily_log pp
                                                                                            where dl.trn_ref_no = pp.trn_ref_no
                                                                                              AND pp.value_dt = dl.value_dt
                                                                                              and pp.trn_code = 'ITS'
                                                                                              and dl.lcy_amount = pp.lcy_amount
                                                                                              and pp.drcr_ind = 'C'
                                                                                              and pp.ac_no <> dl.ac_no
                                                                                              and pp.CUST_GL = 'A')
                                                                             then 'REVERSAL OF INTEREST EARNED ' ||
                                                                                  rtrim(to_char(udevals.suma, 'FM99,999,999,999,999,990.99999'), '.') ||
                                                                                  '%'
                                                                         when dl.TRN_CODE = 'ITS' and dl.DRCR_IND = 'D'
                                                                             then 'INTEREST TRANSFERRED TO ACCOUNT'
                                                                         when dl.TRN_CODE = 'ITS' and dl.DRCR_IND = 'C'
                                                                             then
                                                                                 'INTEREST EARNED ' ||
                                                                                 rtrim(to_char(udevals.suma, 'FM99,999,999,999,999,990.99999'), '.') ||
                                                                                 '%'
                                                                         when dl.TRN_CODE = 'TLQ'
                                                                             and dl.DRCR_IND = 'D'
                                                                             AND exists(SELECT a.ac_no
                                                                                        FROM fcbov.actb_daily_log a
                                                                                        where a.drcr_ind = 'C'
                                                                                          and a.trn_dt = dl.trn_dt
                                                                                          and a.lcy_amount = dl.lcy_amount
                                                                                          and a.trn_ref_no = dl.trn_ref_no
                                                                                          and a.ac_no = dl.ac_no)
                                                                             then 'TERM DEPOSIT PARTIAL REDEMPTION - TRANSFER TO ACCOUNT'
                                                                         when dl.TRN_CODE = 'TLQ' and dl.DRCR_IND = 'D'
                                                                             then 'TERM DEPOSIT LIQUIDATION'
                                                                         when dl.TRN_CODE = 'TLQ' and dl.DRCR_IND = 'C' and dl.external_ref_no is null
                                                                             then 'TERM DEPOSIT RENEWAL'
                                                                         when dl.TRN_CODE = 'TLQ' and
                                                                              dl.DRCR_IND = 'C' and
                                                                              dl.external_ref_no is NOT null
                                                                             then 'DEPOSIT TOP UP'
                                                                         when dl.EVENT = 'DEBK' and dl.DRCR_IND = 'C'
                                                                             then 'INITIAL DEPOSIT'
                                                                         when dl.EVENT = 'DTOP' and dl.DRCR_IND = 'C'
                                                                             then 'DEPOSIT TOP UP'
                                                                         when dl.EVENT = 'INIT' and dl.DRCR_IND = 'D' and
                                                                              dl.TRN_CODE = 'CLA' and s.record_stat <> 'C'
                                                                             then 'TERM DEPOSIT PARTIAL REDEMPTION - TRANSFER TO ACCOUNT'
                                                                         else STTM_TRN_CODE.TRN_DESC
                                          end
                                      else STTM_TRN_CODE.TRN_DESC
                                      end as trn_desc,
                                  dl."MODULE",
                                  dl."TRN_REF_NO",
                                  dl."EVENT_SR_NO",
                                  dl."EVENT",
                                  dl."AC_ENTRY_SR_NO",
                                  dl."AC_BRANCH",
                                  dl."AC_NO",
                                  dl."AC_CCY",
                                  dl."DRCR_IND",
                                  dl."TRN_CODE",
                                  dl."AMOUNT_TAG",
                                  dl."FCY_AMOUNT",
                                  dl."EXCH_RATE",
                                  dl."LCY_AMOUNT",
                                  dl."RELATED_CUSTOMER",
                                  dl."RELATED_ACCOUNT",
                                  dl."RELATED_REFERENCE",
                                  dl."MIS_FLAG",
                                  dl."MIS_HEAD",
                                  dl."TRN_DT",
                                  dl."VALUE_DT",
                                  dl."TXN_INIT_DATE",
                                  dl."FINANCIAL_CYCLE",
                                  dl."PERIOD_CODE",
                                  dl."INSTRUMENT_CODE",
                                  dl."BATCH_NO",
                                  dl."CURR_NO",
                                  dl."USER_ID",
                                  dl."BANK_CODE",
                                  dl."AVLDAYS",
                                  dl."BALANCE_UPD",
                                  dl."TYPE",
                                  dl."AUTH_ID",
                                  dl."PRINT_STAT",
                                  dl."AUTH_STAT",
                                  dl."CATEGORY",
                                  dl."CUST_GL",
                                  dl."DISTRIBUTED",
                                  dl."NODE",
                                  dl."DELETE_STAT",
                                  dl."ON_LINE",
                                  dl."UPDACT",
                                  dl."NODE_SR_NO",
                                  dl."NETTING_IND",
                                  dl."IB",
                                  dl."FLG_POSITION_STATUS",
                                  dl."GLMIS_UPDATE_FLAG",
                                  dl."PRODUCT_ACCRUAL",
                                  dl."GLMIS_UPDATE_STATUS",
                                  dl."VDBAL_UPDATE_FLAG",
                                  dl."PRODUCT",
                                  dl."GLMIS_VAL_UPD_FLAG",
                                  dl."EXTERNAL_REF_NO",
                                  dl."PROCESSED_FLAG",
                                  dl."MIS_SPREAD",
                                  dl."CUST_GL_UPDATE",
                                  dl."DONT_SHOWIN_STMT",
                                  dl."IC_BAL_INCLUSION",
                                  dl."AML_EXCEPTION",
                                  dl."ORIG_PNL_GL",
                                  dl."STMT_DT",
                                  dl."ENTRY_SEQ_NO",
                                  dl."IL_BVT_PROCESSED",
                                  dl."VIRTUAL_AC_NO",
                                  dl."CLAIM_AMOUNT",
                                  dl."SAVE_TIMESTAMP",
                                  dl."AUTH_TIMESTAMP",
                                  dl."GRP_REF_NO",
                                  dl."REL_EVENT_SR_NO",
                                  dl."PRODUCT_PROCESSOR",
                                  dl."RELATED_AC_ENTRY_SR_NO",
                                  dl."DONT_SHOWIN_STMT_FEE",
                                  cltb.field_char_7 --adaugat pt CREQ-423 --06.10.2021
                           FROM fcbov.actb_daily_log dl
                                    inner join fcbov.sttm_cust_account s on (dl.ac_no = s.cust_ac_no)
                                    Left join FCBOV.STTM_TRN_CODE ON (STTM_TRN_CODE.TRN_CODE = dl.TRN_CODE)
                                    left join fcbov.ICTMS_ACC ictm on (dl.ac_branch = ictm.brn and dl.ac_no = ictm.acc)
                                    left join udevals on (dl.ac_branch || dl.ac_no = udevals.cond_key
                               and dl.product = udevals.prod
                               and dl.value_dt between udevals.ude_eff_dt and udevals.next_dt
                               and 1 = (case
                                            when
                                                    dl.value_dt = wdata_mig and
                                                    dl.value_dt < udevals.next_dt
                                                then 1
                                            when
                                                    dl.value_dt <> wdata_mig and
                                                    dl.value_dt > udevals.ude_eff_dt then 1
                                            else 0 end)
                               )
                                    left join (select account_number, esn, field_char_7
                                               from (select account_number,
                                                            esn,
                                                            field_char_7,
                                                            row_number() over (partition by account_number,esn order by esn) rn
                                                     from fcbov.cltb_account_event_userdef
                                                    )
                                               where rn = 1
                           ) cltb
                                              on (cltb.account_number = dl.related_account and cltb.esn = dl.event_sr_no) --adaugat 06.10.2021 pentru CREQ-423
                           WHERE (1 = 1)
                             and dl.ac_entry_sr_no > wmaxentrysr--##### NEW
                             and dl.ac_no = pac_no
                             and nvl(dl.delete_stat, 'N') <> 'D'
                             and nvl(dl.balance_upd, 'N') = 'U'
                             and dl.trn_code <> 'MGR'
                             --and dl.trn_code <> 'RVL'--comentat 07.05.2020 pentru CPRD-1681
                             --and dl.trn_code <> 'REV'
                             and 1 = case
                                         when dl.ac_ccy <> 'EUR' and dl.fcy_amount is null
                                             then 0 --adaugat 07.05.2020 pt excluderea tranzactiilor revaluation CPRD-1681
                                         else 1 end
                             and 1 = case when dl.module = 'FT' and dl.auth_stat = 'U' then 0 else 1 end --adaugat 15.04.2021 pt CPRD-2690
          )
         --### GOOD COST 130
         ,--@@@ AICI MERGE FACUT IN ALT MOD CU MAX
          INSTR_TXN as (select instr_no, contract_ref_no
                        from (select instr_no,
                                     contract_ref_no,
                                     row_number() over (partition by contract_ref_no order by version_no desc) rn
                              from FCBOV.ISTM_INSTR_TXN c)
                        where rn = 1)
         --### GOOD COST 4
         , --@@@ AICI MERGE FACUT CU MAX
          cm as (select txn_ccy,
                        actual_amount,
                        exch_rate,
                        cpty_name,
                        PAYMENT_DETAILS_1,
                        PAYMENT_DETAILS_2,
                        PAYMENT_DETAILS_3,
                        PAYMENT_DETAILS_4,
                        AC_ENTRY_REF_NO,
                        cust_ac_no,
                        cust_ac_brn
                 from (select row_number()
                                      over (partition by AC_ENTRY_REF_NO, cust_ac_no, cust_ac_brn order by cust_ac_no) rn,
                              txn_ccy,
                              actual_amount,
                              --trim(to_char(nvl(exch_rate, 1), '999999999999999999999990.999999999999')) as                  exch_rate, ---number 24,12
                              case
                                  when substr(to_char(t.exch_rate), 1, 1) = '.' then '0' || to_char(t.exch_rate)
                                  else to_char(t.exch_rate) end as                                                     exch_rate, --modificat 12.05.2021 pt FCRC-215
                              cpty_name,
                              PAYMENT_DETAILS_1,
                              PAYMENT_DETAILS_2,
                              PAYMENT_DETAILS_3,
                              PAYMENT_DETAILS_4,
                              AC_ENTRY_REF_NO,
                              cust_ac_no,
                              cust_ac_brn
                       from fcbov.PCTB_CONTRACT_MASTER t
                       where cust_ac_no = pac_no
                      )
                 where rn = 1)--### INDEX AM CREAT PE CUST_AC_NO
         --### GOOD AICI ARE ROST PARAREL INDEX NU PREA ARE ROST IAR NR MARE DE RANDURI
         ,
         --@@@ AICI MERGE FACUT CU MAX
          cstm_c_userdef as (select /* PARRALEL(8) */ field_val_6, contract_ref_no
                             from (select field_val_6,
                                          contract_ref_no,
                                          row_number() over (partition by contract_ref_no order by version_no desc) as rn
                                   from fcbov.cstm_contract_userdef_fields)
                             where rn = 1)
         --@@@ AICI MERGE FACUT CU MAX $$$$$$$$$$
         , CONTRACT_MASTER as (select dr_account,
                                      dr_ccy,
                                      dr_amount,
                                      cr_account,
                                      cr_ccy,
                                      cr_amount,
                                      exchange_rate,
                                      ULT_BENEFICIARY2,
                                      payment_details1,
                                      payment_details2,
                                      payment_details3,
                                      payment_details4,
                                      contract_ref_no
                               from (select c.dr_account,
                                            c.dr_ccy,
                                            c.dr_amount,
                                            c.cr_account,
                                            c.cr_ccy,
                                            c.cr_amount,
                                            c.exchange_rate,
                                            c.ULT_BENEFICIARY2,
                                            c.payment_details1,
                                            c.payment_details2,
                                            c.payment_details3,
                                            c.payment_details4,
                                            c.contract_ref_no,
                                            row_number()
                                                    over (partition by c.contract_ref_no order by c.event_seq_no desc) rn
                                     from FCBOV.FTTB_CONTRACT_MASTER c --FTTBS_CONTRACT_MASTER
                                        --inner join fcbov.actb_daily_log tr on (c.contract_ref_no=tr.trn_ref_no)
                                        --where tr.ac_no = '40021555510'
                                    )
                               where rn = 1
      )
         --@@@ AICI MERGE CU MAX $$$$$$$$$$$$$$$$
         , sitb_cm as (select dr_account, dr_acc_ccy, cr_account, cr_acc_ccy, si_amt, internal_remarks, contract_ref_no
                       from (select dr_account,
                                    dr_acc_ccy,
                                    cr_account,
                                    cr_acc_ccy,
                                    si_amt,
                                    internal_remarks,
                                    contract_ref_no,
                                    row_number() over (partition by contract_ref_no order by event_seq_no desc) rn
                             from FCBOV.sitb_contract_master c)
                       where rn = 1
      )
         --@@@ IACI MERGE CU MAX ASTA E CEL MAI RAU $$$$$$$$$$$$$$$$$
         , ISTBS_CONTRACTIS_ex as
          (
              select /* PARALLEL(8) */ ex_rate, contract_ref_no, value_date
              from (select t.ex_rate,
                           t.contract_ref_no,
                           t.value_date,
                           row_number()
                                   over (partition by t.contract_ref_no order by t.event_seq_no desc, nvl(t.ex_rate, 0) desc) rn
                    from fcbov.ISTBS_CONTRACTIS t)
                   --left join fcbov.cstb_contract tt--CE ROST ARE ACEST JOIN AICI $$$$$$$$$$
                   --on (t.contract_ref_no = tt.contract_ref_no and t.event_seq_no = tt.latest_event_seq_no))
              where rn = 1
          )
      select /* PARALLEL */omnichannel_trn_det_record(
                     tot.ac_no,
                     tot.branch_code,
                     tot.module,
                     tot.trn_ref_no,
                     tot.ac_entry_sr_no,
                     tot.ac_ccy,
                     tot.trn_code,
                     tot.trn_dt,
                     tot.value_dt,
                     tot.fcy_amount,
                     tot.lcy_amount,
                     tot.drcr_ind,
                     tot.external_ref_no,
                     tot.txn_acc,
                     tot.txn_ccy,
                     tot.txn_amount,
                     tot.ofs_acc,
                     tot.ofs_ccy,
                     tot.ofs_amount,
                     tot.exch_rate,
                     tot.narrative,
                     trim(tot.trn_desc || ' ' || tot.cheque_number),--as trn_desc,           --adaugat 31.08.2020 pentru CPRD-2329
                     tot.cheque_number,
                     tot.other_account,
                 -------->>>>>>>>>>>>>>>>>>>>modific aici!                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     --tot.account_designation, ----->>>>>>>>>>>>>>>>>>>>>>AICI
                     case
                         when tot.account_designation = 'Y' then nvl(w_holderi.drcust_ac_no, cust_acc.ac_desc)
                         else '' end,--account_designation
                     tot.related_account,
                     tot.related_customer,
                     tot.event_code,
                     tot.details1,
                     tot.details2,
                     tot.details3,
                     tot.details4,
                     tot.details5,
                     tot.details6,
                     tot.details7,
                     tot.details8,
                     tot.dont_showin_stmt,
                     tot.ic_bal_inclusion,
                 --wdatabancara   as bank_date,
                     tot.delete_stat,
                     tot.balance_upd,
                     tot.util_details1,
                     tot.util_details2,
                     tot.util_details3,
                     tot.util_details4,
                     tot.util_details5,
                     tot.user_id,
                     case
                         when tot.trn_code = 'TLQ' and tot.drcr_ind = 'C' and /*tot.account_designation*/
                         --(case when tot.account_designation='Y' then nvl(w_holderi.drcust_ac_no, cust_acc.ac_desc) else '' end) is not null ----pt merge-ul de la 4846 ---#####inlocuit
                              tot.account_designation = 'Y' and nvl(w_holderi.drcust_ac_no, cust_acc.ac_desc) is not null
                             then 'From Term Account ' ||
                                  trim(substr(/*tot.account_designation*/ nvl(w_holderi.drcust_ac_no, cust_acc.ac_desc),
                                                                          1, 35))
                         when tot.trn_code = 'ITS' and tot.drcr_ind = 'C' and /*tot.account_designation*/
                         --(case when tot.account_designation='Y' then nvl(w_holderi.drcust_ac_no, cust_acc.ac_desc) else '' end) is not null ----pt merge-ul de la 4853
                              tot.account_designation = 'Y' and nvl(w_holderi.drcust_ac_no, cust_acc.ac_desc) is not null
                             then 'From Account ' ||
                                  trim(substr(/*tot.account_designation*/ nvl(w_holderi.drcust_ac_no, cust_acc.ac_desc),
                                                                          1, 35))
                         when tot.tmpldet_template_id in (8, 9) --- ---update-ul de la 4823
                             and 1 =
                                 case ---when tot.product_code in (select product_code from w_product_si UNION select product_code from w_product_ft) then 1 --#############inlocuit
                                     when tot.w_product_code is not null and tot.w_product_module in ('SI', 'FT') then 1
                                     when tot.product_code = 'FTRQ' then 1
                                     when tot.product_code = '24TA' then 1
                                     when tot.product_code = '24PB' then 1
                                     when tot.product_code = '24TP' then 1
                                     else 0
                                     end then trim(substr(/*tot.account_designation*/case
                                                                                         when tot.account_designation = 'Y'
                                                                                             then nvl(w_holderi.drcust_ac_no, cust_acc.ac_desc)
                                                                                         else '' end, 1, 35))
                         when tot.details1 is not null then tot.details1
                         --@@@ AICI MERGE RESCRIS CU UN JOIN CRED
                         when wutilexcept_ac_no is null/*not exists(select ue.account_number from w_utility_except ue where ue.account_number = tot.ac_no)*/
                         --trebuie sa se puna detaliile utility
                             and nvl(tot.utility_account_flag, 'N') = 'Y' --avem detalii utility pe tranzactie
                             then case
                                      when tot.product_code = 'LOCH' and tot.drcr_ind = 'C' then tot.util_details1
                                      when tot.product_code = 'CHDP' then tot.util_details1
                                      when tot.product_code = 'CHWL' then tot.util_details1
                                      when tot.product_code = 'MSCD' then tot.util_details1
                                      when tot.product_code = 'MSCC' then tot.util_details1
                             --when tot.product_code in(SELECT PRODUCT_CODE FROM w_product_cg) then tot.util_details1 --##############inlocuit
                                      when tot.w_product_code is not null and tot.w_product_module = 'CG' AND
                                           tot.w_product_type = 'OC' then tot.util_details1
                                      else ''
                             end
                         else '' end, --det1                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       --det1
          ------------
          ------------
                     case
                         when tot.tmpldet_template_id in (8, 9)
                             and 1 =
                                 case --when tot.product_code in (select product_code from w_product_si UNION select product_code from w_product_ft) then 1 --###########inlocuit
                                     when tot.w_product_code is not null and tot.w_product_module in ('SI', 'FT') then 1
                                     when tot.product_code = 'FTRQ' then 1
                                     when tot.product_code = '24TA' then 1
                                     when tot.product_code = '24PB' then 1
                                     when tot.product_code = '24TP' then 1
                                     else 0
                                     end
                             and tot.drcr_ind = 'D'
                             and nvl(tot.exch_rate, 1) <> 1
                             and tot.trn_code <> 'N02' then
                                 'Exchange Rate: ' || ---then de la primul with pentru final_det_2
                                 case
                                     when substr(to_char(tot.exch_rate), 1, 1) = '.'
                                         then '0' || to_char(tot.exch_rate)
                                     else to_char(tot.exch_rate)
                                     end || ' ' || tot.ofs_ccy || ' ' ||
                                 trim(to_char(tot.ofs_amount, '99,999,999,999,999,990.99'))
                         when tot.details2 is not null then tot.details2
                         when wutilexcept_ac_no is null/*not exists(select ue.account_number from w_utility_except ue where ue.account_number = tot.ac_no)*/--@@@ RESCRIS CU JOIN
                             and nvl(tot.utility_account_flag, 'N') = 'Y'
                             then case
                                      when tot.product_code = 'LOCH' and tot.drcr_ind = 'C' then tot.util_details2
                                      when tot.product_code = 'CHDP' then tot.util_details2
                                      when tot.product_code = 'CHWL' then tot.util_details2
                                      when tot.product_code = 'MSCD' then tot.util_details2
                                      when tot.product_code = 'MSCC' then tot.util_details2
                                      when tot.product_code = 'FTRQ' and tot.drcr_ind = 'C' and tot.trn_code = 'AAT'
                                          then tot.util_details1
                                      when tot.product_code = '24TA' and tot.drcr_ind = 'C' and tot.trn_code = '24T'
                                          then tot.util_details1
                                      when tot.product_code = '24PB' and tot.drcr_ind = 'C' and tot.trn_code = '24B'
                                          then tot.util_details1
                                      when tot.product_code = '24TP' and tot.drcr_ind = 'C' and tot.trn_code = '24A'
                                          then tot.util_details1
                             --when tot.product_code in (SELECT PRODUCT_CODE FROM w_product_cg) then tot.util_details2 --##############inlocuit
                                      when tot.w_product_code is not null and tot.w_product_module = 'CG' AND
                                           tot.w_product_type = 'OC' then tot.util_details2
                             --when tot.product_code in (select product_code from w_product_si) and tot.drcr_ind = 'C' and tot.trn_code = 'N01' then tot.util_details1 --###########inlocuit
                                      when tot.w_product_code is not null and tot.w_product_module = 'SI' and
                                           tot.drcr_ind = 'C' and
                                           tot.trn_code = 'N01' then tot.util_details1
                                      else ''
                             end
                         else '' end, ----final_det2
          -------------
          -------------
                     case --case 1
                         when tot.details3 is not null
                             then tot.details3 --daca am pe det1 at pun ce gasesc. ----merge-ul de la 4881
                         when wutilexcept_ac_no is null/*not exists(select ue.account_number
                                 from w_utility_except ue
                                 where ue.account_number = tot.ac_no)*/ --pot pune detalii utility --@@@ RESCRIS CU JOIN
                             then case --case 2
                                      when tot.drcr_ind = 'D'
                                          and --tot.trn_code in ('AAT', 'N01', '24A', '24B', '24T')
                                           (1 = case tot.trn_code
                                                    when 'AAT' then 1
                                                    when 'N01' then 1
                                                    when '24A' then 1
                                                    when '24B' then 1
                                                    when '24T' then 1
                                                    else 0 end)
                                          and (1 = case
                                                       when tot.product_code = 'FTRQ' then 1
                                                       when tot.product_code = '24TA' then 1
                                                       when tot.product_code = '24PB' then 1
                                                       when tot.product_code = '24TP' then 1
                                              --when tot.product_code in (select product_code from w_product_si) then 1 --###########inlocuit
                                                       when tot.w_product_code is not null and tot.w_product_module = 'SI'
                                                           then 1
                                                       else 0
                                              end)
                                          then case --case 3
                                                   when nvl(tot.utility_account_flag, 'N') = 'Y' and
                                                        nvl(w_trn_det.utility_account_flag, 'N') = 'N'
                                                       then tot.util_details1
                                                   when nvl(tot.utility_account_flag, 'N') = 'N' and
                                                        nvl(w_trn_det.utility_account_flag, 'N') = 'Y' then w_trn_det.det1
                                                   else '' end --end case 3
                                      when nvl(tot.utility_account_flag, 'N') = 'Y' then case /*case 4*/
                                                                                             when tot.product_code = 'LOCH' and tot.drcr_ind = 'C'
                                                                                                 then tot.util_details3
                                                                                             when tot.product_code = 'CHDP'
                                                                                                 then tot.util_details3
                                                                                             when tot.product_code = 'CHWL'
                                                                                                 then tot.util_details3
                                                                                             when tot.product_code = 'MSCD'
                                                                                                 then tot.util_details3
                                                                                             when tot.product_code = 'MSCC'
                                                                                                 then tot.util_details3
                                                                                             when tot.product_code = 'FTRQ' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = 'AAT'
                                                                                                 then tot.util_details2
                                                                                             when tot.product_code = '24TA' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = '24T'
                                                                                                 then tot.util_details2
                                                                                             when tot.product_code = '24PB' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = '24B'
                                                                                                 then tot.util_details2
                                                                                             when tot.product_code = '24TP' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = '24A'
                                                                                                 then tot.util_details2
                                          --when tot.product_code in (select product_code from w_product_cg) then tot.util_details3 --##########inlocuit
                                                                                             when
                                                                                                     tot.w_product_code is not null and
                                                                                                     tot.w_product_module = 'CG' AND
                                                                                                     tot.w_product_type = 'OC'
                                                                                                 then tot.util_details3
                                          --when tot.product_code in (select product_code from w_product_si) and tot.drcr_ind = 'C' and tot.trn_code = 'N01' then tot.util_details2 --#######inlocuit
                                                                                             when tot.w_product_code is not null and
                                                                                                  tot.w_product_module = 'SI' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = 'N01'
                                                                                                 then tot.util_details2
                                                                                             else '' end --end case 4
                                      else '' end --end case 2
                         else ''
                         end /*end case 1*/ , --final_det3                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      --final_det3
          ----------
          ----------
                     case
                         when tot.details4 is not null then tot.details4--case 1
                         when wutilexcept_ac_no is null/*not exists(select ue.account_number
                                 from w_utility_except ue
                                 where ue.account_number = tot.ac_no)*/ --daca trb sa pun detalii pe trn --@@@ RESCRIS CU JOIN
                             then case
                                      when tot.drcr_ind = 'D'--case 2
                                          and --tot.trn_code in ('AAT','N01','24A','24B','24T')
                                           (1 = case tot.trn_code
                                                    when 'AAT' then 1
                                                    when 'N01' then 1
                                                    when '24A' then 1
                                                    when '24B' then 1
                                                    when '24T' then 1
                                                    else 0 end)
                                          and 1 = case
                                                      when tot.product_code = 'FTRQ' then 1
                                                      when tot.product_code = '24TA' then 1
                                                      when tot.product_code = '24PB' then 1
                                                      when tot.product_code = '24TP' then 1
                                              --when tot.product_code in (select product_code from w_product_si) then 1 --##############inlocuit
                                                      when tot.w_product_code is not null and tot.w_product_module = 'SI'
                                                          then 1
                                                      else 0
                                              end
                                          then case
                                                   when nvl(tot.utility_account_flag, 'N') = 'Y' and
                                                        nvl(w_trn_det.utility_account_flag, 'N') = 'N'
                                                       then tot.util_details2 --case3
                                                   when nvl(tot.utility_account_flag, 'N') = 'N' and
                                                        nvl(w_trn_det.utility_account_flag, 'N') = 'Y' then w_trn_det.det2
                                                   else '' end --end case 3
                                      when nvl(tot.utility_account_flag, 'N') = 'Y' then case
                                                                                             when tot.product_code = 'LOCH' and tot.drcr_ind = 'C'
                                                                                                 then tot.util_details4--case 4
                                                                                             when tot.product_code = 'CHDP'
                                                                                                 then tot.util_details4
                                                                                             when tot.product_code = 'CHWL'
                                                                                                 then tot.util_details4
                                                                                             when tot.product_code = 'MSCD'
                                                                                                 then tot.util_details4
                                                                                             when tot.product_code = 'MSCC'
                                                                                                 then tot.util_details4
                                                                                             when tot.product_code = 'FTRQ' and tot.drcr_ind = 'C' and tot.trn_code = 'AAT'
                                                                                                 then tot.util_details3
                                                                                             when tot.product_code = '24TA' and tot.drcr_ind = 'C' and tot.trn_code = '24T'
                                                                                                 then tot.util_details3
                                                                                             when tot.product_code = '24PB' and tot.drcr_ind = 'C' and tot.trn_code = '24B'
                                                                                                 then tot.util_details3
                                                                                             when tot.product_code = '24TP' and tot.drcr_ind = 'C' and tot.trn_code = '24A'
                                                                                                 then tot.util_details3
                                          --when tot.product_code in (select product_code from w_product_cg) then tot.util_details4 --############inlocuit
                                                                                             when
                                                                                                     tot.w_product_code is not null and
                                                                                                     tot.w_product_module = 'CG' AND
                                                                                                     tot.w_product_type = 'OC'
                                                                                                 then tot.util_details4
                                          --when tot.product_code in (select product_code from w_product_si) and tot.drcr_ind='C' and tot.trn_code='N01' then tot.util_details3 --###########inlocuit
                                                                                             when tot.w_product_code is not null and
                                                                                                  tot.w_product_module = 'SI' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = 'N01'
                                                                                                 then tot.util_details3
                                                                                             else ''
                                          end--end case 4
                                      else '' end --end case 2
                         else '' end/*end case 1*/ , --det4
          ------------
                     case --case 1
                         when tot.details5 is not null then tot.details5
                         when wutilexcept_ac_no is null/*not exists(select ue.account_number
                                 from w_utility_except ue
                                 where ue.account_number = tot.ac_no)*/ --daca trb sa pun detalii pe trn --@@@ DE FACUT JOIN
                             then case
                                      when tot.drcr_ind = 'D'--case 2
                                          and --tot.trn_code in ('AAT', 'N01', '24A', '24B', '24T')
                                           (1 = case tot.trn_code
                                                    when 'AAT' then 1
                                                    when 'N01' then 1
                                                    when '24A' then 1
                                                    when '24B' then 1
                                                    when '24T' then 1
                                                    else 0 end)
                                          and 1 = case
                                                      when tot.product_code = 'FTRQ' then 1
                                                      when tot.product_code = '24TA' then 1
                                                      when tot.product_code = '24PB' then 1
                                                      when tot.product_code = '24TP' then 1
                                              --when tot.product_code in (select product_code from w_product_si) then 1 ---###############inlocuit
                                                      when tot.w_product_code is not null and tot.w_product_module = 'SI'
                                                          then 1
                                                      else 0
                                              end
                                          then case --case 3
                                                   when nvl(tot.utility_account_flag, 'N') = 'Y' and
                                                        nvl(w_trn_det.utility_account_flag, 'N') = 'N'
                                                       then tot.util_details3
                                                   when nvl(tot.utility_account_flag, 'N') = 'N' and
                                                        nvl(w_trn_det.utility_account_flag, 'N') = 'Y' then w_trn_det.det3
                                                   else '' end --end case 3
                                      when nvl(tot.utility_account_flag, 'N') = 'Y' then case --case 4
                                                                                             when tot.product_code = 'LOCH' and tot.drcr_ind = 'C'
                                                                                                 then tot.util_details5
                                                                                             when tot.product_code = 'CHDP'
                                                                                                 then tot.util_details5
                                                                                             when tot.product_code = 'CHWL'
                                                                                                 then tot.util_details5
                                                                                             when tot.product_code = 'MSCD'
                                                                                                 then tot.util_details5
                                                                                             when tot.product_code = 'MSCC'
                                                                                                 then tot.util_details5
                                                                                             when tot.product_code = 'FTRQ' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = 'AAT'
                                                                                                 then tot.util_details4
                                                                                             when tot.product_code = '24TA' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = '24T'
                                                                                                 then tot.util_details4
                                                                                             when tot.product_code = '24PB' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = '24B'
                                                                                                 then tot.util_details4
                                                                                             when tot.product_code = '24TP' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = '24A'
                                                                                                 then tot.util_details4
                                          --when tot.product_code in (select product_code from w_product_cg) then tot.util_details5 --############inlocuit
                                                                                             when
                                                                                                     tot.w_product_code is not null and
                                                                                                     tot.w_product_module = 'CG' AND
                                                                                                     tot.w_product_type = 'OC'
                                                                                                 then tot.util_details5
                                          ---when tot.product_code in (select product_code from w_product_si) and tot.drcr_ind = 'C' and tot.trn_code = 'N01' then tot.util_details4 --############# inlocuit
                                                                                             when tot.w_product_code is not null and
                                                                                                  tot.w_product_module = 'SI' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = 'N01'
                                                                                                 then tot.util_details4
                                                                                             else '' end--end case 4
                                      else '' end --end case 2
                         else '' end/*end case 1*/ , --det5
          ------------------
                     case --case 1
                         when tot.details6 is not null then tot.details6
                         when wutilexcept_ac_no is null/*not exists(select ue.account_number
                                 from w_utility_except ue
                                 where ue.account_number = tot.ac_no)*/ --daca trb sa pun detalii pe trn --@@@ CU JOIN
                             then case --case 2
                                      when tot.drcr_ind = 'D'
                                          and --tot.trn_code in ('AAT', 'N01', '24A', '24B', '24T')
                                           (1 = case tot.trn_code
                                                    when 'AAT' then 1
                                                    when 'N01' then 1
                                                    when '24A' then 1
                                                    when '24B' then 1
                                                    when '24T' then 1
                                                    else 0 end)
                                          and 1 = case
                                                      when tot.product_code = 'FTRQ' then 1
                                                      when tot.product_code = '24TA' then 1
                                                      when tot.product_code = '24PB' then 1
                                                      when tot.product_code = '24TP' then 1
                                              --when tot.product_code in (select product_code from w_product_si) then 1 --############## inlocuit
                                                      when tot.w_product_code is not null and tot.w_product_module = 'SI'
                                                          then 1
                                                      else 0
                                              end
                                          then case --case 3
                                                   when nvl(tot.utility_account_flag, 'N') = 'Y' and
                                                        nvl(w_trn_det.utility_account_flag, 'N') = 'N'
                                                       then tot.util_details4
                                                   when nvl(tot.utility_account_flag, 'N') = 'N' and
                                                        nvl(w_trn_det.utility_account_flag, 'N') = 'Y' then w_trn_det.det4
                                                   else '' end --end case 3
                                      when nvl(tot.utility_account_flag, 'N') = 'Y' then case --case 4
                                                                                             when tot.product_code = 'FTRQ' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = 'AAT'
                                                                                                 then tot.util_details5
                                                                                             when tot.product_code = '24TA' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = '24T'
                                                                                                 then tot.util_details5
                                                                                             when tot.product_code = '24PB' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = '24B'
                                                                                                 then tot.util_details5
                                                                                             when tot.product_code = '24TP' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = '24A'
                                                                                                 then tot.util_details5
                                          --when tot.product_code in (select product_code from w_product_si) and tot.drcr_ind = 'C' and tot.trn_code = 'N01' then tot.util_details5 --########### inlocuit
                                                                                             when tot.w_product_code is not null and
                                                                                                  tot.w_product_module = 'SI' and
                                                                                                  tot.drcr_ind = 'C' and
                                                                                                  tot.trn_code = 'N01'
                                                                                                 then tot.util_details5
                                                                                             else '' end--end case 4
                                      else '' end --end case 2
                         else '' end, /*end case 1*/ --as final_details6,
          --------------------
                     case --case 1
                         when tot.details7 is not null then tot.details7
                         when wutilexcept_ac_no is null/*not exists(select ue.account_number
                                 from w_utility_except ue
                                 where ue.account_number = tot.ac_no)*/ --daca trb sa pun detalii pe trn --@@@ CU JOIN
                             then case --case 2
                                      when tot.drcr_ind = 'D'
                                          and tot.trn_code in ('AAT', 'N01', '24A', '24B', '24T')
                                          --(1= case tot.trn_code when 'AAT' then 1 when 'N01' then 1 when '24A' then 1 when '24B' then 1 when '24T' then 1 else 0 end)
                                          and 1 = case
                                                      when tot.product_code = 'FTRQ' then 1
                                                      when tot.product_code = '24TA' then 1
                                                      when tot.product_code = '24PB' then 1
                                                      when tot.product_code = '24TP' then 1
                                              --when tot.product_code in (select product_code from w_product_si) then 1 -----------###############inlocuita
                                                      when tot.w_product_code is not null and tot.w_product_module = 'SI'
                                                          then 1
                                                      else 0
                                              end
                                          then case --case 3
                                                   when nvl(tot.utility_account_flag, 'N') = 'Y' and
                                                        nvl(w_trn_det.utility_account_flag, 'N') = 'N'
                                                       then tot.util_details5
                                                   when nvl(tot.utility_account_flag, 'N') = 'N' and
                                                        nvl(w_trn_det.utility_account_flag, 'N') = 'Y' then w_trn_det.det5
                                                   else '' end --end case 3
                                      else '' end --end case 2
                         else '' end, /*end case 1*/ --as final_details7,--final_det7                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 -------------------------
                     tot.details8, --as final_details8,
                     tot.product_code,
                     tot.utility_account_flag,
                     tot.amount_tag,
                     tot.ft_payment_details1,
                     '',
                     'D', --as source
                     '0', -- as OBPM_FLAG
                     tot.save_timestamp,
                     tot.auth_timestamp,
                     null,
                     null
                 ) bulk collect
      into tabel
          --,
          --tot.ac_branch
      from (select 3                                                                     as process_number,       ---am modificat eu nr aici
                   dl.ac_no                                                              as ac_no,
                   dl.ac_branch                                                          as branch_code,
                   dl.module                                                             as module,
                   dl.trn_ref_no                                                         as trn_ref_no,
                   dl.ac_entry_sr_no                                                     as ac_entry_sr_no,
                   dl.ac_ccy                                                             as ac_ccy,
                   dl.trn_code                                                           as trn_code,
                   dl.trn_dt                                                             as trn_dt,
                   dl.value_dt                                                           as value_dt,
                   case when dl.AC_CCY = 'EUR' then dl.LCY_AMOUNT else dl.FCY_AMOUNT end as fcy_amount,
                   dl.lcy_amount                                                         as lcy_amount,
                   dl.drcr_ind                                                           as drcr_ind,             --drcr_ind
                   case
                       when dl.trn_code in (tmpl_det.tmpldet_trn_code, 'TLQ', 'ITS')/* (select tmpldet_trn_code
                                     from w_tmpl_det
                                     where 1 = case
                                                 when tmpldet_template_id = 8 then 1
                                                 when tmpldet_template_id = 9 then 1
                                                 else 0 end--- tmpldet_template_id in (8, 9)
                                     UNION all
                                     select 'TLQ' from dual
                                     UNION all
                                     select 'ITS' from dual)*/
                           and dl.dont_showin_stmt = 'N' then 'Y' ---nvl(w_holderi.drcust_ac_no, cust_acc.ac_desc)
                           -- FCRC 1547 OBPM
                        when dl.module='PM' and dl.dont_showin_stmt = 'N' then 'Y'
                       else 'N' end                                                      as account_designation,--account_designation
                   dl.external_ref_no,
                   case
                       when dl.TRN_CODE = 'F01' then FTTBS_CONTRACT_MASTER.dr_account
                       when dl.TRN_CODE = 'N01' then sitb_cm.dr_account
                       else rtl.TXN_ACC end                                              as txn_acc,              --txn_acc
                   case
                       when dl.TRN_CODE = 'F01' then FTTBS_CONTRACT_MASTER.dr_ccy
                       when dl.TRN_CODE = 'N01' then sitb_cm.dr_acc_ccy
                       else rtl.TXN_CCY end                                              as txn_ccy,              --txn_ccy
                   case
                       when dl.TRN_CODE = 'F01' then FTTBS_CONTRACT_MASTER.dr_amount
                       else rtl.TXN_AMOUNT end                                           as txn_amount,           --txn_amount
                   case
                       when dl.TRN_CODE = 'F01' then FTTBS_CONTRACT_MASTER.cr_account
                       when dl.TRN_CODE = 'N01' then sitb_cm.cr_account
                       else rtl.OFS_ACC end                                              as ofs_acc,              --ofs_acc
                   case
                       when dl.TRN_CODE = 'F01' then FTTBS_CONTRACT_MASTER.cr_ccy
                       when dl.TRN_CODE = 'N01' then sitb_cm.cr_acc_ccy
                       else rtl.OFS_CCY end                                              as ofs_ccy,              --ofs_ccy
                   case
                       when dl.TRN_CODE = 'F01' then FTTBS_CONTRACT_MASTER.cr_amount
                       when dl.TRN_CODE = 'N01' then sitb_cm.si_amt
                       else rtl.OFS_AMOUNT end                                           as ofs_amount,           --ofs_amount
                   case
                       when dl.TRN_CODE = 'F01' then FTTBS_CONTRACT_MASTER.exchange_rate
                       --when dl.product in (select product_code from w_product_si) and dl.trn_code = 'N01' then nvl(ISTBS_CONTRACTIS_ex.ex_rate, rtl.EXCH_RATE)--####inlocuit
                       when w_product.product_code is not null and w_product.module = 'SI' and dl.trn_code = 'N01'
                           then nvl(ISTBS_CONTRACTIS_ex.ex_rate, rtl.EXCH_RATE)
                       --when dl.product in (select product_code from w_product_si) then nvl(ISTBS_CONTRACTIS.ex_rate, rtl.EXCH_RATE) --costu da la fel daca folosesc exists --####inlocuit
                       when w_product.product_code is not null and w_product.module = 'SI'
                           then nvl(ISTBS_CONTRACTIS.ex_rate, rtl.EXCH_RATE)
                       else nvl(rtl.EXCH_RATE, dl.exch_rate) end                         as exch_rate,            --exch_rate
                   case
                       when dl.TRN_CODE = 'TDO' then ''
                       when dl.TRN_CODE = 'DDF' then ''
                       when dl.TRN_CODE = 'CHC' then ''
                       when dl.TRN_CODE = 'CHP' then ''
                       when dl.TRN_CODE = 'F50' then ''
                       when dl.TRN_CODE = 'S01' then ''
                       when dl.TRN_CODE = 'CQW' and dl.DRCR_IND = 'D' then ''
                       when dl.TRN_CODE = 'EAC' then ''
                       when dl.TRN_CODE = 'BCC' then ''
                       when rtl.product_code = 'DDSA' then ''
                       when dl.TRN_CODE = 'N01' then sitb_cm.internal_remarks
                       --when dl.product in (select product_code from w_product_cg) and dl.drcr_ind = 'C' then cstb_cm.remarks
                       when
                               w_product.product_code is not null and w_product.module = 'CG' AND
                               w_product.product_type = 'OC' and
                               dl.drcr_ind = 'C' then cstb_cm.remarks
                       when dl.product = 'LOCM' and dl.drcr_ind = 'C' then rt_m.remarks
                       when dl.product = 'FTRQ' and dl.drcr_ind = 'C' then cstm_c_userdef.field_val_6
                       when dl.module = 'DE' then nvl(rtl.NARRATIVE, cstb_additional_text.addl_text)
                       when dl.product = 'PTSO' then nvl(rtl.NARRATIVE, cstb_additional_text.addl_text)
                       when dl.trn_code = 'TAF' then nvl(rtl.NARRATIVE, cstb_additional_text.addl_text)
                       when tmpl_det.tmpldet_template_id = 11 and dl.TRN_CODE = tmpl_det.tmpldet_trn_code and
                            dl.event = 'DSBR'
                           then dl.field_char_7 --Populate Narrative with REMARKS_CREDIT for DSBR --adaugat 06.10.2021 pentru CREQ-423
                       when tmpl_det.tmpldet_template_id = 12 and dl.TRN_CODE = tmpl_det.tmpldet_trn_code and
                            dl.event = 'MLIQ'
                           then dl.field_char_7 --Populate Narrative with REMARKS_DEBIT for MLIQ --adaugat 06.10.2021 pentru CREQ-423
                       else rtl.NARRATIVE
                       end                                                               as narrative,            --narrative
                   dl.TRN_DESC                                                           as trn_desc,
                   case
                       when dl.TRN_CODE = 'CQW' and rtl.product_code = 'LOCH' then rtl.dr_instrument_code
                       when dl.TRN_CODE = 'CQW' and rtl.product_code = 'LOCM' then rtl.dr_instrument_code
                       when dl.TRN_CODE = 'BCI' and rtl.product_code = 'BCSA' then ISTM_INSTR_TXN.instr_no
                       when dl.TRN_CODE = 'BCQ' and rtl.product_code = 'BCSA' then ISTM_INSTR_TXN.instr_no
                       when dl.TRN_CODE = 'DDI' and rtl.product_code = 'DDSA' then ISTM_INSTR_TXN.instr_no
                       when dl.TRN_CODE = 'DDF' and rtl.product_code = 'DDSA' then ISTM_INSTR_TXN.instr_no
                       when dl.TRN_CODE = 'BCI' and rtl.product_code = 'BCMI' then ''
                       when dl.TRN_CODE = 'BCQ' and rtl.product_code = 'BCMI' then ''
                       when dl.TRN_CODE = 'BCC' and rtl.product_code = 'BCMI' then ''
                       when dl.TRN_CODE = 'CQW' and rtl.product_code = 'CQWL' then rtl.dr_instrument_code
                       when dl.TRN_CODE = 'CQF' then rtl.dr_instrument_code
                       when dl.TRN_CODE = 'BCC' then ISTM_INSTR_TXN.instr_no
                       when dl.TRN_CODE = 'CQW' and rtl.product_code = 'CRCM' then rtl.dr_instrument_code
                       else ISTM_INSTR_TXN.instr_no
                       end                                                               as cheque_number,        --cheque_number
                   case
                       when dl.module='PM' then dl.related_account  --FCRC 1547 Victor 16.11.2022
                       when dl.TRN_CODE = 'TLQ' then dl.related_account
                       when dl.TRN_CODE = 'F01' and dl.drcr_ind = 'D' then FTTBS_CONTRACT_MASTER.cr_account
                       when dl.TRN_CODE = 'F01' and dl.drcr_ind = 'C' then FTTBS_CONTRACT_MASTER.dr_account
                       --when dl.product in (select product_code from w_product_ft) and dl.drcr_ind = 'D' then FTTBS_CONTRACT_MASTER.cr_account --#####inlocuit
                       when w_product.product_code is not null and w_product.module = 'FT' and dl.drcr_ind = 'D'
                           then FTTBS_CONTRACT_MASTER.cr_account
                       --when dl.product in (select product_code from w_product_ft) and dl.drcr_ind = 'C' then FTTBS_CONTRACT_MASTER.dr_account --#############inlocuit
                       when w_product.product_code is not null and w_product.module = 'FT' and dl.drcr_ind = 'C'
                           then FTTBS_CONTRACT_MASTER.dr_account
                       when dl.TRN_CODE = 'N01' and dl.drcr_ind = 'D' then sitb_cm.cr_account
                       when dl.TRN_CODE = 'N01' and dl.drcr_ind = 'C' then sitb_cm.dr_account
                       when dl.TRN_CODE = 'N02' and dl.drcr_ind = 'D' then sitb_cm.cr_account
                       when dl.TRN_CODE = 'N02' and dl.drcr_ind = 'C' then sitb_cm.dr_account
                       when dl.drcr_ind = 'D' then nvl(rtl.ofs_acc, dl.related_account)
                       when dl.drcr_ind = 'C' then nvl(rtl.txn_acc, dl.related_account)
                       else null end                                                     as other_account,        --other_account
                   dl.related_account                                                    as related_account,      --related_account
                   dl.related_customer                                                   as related_customer,     --related_customer
                   dl.event                                                              as event_code,           --event_code
                   case /*case 1 det1*/
                       when dl.TRN_CODE = tmpl_det.tmpldet_trn_code then case /*case 2*/
                                                                             when tmpl_det.tmpldet_template_id = 1 and dl.DRCR_IND = 'D'
                                                                                 then cm.txn_ccy || ' ' ||
                                                                                      trim(to_char(cm.actual_amount, '99,999,999,999,999,990.99')) ||
                                                                                      case
                                                                                          when cm.exch_rate <> '1'
                                                                                              then 'Exchange Rate ' || cm.exch_rate
                                                                                          else ''
                                                                                          end
                                                                             when tmpl_det.tmpldet_template_id = 2 and dl.DRCR_IND = 'C'
                                                                                 then ISTBS_CONTRACTIS.ORDERING_CUSTOMER2
                                                                             when tmpl_det.tmpldet_template_id = 3
                                                                                 then case
                                                                                          when dl.trn_code = 'N03' and dl.module = 'SI'
                                                                                              then ISTBS_CONTRACTIS.ext_party_name
                                                                                          else cm.cpty_name end
                                                                             when tmpl_det.tmpldet_template_id = 4 then
                                                                                     substr(to_char(t.cr_card_no), 1, 4)
                                                                                     || case
                                                                                            when length(substr(to_char(t.cr_card_no), 5, 8)) > 0
                                                                                                then ' **** **** '
                                                                                            else '' end
                                                                                     || substr(to_char(t.cr_card_no), 13)
                                                                             when tmpl_det.tmpldet_template_id = 5 and
                                                                                  c.start_check_no is not null then
                                                                                     'CHEQUE(S) ' || c.start_check_no ||
                                                                                     case
                                                                                         when c.start_check_no <> c.end_check_no
                                                                                             then ' - ' || c.end_check_no
                                                                                         else '' end
                                                                             when tmpl_det.tmpldet_template_id = 6 and dl.DRCR_IND = 'D'
                                                                                 then FTTBS_CONTRACT_MASTER.ULT_BENEFICIARY2
                                                                             when tmpl_det.tmpldet_template_id = 7 then
                                                                                     'Exchange Rate ' ||
                                                                                     (case
                                                                                          when substr(to_char(rtl.EXCH_RATE), 1, 1) = '.'
                                                                                              then '0' || to_char(rtl.EXCH_RATE)
                                                                                          else to_char(rtl.EXCH_RATE) end)
                                                                             when tmpl_det.tmpldet_template_id = 10
                                                                                 then dl.related_account
                                                                             else ''
                           end/*end case 2*/
                       when dl.trn_code = 'CQR' and dl.event = 'ILIQ'
                           then substr('CHQ NUMBER/S: ' || w_chq_numbers.cheque_no, 1, 255)--merge-ul de la 4322
                       else '' end /*end case 1 det1*/                                   as details1,
                   -------------------------------------------------
                   case /*case 1 det2*/
                       when dl.trn_code = 'CQR' then 'Value date - ' || to_char(dl.value_dt, 'dd.mm.yyyy')
                       when dl.TRN_CODE = tmpl_det.tmpldet_trn_code then case /*case 2*/
                                                                             when tmpl_det.tmpldet_template_id = 1 and dl.DRCR_IND = 'D'
                                                                                 then cm.PAYMENT_DETAILS_1
                                                                             when tmpl_det.tmpldet_template_id = 2 and dl.DRCR_IND = 'C'
                                                                                 then 'Original Amt: ' ||
                                                                                      FTTBS_CONTRACT_MASTER.dr_ccy ||
                                                                                      ' ' ||
                                                                                      trim(
                                                                                              to_char(FTTBS_CONTRACT_MASTER.dr_amount, '99,999,999,999,999,990.99'))
                                                                             when tmpl_det.tmpldet_template_id = 3
                                                                                 then case /*case 3*/
                                                                                          when dl.trn_code = 'N03' and dl.module = 'SI'
                                                                                              then
                                                                                                  ISTBS_CONTRACTIS.acc_ccy ||
                                                                                                  ' ' || trim(
                                                                                                          to_char(ISTBS_CONTRACTIS.settlement_amt, '99,999,999,999,999,990.99')) ||
                                                                                                  case /*case4*/
                                                                                                      when ISTBS_CONTRACTIS.ex_rate <> 1 and ISTBS_CONTRACTIS.ex_rate is not null
                                                                                                          then
                                                                                                              ' Exchange Rate ' ||
                                                                                                              (case
                                                                                                                   when substr(to_char(ISTBS_CONTRACTIS.ex_rate), 1, 1) = '.'
                                                                                                                       then '0' || to_char(ISTBS_CONTRACTIS.ex_rate)
                                                                                                                   else to_char(ISTBS_CONTRACTIS.ex_rate) end)
                                                                                                      else '' end/*end case4*/
                                                                                          else cm.txn_ccy || ' ' ||
                                                                                               trim(to_char(cm.actual_amount, '99,999,999,999,999,990.99')) ||
                                                                                               case
                                                                                                   when cm.exch_rate <> '1'
                                                                                                       then ' Exchange Rate ' || cm.exch_rate
                                                                                                   else '' end
                                                                                 end/*end case 3*/
                                                                             when tmpl_det.tmpldet_template_id = 6 and dl.DRCR_IND = 'D'
                                                                                 then FTTBS_CONTRACT_MASTER.cr_ccy ||
                                                                                      ' ' ||
                                                                                      trim(
                                                                                              to_char(FTTBS_CONTRACT_MASTER.cr_amount, '99,999,999,999,999,990.99')) ||
                                                                                      case
                                                                                          when
                                                                                                  FTTBS_CONTRACT_MASTER.exchange_rate <> 1 and
                                                                                                  FTTBS_CONTRACT_MASTER.exchange_rate is not null
                                                                                              then ' Exchange Rate ' ||
                                                                                                   (case
                                                                                                        when substr(to_char(FTTBS_CONTRACT_MASTER.exchange_rate), 1, 1) = '.'
                                                                                                            then '0' || to_char(FTTBS_CONTRACT_MASTER.exchange_rate)
                                                                                                        else to_char(FTTBS_CONTRACT_MASTER.exchange_rate) end)
                                                                                          else '' end
                                                                             when tmpl_det.tmpldet_template_id = 9 and dl.DRCR_IND = 'C'
                                                                                 then FTTBS_CONTRACT_MASTER.payment_details1
                                                                             else '' end /*end case 2*/
                       else '' end /*end case 1 det2*/                                   as details2,             --details2
                   --------------------------------
                   case /*case 1 det3*/
                       when dl.TRN_CODE = tmpl_det.tmpldet_trn_code then case /*case 2*/
                                                                             when tmpl_det.tmpldet_template_id = 1 and dl.DRCR_IND = 'D'
                                                                                 then cm.PAYMENT_DETAILS_2
                                                                             when tmpl_det.tmpldet_template_id = 2 and dl.DRCR_IND = 'C'
                                                                                 then 'Received Amt: ' ||
                                                                                      FTTBS_CONTRACT_MASTER.cr_ccy ||
                                                                                      ' ' ||
                                                                                      trim(
                                                                                              to_char(FTTBS_CONTRACT_MASTER.cr_amount, '99,999,999,999,999,990.99'))
                                                                             when tmpl_det.tmpldet_template_id = 3
                                                                                 then case
                                                                                          when dl.trn_code = 'N03' and dl.module = 'SI'
                                                                                              then ISTBS_CONTRACTIS.PAYMENT_DETAILS1
                                                                                          else cm.PAYMENT_DETAILS_1 end
                                                                             when tmpl_det.tmpldet_template_id = 6 and dl.DRCR_IND = 'D'
                                                                                 then FTTBS_CONTRACT_MASTER.payment_details1
                                                                             when tmpl_det.tmpldet_template_id = 9 and dl.DRCR_IND = 'C'
                                                                                 then FTTBS_CONTRACT_MASTER.payment_details2
                                                                             when tmpl_det.tmpldet_template_id = 9 and dl.DRCR_IND = 'D'
                                                                                 then FTTBS_CONTRACT_MASTER.payment_details1
                                                                             else ''
                           end/*end case 2*/
                       else '' end /*end case 1 det3*/                                   as details3,             --details3
                   --------------------------------------------------
                   case /*case 1 det4*/
                       when dl.TRN_CODE = tmpl_det.tmpldet_trn_code then case /*case 2*/
                                                                             when tmpl_det.tmpldet_template_id = 1 and dl.DRCR_IND = 'D'
                                                                                 then cm.PAYMENT_DETAILS_3
                                                                             when tmpl_det.tmpldet_template_id = 2 and dl.DRCR_IND = 'C'
                                                                                 then case
                                                                                          when
                                                                                                  FTTBS_CONTRACT_MASTER.exchange_rate <> 1 and
                                                                                                  FTTBS_CONTRACT_MASTER.exchange_rate is not null
                                                                                              then
                                                                                                  'Rate: ' || (case
                                                                                                                   when substr(to_char(FTTBS_CONTRACT_MASTER.exchange_rate), 1, 1) = '.'
                                                                                                                       then '0' || to_char(FTTBS_CONTRACT_MASTER.exchange_rate)
                                                                                                                   else to_char(FTTBS_CONTRACT_MASTER.exchange_rate) end)
                                                                                          else '' end
                                                                             when tmpl_det.tmpldet_template_id = 3
                                                                                 then case
                                                                                          when dl.trn_code = 'N03' and dl.module = 'SI'
                                                                                              then ISTBS_CONTRACTIS.PAYMENT_DETAILS2
                                                                                          else cm.PAYMENT_DETAILS_2 end
                                                                             when tmpl_det.tmpldet_template_id = 6 and dl.DRCR_IND = 'D'
                                                                                 then FTTBS_CONTRACT_MASTER.payment_details2
                                                                             when tmpl_det.tmpldet_template_id = 9 and dl.DRCR_IND = 'C'
                                                                                 then FTTBS_CONTRACT_MASTER.payment_details3
                                                                             when tmpl_det.tmpldet_template_id = 9 and dl.DRCR_IND = 'D'
                                                                                 then FTTBS_CONTRACT_MASTER.payment_details2
                                                                             else ''
                           end/*end case 2*/
                       else '' end /*end case 1 det4*/                                   as details4,             --details4
                   ------------------------------------------------
                   case /*case 1 det5*/
                       when dl.TRN_CODE = tmpl_det.tmpldet_trn_code then case /*case 2*/
                                                                             when tmpl_det.tmpldet_template_id = 1 and dl.DRCR_IND = 'D'
                                                                                 then cm.PAYMENT_DETAILS_4
                                                                             when tmpl_det.tmpldet_template_id = 2 and dl.DRCR_IND = 'C'
                                                                                 then FTTBS_CONTRACT_MASTER.payment_details1
                                                                             when tmpl_det.tmpldet_template_id = 3
                                                                                 then case
                                                                                          when dl.trn_code = 'N03' and dl.module = 'SI'
                                                                                              then ISTBS_CONTRACTIS.PAYMENT_DETAILS3
                                                                                          else cm.PAYMENT_DETAILS_3 end
                                                                             when tmpl_det.tmpldet_template_id = 6 and dl.DRCR_IND = 'D'
                                                                                 then FTTBS_CONTRACT_MASTER.payment_details3
                                                                             when tmpl_det.tmpldet_template_id = 9 and dl.DRCR_IND = 'C'
                                                                                 then FTTBS_CONTRACT_MASTER.payment_details4
                                                                             when tmpl_det.tmpldet_template_id = 9 and dl.DRCR_IND = 'D'
                                                                                 then FTTBS_CONTRACT_MASTER.payment_details3
                                                                             else ''
                           end /*end case 2*/
                       else '' end /*end case 1 det5*/                                   as details5,             --details5
                   --------------------------------------------
                   case /*case 1 det6*/
                       when dl.TRN_CODE = tmpl_det.tmpldet_trn_code then case /*case 2*/
                                                                             when tmpl_det.tmpldet_template_id = 2 and dl.DRCR_IND = 'C'
                                                                                 then FTTBS_CONTRACT_MASTER.payment_details2
                                                                             when tmpl_det.tmpldet_template_id = 3
                                                                                 then case
                                                                                          when dl.trn_code = 'N03' and dl.module = 'SI'
                                                                                              then ISTBS_CONTRACTIS.PAYMENT_DETAILS4
                                                                                          else cm.PAYMENT_DETAILS_4 end
                                                                             when tmpl_det.tmpldet_template_id = 6 and dl.DRCR_IND = 'D'
                                                                                 then FTTBS_CONTRACT_MASTER.payment_details4
                                                                             when tmpl_det.tmpldet_template_id = 9 and dl.DRCR_IND = 'D'
                                                                                 then FTTBS_CONTRACT_MASTER.payment_details4
                                                                             else ''
                           end/*end case 2*/
                       else '' end /*end case 1 det6*/                                   as details6,             --details6
                   -----------------------------------------
                   case /*case 1 det7*/
                       when dl.TRN_CODE = tmpl_det.tmpldet_trn_code and tmpl_det.tmpldet_template_id = 2 and
                            dl.DRCR_IND = 'C'
                           then FTTBS_CONTRACT_MASTER.payment_details3
                       else ''
                       end /*end case 1 det7*/                                           as details7,             --details7
                   -----------------------------------
                   case /*case 1 det8*/
                       when dl.TRN_CODE = tmpl_det.tmpldet_trn_code and tmpl_det.tmpldet_template_id = 2 and
                            dl.DRCR_IND = 'C'
                           then FTTBS_CONTRACT_MASTER.payment_details4
                       else ''
                       end/*end case 1 det8*/                                            as details8,             --details8
                   dl.dont_showin_stmt                                                   as dont_showin_stmt,     --dont_showin_stmt
                   dl.ic_bal_inclusion                                                   as ic_bal_inclusion,     --ic_bal_inclusion
                   dl.delete_stat                                                        as delete_stat,          --delete_stat ----> trbeuie sa pun conditia asta sa fac selectul cu delete_stat=U sau cv de genu
                   dl.balance_upd                                                        as balance_upd,          --balance_upd --->la fel si aici
                   w_utility_det.det1                                                    as util_details1,        --util_det1
                   w_utility_det.det2                                                    as util_details2,        --util_det2
                   w_utility_det.det3                                                    as util_details3,        --util_det3
                   w_utility_det.det4                                                    as util_details4,        --util_det4
                   w_utility_det.det5                                                    as util_details5,        --util_det5
                   dl.user_id                                                            as user_id,              --user_id
                   dl.product                                                            as product_code,         --product_code
                   case when w_utility_det.cust_ac_no is not null then 'Y' else 'N' end  as utility_account_flag, --utility_flag
                   dl.amount_tag                                                         as amount_tag,           --amount_tag
                   FTTBS_CONTRACT_MASTER.payment_details1                                as ft_payment_details1,  --ft_payment_det1
                   dl.event_sr_no                                                        as event_sr_no,
                   w_product.module                                                      as w_product_module,
                   w_product.product_type                                                as w_product_type,
                   w_product.product_code                                                as w_product_code,
                   tmpl_det.tmpldet_template_id                                          as tmpldet_template_id,
                   wutilexcept.account_number                                            as wutilexcept_ac_no,
                   dl.save_timestamp                                                     as save_timestamp,
                   dl.auth_timestamp                                                     as auth_timestamp,
                   null                                                                  as running_balance,
                   null                                                                  as nr_trn
            FROM w_tranzactii dl
                     Left join FCBOV.DETB_RTL_TELLER rtl ON (dl.TRN_REF_NO = rtl.TRN_REF_NO) --rtl
            --JOIN #2
                     Left join CONTRACT_MASTER FTTBS_CONTRACT_MASTER
                               on (FTTBS_CONTRACT_MASTER.contract_ref_no = dl.TRN_REF_NO and
                                   dl.module = 'FT') --FTTBS_CONTRACT_MASTER
                --JOIN #3
                     Left join INSTR_TXN ISTM_INSTR_TXN on (ISTM_INSTR_TXN.contract_ref_no = dl.TRN_REF_NO) --JOIN #4
                     Left join cm ON (dl.TRN_REF_NO = cm.AC_ENTRY_REF_NO --cm
                and dl.ac_no = cm.cust_ac_no
                and dl.ac_branch = cm.cust_ac_brn) --JOIN #5
                     Left join fcbov.CSTB_CC_PAYMENT_DTLS t ON (dl.TRN_REF_NO = t.trn_ref_no) --t
            --JOIN #6
                     Left join fcbov.CATMS_STOP_PAYMENTS c on (dl.TRN_REF_NO = c.trn_ref_no --c
                and dl.ac_no = c.account
                and dl.ac_branch = c.branch) --JOIN #7
                     Left join w_tmpl_det tmpl_det on (dl.TRN_CODE = tmpl_det.tmpldet_trn_code
                and dl.module like tmpl_det.like_module --sa nu imi puna detalii pentru PM
                and dl.module not like tmpl_det.not_like_module
                and 1 = case
                            when TMPL_DB_CR is null then 1
                            when TMPL_DB_CR is not null and dl.drcr_ind = TMPL_DB_CR then 1
                            else 0 end --putem sa o punem si pe asta
                ) --tmpl_det
            --JOIN #8 Nu pare sa afecteze mare chestie ( FOLOSESTE INDEX )
                     Left join fcbov.ISTBS_CONTRACTIS
                               on (ISTBS_CONTRACTIS.contract_ref_no = dl.TRN_REF_NO --ISTBS_CONTRACTIS
                                   and ISTBS_CONTRACTIS.event_seq_no = dl.event_sr_no
                                   and
                                   ISTBS_CONTRACTIS.amount_tag = case
                                                                     when dl.trn_code = 'N03' and dl.module = 'SI'
                                                                         then 'AMT_EQV'
                                                                     else dl.amount_tag end) --JOIN #9 (Cam nasol asta, mi se pare ca incetineste destul ) Foloseste index la join
                     Left join ISTBS_CONTRACTIS_ex
                               on (ISTBS_CONTRACTIS_ex.contract_ref_no = dl.TRN_REF_NO --ISTBS_CONTRACTIS_ex
                                   and
                                   ISTBS_CONTRACTIS_ex.value_date = dl.value_dt) --JOIN #10 Foloseste index, range scan
                     Left join sitb_cm on (sitb_cm.contract_ref_no = dl.TRN_REF_NO) --sitb_cm
            --JOIN #11 Foloseste unique index
                     Left join fcbov.cstb_clearing_master cstb_cm on (cstb_cm.REFERENCE_NO = dl.trn_ref_no) --cstb_cm
            --JOIN #12
                     Left join fcbov.DETB_RT_MIC_MASTER_EE_CU rt_m on (rt_m.ext_ref_no = rtl.xref --rt_m
                and to_char(rt_m.cr_ac_no) = rtl.txn_acc
                and rt_m.cr_ac_brn = rtl.txn_branch) --JOIN #13
                     Left join cstm_c_userdef on (cstm_c_userdef.contract_ref_no = dl.trn_ref_no) --JOIN #14
                     Left join fcbov.CSTBS_ADDL_TEXT cstb_additional_text
                               on (dl.trn_ref_no = cstb_additional_text.reference_no--FOLOSESTE UNIQUE INDEX
                                   and dl.event_sr_no = cstb_additional_text.evnt_seq_no) --pentru CPRD-260
                --JOIN #15
                     Left join w_chq_numbers on (dl.ac_no = w_chq_numbers.account_no --w_chq_numbers
                and dl.trn_dt = w_chq_numbers.ent_dt
                and dl.fcy_amount = w_chq_numbers.amt) --JOIN #16
                     Left join w_utility_det on (dl.ac_no = w_utility_det.cust_ac_no and
                                                 dl.ac_entry_sr_no = w_utility_det.ac_entry_sr_no) --w_utility_det*/
                     left join fcbov.cstm_product w_product
                               on (dl.product = w_product.product_code and w_product.record_stat = 'O' AND
                                   w_product.auth_stat = 'A')
                     left join bv_stmt_utility_except wutilexcept on
                (wutilexcept.status = '1' and wutilexcept.account_number = dl.ac_no)
           ) tot
               left join w_trn_det ON (w_trn_det.trn_ref_no = tot.trn_ref_no --w_trn_det
          and tot.module = w_trn_det.module
          and tot.trn_code = w_trn_det.trn_code
          and tot.trn_dt = w_trn_det.trn_dt
          and tot.product_code = w_trn_det.product
          and tot.event_code = w_trn_det.event
          and tot.event_sr_no = w_trn_det.event_sr_no)
               left join fcbov.sttm_cust_account cust_acc on (tot.other_account = cust_acc.cust_ac_no) --cust_acc
               left join w_holderi ON (tot.ac_no = w_holderi.stcust_ac_no
          And tot.other_account = w_holderi.drcust_ac_no);

    --END IF;--end if run select

    --2.2 victor informatii obpm
    -- victor info din obpm
    -- setez contextul pentru view-ul de OBPM trnfefno (cel fara cont)
    --DBMS_SESSION.set_context ('my_ctx','wdata',TO_CHAR (wdata, 'dd/mm/yyyy'));

--Luam current balance --CREQ-938

select acy_curr_balance into wac_no_current_balance from fcbov.sttm_cust_account where cust_ac_no=pac_no;

   -- IF runselect='Y' THEN--##### NEW

    IF nvl(run_obpm,'Y')='Y' THEN--##### NEW  CPRD-12282: added run_obpm

        with
         w_linked_entries AS (SELECT /*+ INLINE */ cust_ac_no, joint_holder_code, joint_holder_description
                                     from fcbov.sttm_ac_linked_entities
                                     where joint_holder_code = wcust_no
                )
               --### GOOD COST 3
               ,
                w_cust_account AS (SELECT /*+ INLINE */ cust_ac_no, cust_no, record_stat, account_type
                                   FROM fcbov.sttm_cust_account
                                   where cust_no = wcust_no
                )
               --### GOOD COST 11
               ,
                w_holderi AS (
                    select DISTINCT STCUST_AC_NO, DRCUST_AC_NO
                    FROM (SELECT --iau conturile din tabela de holderi care au aceeasi holderi
                                 stanga.cust_ac_no  stcust_ac_no,
                                 dreapta.cust_ac_no drcust_ac_no
                          FROM w_linked_entries stanga,
                               w_linked_entries dreapta
                          WHERE stanga.cust_ac_no <> dreapta.cust_ac_no
                            AND stanga.joint_holder_code = dreapta.joint_holder_code
                          UNION ALL
                          SELECT --iau conturile cu acelasi cust_no
                                 conturi_stanga.cust_ac_no  stcust_ac_no,
                                 conturi_dreapta.cust_ac_no drcust_ac_no
                          FROM w_cust_account conturi_stanga,
                               w_cust_account conturi_dreapta
                          WHERE conturi_stanga.cust_ac_no <> conturi_dreapta.cust_ac_no
                            AND conturi_stanga.cust_no = conturi_dreapta.cust_no
                          UNION ALL
                          SELECT --iau conturile din tabela de holderi care au ca detinator pe codul de client al contului ac_no
                                 conturi_stanga.cust_ac_no  stcust_ac_no,
                                 conturi_dreapta.cust_ac_no drcust_ac_no
                          FROM w_cust_account conturi_stanga,
                               w_linked_entries conturi_dreapta
                          WHERE conturi_stanga.cust_ac_no <> conturi_dreapta.cust_ac_no
                            AND conturi_stanga.cust_no = conturi_dreapta.joint_holder_code
                          UNION ALL
                          SELECT --unul din holderii lui ac_no sunt holderi pt other_acc
                                 conturi_stanga.cust_ac_no  stcust_ac_no,
                                 conturi_dreapta.cust_ac_no drcust_ac_no
                          FROM w_linked_entries conturi_stanga,
                               w_cust_account conturi_dreapta
                          WHERE conturi_stanga.cust_ac_no <> conturi_dreapta.cust_ac_no
                            AND conturi_dreapta.cust_no = conturi_stanga.joint_holder_code))

        ,txn_ref as (select distinct to_number(trn_ref_no) trn_ref_no_num 
           from TABLE(tabel)
           where module='PM'  and REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$')
          )
        ,s1 as (select a.*,t.trn_ref_no_num from bovasig_phub.OBPM_ONLINE_DETAILS_MV@phub a ---view-ul meu materializat
          right join txn_ref t on (a.txn_ref_no = t.trn_ref_no_num)
          where (1=1)
          and pac_no = case when a.ac_no is null then pac_no else a.ac_no end --nvl(a.ac_no,pac_no)=pac_no 
        )
        ,s2 as (select a.*,s1.trn_ref_no_num from bovasig_phub.OBPM_ONLINE_DETAILS_VIEW@phub a 
          inner join s1 on s1.txn_ref_no is null and a.txn_ref_no=s1.trn_ref_no_num
          where pac_no = case when a.ac_no is null then pac_no else a.ac_no end
        ) 
        ,s as (select * from s1 where s1.txn_ref_no is not null --s-au pus details din s1 
            UNION ALL 
            select * from s2 --se ia tot din s2 -- daca avem ceva
         )
        
        select obpm_det_record(TXN_REF_NO,
                               TXN_ARCH_DT,
                               TRANSFER_TYPE,
                               TMPL_ID,
                               SCREEN,
                               DB_CR,
                               CL_NAME,
                               BRN,
                               AC_NO,
                               TXN_CCY,
                               TXN_AMOUNT,
                               EXCH_RATE,
                               AC_CCY,
                               UNSTR_INFO,
                               DETAILS1,
                               DETAILS2,
                               DETAILS3,
                               DETAILS4,
                               DETAILS5,
                               DETAILS6,
                               DETAILS7
                              )
        bulk collect into tab_obpm_cont
        from
        (select /* PARALLEL(8) */
        txn_ref_no
        ,txn_arch_dt
        ,transfer_type
        ,tmpl_id
        ,screen
        ,db_cr
        ,case when tmpl_id in (26, 27) then cust_acc.ac_desc else cl_name end as cl_name
        ,brn
        ,ac_no
        ,txn_ccy
        ,txn_amount
        ,exch_rate
        ,ac_ccy
        ,unstr_info
        ,details1
        ,details2
        ,details3
        ,details4
        ,case when tmpl_id in (26, 27) then  nvl(w_holderi.drcust_ac_no, cust_acc.ac_desc) else details5 end as details5
        ,details6
        ,details7
        from s --s1
        left join fcbov.sttm_cust_account cust_acc on
        (case when tmpl_id in (26, 27) then details6 else ac_no end = cust_acc.cust_ac_no)
        left join w_holderi ON (ac_no = w_holderi.stcust_ac_no -- acopera bine si 26 si 27
        And case when tmpl_id in (26, 27) then details6 else ac_no end  = w_holderi.drcust_ac_no))
        ;

   END IF; --CPRD-12282

    --insert into vct_temp(coloana1,coloana2, date_created) values (pac_no, to_char(wdata,'dd/mm/yyyy'), sysdate);
    --commit;




    --3. Parcurgere tranzactii, pentru cele cu module PM calculez detaliile acum ca sa nu avem un view mare care face join nu dblink si dureaza foarte mult
    --IF runselect='Y' THEN--##### NEW

           FOR indx IN 1..tabel.COUNT
                  LOOP

                      if tabel(indx).MODULE = 'PM' then
                          --3.1 calculare template id pentru aceasta tranzactie (zicea victor ca se face si in alt fel)
                          --3.1.1 ca sa calculez template id imi  trebuie transfer_type
                          wtemplateid := 0;
                          wtransfer_type:=null;
                          wdetails1:=null;
                          wdetails2:=null;
                          wdetails3:=null;
                          wdetails4:=null;
                          wdetails5:=null;
                          wdetails6:=null;
                          wdetails7:=null;
                          wdetails8:=null;
                          wPATB_OUT_TXN:=null;
                          wPATB_OUT_TXN_detail:=null;
                         if nvl(run_obpm,'Y')='Y' then -- CPRD-12282
                         FOR obpm_idx IN 1..tab_obpm_cont.COUNT
                          LOOP
                          if tabel(indx).trn_ref_no=tab_obpm_cont(obpm_idx).TXN_REF_NO and
                             tabel(indx).branch_code=tab_obpm_cont(obpm_idx).BRN
                             then

                             wtransfer_type:= tab_obpm_cont(obpm_idx).transfer_type;

                          begin
                              select  b.tmpldet_template_id into wtemplateid from bv_template_details b where b.tmpldet_status='1'
                              and b.tmpldet_trn_code=tabel(indx).trn_code
                              and b.like_module like tabel(indx).module
                              and b.not_like_module not like tabel(indx).module
                              and 1=case when b.TMPL_DB_CR is null then 1
                              when b.TMPL_DB_CR is not null and tabel(indx).drcr_ind=b.TMPL_DB_CR then 1
                              else 0 end
                              and
                              1=case
                              when b.transfer_type=wtransfer_type then 1
                              else 0
                              end
                              and b.tmpldet_template_id=tab_obpm_cont(obpm_idx).tmpl_id;
                              ----------------------------
                              --se populeaza detaliile
                              tabel(indx).obpm_flag:='1';
                              --FCRC-1547 Victor
                              tabel(indx).details1:=tab_obpm_cont(obpm_idx).details1;
                              tabel(indx).details2:=tab_obpm_cont(obpm_idx).details2;
                              tabel(indx).details3:=tab_obpm_cont(obpm_idx).details3;
                              tabel(indx).details4:=tab_obpm_cont(obpm_idx).details4;
                              tabel(indx).details5:=tab_obpm_cont(obpm_idx).details5;
                              tabel(indx).details6:=tab_obpm_cont(obpm_idx).details6;
                              if tab_obpm_cont(obpm_idx).tmpl_id in (26, 27) then
                               tabel(indx).other_account:=tab_obpm_cont(obpm_idx).details7; -- CPRD 7398 other_account
                               tabel(indx).account_designation:=tab_obpm_cont(obpm_idx).details1; -- CPRD 7398 other_account
                              else
                               tabel(indx).details7:=tab_obpm_cont(obpm_idx).details7;
                              end if;
                              tabel(indx).final_details1:=tabel(indx).details1;
                              tabel(indx).final_details2:=tabel(indx).details2;
                              tabel(indx).final_details3:=tabel(indx).details3;
                              tabel(indx).final_details4:=tabel(indx).details4;
                              tabel(indx).final_details5:=tabel(indx).details5;
                              tabel(indx).final_details6:=tabel(indx).details6;
                              tabel(indx).final_details7:=tabel(indx).details7;
                              exit; -- iese din loop
                          EXCEPTION
                                  WHEN NO_DATA_FOUND
                                      THEN null; -- iese din for?

                          end;
                        --  dbms_output.put_line(wtemplateid || '  ' ||tabel(indx).trn_ref_no);

                         --3.1.2 POPULARE DETALII 1-8 Pentru fiecare case

                       end if;
                      end loop;
                      end if; -- CPRD-12282

                      -- daca nu a gasit nici unul dim template-urile la nivel de cont, se duce si cauta si in templateutile
                      --cu join doar pe refno
          --commit;


end if;   --if tabel(indx).MODULE = 'PM'

                      --TODO: ASTA POATE E MAI BINE SA O PUN IN SELECT SUS GEN
                      tabel(indx).narrative_osb :=
                              format_details_for_osb(
                                      tabel(indx).final_details1,
                                      tabel(indx).final_details2,
                                      tabel(indx).final_details3,
                                      tabel(indx).final_details4,
                                      tabel(indx).final_details5,
                                      tabel(indx).final_details6,
                                      tabel(indx).final_details7,
                                      tabel(indx).final_details8, --CPRD-7930
                                      tabel(indx).narrative, tabel(indx).trn_ref_no, tabel(indx).ac_entry_sr_no,
                                      tabel(indx).UTIL_DETAILS1, tabel(indx).UTIL_DETAILS2,
                                      tabel(indx).UTIL_DETAILS3,
                                      tabel(indx).UTIL_DETAILS4,
                                      tabel(indx).UTIL_DETAILS5);
                      --PIPE ROW (tabel(indx));

                      tabel2.extend;--adauga spatiu --CREQ-938
                      tabel2(windx2):=tabel(indx);
                      windx2:=windx2+1;

                  END LOOP;



   -- END IF;--end if run select


    --##### NEW
    /*IF wmaxentrysr <> 0 THEN--DACA AM IN TABELU ALA PENTRU CONT
      SELECT omnichannel_trn_det_record(  "AC_NO",
                              "BRANCH_CODE",
                              "MODULE",
                              "TRN_REF_NO",
                              "AC_ENTRY_SR_NO",
                              "AC_CCY",
                              "TRN_CODE",
                              "TRN_DT",
                              "VALUE_DT",
                              "FCY_AMOUNT",
                              "LCY_AMOUNT",
                              "DRCR_IND",
                              "EXTERNAL_REF_NO",
                              "TXN_ACC",
                              "TXN_CCY",
                              "TXN_AMOUNT",
                              "OFS_ACC",
                              "OFS_CCY",
                              "OFS_AMOUNT",
                              "EXCH_RATE",
                              "NARRATIVE",
                              trim("TRN_DESC" || ' ' || cheque_number),
                              "CHEQUE_NUMBER",
                              "OTHER_ACCOUNT",
                              "ACCOUNT_DESIGNATION",
                              "RELATED_ACCOUNT",
                              "RELATED_CUSTOMER",
                              "EVENT_CODE",
                              "DETAILS1",
                              "DETAILS2",
                              "DETAILS3",
                              "DETAILS4",
                              "DETAILS5",
                              "DETAILS6",
                              "DETAILS7",
                              "DETAILS8",
                              "DONT_SHOWIN_STMT",
                              "IC_BAL_INCLUSION",
                              "DELETE_STAT",
                              "BALANCE_UPD",
                              "UTIL_DETAILS1",
                              "UTIL_DETAILS2",
                              "UTIL_DETAILS3",
                              "UTIL_DETAILS4",
                              "UTIL_DETAILS5",
                              "USER_ID",
                              "FINAL_DETAILS1",
                              "FINAL_DETAILS2",
                              "FINAL_DETAILS3",
                              "FINAL_DETAILS4",
                              "FINAL_DETAILS5",
                              "FINAL_DETAILS6",
                              "FINAL_DETAILS7",
                              "FINAL_DETAILS8",
                              "PRODUCT_CODE",
                              nvl("UTILITY_ACCOUNT_FLAG", 'N'), --modificat 21.08.2020 pentru CPRD-2275 --in view se pune nvl
                              "AMOUNT_TAG",
                              "FT_PAYMENT_DETAILS1",
                              format_details_for_osb(
                                      final_details1,
                                      final_details2,
                                      final_details3,
                                      final_details4,
                                      final_details5,
                                      final_details6,
                                      final_details7,
                                      final_details8,
                                      narrative,
                                      trn_ref_no,
                                      ac_entry_sr_no,
                                      UTIL_DETAILS1,
                                      UTIL_DETAILS2,
                                      UTIL_DETAILS3,
                                      UTIL_DETAILS4,
                                      UTIL_DETAILS5), 'D', '0', save_timestamp,auth_timestamp,null,null) bulk collect
         into tabel
         FROM DAILY_TRN_ONLINE t
         WHERE ac_no = pac_no;
         --order by AC_ENTRY_SR_NO asc;


    END IF;*/
    --#####


    --4. UNION CU HISTORY
    if pdata is  null then --is not null -- am comentat sa nu mai ia din history
        SELECT omnichannel_trn_det_record("AC_NO",
                              "BRANCH_CODE",
                              "MODULE",
                              "TRN_REF_NO",
                              "AC_ENTRY_SR_NO",
                              "AC_CCY",
                              "TRN_CODE",
                              "TRN_DT",
                              "VALUE_DT",
                              "FCY_AMOUNT",
                              "LCY_AMOUNT",
                              "DRCR_IND",
                              "EXTERNAL_REF_NO",
                              "TXN_ACC",
                              "TXN_CCY",
                              "TXN_AMOUNT",
                              "OFS_ACC",
                              "OFS_CCY",
                              "OFS_AMOUNT",
                              "EXCH_RATE",
                              "NARRATIVE",
                              trim("TRN_DESC" || ' ' || cheque_number), --modificat 31.08.2020 pentru CPRD-2329
                              "CHEQUE_NUMBER",
                              "OTHER_ACCOUNT",
                              "ACCOUNT_DESIGNATION",
                              "RELATED_ACCOUNT",
                              "RELATED_CUSTOMER",
                              "EVENT_CODE",
                              "DETAILS1",
                              "DETAILS2",
                              "DETAILS3",
                              "DETAILS4",
                              "DETAILS5",
                              "DETAILS6",
                              "DETAILS7",
                              "DETAILS8",
                              "DONT_SHOWIN_STMT",
                              "IC_BAL_INCLUSION",
                              "DELETE_STAT",
                              "BALANCE_UPD",
                              "UTIL_DETAILS1",
                              "UTIL_DETAILS2",
                              "UTIL_DETAILS3",
                              "UTIL_DETAILS4",
                              "UTIL_DETAILS5",
                              "USER_ID",
                              "FINAL_DETAILS1",
                              "FINAL_DETAILS2",
                              "FINAL_DETAILS3",
                              "FINAL_DETAILS4",
                              "FINAL_DETAILS5",
                              "FINAL_DETAILS6",
                              "FINAL_DETAILS7",
                              "FINAL_DETAILS8",
                              "PRODUCT_CODE",
                              nvl("UTILITY_ACCOUNT_FLAG", 'N'), --modificat 21.08.2020 pentru CPRD-2275 --in view se pune nvl
                              "AMOUNT_TAG",
                              "FT_PAYMENT_DETAILS1",
                              format_details_for_osb(
                                      final_details1,
                                      final_details2,
                                      final_details3,
                                      final_details4,
                                      final_details5,
                                      final_details6,
                                      final_details7,
                                      final_details8,
                                      narrative,
                                      trn_ref_no,
                                      ac_entry_sr_no,
                                      UTIL_DETAILS1,
                                      UTIL_DETAILS2,
                                      UTIL_DETAILS3,
                                      UTIL_DETAILS4,
                                      UTIL_DETAILS5), 'H', '0', save_timestamp,auth_timestamp,null, null) bulk collect
        into tabel
        FROM bv_all_ac_entries t
        WHERE ac_no = pac_no
          AND t.trn_dt >= pdata
          and nvl(t.delete_stat, 'N') <> 'D' --NCHR-11331 Doru
          AND nvl(t.balance_upd, 'N') = 'U' --NCHR-11331 Doru
          and t.TRN_CODE<>'MGR'   --NCHR-11331 Doru
          and not (t.ac_ccy<>'EUR' and nvl(t.fcy_amount,0)=0); --NCHR-11331 Doru



-- pun toate
        FOR indx IN 1..tabel.COUNT
            LOOP

                      tabel2.extend;--adauga spatiu
                      tabel2(windx2):=tabel(indx);
                      windx2:=windx2+1;

         END LOOP;



    end if;


select   --CREQ-938
omnichannel_trn_det_record(  AC_NO
,BRANCH_CODE
,MODULE
,TRN_REF_NO
,AC_ENTRY_SR_NO
,AC_CCY
,TRN_CODE
,TRN_DT
,VALUE_DT
,FCY_AMOUNT
,LCY_AMOUNT
,DRCR_IND
,EXTERNAL_REF_NO
,TXN_ACC
,TXN_CCY
,TXN_AMOUNT
,OFS_ACC
,OFS_CCY
,OFS_AMOUNT
,EXCH_RATE
,NARRATIVE
,TRN_DESC
,CHEQUE_NUMBER
,OTHER_ACCOUNT
,ACCOUNT_DESIGNATION
,RELATED_ACCOUNT
,RELATED_CUSTOMER
,EVENT_CODE
,DETAILS1
,DETAILS2
,DETAILS3
,DETAILS4
,DETAILS5
,DETAILS6
,DETAILS7
,DETAILS8
,DONT_SHOWIN_STMT
,IC_BAL_INCLUSION
,DELETE_STAT
,BALANCE_UPD
,UTIL_DETAILS1
,UTIL_DETAILS2
,UTIL_DETAILS3
,UTIL_DETAILS4
,UTIL_DETAILS5
,USER_ID
,FINAL_DETAILS1
,FINAL_DETAILS2
,FINAL_DETAILS3
,FINAL_DETAILS4
,FINAL_DETAILS5
,FINAL_DETAILS6
,FINAL_DETAILS7
,FINAL_DETAILS8
,PRODUCT_CODE
,UTILITY_ACCOUNT_FLAG
,AMOUNT_TAG
,FT_PAYMENT_DETAILS1
,NARRATIVE_OSB
,SOURCE
,OBPM_FLAG
,save_timestamp
,auth_timestamp
,running_balance
,row_number() over (partition by ac_no order by trn_dt  ,ac_entry_sr_no )
)
bulk collect into tabel_ordonat
from table(tabel2);


if tabel_ordonat.COUNT >=1 then --CREQ-938 NCHR-8003 Doru 25.11.2024

   tabel_ordonat(tabel_ordonat.COUNT).running_balance:=wac_no_current_balance;

    if tabel_ordonat.COUNT >=2 then

              FOR indx IN reverse 2 .. tabel_ordonat.COUNT
              LOOP
              wac_no_current_balance:=wac_no_current_balance - case when  tabel_ordonat(indx).DRCR_IND = 'D' then -1 * nvl(tabel_ordonat(indx).fcy_amount,tabel_ordonat(indx).lcy_amount)
                                                                    else  nvl(tabel_ordonat(indx).fcy_amount,tabel_ordonat(indx).lcy_amount)  end;

              tabel_ordonat(indx-1).running_balance:=wac_no_current_balance;
              END LOOP;

    end if;

end if;



FOR indx IN REVERSE 1 .. tabel_ordonat.COUNT LOOP --CREQ-938

         IF tabel_ordonat(indx).TRN_DT BETWEEN pdata AND date_to THEN

            tabel_ordonat(indx).nr_trn := tabel_ordonat(indx).nr_trn + wtrnno;
            row_count := row_count + 1;

            IF ptrnno IS NOT NULL AND row_count > ptrnno THEN
                RETURN;
            END IF;

            PIPE ROW (tabel_ordonat(indx));

        END IF;
    END LOOP;

    return;

EXCEPTION
    WHEN exceptie
        THEN
            DBMS_OUTPUT.put_line('select_view_det_trn_as_tbl Err:' || wmesaj);
            RETURN;
    WHEN OTHERS
        THEN
            wmesaj :=
                    SUBSTR(DBMS_UTILITY.format_error_backtrace || SQLERRM,
                           1,
                           255);
            DBMS_OUTPUT.put_line('select_view_det_trn_as_tbl Err:' || wmesaj);
            RETURN;

END omnichannel_det_trn_as_tbl_V5;

/
