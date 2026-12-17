--------------------------------------------------------
--  DDL for Package VAT_REP_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."VAT_REP_PKG" is

/*
modificat 17.07.2023 - Doru
pentru CPRD-8039 - am modificat merge-ul sa seteze Client_Name cu AC DESC pt toate extrasele ce nu au ac_desc null

modificat 23.08.2023 - Doru
pentru CPRD-8039 - am modificat merge-ul care pune ac desc pe conturi
pentru CPRD-7505 - am adaugat stg pentru bv_all_ac_entries_v pentru optimizare performanta si rescriere merge1 STG_VAT_TRANSACTIONS

*/

function prepare_statements(pidproces in number) return varchar2;

end VAT_REP_PKG;

/
