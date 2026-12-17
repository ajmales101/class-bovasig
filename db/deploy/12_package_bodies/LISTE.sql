--------------------------------------------------------
--  DDL for Package Body LISTE
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."LISTE" is

FUNCTION lista_parametrii(sircautare in varchar2,cod in varchar2,pdata in varchar2, plang in varchar2,ppagina varchar2)
RETURN ref_cursor
 is
listacl ref_cursor;
wdatat varchar2(10);
wdataactiv varchar2(10);
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage integer :=0;
begin

if pdata is not null then
 if length(pdata) <> '10' then 
  wmesaj:=eroare('formatdata',plang);
  raise exceptie;
 end if;
 wdatat:=pdata;
 if not checkdate(wdatat) then
  wmesaj:=eroare('formatdata',plang);
  raise exceptie;
 end if;
end if;



begin
select to_char(today,'dd/mm/yyyy') into wdataactiv from fcbov.sttm_dates where branch_code='300';
exception 
when no_data_found then
wmesaj:=eroare('lipsadataactiva',plang);
raise exceptie;
end;

begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE','RO');
raise exceptie;
end;

-- am facut perioada activa

if pdata is null or length(pdata)=0 or to_date(pdata,'dd/mm/yyyy') >= to_date(wdataactiv,'dd/mm/yyyy') then
if plang='EN' then
 OPEN listacl FOR  
 --select * from (
   --select a.PR_par_pk,a.PR_nume,to_char(a.PR_id), a.PR_valoare1_en,
     --                                 a.PR_valoare2_en,
       --                               a.PR_valoare3_en,rownum idx
   --from bv_parametrii a
   --where
    --((sircautare='TOT' or upper(trim(a.PR_nume)) like upper(trim(sircautare)))
     --and (cod='TOT' or to_char(a.PR_id) like cod))
    --order by a.PR_nume,a.PR_id)
    --where (idx >= wmaxperpage*(ppagina-1)+1 and idx <= wmaxperpage*ppagina);
  ------  
    select * from (
select PR_par_pk,PR_nume, prid, PR_valoare1_en,
                                    PR_valoare2_en,
                                    PR_valoare3_en,rownum idx from (
select a.PR_par_pk,a.PR_nume,to_char(a.PR_id) prid, a.PR_valoare1_en,
                                    a.PR_valoare2_en,
                                    a.PR_valoare3_en
 from bv_parametrii a
 where
  ((sircautare='TOT' or upper(trim(a.PR_nume)) like upper(trim(sircautare)))
   --and (cod='TOT' or to_char(a.PR_id) like cod)
   )
  order by a.PR_nume,a.PR_id
  ))

  where (idx >= wmaxperpage*(ppagina-1)+1 and idx <= wmaxperpage*ppagina);
  --
  RETURN listacl;
else
 OPEN listacl FOR  
 --select * from (
 --  select a.PR_par_pk,a.PR_nume,to_char(a.PR_id), a.PR_valoare1_ro,
 --                                     a.PR_valoare2_ro,
  --                                    a.PR_valoare3_ro, rownum idx
  -- from bv_parametrii a
 --  where
--   ((sircautare='TOT' or upper(trim(a.PR_nume)) like upper(trim(sircautare)))
 --    and (cod='TOT' or to_char(a.PR_id) like cod)) 
--    order by a.PR_nume,a.PR_id)
--    where (idx >= wmaxperpage*(ppagina-1)+1 and idx <= wmaxperpage*ppagina);

 select * from (
select PR_par_pk,PR_nume, prid, PR_valoare1_en,
                                    PR_valoare2_en,
                                    PR_valoare3_en,rownum idx from (
select a.PR_par_pk,a.PR_nume,to_char(a.PR_id) prid, a.PR_valoare1_en,
                                    a.PR_valoare2_en,
                                    a.PR_valoare3_en
 from bv_parametrii a
 where
  ((sircautare='TOT' or upper(trim(a.PR_nume)) like upper(trim(sircautare)))
   --and (cod='TOT' or to_char(a.PR_id) like cod)
   )
  order by a.PR_nume,a.PR_id
  ))

  where (idx >= wmaxperpage*(ppagina-1)+1 and idx <= wmaxperpage*ppagina);
--
  RETURN listacl;
end if;
else
if plang='EN' then
 OPEN listacl FOR  
 --select * from (
 --  select a.PR_par_pk,a.PR_nume,to_char(a.PR_id), a.PR_valoare1_en,
  --                                    a.PR_valoare2_en,
  --                                    a.PR_valoare3_en,rownum idx
 --  from bv_parametrii_hist a
 --  where
--    a.PR_data_i<= pdata and (a.PR_data_s is null or a.PR_data_s >= pdata) and
 --       ((sircautare='TOT' or upper(trim(a.PR_nume)) like upper(trim(sircautare)))
 --    and (cod='TOT' or to_char(a.PR_id) like cod)) 
--    order by a.PR_nume,a.PR_id)
--    where (idx >= wmaxperpage*(ppagina-1)+1 and idx <= wmaxperpage*ppagina);

 select * from (
select PR_par_pk,PR_nume, prid, PR_valoare1_en,
                                    PR_valoare2_en,
                                    PR_valoare3_en,rownum idx from (
select a.PR_par_pk,a.PR_nume,to_char(a.PR_id) prid, a.PR_valoare1_en,
                                    a.PR_valoare2_en,
                                    a.PR_valoare3_en
 from bv_parametrii a
 where
  ((sircautare='TOT' or upper(trim(a.PR_nume)) like upper(trim(sircautare)))
   --and (cod='TOT' or to_char(a.PR_id) like cod)
   )
  order by a.PR_nume,a.PR_id
  ))

  where (idx >= wmaxperpage*(ppagina-1)+1 and idx <= wmaxperpage*ppagina);
  --
  RETURN listacl;
else
 OPEN listacl FOR 
 -- select * from (
 --  select a.PR_par_pk,a.PR_nume,to_char(a.PR_id), a.PR_valoare1_ro,
  --                                    a.PR_valoare2_ro,
  --                                    a.PR_valoare3_ro, rownum idx
  -- from bv_parametrii_hist a
  -- where
 --    a.PR_data_i<= pdata and (a.PR_data_s is null or a.PR_data_s >= pdata) and
 --   ((sircautare='TOT' or upper(trim(a.PR_nume)) like upper(trim(sircautare)))
 --    and (cod='TOT' or to_char(a.PR_id) like cod))
 --   order by a.PR_nume,a.PR_id)
--    where (idx >= wmaxperpage*(ppagina-1)+1 and idx <= wmaxperpage*ppagina);
 select * from (
select PR_par_pk,PR_nume, prid, PR_valoare1_en,
                                    PR_valoare2_en,
                                    PR_valoare3_en,rownum idx from (
select a.PR_par_pk,a.PR_nume,to_char(a.PR_id) prid, a.PR_valoare1_en,
                                    a.PR_valoare2_en,
                                    a.PR_valoare3_en
 from bv_parametrii a
 where
  ((sircautare='TOT' or upper(trim(a.PR_nume)) like upper(trim(sircautare)))
   --and (cod='TOT' or to_char(a.PR_id) like cod)
   )
  order by a.PR_nume,a.PR_id
  ))

  where (idx >= wmaxperpage*(ppagina-1)+1 and idx <= wmaxperpage*ppagina);
--
  RETURN listacl;
end if;
end if;

exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
 return listacl;
end lista_parametrii;
-----------------------------------------------------------------------------------------------------------------------------------------------
function eroare(pcoderoare in varchar2,plang in varchar2) return varchar2
is
wmesaj varchar2(4000);
begin

begin
select a.mesaj into wmesaj from bovsecurity.h_erori a
 where a.cod_eroare=pcoderoare and a.limba=plang;
exception
 when no_data_found then 
 wmesaj:=pcoderoare;
end; 

return wmesaj;

exception
when others then
wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
return wmesaj;
end eroare;
--------------------------------------------------------------------------------------------------------
FUNCTION lista_upload_accounts_m(
                        pdata in varchar2,
                        ppag in varchar2, plang in varchar2)
RETURN ref_cursor
 is
listacl ref_cursor;
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage number(4);

begin


begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
 wmesaj:=eroare('MAXPERPAGE',plang);
 raise exceptie;
end;
 
 OPEN listacl FOR  select * from(
 select bv_id, bv_file_name, bv_desc,to_char( bv_bank_date,'dd/mm/yyyy'), bv_created_by, to_char(bv_date_created,'dd/mm/yyyy HH24:MI:SS'),
 decode(bv_status,1,'Activ','Inactiv')
 ,bv_lines,bv_errors, rownum idx from bv_upload_accounts_file
 where
(pdata is null or length(pdata)=0 or (length(pdata)<>0 and to_date(pdata,'dd/mm/yyyy')= bv_bank_date))

 order by bv_status desc
 ) where idx >= wmaxperpage*(ppag-1)+1
   and idx <= wmaxperpage*ppag;
   
  RETURN listacl;

exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
return listacl;

end lista_upload_accounts_m;
-------------------------------------------------------------------------------------------------------------------------------------------------
FUNCTION lista_updateAccounts(pidfisier in varchar2)
RETURN ref_cursor
 is
listacl ref_cursor;
wdatat varchar2(8);
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage integer:=0;

