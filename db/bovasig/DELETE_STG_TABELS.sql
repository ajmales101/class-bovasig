--------------------------------------------------------
--  DDL for Procedure DELETE_STG_TABELS
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "BOVASIG"."DELETE_STG_TABELS" 
(pidproces number,
puser varchar2,
pdate date)
 is

    
/*cursor cobjects (nume_tabel varchar2)
        is select * from USER_OBJECTS 
      WHERE upper(OBJECT_NAME) like nume_tabel||'%' 
      and upper(object_type)='TABLE'
      order by created desc;
*/
exceptie exception;
wmesaj varchar2(4000);

cursor cobjects (nume_tabel varchar2)
      is select to_date(substr(TABLE_NAME,length(TABLE_NAME)-7,length(TABLE_NAME)),'yyyymmdd') data ,t.* 
      from all_tables  t
      WHERE upper(TABLE_NAME) like nume_tabel||'%' 
      and upper(OWNER)='BOVASIG'
      order by to_date(substr(TABLE_NAME,length(TABLE_NAME)-7,length(TABLE_NAME)),'yyyymmdd') desc;

wnr_rand number;

wobjects cobjects%rowtype;

wsql varchar2(4000);
begin
/*
created by Carmen
date created 10.09.2019
scop: sterg tabelele  (bv_casa_account_set_ , BV_LOAN_ACCOUNT_SET_, BV_STTM_CUST_ACCOUNT_)
las doar ultimele 10 create

modificat 10.10.2019 
am adaugat tratarea exceptiilor, sa imi scrie in bv_run_log
*/


wnr_rand:=0;
open cobjects('BV_CASA_ACCOUNT_SET_');
loop
  fetch cobjects into wobjects;
  exit when cobjects%notfound;
  wnr_rand:=wnr_rand+1;
  
  if wnr_rand>10 then --daca e mai mare atunci sterg tabelul
     wsql:='drop table '||wobjects.table_name;
     dbms_output.put_line('SQL= ' ||wsql);
     begin
        execute immediate wsql;
     exception
        when others then
          null;
     end;
  end if;

end loop;
close cobjects;


wnr_rand:=0;
open cobjects('BV_LOAN_ACCOUNT_SET_');
loop
  fetch cobjects into wobjects;
  exit when cobjects%notfound;
  wnr_rand:=wnr_rand+1;
  
  if wnr_rand>10 then --daca e mai mare atunci sterg tabelul
     wsql:='drop table '||wobjects.table_name;
     dbms_output.put_line('SQL= ' ||wsql);
     begin
        execute immediate wsql;
     exception
        when others then
          null;
     end;
  end if;

end loop;
close cobjects;

wnr_rand:=0;
open cobjects('BV_STTM_CUST_ACCOUNT_');
loop
  fetch cobjects into wobjects;
  exit when cobjects%notfound;
  wnr_rand:=wnr_rand+1;
  
  if wnr_rand>10 then --daca e mai mare atunci sterg tabelul
     wsql:='drop table '||wobjects.table_name;
     dbms_output.put_line('SQL= ' ||wsql);
     begin
        execute immediate wsql;
     exception
        when others then
          null;
     end;
  end if;

end loop;
close cobjects;



exception
when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'delete_stg_tables'
  ,nvl(pdate,sysdate)
  ,wmesaj
  ,nvl(puser,'admin')
  ,'batch'
  ,null);

end delete_stg_tabels;

/
