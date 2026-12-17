--------------------------------------------------------
--  DDL for Package STATEMENTGEN_ADHOC_TEMP
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."STATEMENTGEN_ADHOC_TEMP" is

function accounts_set_temp(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2, prun_type in varchar2, pcont varchar2, pmotiv varchar2) RETURN varchar2;

function insert_trn_test_temp(pidproces in number,puser in varchar2, pbranch in varchar2, prun_type in varchar2, pcont varchar2)
RETURN varchar2;

function insert_trn_gsit_temp(pidproces in number,puser in varchar2, pbranch in varchar2, prun_type in varchar2, pcont varchar2,pdate_to_casa date)
RETURN varchar2;

function get_daily_trn_temp(pidproces in out number, pdate in out date, puser in varchar2, pbranch in varchar2)
RETURN varchar2;

function insert_fcbov_temp(puser in out varchar2)
RETURN varchar2;

end statementgen_adhoc_temp;


/
