--------------------------------------------------------
--  DDL for Package FSTMT_D
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."FSTMT_D" is
/*
  MODIFIED FOR PERFORMANCE OPTIMIZATION
  Renamed to: fstmt_d
  All optimizations can be tracked using search string: /* OPTIMIZATION: 
*/
function accounts_set(pidproces in out number)
RETURN varchar2;

end fstmt_d;

/
