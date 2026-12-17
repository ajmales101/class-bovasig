--------------------------------------------------------
--  DDL for Procedure MESSAGE_LOG
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "BOVASIG"."MESSAGE_LOG" 
(pidproces in number
,ptype in number --1=Info, 2=Error
,pprogram in varchar2
,pdate in date
,pdescriere in varchar2
,puser in varchar2
,prun_type in varchar2
,pcont in varchar2
)
is
begin

insert into bv_run_log 
select 
bv_run_log_sq.nextval 
,pidproces
,ptype
,pprogram
,pdate
,pdescriere
,sysdate
, puser 
,prun_type
,pcont
from dual;
commit;
--------------------------
end message_log;

/
