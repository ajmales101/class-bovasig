--------------------------------------------------------
--  DDL for Package CHARGES_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."CHARGES_PKG" is

function charges_files(pidproces in out number, puser in varchar2)
return varchar2;

end charges_pkg;

/
