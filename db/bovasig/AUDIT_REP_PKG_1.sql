--------------------------------------------------------
--  DDL for Package AUDIT_REP_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."AUDIT_REP_PKG" is

function insert_audit_si_activity(pidproces in number) return varchar2;

function eroare(pcoderoare in varchar2,plang in varchar2) return varchar2;

function insert_audit_col_schedule(pdata in varchar2,puser in varchar2) return varchar2;

end AUDIT_REP_PKG;

/
