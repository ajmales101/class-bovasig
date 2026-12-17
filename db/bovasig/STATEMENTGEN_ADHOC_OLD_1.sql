--------------------------------------------------------
--  DDL for Package STATEMENTGEN_ADHOC_OLD
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."STATEMENTGEN_ADHOC_OLD" is

/*
--START COMMENTS
--Modificari pe PROD:

modificat 21.01.2020:
CPRD-260 -> modificat get_daily_trn -> insertul pe narrative: am pus additional text daca module=DE
CPRD-358 -> modificat get_daily_trn -> la popularea coloanei cheque_number am comentat product_code='CQWL' pentru trn_code=CQF
CPRD-359 -> modificat get_daily_trn -> am creat template cu id-ul 10 si am adaugat trn_code=OSW in bv_template_details
                                    -> am populat details1 cu related_account pentru template_id=10
CPRD-397 -> modificat accounts_set -> la popularea col dr_intrt_rate am comentat conditia rate<>0 sau amt<>0 pentru cond_key=brn_acc (la fel ca la fee)


modificat 04.02.2020:
CPRD-260 -> modificat get_daily_trn -> join-ul cu tabela FCUBS.CSTBS_ADDL_TEXT


modificat 04.08.2020 (dev)
pentru CPRD-2029 -> functia get_daily_trn pentru a pune pe details2 value_date pentru trn_code=CQR


modificat 06.08.2020 (dev)
pentru CPRD-2170 -> accounts_set se ruleaza pt adhoc pt toate conturile adhoc si insert_trn_gsit am facut insertul diferit pt adhoc si batch

modificat 30.10.2020 (dev)
pentru CPRD-2627 -> am luat dr_intrt_final si dr_intrt_addxs_final din tabelul FCUBS.BPTB_ORION_IC_RATES
                 -> subiect mail: CPRD-2627 ; data: 29.10.2020

modificat 01.04.2021 (dev)
pentru CPRD-3422 -> am adaugat conditia and a.record_stat='O' cand se fac extrase TD la EOY (sa nu mai faca extrase pt conturile care sunt inchise)

modificari 01.03.2022. OBPM changes

25.05.2022 FCRC-1337 ???????? PXDOTONL  (found 2 different versions for transaction code F02), FCRC-1341 - PADOVIEW
FCRC-1342 ???????? PSDIT2CV
FCRC-1354 - PBDOVIEW

modificat 21.07.2022
pentru CREQ-690 -> selectul pe detalii utility pentru OBPM

01.09.2022 v10 FCRC-1400, Statement Template PADORTVW - SCT Out Recall Transaction Code S11, changed DB_CR indicator fo templates 30 and 36
-- removed 31 template, it is not used anymore

02.09.2022 v11 FCRC 1443, remove details 3 for template 29
, FCRC- 1478 reinitialize wit null column bv_casa_account_set.direct_marketing_opt_out

08.09.2022 FCRC-1484 Statement details not present when a transaction is received on OBPM and executed at a later date

28.09.2022 added and  REGEXP_LIKE(TRN_REF_NO, '^[[:digit:]]+$')) for
FCRC-1498 EOD on UAT2 finished with errors. ORA-6512: at BOVASIG.STATMENTGEN_ADHOC

21.10.2022 FCRC-1515 - D02 debit missing transaction details, changed the data source from PCTB_DD_IN to pctb_in_txn

10.11.2022, Victor  CREQ-703 Corona Gozo Files OBPM, add on util_details fields conditions from the view used by Teo Macovei

18.01.2023, Victor FCRC-1481 new template 39 OBPM SDD Reject PCDORJVW screen

26.04.2023, Doru CREQ-604 -> am adaugat update pe first_stmt_of_month='Y',charge_flag='N' sa aiba primul extras lunar gratis

02.06.2023, Doru CPRD-7930 -> adaugare coloane detalii template 39

14.06.2023, Doru FCRC-1663 -> aduagare update ca primul extras din luna sa fie gratis

14.07.2023, Doru FCRC-1673 -> modificare update ca doar primul extras cu ac_stmt_cycle='M' din luna sa fie gratis

09.08.2023, Victor CPRD 8392 01.08 EOD blocked
-split get_daily_trn in 3 different steps
-changes in step2 insert into stg_corona_obpm_utils, removed parallel(16) hint and split the union all insert into four different inserts, with commit executed after each

CREQ 883
14.03.2024  First Version Olteanu Radu  First Version
14.03.2024  Revised by  Victor Radulescu  Revised
01.04.2024  Second Version  Olteanu Radu  Added grants
20.09.2024  Third Version Victor Radulescu  NCHR-10933, Missing exchange Rate
04.11.2024  4th version Victor Radulescu NCHR-11591 - Missing Debtor name for Instant Incoming Payment Recall on BOVASIG

--END COMMENTS
*/


function accounts_set(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2, prun_type in varchar2) RETURN varchar2;

function insert_trn_test(pidproces in number,puser in varchar2, pbranch in varchar2, prun_type in varchar2, pcont varchar2)
RETURN varchar2;

function insert_trn_gsit(pidproces in number,puser in varchar2, pbranch in varchar2, prun_type in varchar2,pdate_to_casa date)
RETURN varchar2;

/* victor removed at 09.08.2023 for CPRD-8392

function get_daily_trn(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2;
*/

--victor added at 09.08.2023 for CPRD-8392
function get_daily_trn_step1(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2;

function get_daily_trn_step2(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2;

function get_daily_trn_step3(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2;



function insert_fcbov(puser in out varchar2)
RETURN varchar2;



end statementgen_adhoc_old;

/