begin


OPEN listacl FOR  select * from (  
  select ac_id, ac_account,ac_id_file,ac_message, ac_cust_name  
   from BV_UPLOAD_ACCOUNTS 
   where
   (1=1)
   and  ac_id_file=to_number(pidfisier) 
   order by ac_message desc ,ac_id
 
   );

RETURN listacl;


exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
 return listacl;

end lista_updateAccounts;
--------------------------------------------------------------------------------------------------------------------------------------------
function bv_clob_to_table
(
 pidfisier in number,puser in varchar2
)
return varchar2
is
exceptie exception;
wmesaj varchar2(4000);
  p_clob clob;
  p_delim constant char(1) :=chr(9);
  p_optionally_enclosed varchar2(1) default '"';
  --
  CARRIAGE_RETURN constant char(1) := chr(13);
  LINE_FEED constant char(1) := chr(10);
  --
  l_char char(1);
  l_lookahead char(1);
  l_pos number := 0;
  l_token varchar2(32767) := null;
  l_token_complete boolean := false;
  l_line_complete boolean := false;
  l_new_token boolean := true;
  l_enclosed boolean := false;
  --
  l_lineno number := 1;
  l_columnno number := 1;
  wcont varchar2(35);
  

  

wacc_fis bv_upload_accounts_file%rowtype;
wacc bv_upload_accounts%rowtype;
wcontract varchar2(35);
wacc_temp bv_upload_accounts%rowtype;
num varchar2(100);
wcust_no varchar2(9);
begin





begin
select a.bv_file into p_clob from bv_upload_acc_clob a 
where a.bv_id=pidfisier;
exception
when no_data_found then
wmesaj:='Eroare, nu exista salvat fisier cu id '|| pidfisier;
return wmesaj;
end;

if dbms_lob.getLength( p_clob ) = 0 then
 wmesaj:='Fisierul incarcat este gol, si nu se accepta!';
 return wmesaj;
end if;


begin
select * into wacc_fis from bv_upload_accounts_file a where a.bv_id=pidfisier;
exception
when no_data_found then
wmesaj:='Nu am gasit inreg. in bv_upload_accounts_file cu id '|| pidfisier;
return wmesaj;
end;



begin
select * into wacc from bv_upload_accounts a
where a.ac_id_file=wacc_fis.bv_id and rownum=1;
wmesaj:='Exista deja inregistrari pentru id '|| pidfisier ||' in bv_update_accounts';
return wmesaj;
exception
when no_data_found then 
null;
end;


update bv_upload_accounts_file a set a.bv_status='0' where to_date(a.bv_bank_date,'dd/mm/yyyy')=to_date(wacc_fis.bv_bank_date,'dd/mm/yyyy') ---nu am perioada nici data in detalii
and a.bv_id in
(select c.bv_id from bv_upload_accounts_file c
 where to_date(c.bv_bank_date,'dd/mm/yyyy')=to_date(wacc_fis.bv_bank_date,'dd/mm/yyyy')
);
/*
update bv_upload_accounts a set a.ac_state='0' where  a.ac_data=wacc_fis.bv_bank_date ---nu am perioada nici data in detalii
and 
a.ac_id_file in
(select b.bv_id from bv_update_accounts_file b
where b.bv_bank_date=wacc_fis.bv_bank_date
and b.bv_state ='0');
wacc.ac_state:='1';
*/
loop

    -- increment position index
    l_pos := l_pos + 1;
 
    -- get next character from clob
    l_char := dbms_lob.substr( p_clob, 1, l_pos);
    -- exit when no more characters to process
    exit when l_char is null or l_pos > dbms_lob.getLength( p_clob );
 
    -- if first character of new token is optionally enclosed character
    -- note that and skip it and get next character
    if l_new_token and l_char = p_optionally_enclosed then
      l_enclosed := true;
      l_pos := l_pos + 1;
      l_char := dbms_lob.substr( p_clob, 1, l_pos);
    end if;
    l_new_token := false;
 
    -- get look ahead character
    l_lookahead := dbms_lob.substr( p_clob, 1, l_pos+1 );
 
    -- inspect character (and lookahead) to determine what to do
    if l_char = p_optionally_enclosed and l_enclosed then
 
      if l_lookahead = p_optionally_enclosed then
        l_pos := l_pos + 1;
        l_token := l_token || l_lookahead;
      elsif l_lookahead = p_delim then
        l_pos := l_pos + 1;
        l_token_complete := true;
      else
        l_enclosed := false;
      end if;
 
    elsif l_char in ( CARRIAGE_RETURN, LINE_FEED ) and NOT l_enclosed then
      l_token_complete := true;
      l_line_complete := true;
 
      if l_lookahead in ( CARRIAGE_RETURN, LINE_FEED ) then
        l_pos := l_pos + 1;
      end if;
 
    elsif l_char = p_delim and not l_enclosed then
      l_token_complete := true;
 
    elsif l_pos = dbms_lob.getLength( p_clob ) then
      l_token := l_token || l_char;
      l_token_complete := true;
      l_line_complete := true;
 
    else
      l_token := l_token || l_char;
    end if;
    

    -- process a new token
    if l_token_complete then
     wacc.ac_id:=bv_upload_accounts_sq.nextval;
      wacc.ac_account:=l_token;
      wcont:=null;
      wcust_no:=null;
    begin
    select a.cust_ac_no,b.full_name  into wcont,wacc.ac_cust_name from FCBOV.sttm_cust_account a inner join FCBOV.sttm_customer b on b.customer_no=a.cust_no 
    where a.cust_ac_no = wacc.ac_account;
    wacc.ac_message:='OK';
    exception
    when no_data_found then
    wacc.ac_message:='Wrong Account!';
    wacc.ac_cust_name:='';
    end;
    
 

      l_columnno := l_columnno + 1;
      l_token := null;
      l_enclosed := false;
      l_new_token := true;
      l_token_complete := false;
    end if;

    -- process end-of-line here
    if l_line_complete then
      --dbms_output.put_line( '-----' );
      
      
      
      l_lineno := l_lineno + 1;
      l_columnno := 1;
      l_line_complete := false;
      
      
     -- wcordetalii.cd_linie:=l_lineno;
     wacc.ac_date_created:=sysdate();
     wacc.ac_id_file:=pidfisier;
     wacc.ac_created_by:=puser;

        insert into bv_upload_accounts values wacc;
    end if;
  end loop;


delete from bv_upload_acc_clob a where a.bv_id=pidfisier;


update bv_upload_accounts_file a set a.bv_lines=(select count(*) from bv_upload_accounts b where b.ac_id_file=pidfisier), a.bv_status=1
where a.bv_id=pidfisier;

