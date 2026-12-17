--------------------------------------------------------
--  DDL for Package FEE_STATEMENTS_PKG_EOY
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."FEE_STATEMENTS_PKG_EOY" is


/*


modificat 26.09.2023
CREQ-828 D. - Am adaugat flagul pentru rate_code si am adaugat un merge pentru flagul interest_not_aplicable.
Am modificat ca pentru conturile cu total interest zero, nicio rata lichidata dar cu rate_code asociat sa nu se afiseze "interest not aplicable".

modificat 11.10.2023
FCRC-1705 D. - Am adaugat stg_bv_fees_account_set sa pot genera extras de inchidere pe baza flagului past_closed_account=Y.

modificat 15.10.2024 pentru CRPD-9639_CRPD-9637 SOF EOY

modified 17.02.2025 for CPRD-12063 Doru 

modified 12.03.2025 for CPRD-12063 Doru - corected the calculation of interest earn

modified 22.05.2025 for CPRD-12063 Carmen - calculation of interest earn, added to_dt to row_number

*/

procedure run_sof_eoy(pyear IN varchar2);

function accounts_set(pidproces in out number)
RETURN varchar2;

function sof_ictb_icalc_int(pidproces in out number, pstart_date in date, pend_date in date, puser in varchar2)
RETURN varchar2;



end fee_statements_pkg_eoy;

/
