--------------------------------------------------------
--  DDL for Package LOAN_STATEMENTS_823
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."LOAN_STATEMENTS_823" is


/*
modificat 26.03.2020
-> am pus modificarile de pe TEST

modificat 16.04.2020
-> am pus modificarile de pe TEST

modificat 24.06.2020 pe DEV
-> pentru CPRD-751 -> am pus toate modificarile din functia de regenerare

Victor Radulescu:
20201009, errors on EOD from 07.10 and 08.10.

ORA-06512: at "BOVASIG.LOAN_STATEMENTS", line 1557
ORA-30926: unable to get a stable set of rows in the source tables

Changed at line number from union all into union:

Sent the changed package by email To Adrian B. to be applied on PROD and TEST


modificat 11.11.2020 pe DEV
-> pentru CPRD-2735 -> la setarea trnno_from_last_stmt am adaugat execution_date

modificat 21.01.2021 (pe dev)
pentru CPRD-3002 -> nu trebuie sa generam extras la batch pentru stmt_del_method=N (no printing)

modificat 27.05.2021
pentru FCRC-619 + CPRD-3754 -> am adaugat o functie noua pentru popularea interest_rate pt product_code=BEX7 si BL02

modificat 07.07.2021
pentru CPRD-3888 -> generez extras cu account closed chiar daca nu are tranzactii pe extras, doar daca nu exista extras cu account closed

11/10/2022-Victor CPRD-6456 Data Amendment to mark stmt_del_method from N to P for liquidated loan 40025363274
one time
06/12/2022-Victor CPRD-6456 Data Amendment to mark stmt_del_method from N to P, force status change during batch processibg

modificat 11.04.2023 - Doru
pentru CPRD-7000 -> am adaugat coloana Subsidy_rate si am afisat-o in extras, am inserat amount_tagurile "SUBSIDY_INT_LIQD" in bv_loan_events_mapping.

modificat 17.05.2023 - Doru
pentru CREQ-786 -> am eliminat conditia de pe Loan statement delivery(stmt_del_method)

modificat 05.09.2023 - Ebru
pentru CREQ-823 -> am parametrizat product codurile pentru SUBSIDY, am inserat componentele SUBSIDY_INT_CAP SI SUBSIDY_INT_WAVD

modificat 21.03.2024 - Doru
pentru CREQ-823 -> am adaugat conditie sa nu mai am doubled amounts in stg_cltb_event_entries pentru SUBSIDY_INT_LIQD

*/

function loan_accounts_set(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2,
  prun_type in varchar2, pcont varchar2, pmotiv varchar2)
RETURN varchar2;


function update_int_rate(pidproces in number, pdate in date, puser in varchar2, prun_type in varchar2,pcont in varchar2) return varchar2;


end loan_statements_823;

/