select bv_file_name into num from bv_upload_accounts_file where bv_id=pidfisier;
while instr(num,'\')!=0 loop
num:=substr(num,instr(num,'\')+1);
end loop;


update bv_upload_accounts_file a set a.bv_errors=(select count(*) from bv_upload_accounts b where b.ac_id_file=pidfisier and b.ac_message<>'OK')
where a.bv_id=pidfisier;



return 'OK';

exception
 when exceptie then
 rollback;
 return wmesaj;
when others then
 rollback;
 wmesaj:= substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return wmesaj;
 
 

end bv_clob_to_table;
-----------------------------------------------------------------------------------------------------------------------------------------------
FUNCTION lista_statements(pidstatements      in varchar2,     paccount       in varchar2,
                          pdela        in varchar2,     ppanala in varchar2,
                          ppagina  in varchar2,          plang  in varchar2)
RETURN ref_cursor
 is
listacl ref_cursor;
wdatat varchar2(10);
wdataactiv varchar2(10);
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage integer:=0;
widraportare number;
begin

begin
select to_char(today,'dd/mm/yyyy') into wdataactiv from fcbov.sttm_dates where branch_code='300';
exception 
when no_data_found then
wmesaj:=eroare('lipsadataactiva',plang);
raise exceptie;
end;

begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE','RO');
raise exceptie;
end;

     
OPEN listacl FOR  select * from (
select id_lista, account_lista,branch_lista, tipacc_lista, motiv_lista, stmt_number, numefis, stare_lista,balance_i,balance_f,creatde,creatla, rownum idx 
from (
   select id_lista, account_lista,branch_lista, tipacc_lista, motiv_lista, stmt_number, numefis, stare_lista,balance_i,balance_f,creatde,creatla
   from (select    bv_id id_lista, 
              bv_process, 
              bv_account_number account_lista, 
              bv_branch branch_lista, 
              bv_account_type tipacc_lista, 
              bv_stmt_reason motiv_lista, 
              bv_stmt_number stmt_number, 
              bv_file_name numefis, 
              case bv_status when '1' then 'Initiated' when '2' then 'In processing' else 'Completed' end stare_lista, 
              bv_date_from, 
              bv_date_to, 
              bv_created_by creatde, 
              to_char(bv_date_created,'dd/mm/yyyy hh24:mi:ss') creatla, 
              bv_file_path, 
              bv_errors_number, 
              bv_initial_balance balance_i, 
              bv_final_balance balance_f
   from bv_statements 
   where
   (1=1)
   and (pidstatements is null or bv_id=to_number(pidstatements))
  -- and   to_date(bv_date_from,'dd/mm/yyyy') >= to_date(pdela, 'dd/mm/yyyy') 
   --and  to_date(bv_date_to,'dd/mm/yyyy') <= to_date(ppanala,'dd/mm/yyyy')
   and   bv_date_from >= to_date(pdela, 'dd/mm/yyyy')
   and  bv_date_to <= to_date(ppanala,'dd/mm/yyyy')
   and (paccount is null  or bv_account_number=paccount ) 
   order by bv_id
   )) )
   where idx >= wmaxperpage*(ppagina-1)+1
     and idx <= wmaxperpage*ppagina;  



RETURN listacl;


exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
 return listacl;

end lista_statements;
-----------------------------------------------------------------------------------------------------------------------------------------------
FUNCTION lista_statements_charges(pidstatements      in varchar2,     paccount       in varchar2,
                          pdela        in varchar2, ppanala in varchar2,
                          ppagina  in varchar2,          plang  in varchar2)
RETURN ref_cursor
 is
listacl ref_cursor;
wdatat varchar2(10);
wdataactiv varchar2(10);
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage integer:=0;
widraportare number;
begin

begin
select to_char(today,'dd/mm/yyyy') into wdataactiv from fcbov.sttm_dates where branch_code='300';
exception 
when no_data_found then
wmesaj:=eroare('lipsadataactiva',plang);
raise exceptie;
end;

begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE','RO');
raise exceptie;
end;

     
OPEN listacl FOR  select * from (
select id_lista, chg_id, chg_stmt_process, account_lista,branch_lista, tipacc_lista, acc_ccy_lista, stmt_number,stmt_date, chg_date, stare_lista,chg_ccy,chg_amount,chg_cr_gl,chg_trn_code,chg_nar,creatde,creatla, rownum idx 
from (
   select id_lista, chg_id, chg_stmt_process ,account_lista,branch_lista, tipacc_lista, acc_ccy_lista, stmt_number,stmt_date, chg_date, stare_lista,chg_ccy,chg_amount,chg_cr_gl,chg_trn_code,chg_nar,creatde,creatla
   from (select stmt_id id_lista, 
              chg_stmt_process, 
              account_number account_lista, 
              branch branch_lista, 
              acc_type tipacc_lista, 
              acc_ccy acc_ccy_lista, 
              stmt_number stmt_number, 
              chg_id,
              to_char(stmt_date, 'dd/mm/yyyy') stmt_date,
              to_char(chg_date, 'dd/mm/yyyy') chg_date, 
              case chg_status when 'U' then 'U' when 'P' then 'P' end stare_lista, 
             -- bv_date_from, 
             -- bv_date_to, 
              chg_created_by creatde, 
              to_char(chg_date_created,'dd/mm/yyyy hh24:mi:ss') creatla, 
             -- bv_file_path, 
             -- bv_errors_number, 
              chg_ccy chg_ccy, 
              chg_amount chg_amount,
              chg_cr_gl chg_cr_gl,
              chg_trn_code chg_trn_code,
              chg_narrative chg_nar
   from bv_stmt_charges
   where
   (1=1)
   and (pidstatements is null or stmt_id=to_number(pidstatements))
  -- and   to_date(bv_date_from,'dd/mm/yyyy') >= to_date(pdela, 'dd/mm/yyyy') 
   --and  to_date(bv_date_to,'dd/mm/yyyy') <= to_date(ppanala,'dd/mm/yyyy')
   --and   bv_date_from >= to_date(pdela, 'dd/mm/yyyy')
   --and  bv_date_to <= to_date(ppanala,'dd/mm/yyyy')
   and chg_date >= to_date(pdela,'dd/mm/yyyy')
   and chg_date <= to_date(ppanala, 'dd/mm/yyyy')
   and (paccount is null  or account_number=paccount ) 
   order by chg_id
   )) )
   where idx >= wmaxperpage*(ppagina-1)+1
     and idx <= wmaxperpage*ppagina;  



RETURN listacl;


exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
 return listacl;

end lista_statements_charges;
-------------------------------------------------------------------------
FUNCTION lista_corona_param_load_header(pdata in varchar2,ppag in varchar2, plang in varchar2)
RETURN ref_cursor
 is


listacl ref_cursor;
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage number(4);

begin

--max per page
begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE',plang);
raise exceptie;
end;
--select date

OPEN listacl FOR select * from(
     select t.*,rownum idx from(select id, 
      file_name, 
      description, 
      case status when '1' then 'Active' else 'Inactive' end status, 
      lines, 
      date_created, 
      created_by, 
      errors, 
      to_char(start_date,'dd/mm/yyyy'), 
      to_char(end_date,'dd/mm/yyyy')
       from CORONA_PARAM_LOAD_HEADER
      where(--afisare fisierele de parametri care au fost active la o anumita data, daca data nu este prezenta afiseaza tot
             pdata IS NULL or (to_date(pdata,'dd/mm/yyyy')>=start_date AND (end_date IS NULL OR end_date >=to_date(pdata,'dd/mm/yyyy')) )       
      )
      order by start_date desc,id desc) t
      )where idx >= wmaxperpage*(ppag-1)+1
      and idx <= wmaxperpage*ppag;
      
RETURN listacl;

exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
return listacl;


end lista_corona_param_load_header;
--listeaza continutul unui fisier
FUNCTION lista_corona_param_files(pidfisier in varchar2)--cand da click pe detalii se da idul
RETURN ref_cursor
 is
listacl ref_cursor;
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);

begin
  
--select
OPEN listacl FOR select * from(
       select id,id_file,export_type,file_name,account_number,message,case status when '1' then 'Active' else 'Inactive' end Status,      to_char(start_date,'dd/mm/yyyy'), 
      to_char(end_date,'dd/mm/yyyy'),continut
       from(select id,id_file,export_type,file_name,account_number,message,status,start_date,end_date,
       account_number||'|'||file_name||'|'||export_type continut
        from CORONA_PARAM_FILES_DETAILS WHERE(1=1) and id_file=to_number(pidfisier)--cheie straina
       order by id asc,message desc
       ));
RETURN listacl;


exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
 return listacl;

end lista_corona_param_files;
--Functie care insereaza in corona_param_files detaliile unui fisier
function corona_param_clob_to_table
(
 pidcoronaloadheader in number
)
return varchar2
is
exceptie exception;

  wmesaj varchar2(4000);
  p_clob clob;--fisierul
  p_delim constant char(1) :=chr(124);--pipe separator era char(9) adica tab space
  p_optionally_enclosed varchar2(1) default '"';
  --
  CARRIAGE_RETURN constant char(1) := chr(13);
  LINE_FEED constant char(1) := chr(10);
  --
  l_char char(1);
  l_lookahead char(1);
  l_pos number := 0;--variabila aux loop
  l_token varchar2(32767) := null;
  l_token_complete boolean := false;
  l_line_complete boolean := false;
  l_new_token boolean := true;
  l_enclosed boolean := false;
  --
  l_lineno number := 1;
  l_columnno number := 1;
  
  wcont varchar2(255);
  wcount number;
  sqlstmt varchar2(4000);


  wcorona_load_header corona_param_load_header%rowtype;--fisierul uploadat
  wcorona_detalii corona_param_files_details%rowtype;-- continut fisier
  wfilename varchar2(255);
  waccountnumber varchar2(255);
  wexporttype varchar2(255);
  wauxv varchar2(255);
  wcorona_detalii_temp corona_param_files_details%rowtype;
  num varchar2(100);
  nrerrors number:=0;
  nrline number:=1;



begin

--### GET CLOB
begin
   select  a.corona_file into p_clob from corona_param_clob a
   where a.id=pidcoronaloadheader;
   exception
   when no_data_found then
   wmesaj:='Error , no file with id: '||pidcoronaloadheader||' found';
   return wmesaj;
end;

if dbms_lob.getLength( p_clob ) = 0 then
 wmesaj:='Uploaded file is empty, and is not accepted!';
 return wmesaj;
end if;
--

--### GET row fisier uploadat din load_header
begin
  select * into wcorona_load_header from corona_param_load_header where id=pidcoronaloadheader;
  exception
  when no_data_found then
  wmesaj:='No entry found in corona_param_load_header where id is: ' || pidcoronaloadheader;
  return wmesaj;
end;
--###Verificare daca exista detalii deja pentru un fisier
begin
  select * into wcorona_detalii from corona_param_files_details a
  where a.id_file=wcorona_load_header.id and rownum=1;
  wmesaj:='Entries already exist for id: '|| pidcoronaloadheader ||' in corona_param_files_details';
  return wmesaj;
  exception
  when no_data_found then
  null;
end;
--
 --end date la precedentu e new date-1 de la asta nou
--###Inactiveaza fisierele anterioare si seteaza end date la ultimul
update corona_param_load_header a set a.status='0',a.end_date=
case when a.start_date > wcorona_load_header.start_date-1 then wcorona_load_header.start_date
  else wcorona_load_header.start_date-1
    end
where a.id <> pidcoronaloadheader and a.end_date IS NULL;
--update precedentul
--update detalii
update corona_param_files_details a set a.status='0', a.end_date=case when a.start_date > wcorona_load_header.start_date-1 then wcorona_load_header.start_date
  else wcorona_load_header.start_date-1
    end
where a.id_file <> pidcoronaloadheader and a.end_date IS NULL;

--### Valori comune la fiecare rand
wcorona_detalii.id_file:=pidcoronaloadheader;
wcorona_detalii.created_by:=wcorona_load_header.created_by;--lafel si la restul sunt 1 la 1 mapate
wcorona_detalii.date_created:=wcorona_load_header.date_created;
wcorona_detalii.status:=wcorona_load_header.status;
wcorona_detalii.start_date:=wcorona_load_header.start_date;
wcorona_detalii.account_number:='**null**';
wcorona_detalii.file_name:='**null**';
wcorona_detalii.export_type:='**null**';
--### LOOP SCRIERE IN DETALII DIN CLOB
loop
    -- increment position index
    l_pos := l_pos + 1;

    -- get next character from clob
    l_char := dbms_lob.substr( p_clob, 1, l_pos);

    -- exit when no more characters to process
    exit when l_char is null or l_pos > dbms_lob.getLength( p_clob );

    -- if first character of new token is optionally enclosed character
    -- note that and skip it and get next character
    if l_new_token and l_char = p_optionally_enclosed then
      l_enclosed := true;
      l_pos := l_pos + 1;
      l_char := dbms_lob.substr( p_clob, 1, l_pos);
    end if;
    l_new_token := false;

    -- get look ahead character
    l_lookahead := dbms_lob.substr( p_clob, 1, l_pos+1 );

    -- inspect character (and lookahead) to determine what to do
    if l_char = p_optionally_enclosed and l_enclosed then

      if l_lookahead = p_optionally_enclosed then
        l_pos := l_pos + 1;
        l_token := l_token || l_lookahead;
      elsif l_lookahead = p_delim then -- la intalnirea deliminatotorului creste index, si se completeaza un token, un token este un cuvant separat dintr-un rand din fisier
        l_pos := l_pos + 1;
        l_token_complete := true;
      else
        l_enclosed := false;
      end if;

    elsif l_char in ( CARRIAGE_RETURN, LINE_FEED ) and NOT l_enclosed then
      l_token_complete := true;
      l_line_complete := true;--cand s-a terminat un rand

      if l_lookahead in ( CARRIAGE_RETURN, LINE_FEED ) then
        l_pos := l_pos + 1;
      end if;

    elsif l_char = p_delim and not l_enclosed then
      l_token_complete := true;

    elsif l_pos = dbms_lob.getLength( p_clob ) then
      l_token := l_token || l_char;
      l_token_complete := true;
      l_line_complete := true;

    else
      l_token := l_token || l_char;
    end if;

    --### PROCESARE TOKEN
    -- process a new token
    if l_token_complete then--### TOKEN ESTE UN WO
      --dbms_output.put_line( 'R' || l_lineno || 'C' || l_columnno || ': ' ||
      --                      nvl(l_token,'**null**') );
      if to_number(l_columnno)=1 then--### ACCOUNT NUMBER
         wcorona_detalii.account_number:=nvl(l_token,'**null**');
      end if;
      if to_number(l_columnno)=2 then--### FILE NAME
       wcorona_detalii.file_name:=nvl(l_token,'**null**');
      end if;
      if to_number(l_columnno)=3 then--### EXPORT TYPE
       wcorona_detalii.export_type:=nvl(l_token,'**null**');--### MOMENTAN ARE DIMENSIUNEA 1 , o sa dea crash
      end if;


      l_columnno := l_columnno + 1;
      l_token := null;
      l_enclosed := false;
      l_new_token := true;
      l_token_complete := false;
      
    end if;

    -- process end-of-line here
    if l_line_complete then --### LINIA COMPLETATA, INSEREAZA RANDUL IN TABEL
      --dbms_output.put_line( '-----' );
      l_lineno := l_lineno + 1;--### CRESTE NUMARUL LINIEI
      l_columnno := 1;
      l_line_complete := false;
      
      --### set the rest of the columns
      wcorona_detalii.id:=CORONA_UPLOAD_FILE_LINES_SQ.Nextval;--todo foloseste acelasi sq 
      wcorona_detalii.line:=nrline;
      nrline:=nrline+1;
      --### todo restul valorilor
                 

      --### PROCESARE ERORI(SETARE COLOANA DE MESAJ)
      nrerrors:=0;
      wcorona_detalii.message:='';
   
      --### Wrong export type
      if wcorona_detalii.export_type NOT IN ('3','1','0','4') then
        --wcorona_detalii.message:=wcorona_detalii.message||'Wrong Export Type'||chr(13)||chr(10);
        wcorona_detalii.message:='Wrong Export Type';
        nrerrors:=nrerrors+1;
      end if;
      
     --### Wrong File name
      wauxv:=null;
      begin
        SELECT PR_VALOARE1_EN INTO wauxv FROM BV_PARAMETRII 
        WHERE PR_NUME='CORONA_FILES' 
        AND PR_VALOARE1_EN||'.DAT'=wcorona_detalii.file_name
        AND ROWNUM=1;
      exception
        when no_data_found then
          wcorona_detalii.message:='Wrong File Name';
          nrerrors:=nrerrors+1;
      end;
   
         
      --### WRONG ACCOUNT NUMBER
      begin
      select a.cust_ac_no  into wcont from fcbov.sttm_cust_account a
      where a.cust_ac_no = wcorona_detalii.account_number;
      exception
      when no_data_found then
      --wcorona_detalii.message:=wcorona_detalii.message||'Wrong Account'||chr(13)||chr(10);(sa se vada toate erorile una sub alta)
      wcorona_detalii.message:='Wrong Account';
      nrerrors:=nrerrors+1;
      end;
      --### DUPLICATE ACCOUNT NUMBER
      if wcorona_detalii.account_number <> '**null**' then
        begin
        select a.account_number into wcont from corona_param_files_details a where a.account_number=wcorona_detalii.account_number and a.file_name <> wcorona_detalii.file_name and a.id_file=pidcoronaloadheader and ROWNUM = 1;
        if SQL%FOUND THEN
          --RAISE exceptie;
                wcorona_detalii.message:='Already exists';
                nrerrors:=nrerrors+1;
        end if;
        exception
        when no_data_found then
          --### e bine no duplicates
          NULL;
        end;
      end if;
      --###
      
     
      --### END OF PROCESARE ERORI
       if nrerrors = 0 then
               --wcorona_detalii.message:=wcorona_detalii.message||'OK';
               wcorona_detalii.message:='OK';
        end if;
     
      --### INSERARE RAND DETALII
      insert into corona_param_files_details values wcorona_detalii;--inserare rand in tabel de detalii
      
      --### RESETARE VALORI DUPA INSERT
      wcorona_detalii.account_number:='**null**';
      wcorona_detalii.file_name:='**null**';
      wcorona_detalii.export_type:='**null**';
     end if;

end loop;

--### STERGERE CLOB DUPA CE AU FOST INSERATE DETALIILE (Clob e stocat temporar)
delete from corona_param_clob  a where a.id=pidcoronaloadheader;


--### UPDATE NR DE LINII 
update  corona_param_load_header a set a.lines=(select count(*) from corona_param_files_details b where b.id_file=pidcoronaloadheader)
where a.id=pidcoronaloadheader;

--NR erori
update corona_param_load_header a set a.errors=(select count(*) from corona_param_files_details b where b.id_file=pidcoronaloadheader and b.message<>'OK')
where a.id=pidcoronaloadheader;

  
sqlstmt:='truncate table corona_param_files';
execute immediate sqlstmt;


INSERT INTO corona_param_files(export_type,file_name,account_number,created_by,date_created) SELECT a.export_type,a.file_name,a.account_number,a.created_by,a.date_created FROM CORONA_PARAM_FILES_DETAILS a
WHERE a.message='OK' and a.id_file=pidcoronaloadheader
ORDER BY a.id asc; --toata verificarea asta ca sa nu insereze header daca exista in tabelul clean


return 'OK';
--return wmesaj;

exception
 when exceptie then
 rollback;
   wmesaj:='Duplicate account number:'||wcorona_detalii.account_number;
 return wmesaj;
 --Valoare eronata
 when value_error then
  rollback;
  wmesaj:='Wrong field format! Value: '||l_token||' Row: '||nrline;
  return wmesaj;
  --Cheie primara
  WHEN DUP_VAL_ON_INDEX THEN
  rollback;
  wmesaj:='Unique key violation! Value: '||l_token||' Row: '||nrline;
  return wmesaj;
  when others then
 rollback;
 wmesaj:= substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return wmesaj;

end corona_param_clob_to_table;
---------------------------------------------------------------------------------------------------------------------------------------
/*---------------------------------------------

--### Incarcare in ACC_CLASS_PARAM

---------------------------------------------------------------------------------------------------------------------------------------
FUNCTION lista_acc_class_param_file(pdata in varchar2,ppag in varchar2, plang in varchar2)
RETURN ref_cursor
 is

listacl ref_cursor;
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage number(4);

begin

begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE',plang);
raise exceptie;
end;

--select date
OPEN listacl FOR select * from(
     select t.*,rownum idx from(select id, 
      file_name, 
      case status when '1' then 'Active' else 'Innactive' end status, 
      lines, 
      date_created, 
      created_by, 
      errors,
      description,
      to_char(bank_date,'dd/mm/yyyy')
       from BV_ACC_CLASS_PARAM_FILE
       WHERE pdata IS NULL OR bank_date=to_date(pdata,'dd/mm/yyyy')
      order by status asc,id desc) t
      )where idx >= wmaxperpage*(ppag-1)+1
      and idx <= wmaxperpage*ppag;
      
RETURN listacl;

exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
return listacl;

end lista_acc_class_param_file;
-----------------------------------------------------------------------------------------------------------

FUNCTION lista_acc_class_param(pidfisier in varchar2)--## Fisierul parinte
RETURN ref_cursor
 is
listacl ref_cursor;
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);

begin
  
--select
OPEN listacl FOR select * from(
       select id,id_file,line,ACCOUNT_CLASS,ACCOUNT_TYPE,STMT_TRNNO_LIMIT,message,case status when '1' then 'Active' else 'Innactive' end Status
       ,continut
       from(select id,id_file,line,account_class,account_type,stmt_trnno_limit,message,status,
       account_class||'|'||account_type||'|'||stmt_trnno_limit continut
        from BV_ACC_CLASS_PARAM_DETAILS WHERE(1=1) and id_file=to_number(pidfisier)--cheie straina
       order by id asc
       ));
RETURN listacl;


exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
 return listacl;

end lista_acc_class_param;
----------------------------------------------------------------------------------------------------------------
function acc_class_param_clob_to_table
(
 pidaccclassparamfile in number --### Idul fiserului deja inserat in param_file (Acum i se insereaza continutul)
)
return varchar2
is
exceptie exception;

  wmesaj varchar2(4000);
  p_clob clob;--fisierul
  p_delim constant char(1) :=chr(124);--pipe separator
  p_optionally_enclosed varchar2(1) default '"';
  --
  CARRIAGE_RETURN constant char(1) := chr(13);
  LINE_FEED constant char(1) := chr(10);
  --
  l_char char(1);
  l_lookahead char(1);
  l_pos number := 0;
  l_token varchar2(32767) := null;
  l_token_complete boolean := false;
  l_line_complete boolean := false;
  l_new_token boolean := true;
  l_enclosed boolean := false;
  --
  l_lineno number := 1;
  l_columnno number := 1;
  
  wcount number;
  waccount_class varchar2(255);

  sqlstmt varchar2(4000);
  wacc_class_param_file bv_acc_class_param_file%rowtype;--fisierul uploadat
  wacc_class_param_detalii bv_acc_class_param_details%rowtype;--continut fisier
  waccountclass varchar2(6);
  waccounttype varchar2(10);
  wstmt_trnno_limit number;

  wacc_class_param_detalii_temp bv_acc_class_param_details%rowtype;
  num varchar2(100);
  nrerrors number:=0;
  nrline number:=1;


begin

--### GET CLOB
begin
   select  a.param_file into p_clob from BV_ACC_CLASS_PARAM_CLOB a
   where a.id=pidaccclassparamfile;
   exception
   when no_data_found then
   wmesaj:='Error , no file with id: '||pidaccclassparamfile||' found';
   return wmesaj;
end;

if dbms_lob.getLength( p_clob ) = 0 then
 wmesaj:='Uploaded file is empty, and is not accepted!';
 return wmesaj;
end if;
--

--### GET row fisier uploadat din load_header
begin
  select * into wacc_class_param_file from BV_ACC_CLASS_PARAM_FILE where id=pidaccclassparamfile;
  exception
  when no_data_found then
  wmesaj:='No entry found in BV_ACC_CLASS_PARAM_FILE where id is: ' || pidaccclassparamfile;
  return wmesaj;
end;
--###Verificare daca exista detalii deja pentru un fisier
begin
  select * into wacc_class_param_detalii from BV_ACC_CLASS_PARAM_DETAILS a
  where a.id_file=wacc_class_param_file.id and rownum=1;
  wmesaj:='Entries allready exist for id: '|| pidaccclassparamfile ||' in bv_acc_class_param_details';
  return wmesaj;
  exception
  when no_data_found then
  null;
end;
--

--###Inactiveaza fisierele anterioare ( LE FACE PE TOATE PRECEDENTE INACTIVE )
update BV_ACC_CLASS_PARAM_FILE a set a.status='0'
where a.id <> pidaccclassparamfile;

--update detalii
update BV_ACC_CLASS_PARAM_DETAILS a set a.status='0'
where a.id_file <> pidaccclassparamfile;


--### Valori comune la fiecare rand
wacc_class_param_detalii.id_file:=pidaccclassparamfile;
wacc_class_param_detalii.created_by:=wacc_class_param_file.created_by;
wacc_class_param_detalii.date_created:=wacc_class_param_file.date_created;
wacc_class_param_detalii.status:=wacc_class_param_file.status;
wacc_class_param_detalii.account_class:='**null**';
wacc_class_param_detalii.account_type:='**null**';
wacc_class_param_detalii.stmt_trnno_limit:='**null**';
--### LOOP SCRIERE IN DETALII DIN CLOB
loop
    -- increment position index
    l_pos := l_pos + 1;

    -- get next character from clob
    l_char := dbms_lob.substr( p_clob, 1, l_pos);

    -- exit when no more characters to process
    exit when l_char is null or l_pos > dbms_lob.getLength( p_clob );

    -- if first character of new token is optionally enclosed character
    -- note that and skip it and get next character
    if l_new_token and l_char = p_optionally_enclosed then
      l_enclosed := true;
      l_pos := l_pos + 1;
      l_char := dbms_lob.substr( p_clob, 1, l_pos);
    end if;
    l_new_token := false;

    -- get look ahead character
    l_lookahead := dbms_lob.substr( p_clob, 1, l_pos+1 );

    -- inspect character (and lookahead) to determine what to do
    if l_char = p_optionally_enclosed and l_enclosed then

      if l_lookahead = p_optionally_enclosed then
        l_pos := l_pos + 1;
        l_token := l_token || l_lookahead;
      elsif l_lookahead = p_delim then -- la intalnirea deliminatotorului creste index, si se completeaza un token, un token este un cuvant separat dintr-un rand din fisier
        l_pos := l_pos + 1;
        l_token_complete := true;
      else
        l_enclosed := false;
      end if;

    elsif l_char in ( CARRIAGE_RETURN, LINE_FEED ) and NOT l_enclosed then
      l_token_complete := true;
      l_line_complete := true;--cand s-a terminat un rand

      if l_lookahead in ( CARRIAGE_RETURN, LINE_FEED ) then
        l_pos := l_pos + 1;
      end if;

    elsif l_char = p_delim and not l_enclosed then
      l_token_complete := true;

    elsif l_pos = dbms_lob.getLength( p_clob ) then
      l_token := l_token || l_char;
      l_token_complete := true;
      l_line_complete := true;

    else
      l_token := l_token || l_char;
    end if;

    --### PROCESARE TOKEN
    -- process a new token
    if l_token_complete then
      if to_number(l_columnno)=1 then
         wacc_class_param_detalii.account_class:=nvl(l_token,'**null**');
      end if;
      if to_number(l_columnno)=2 then
       wacc_class_param_detalii.account_type:=nvl(l_token,'**null**');
      end if;
      if to_number(l_columnno)=3 then
       wacc_class_param_detalii.stmt_trnno_limit:=nvl(l_token,'**null**');
      end if;


      l_columnno := l_columnno + 1;
      l_token := null;
      l_enclosed := false;
      l_new_token := true;
      l_token_complete := false;
      
    end if;

    -- process end-of-line here
    if l_line_complete then --### LINIA COMPLETATA, INSEREAZA RANDUL IN TABEL
      --dbms_output.put_line( '-----' );
      l_lineno := l_lineno + 1;--### CRESTE NUMARUL LINIEI
      l_columnno := 1;
      l_line_complete := false;
      
      --### set the rest of the columns
      wacc_class_param_detalii.id:=ACC_CLASS_PARAM_FILE_LINES_SQ.Nextval;
      wacc_class_param_detalii.line:=nrline;
      nrline:=nrline+1;                 

      --### PROCESARE ERORI ( SE VERIFICA SI DIMENSIUNILE ETC SA FIE BINE INSERATE IN TABELUL _CLEAN )
      nrerrors:=0;
      wacc_class_param_detalii.message:='';

      --### Wrong stmt_trnno_limit (!! E number coloana asta)
      begin 
        if to_number(wacc_class_param_detalii.stmt_trnno_limit) < 0 then
              wacc_class_param_detalii.message:='Wrong stmt_trnno_limit';
              nrerrors:=nrerrors+1;
         end if;
      EXCEPTION
        WHEN value_error THEN
           wacc_class_param_detalii.message:='Wrong stmt_trnno_limit';
          nrerrors:=nrerrors+1;
      end;
      
      --### Wrong Account type
      if wacc_class_param_detalii.account_type NOT IN ('Casa', 'Loan', 'TD') then
        wacc_class_param_detalii.message:='Wrong account_type';
        nrerrors:=nrerrors+1;
      end if;
      
         
      --### WRONG Account class (TODO) ( DE NECOMENTANT )
     /* Select count(account_class) into wcount from fcbov.sttm_account_class 
      where account_class=wacc_class_param_detalii.account_class;
      
      if wcount=0 then
        wacc_class_param_detalii.message:='Wrong account_class';
        nrerrors:=nrerrors+1;
      end if;* /
     begin
        select account_class into waccount_class from fcbov.sttm_account_class
        where account_class=wacc_class_param_detalii.account_class;
        exception
          when no_data_found then
            wacc_class_param_detalii.message:='Wrong account_class';
            nrerrors:=nrerrors+1;
           when too_many_rows then
              null;                   
      end;
     
      wcount:=0;
      
      
      /*begin
      select a.cust_ac_no  into wcont from fcbov.sttm_cust_account a
      where a.cust_ac_no = wcorona_detalii.account_number;
      exception
      when no_data_found then
      wcorona_detalii.message:='Wrong Account';
      nrerrors:=nrerrors+1;
      end;* /
      
      --### OTHER ERRORS (TODO)
      
     
      --### END OF PROCESARE ERORI
       if nrerrors = 0 then
               wacc_class_param_detalii.message:='OK';
        end if;

      
      --### INSERARE RAND DETALII
      insert into BV_ACC_CLASS_PARAM_DETAILS values wacc_class_param_detalii;--inserare rand in tabel de detalii
      
      --### RESETARE VALORI DUPA INSERT
      wacc_class_param_detalii.account_class:='**null**';
      wacc_class_param_detalii.account_type:='**null**';
      wacc_class_param_detalii.stmt_trnno_limit:='**null**';

     end if;

end loop;

--### STERGERE CLOB DUPA CE AU FOST INSERATE DETALIILE (Clob e stocat temporar)
delete from BV_ACC_CLASS_PARAM_CLOB  a where a.id=pidaccclassparamfile;


update  BV_ACC_CLASS_PARAM_FILE a set a.lines=(select count(*) from BV_ACC_CLASS_PARAM_DETAILS b where b.id_file=pidaccclassparamfile)
where a.id=pidaccclassparamfile;


update BV_ACC_CLASS_PARAM_FILE a set a.errors=(select count(*) from BV_ACC_CLASS_PARAM_DETAILS b where b.id_file=pidaccclassparamfile and b.message<>'OK')
where a.id=pidaccclassparamfile;


--### TRUNCATE SI INSERARE IN TABEL CURAT DACA NU SUNT ERORI IN AFARA DE HEADER

SELECT count(*) into wcount from BV_ACC_CLASS_PARAM_DETAILS a 
WHERE UPPER(a.account_class) <> 'ACCOUNT_CLASS' AND UPPER(a.account_type) <> 'ACCOUNT_TYPE'
AND UPPER(a.stmt_trnno_limit) <> 'TRNNO_LIMIT' AND a.message<>'OK' AND a.id_file=pidaccclassparamfile;
--### daca sunt 0 erori, header nu e luat in considerare ca erroare daca exista, insereaza in tabelul curat

--### Sa il goleasca la fiecare incarcare de fisiere
sqlstmt:='truncate table bv_acc_class_param';--### ACESTA ESTE TABELUL CURAT
execute immediate sqlstmt;

if wcount =0 then
  
--todo insert to_number de strnolimit
INSERT INTO bv_acc_class_param(account_class,account_type,stmt_trnno_limit,created_by,date_created) SELECT a.account_class,a.account_type,to_number(a.stmt_trnno_limit),a.created_by,a.date_created FROM BV_ACC_CLASS_PARAM_DETAILS a
WHERE UPPER(a.account_class) <> 'ACCOUNT_CLASS' AND UPPER(a.account_type) <> 'ACCOUNT_TYPE'
AND UPPER(a.stmt_trnno_limit) <> 'TRNNO_LIMIT' AND a.id_file=pidaccclassparamfile
ORDER BY a.id asc; --toata verificarea asta ca sa nu insereze header daca exista in tabelul clean
  
end if;



return 'OK';
--return wmesaj;

exception
 when exceptie then
 rollback;
 return wmesaj;
when value_error then
  rollback;
  wmesaj:='Wrong field format! Value: '||l_token||' Row: '||nrline;
  return wmesaj;
when others then
 rollback;
 wmesaj:= substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return wmesaj;
end acc_class_param_clob_to_table;

*/
---------------------------------------------------------------------------------------------------------------
FUNCTION lista_procese_corona(pdata in varchar2,ppag in varchar2, plang in varchar2,pprtype in number)
RETURN ref_cursor
 is
--pdata=data imput cautare

listacl ref_cursor;--returneaza un cursor
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage number(4);

begin

--max per page
begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE',plang);
raise exceptie;
end;
--select date

OPEN listacl FOR select * from(
     select t.*,rownum idx from(select pr_id, 
      pr_type, 
 case when pr_status=1 then 'Initiated' when pr_status=2 then 'In processing' when pr_status=3 then 'PLSQL Pkg Done' when pr_status=4 then 'Java Class Started' else 'Completed' end status,      to_char(pr_bank_date,'dd/mm/yyyy'), --pdate
      pr_errors,
      to_char(pr_started,'dd/mm/yyyy hh24:mi:ss'),
      to_char(pr_ended,'dd/mm/yyyy hh24:mi:ss'),
      pr_reason,
      pr_branch,
      pr_run_type
      from BV_PROCESSES
      where(
             pdata IS NULL or (to_date(pdata,'dd/mm/yyyy')=pr_bank_date )      
      ) AND pr_type=pprtype
      order by  pr_status,pr_id desc) t
      )where idx >= wmaxperpage*(ppag-1)+1
      and idx <= wmaxperpage*ppag;
      
RETURN listacl;

exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
return listacl;


end lista_procese_corona;
-----------------------------------------------------------------------------------------------------
FUNCTION lista_procese_fw(pdata in varchar2,ppag in varchar2, plang in varchar2)
RETURN ref_cursor --procese de tip 5,6,7,8,9
 is
--pdata=data imput cautare

listacl ref_cursor;
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage number(4);
begin

--max per page
begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE',plang);
raise exceptie;
end;
--select date
OPEN listacl FOR select * from(
     select t.*,rownum idx from(select pr_id, 
      case when pr_type=5 then 'New Forward Contracts Bank (R001 XT)' when pr_type=6 then 'New Forward Contracts Customer (R001 XT)' when pr_type=7 then 'Market to Market Revaluation (R002)' when pr_type=8 then 'New Forward Contracts Utilisations (R001 MX)' when pr_type=9 then 'Collateral Update (R003)' end, 
       case when pr_status=1 then 'Initiated' when pr_status=2 then 'In processing' when pr_status=3 then 'PLSQL Pkg Done' when pr_status=4 then 'Java Class Started' else 'Completed' end status,
      to_char(pr_bank_date,'dd/mm/yyyy'), --pdate
      pr_errors,
      to_char(pr_started,'dd/mm/yyyy hh24:mi:ss'),
      to_char(pr_ended,'dd/mm/yyyy hh24:mi:ss'),
      pr_reason,
      pr_branch,
      pr_run_type
      from BV_PROCESSES
      where(
             pdata IS NULL or (to_date(pdata,'dd/mm/yyyy')=pr_bank_date )      
      ) AND pr_type IN (5,6,7,8,9)
      order by pr_status, pr_id desc) t
      )where idx >= wmaxperpage*(ppag-1)+1
      and idx <= wmaxperpage*ppag;
      
RETURN listacl;

exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
return listacl;


end lista_procese_fw;
-----------------------------------------------------------------------------------------------------

FUNCTION lista_account_class(sircautare in varchar2,
cod in varchar2,pdata in varchar2, plang in varchar2,ppagina varchar2)
RETURN ref_cursor
 is
listacl ref_cursor;
wdatat varchar2(10);
wdataactiv varchar2(10);
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage integer :=0;
begin

if pdata is not null then
 if length(pdata) <> '10' then 
  wmesaj:=eroare('formatdata',plang);
  raise exceptie;
 end if;
 wdatat:=pdata;
 if not checkdate(wdatat) then
  wmesaj:=eroare('formatdata',plang);
  raise exceptie;
 end if;
end if;



begin
select to_char(today,'dd/mm/yyyy') into wdataactiv from fcbov.sttm_dates where branch_code='300';
exception 
when no_data_found then
wmesaj:=eroare('lipsadataactiva',plang);
raise exceptie;
end;

begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE','RO');
raise exceptie;
end;


-- am facut perioada activa

if pdata is null or length(pdata)=0 or to_date(pdata,'dd/mm/yyyy') >= to_date(wdataactiv,'dd/mm/yyyy') then
 OPEN listacl FOR  select * from (
   select a.id,a.account_class, a.description,
                                      to_char(a.start_date,'dd/mm/yyyy'),
                                      to_char(a.end_date,'dd/mm/yyyy'),
                                      case when status=1 then 'Activ' else 'Inactiv' end,
                                      rownum idx
   from bv_fees_account_classes a
   where
    ((sircautare='TOT' or upper(trim(a.account_class)) like upper(trim(sircautare)))
     and (cod='TOT' or to_char(a.id) like cod)
     --and status=1
     )
    order by status desc,a.account_class,a.id desc)
    where (idx >= wmaxperpage*(ppagina-1)+1 and idx <= wmaxperpage*ppagina);
  RETURN listacl;
else
 OPEN listacl FOR  select * from (
   select a.id,a.account_class, a.description,
                                      to_char(a.start_date,'dd/mm/yyyy'),
                                      to_char(a.end_date,'dd/mm/yyyy'),
                                      case when status=1 then 'Activ' else 'Inactiv' end,
                                      rownum idx
   from bv_fees_account_classes a
   where
    a.start_date<= pdata and (a.end_date is null or a.end_date >= pdata) and
        ((sircautare='TOT' or upper(trim(a.account_class)) like upper(trim(sircautare)))
     and (cod='TOT' or to_char(a.id) like cod)) 
    order by status desc,a.account_class,a.id desc)
    where (idx >= wmaxperpage*(ppagina-1)+1 and idx <= wmaxperpage*ppagina);
  RETURN listacl;

end if;

exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
 return listacl;
end lista_account_class;

------------------------------------------------------------------------------------------------------
FUNCTION lista_acc_class_trn_lim(pdata in varchar2,paccount_class in varchar2,ppag in varchar2, plang in varchar2)
RETURN ref_cursor
 is

listacl ref_cursor;
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage number(4);

begin

begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE',plang);
raise exceptie;
end;

--select date
OPEN listacl FOR select * from(
     select t.*,rownum idx from(select id, 
      account_class,
      STMT_TRNNO_LIMIT,
      STMT_FREQ,
      DAY_IN_MONTH,
      to_char(start_date,'dd/mm/yyyy'),
      to_char(end_date,'dd/mm/yyyy'),
      description,
      case when status=1 then 'Activ' else 'Inactiv' end
       from BV_TRN_LIMIT_PARAMS
       WHERE(1=1)
       and (pdata IS NULL OR start_date=to_date(pdata,'dd/mm/yyyy'))
       and (paccount_class is NULL or account_class=paccount_class)
      order by status desc, account_class,id desc) t
      )where idx >= wmaxperpage*(ppag-1)+1
      and idx <= wmaxperpage*ppag;
     
RETURN listacl;

exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
return listacl;

end lista_acc_class_trn_lim;

--
FUNCTION lista_templates(pid in varchar2,pdesc in varchar2,ppag in varchar2, plang in varchar2)
RETURN ref_cursor
 is

listacl ref_cursor;
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage number(4);

begin

begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE',plang);
raise exceptie;
end;

--select date
OPEN listacl FOR select * from(
     select t.*,rownum idx from(select tmpl_id, 
        tmpl_description, 
        tmpl_details1, 
        tmpl_details2,  
        tmpl_details3, 
        tmpl_details4,  
        tmpl_details5, 
        tmpl_details6, 
        tmpl_details7, 
        tmpl_details8
       from bv_templates
       WHERE(1=1)
       and (pdesc is NULL or pdesc=tmpl_description)
      order by tmpl_id) t
      )where idx >= wmaxperpage*(ppag-1)+1
      and idx <= wmaxperpage*ppag;
     
RETURN listacl;

exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
return listacl;

end lista_templates;
--
FUNCTION lista_tmpl_det(pdata in varchar2,ptrn_code in varchar2,ptmpl_desc in varchar2,ppag in varchar2, plang in varchar2)
RETURN ref_cursor
 is

listacl ref_cursor;
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage number(4);

begin

begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE',plang);
raise exceptie;
end;

--select date
OPEN listacl FOR select * from(
     select t.*,rownum idx from(select tmpldet_id,tmpldet_trn_code,
     trn_desc,tmpl_description
      ,case when tmpldet_status=1 then 'Activ' else 'Inactiv' end,
      tmpldet_start_date,tmpldet_end_date,b.tmpl_id
      FROM (BV_TEMPLATE_DETAILS a 
      INNER JOIN BV_TEMPLATES b ON a.tmpldet_template_id=b.tmpl_id) 
      LEFT JOIN fcbov.sttm_trn_code c ON c.trn_code=a.tmpldet_trn_code
       WHERE(1=1)
       and (pdata IS NULL OR tmpldet_start_date=to_date(pdata,'dd/mm/yyyy'))
       and (ptrn_code is NULL or tmpldet_trn_code=ptrn_code)
       and (ptmpl_desc is NULL or tmpl_description=ptmpl_desc)
      order by tmpldet_status desc,tmpl_id,tmpldet_trn_code) t
      )where idx >= wmaxperpage*(ppag-1)+1
      and idx <= wmaxperpage*ppag;
     
RETURN listacl;

exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
return listacl;

end lista_tmpl_det;
----------------------------------------
FUNCTION lista_procese_fee(pdata in varchar2,ppag in varchar2, plang in varchar2)
RETURN ref_cursor
 is
--pdata=data imput cautare

listacl ref_cursor;--returneaza un cursor
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage number(4);

begin

--max per page
begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE',plang);
raise exceptie;
end;
--select date

OPEN listacl FOR select * from(
     select t.*,rownum idx from(select pr_id, 
      --pr_type, 
      case when pr_status=1 then 'Initiated' when pr_status=2 then 'In processing' when pr_status=3 then 'PLSQL Pkg Done' when pr_status=4 then 'Java Class Started' else 'Completed' end status,      to_char(pr_bank_date,'dd/mm/yyyy'), --pdate
      pr_errors,
      to_char(pr_started,'dd/mm/yyyy hh24:mi:ss'),
      to_char(pr_ended,'dd/mm/yyyy hh24:mi:ss'),
      pr_reason,
      pr_branch,
      pr_run_type,
      pr_cont_adhoc
      from BV_PROCESSES
      where(
             pdata IS NULL or (to_date(pdata,'dd/mm/yyyy')=pr_bank_date )      
      ) AND pr_type=10 --pentru fee
      order by pr_status, pr_id desc) t
      )where idx >= wmaxperpage*(ppag-1)+1
      and idx <= wmaxperpage*ppag;
      
RETURN listacl;

exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
return listacl;


end lista_procese_fee;
----------------------
FUNCTION lista_fee_statements(pidstatements      in varchar2,     paccount       in varchar2,
                          pdela        in varchar2,     ppanala in varchar2,
                          ppagina  in varchar2,          plang  in varchar2)
RETURN ref_cursor
 is
listacl ref_cursor;
wdatat varchar2(10);
wdataactiv varchar2(10);
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage integer:=0;
widraportare number;
begin

begin
select to_char(today,'dd/mm/yyyy') into wdataactiv from fcbov.sttm_dates where branch_code='300';
exception 
when no_data_found then
wmesaj:=eroare('lipsadataactiva',plang);
raise exceptie;
end;

begin
select to_number(pr_valoare1_ro) into wmaxperpage from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE','RO');
raise exceptie;
end;

     
OPEN listacl FOR  select * from (
select id_lista, account_lista,branch_lista, cust_no, ac_desc, stmt_number, numefis, stare_lista,creatde,creatla,fees_process,data_f,data_t, rownum idx 
from (
   select id_lista, account_lista,branch_lista, cust_no, ac_desc, stmt_number, numefis, stare_lista,creatde,creatla,fees_process,data_f,data_t
   from (select    fees_id id_lista, 
              fees_process, 
              account_number account_lista, 
              branch_code branch_lista, 
              cust_no,
              ac_desc,
              --bv_account_type tipacc_lista, 
              --bv_stmt_reason motiv_lista, 
              fees_stmt_number stmt_number, 
              fees_file_name numefis, 
              case status when '1' then 'Initiated' when '2' then 'In processing' else 'Completed' end stare_lista, 
              to_char(date_from,'dd/mm/yyyy') data_f, 
              to_char(date_to,'dd/mm/yyyy') data_t, 
              created_by creatde, 
              to_char(date_created,'dd/mm/yyyy hh:mi:ss') creatla 
              --bv_file_path, 
              --bv_errors_number, 
              --bv_initial_balance balance_i, 
              --bv_final_balance balance_f
   from bv_fees_statements 
   where
   (1=1)
   and (pidstatements is null or fees_id=to_number(pidstatements))
   and   date_from >= to_date(pdela, 'dd/mm/yyyy')
   and  date_to <= to_date(ppanala,'dd/mm/yyyy')
   and (paccount is null  or account_number=paccount ) 
   order by fees_process desc,id_lista,account_lista
   )) )
   where idx >= wmaxperpage*(ppagina-1)+1
     and idx <= wmaxperpage*ppagina;  



RETURN listacl;


exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
 return listacl;

end lista_fee_statements;
----------------------
--------
 FUNCTION lista_procese_utility(pdata in varchar2,ppag in varchar2, plang in varchar2,pprtype in number)
RETURN ref_cursor
 is
--pdata=data imput cautare

listacl ref_cursor;--returneaza un cursor
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage number(4);

begin

--max per page
begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE',plang);
raise exceptie;
end;
--select date

OPEN listacl FOR select * from(
     select t.*,rownum idx from(select pr_id, 
      pr_type, 
       case when pr_status=1 then 'Initiated' when pr_status=2 then 'In processing' when pr_status=3 then 'PLSQL Pkg Done' when pr_status=4 then 'Java Class Started' else 'Completed' end status, 
      to_char(pr_bank_date,'dd/mm/yyyy'), --pdate
      pr_errors,
      to_char(pr_started,'dd/mm/yyyy hh24:mi:ss'),
      to_char(pr_ended,'dd/mm/yyyy hh24:mi:ss'),
      pr_reason,
      pr_branch,
      pr_run_type
      from BV_PROCESSES
      where(
             pdata IS NULL or (to_date(pdata,'dd/mm/yyyy')=pr_bank_date )      
      ) AND pr_type=pprtype
      order by  pr_status,pr_id desc) t
      )where idx >= wmaxperpage*(ppag-1)+1
      and idx <= wmaxperpage*ppag;
      
RETURN listacl;

exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
return listacl;


end lista_procese_utility;
 FUNCTION lista_procese_auditrep(pdata in varchar2,ppag in varchar2, plang in varchar2,pprtype in number)
RETURN ref_cursor
 is
--pdata=data imput cautare

listacl ref_cursor;--returneaza un cursor
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage number(4);

begin

--max per page
begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE',plang);
raise exceptie;
end;
--select date

OPEN listacl FOR select * from(
     select t.*,rownum idx from(select pr_id, 
      pr_type, 
       case when pr_status=1 then 'Initiated' when pr_status=2 then 'In processing' when pr_status=3 then 'PLSQL Pkg Done' when pr_status=4 then 'Java Class Started' else 'Completed' end status, 
      to_char(pr_bank_date,'dd/mm/yyyy'), --pdate
      pr_errors,
      to_char(pr_started,'dd/mm/yyyy hh24:mi:ss'),
      to_char(pr_ended,'dd/mm/yyyy hh24:mi:ss'),
      pr_reason,
      pr_branch,
      pr_run_type
      from BV_PROCESSES
      where(
             pdata IS NULL or (to_date(pdata,'dd/mm/yyyy')=pr_bank_date )      
      ) AND pr_type=pprtype
      order by  pr_status,pr_id desc) t
      )where idx >= wmaxperpage*(ppag-1)+1
      and idx <= wmaxperpage*ppag;
      
RETURN listacl;

exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
return listacl;


end lista_procese_auditrep;

--Pt incarcere exceptie conturi utility
function detalii_to_clean_table_utx
(
  pidfis in number
)
return varchar2
is
exceptie exception;
wmesaj varchar2(4000);
wfile BV_STMT_UTILITY_FILE%ROWTYPE;--fisierul tocmai incarcat

begin

    --Ia fisier
    begin
    select * into wfile from  BV_STMT_UTILITY_FILE a where a.id=pidfis;
    exception
    when no_data_found then
    wmesaj:='Nu am gasit inreg. in  BV_STMT_UTILITY_FILE cu id '|| pidfis;
    return wmesaj;
    end;

      --Inactiveaza restul
      update BV_STMT_UTILITY_FILE a set a.STATUS='0',a.END_DATE=wfile.START_DATE
      where a.id<> pidfis and status<>'0';

      update BV_STMT_UTILITY_FILE_DET a set a.status='0',a.END_DATE=wfile.START_DATE
      where a.FIS_ID<>pidfis and status<>'0';

      update BV_STMT_UTILITY_EXCEPT a set a.STATUS='0',a.END_DATE=wfile.START_DATE
      where a.FIS_ID<>pidfis and status<>'0';


      --SE FAC VERIFICARI
      update BV_STMT_UTILITY_FILE_DET   t
      set t.MESAJ=
      case when  EXISTS (SELECT 1 FROM FCBOV.STTM_CUST_ACCOUNT f where f.cust_ac_no=t.ACCOUNT_NUMBER )
          then 'OK' else 'Invalid ACCOUNT' end
      where t.fis_id=pidfis;
      commit;

    --Update nr linii
      update  BV_STMT_UTILITY_FILE a set a.LINES=(select count(*) from  BV_STMT_UTILITY_FILE_DET b where b.fis_id=pidfis)
      where a.id=pidfis;
      commit;

    --Update pe erori
      update  BV_STMT_UTILITY_FILE a set a.ERRORS=(select count(*) from  BV_STMT_UTILITY_FILE_DET b where b.fis_id=pidfis and b.mesaj <> 'OK')
      where a.id=pidfis;
      commit;


      --inserare in tabel curat
      insert into BV_STMT_UTILITY_EXCEPT(id,
                                         ACCOUNT_NUMBER,
                                         STATUS,
                                         START_DATE,
                                         DATE_CREATED,
                                         CREATED_BY,
                                         FIS_ID)
      Select
      id,t.ACCOUNT_NUMBER,t.STATUS,t.START_DATE,sysdate,t.CREATED_BY,t.FIS_ID
      From BV_STMT_UTILITY_FILE_DET t
      where t.FIS_ID=pidfis and t.MESAJ='OK';
      commit;



      return 'OK';
      --return wmesaj;

      exception
      when exceptie then
      rollback;
      return wmesaj;
      when others then
      rollback;
      wmesaj:= substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
      return wmesaj;
end detalii_to_clean_table_utx;
---------------
FUNCTION lista_det_utx(pidfisier in varchar2)
RETURN ref_cursor
 is
listacl ref_cursor;
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);

begin

--select
OPEN listacl FOR select * from(
        Select to_char(t.LINE,'99999'),t.STATUS,t.MESAJ,t.ACCOUNT_NUMBER
        from BV_STMT_UTILITY_FILE_DET t WHERE(1=1) and t.FIS_ID=to_number(pidfisier)--cheie straina
        order by t.LINE asc
       );
RETURN listacl;

exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
 return listacl;

end lista_det_utx;

-----fisiere
FUNCTION lista_fis_utx(pdata in varchar2,ppag in varchar2)
RETURN ref_cursor
 is
listacl ref_cursor;
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage number(4);

begin


--max per page
begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
wmesaj:=eroare('MAXPERPAGE','EN');
raise exceptie;
end;

--select
OPEN listacl FOR select * from(
       Select t.*,rownum idx from ( Select ID,t.FILE_NAME,t.STATUS,to_char(t.LINES,'999999'),to_char(t.ERRORS,'999999'),
        t.DESCRIPTION,to_char(t.START_DATE,'dd/mm/yyyy')
        from BV_STMT_UTILITY_FILE t WHERE(1=1) and
        pdata IS NULL or (pdata >= to_date(t.start_date,'dd/mm/yyyy') and pdata<=to_date(t.end_date,'dd/mm/yyyy'))
        --cheie straina
        order by t.STATUS desc ) t
        )
        where idx >= wmaxperpage*(ppag-1)+1
        and idx <= wmaxperpage*ppag;
     
RETURN listacl;


exception
when exceptie then
 peroare:=wmesaj;
 return listacl;
when others then
 peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 peroare:=wmesaj;
 return listacl;

end lista_fis_utx;
---------------------------------

function lista_account_class_r(paccountclass in varchar2,pdescription in varchar2,paccountclasstype in varchar2)
RETURN ref_cursor
 is
listacl ref_cursor;
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);

