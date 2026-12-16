--------------------------------------------------------
--  DDL for Package FEE_STATEMENTS_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."FEE_STATEMENTS_PKG" is


/*
modificat 26.03.2020
am pus modificarile de pe TEST

modificat 04.09.2023
CPRD-5677 D. - Am modificat sa se genereze extrase fees de inchidere pentru toate conturile inchise cu sau fara tranzactii

modificat 26.09.2023
CREQ-828 D. - Am adaugat flagul pentru rate_code si am adaugat un merge pentru flagul interest_not_aplicable.
Am modificat ca pentru conturile cu total interest zero, nicio rata lichidata dar cu rate_code asociat sa nu se afiseze "interest not aplicable".

modificat 11.10.2023
FCRC-1705 D. - Am adaugat stg_bv_fees_account_set sa pot genera extras de inchidere pe baza flagului past_closed_account=Y.

modificat 26.02.2024
CPRD-9697 Doru - Am modificat sa stergem bv_fees_account_set doar la batch.

modificat 16.10.2024
CPRD-9352 Doru - Am eliminat bv_fees_mgr_accrued pentru ca a fost folosit doar la migrare

*/

function accounts_set(pidproces in out number)

RETURN varchar2;

end fee_statements_pkg;

/
