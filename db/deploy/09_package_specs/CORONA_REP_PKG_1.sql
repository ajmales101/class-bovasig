--------------------------------------------------------
--  DDL for Package CORONA_REP_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."CORONA_REP_PKG" is


/*
20230419
CPRD-7583 Corona VFM.dat file 'Our ref2' and 'Booking text1' not populated on Corona
modificat populare details1 la F01 debit din PM

modified 28.02.2025 Doru
for CPRD-12473 - added in Corona File PRFGOCRE.DAT type 4 the "details" columns to take the details if "util_details" columns are empty

*/

function corona_set(pidproces in  number )
RETURN varchar2;


function corona_files(pidproces in  number)
RETURN varchar2;

end CORONA_REP_PKG;

/