begin

OPEN listacl FOR select continut from(
     select ACCOUNT_CLASS||'|'||DESCRIPTION||'|'||AC_CLASS_TYPE||'|' as continut
     from ( select a.account_class ACCOUNT_CLASS,a.description DESCRIPTION, a.ac_class_type AC_CLASS_TYPE
          from bv_charge_exceptions a
          where
          ((paccountclass is null or length(paccountclass)=0) or (length(paccountclass)<> 0 and upper(a.account_class) like upper(paccountclass))) and
          ((pdescription is null or length(pdescription)=0) or (length(pdescription)<> 0 and upper(a.description) like upper(pdescription))) and
          ((paccountclasstype is null or length(paccountclasstype)=0) or (length(paccountclasstype)<> 0 and upper(a.ac_class_type) like upper(paccountclasstype)))
          order by ACCOUNT_CLASS));
              
       RETURN listacl;

exception
when exceptie then
     peroare:=wmesaj;
     return listacl;
when others then
     peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
     peroare:=wmesaj;
     return listacl; 

end lista_account_class_r;
----------------------------------------------
FUNCTION charge_exception_list( paccountclass in varchar2, pdescription in varchar2,
                                paccountclasstype in varchar2, ppagina in varchar2)
                        
RETURN ref_cursor
 is
