--------------------------------------------------------
--  DDL for Package ONLINE_DAILY_TRN_PM_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."ONLINE_DAILY_TRN_PM_PKG" is

function fcc_daily_trn_step1(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2;

end ONLINE_DAILY_TRN_PM_PKG;

/