listacl ref_cursor;
wmesaj varchar2(4000);
exceptie exception;
peroare varchar2(4000);
wmaxperpage integer:=0;
wlang varchar2(2):='RO';

begin

begin
select to_number(pr_valoare1_ro) into wmaxperpage
from bv_parametrii a where pr_nume='MAXPERPAGE' ;
exception
when no_data_found then
     wmesaj:=eroare('MAXPERPAGE',wlang);
     raise exceptie;
end;

OPEN listacl FOR select * from(
     select accountclassl, descriptionl, accountclasstypel, rownum idx
     from ( select a.account_class accountclassl,a.description descriptionl, a.ac_class_type accountclasstypel
          from bv_charge_exceptions a
          where
          ((paccountclass is null or length(paccountclass)=0) or (length(paccountclass)<> 0 and upper(a.account_class) like upper(paccountclass))) and
          ((pdescription is null or length(pdescription)=0) or (length(pdescription)<> 0 and upper(a.description) like upper(pdescription))) and
          ((paccountclasstype is null or length(paccountclasstype)=0) or (length(paccountclasstype)<> 0 and upper(a.ac_class_type) like upper(paccountclasstype)))
          order by a.account_class))
          where idx >= wmaxperpage*(ppagina-1)+1
          and idx <= wmaxperpage*ppagina;
          
          RETURN listacl;
     
exception
when exceptie then
     peroare:=wmesaj;
     return listacl;
when others then
     peroare:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
     peroare:=wmesaj;
     return listacl;     
     
end charge_exception_list;


end liste;

/
