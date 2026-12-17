--------------------------------------------------------
--  DDL for Package Body ACTUALIZARI
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "BOVASIG"."ACTUALIZARI" is


-----------------------------
function inverificare_cl(pprogram in varchar2, pidclient in varchar2) return varchar2 is
wmesaj varchar2(4000);
wdrepturi_verificare bovsecurity.h_drepturi_verificare%rowtype;
wverificare bovsecurity.h_verificare%rowtype;
wcodverificare bv_tranzactii_verificare.tv_cod_verificare%type;
wtrnver bv_tranzactii_verificare%rowtype;
begin

begin
select * into wverificare from bovsecurity.h_verificare a 
where a.aplicatie='BOVASIG' and 
      a.program=pprogram;
wcodverificare:=wverificare.codverificare;
exception
when no_data_found then
 return 'OK';-- nu este eroare, permitem modificarea--e o eroare
end;
     

begin
select * into wtrnver from bv_tranzactii_verificare a
where a.tv_cod_verificare=wcodverificare and
      a.tv_cod_client_in=pidclient;
   return 'NOTOK';   
exception
 when no_data_found then
  return 'OK';
 when too_many_rows then 
  return 'NOTOK';    
end;

exception
when others then
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return wmesaj;  
end inverificare_cl;
-----------------------------------------------------------------------------------------------------------
function muta_parametru(pparpk in varchar2, pdatabancara in date, perprecedenta in date) return varchar2
is

exceptie exception;
wmesaj varchar2(4000);
wparametru bv_parametrii%rowtype;
wpunctajhist bv_parametrii_hist%rowtype;

wparametruhist bv_parametrii_hist%rowtype;

begin

begin
select * into wparametru from bv_parametrii a where a.PR_par_pk=to_number(pparpk);
exception
when no_data_found then
 return 'OK';
end;

begin
select * into wparametruhist from bv_parametrii_hist a where a.PR_par_pk=to_number(pparpk);
exception
when no_data_found then
 return 'OK';
end;
--if wparametru.PR_data_bancara=pdatabancara then
-- delete from bv_parametrii_hist a where a.PR_par_pk=wparametru.PR_par_pk and a.pr_data_i=pdatabancara;
--else
-- update bv_parametrii_hist a set a.PR_data_s=perprecedenta 
-- where a.PR_par_pk=wparametru.PR_par_pk and a.pr_data_i=wparametru.pr_data_bancara;
--end if;


if wparametruhist.pr_data_i=pdatabancara then
  delete from bv_parametrii_hist a where a.pr_par_pk=to_number(pparpk);
  else
    update bv_parametrii_hist a set a.pr_data_s=pdatabancara
    where a.pr_par_pk=to_number(pparpk);
    end if;

delete from bv_parametrii a where a.PR_par_pk=wparametru.PR_par_pk;




return 'OK';
exception
 when exceptie then
 rollback;
 return wmesaj;
when others then
 rollback;
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return wmesaj;
end muta_parametru;
-----------------------------------------------------------------------------------------------------------
function update_parametru_g
(
 pparpk           in varchar2,
 pnume            in varchar2,
 pid              in out varchar2,
 pvaloare1ro      in varchar2,
 pvaloare1en      in varchar2,
 pvaloare2ro      in varchar2,
 pvaloare2en      in varchar2,
 pvaloare3ro      in varchar2,
 pvaloare3en      in varchar2,
 pcmd             in varchar2,
 puserm           in varchar2,
 pdatam           in date,
 puserv           in varchar2,
 plang            in varchar2
)
return varchar2
is
exceptie exception;
wmesaj varchar2(4000);
wparametruv bv_parametrii%rowtype;
wparametru  bv_parametrii%rowtype;
wdata date;
wdatas varchar2(10);
wcodverificare bv_tranzactii_verificare.tv_cod_verificare%type;
wverificare varchar2(10);
wtvverificare bv_tranzactii_verificare%rowtype;

wnrverificare varchar2(100);
wtrnverificare bv_tranzactii_verificare%rowtype;
wtemp varchar2(100);
wlungime integer:=0;
wpid integer:=0;
wparametruhist bv_parametrii_hist%rowtype;
---------------------------
begin


begin
select to_char(today,'dd/mm/yyyy') into wdatas from fcbov.sttm_dates where branch_code='300';
exception
when no_data_found then
 wmesaj:=eroare('lipsadataactiva',plang);
 raise exceptie;
end;

--wdatas:=wdatas;

if not checkdate(wdatas) then
 wmesaj:=eroare('datanevalida',plang)|| wdatas;
 raise exceptie;
end if;


--wdata:=to_date(wdatas,'dd/mm/yyyy');
--wdata:=add_months(wdata,-1);
--wdata:=wdata-1;

wdata:=to_date(to_char(sysdate,'dd/mm/yyyy'),'dd/mm/yyyy');

wdatas:=to_date(to_char(sysdate,'dd/mm/yyyy'),'dd/mm/yyyy');


if pcmd='stergere' then
 wmesaj:=muta_parametru(pparpk, wdata, wdatas); 
 if wmesaj <> 'OK' then
  raise exceptie;
 end if;
 wmesaj:='';
 delete from bv_parametrii a where a.pr_par_pk=to_number(pparpk);
 return 'OK';
end if;


if pcmd is null or pcmd not in ('nou','modificare','stergere') then
 wmesaj:=eroare('valoarenedefinita',plang)||'-'||'pcmd='||pcmd;
 raise exceptie;
end if;

if pcmd <> 'nou' then
 wmesaj:=muta_parametru(pparpk, wdata, wdatas); 
if wmesaj <> 'OK' then
 raise exceptie;
end if;
wmesaj:='';
end if;

wparametru:=null;
select bv_parametrii_sq.nextval into wparametru.pr_par_pk from dual;
wparametru.pr_nume:=pnume;
if pid is not null and length(pid) <> 0 then
 wparametru.pr_id:=to_number(pid);
else
 begin
  select max(a.pr_id) into wpid from bv_parametrii a where a.pr_nume=pnume;
 exception
  when no_data_found then
  wpid:=0;
 end;
 if wpid is null then
  wpid:=0;
 end if;
 wpid:=wpid +1;
 wparametru.pr_id:=wpid;
end if;
wparametru.pr_valoare1_ro:=pvaloare1ro;
wparametru.pr_valoare2_ro:=pvaloare2ro;
wparametru.pr_valoare3_ro:=pvaloare3ro;
wparametru.pr_valoare1_en:=pvaloare1en;
wparametru.pr_valoare2_en:=pvaloare2en;
wparametru.pr_valoare3_en:=pvaloare3en;
wparametru.pr_creat_de:=puserm;
wparametru.pr_creat_la:=pdatam;
wparametru.pr_verificat_de:=puserv;
wparametru.pr_verificat_la:=sysdate;
--wparametru.pr_data_bancara:=wdata;
--wparametru.pr_data_i:=to_char(sysdate,'dd/mm/yyyy');
wparametru.pr_data_i:=to_date(to_char(sysdate,'dd/mm/yyyy'),'dd/mm/yyyy');

insert into bv_parametrii values wparametru;

wparametruhist:=null;
wparametruhist.pr_nume:=wparametru.pr_nume;
wparametruhist.pr_id:=wparametru.pr_id;
wparametruhist.pr_valoare1_ro:=wparametru.pr_valoare1_ro;
wparametruhist.pr_valoare2_ro:=wparametru.pr_valoare2_ro;
wparametruhist.pr_valoare3_ro:=wparametru.pr_valoare3_ro;
wparametruhist.pr_valoare1_en:=wparametru.pr_valoare1_en;
wparametruhist.pr_valoare2_en:=wparametru.pr_valoare2_en;
wparametruhist.pr_valoare3_en:=wparametru.pr_valoare3_en;
wparametruhist.pr_creat_de:=wparametru.pr_creat_de;
wparametruhist.pr_creat_la:=wparametru.pr_creat_la;
wparametruhist.pr_verificat_de:=wparametru.pr_verificat_de;
wparametruhist.pr_verificat_la:=sysdate;
--wparametruhist.pr_data_i:=to_char(wparametru.pr_data_bancara,'dd/mm/yyyy');
wparametruhist.pr_data_i:=wdata;
wparametruhist.pr_par_pk:=wparametru.pr_par_pk;

insert into bv_parametrii_hist values wparametruhist;


return 'OK';

exception
 when exceptie then
 rollback;
 return wmesaj;
when others then
 rollback;
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return wmesaj;
end update_parametru_g;
----------------------------------------------------------------------------------------------------------
function areverificare(pprogram in varchar2, puser in varchar2, pcodverificare out varchar2) return varchar2 is

wmesaj varchar2(4000);
wdrepturi_verificare bovsecurity.h_drepturi_verificare%rowtype;
wverificare bovsecurity.h_verificare%rowtype;

begin

begin
select * into wverificare from bovsecurity.h_verificare a 
where a.aplicatie='BOVASIG' and 
      a.program=pprogram;
pcodverificare:=wverificare.codverificare;
exception
when no_data_found then
null;
end;

begin
select * into wdrepturi_verificare from bovsecurity.h_drepturi_verificare a
where a.aplicatie='BOVASIG' and 
      a.utilizator=puser and
      a.program=pprogram;
  return '0';    
exception
when no_data_found then null;
end;

begin
select * into wverificare from bovsecurity.h_verificare a 
where a.aplicatie='BOVASIG' and
      a.program=pprogram;
pcodverificare:=wverificare.codverificare;
return '1';
exception
when no_data_found then
 return '-1'; --e o eroare
end;
     

exception
when others then
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return '-1';
end areverificare;
-----------------------------------------------------------------------------------------------------------
function update_parametru--_m
(
 pcodverificare   in out varchar2,
 pnumarverificare in out varchar2,
 pid              in out varchar2,
 pparpk           in varchar2,
 pnume            in varchar2,
 pvaloare1ro      in varchar2,
 pvaloare1en      in varchar2,
 pvaloare2ro      in varchar2,
 pvaloare2en      in varchar2,
 pvaloare3ro      in varchar2,
 pvaloare3en      in varchar2,
 pcmd             in varchar2,
 pprogram         in varchar2,
 puser            in varchar2,
 plang            in varchar2
)
return varchar2
is
exceptie exception;
wmesaj varchar2(4000);
wparametruv bv_parametrii%rowtype;
wparametru  bv_parametrii%rowtype;
wdata date;
wdatas varchar2(10);
wcodverificare bv_tranzactii_verificare.tv_cod_verificare%type;
wverificare varchar2(10);
wtvverificare bv_tranzactii_verificare%rowtype;
wmeniu bovsecurity.h_meniu%rowtype;
wnrverificare varchar2(100);
wtrnverificare bv_tranzactii_verificare%rowtype;
wtemp varchar2(100);
wlungime integer:=0;
---------------------------
begin

 if pcmd is null or length(pcmd)=0 or pcmd not in ('nou','modificare','stergere') then
  wmesaj:=eroare('valoaregresita',plang)||'-'||pcmd;
  raise exceptie;
 end if;

if pparpk is not null and length(pparpk) <> 0 and pcmd not in ('modificare','stergere') then
 wmesaj:=eroare('valoaregresita',plang)||'-'||pcmd;
 raise exceptie;
 if not checknumeric(pparpk) then
  wmesaj:=eroare('nuestenumar',plang);
  raise exceptie;
 end if;

end if;

if (pparpk is null and length(pparpk) = 0) and pcmd not in ('nou') then
 wmesaj:=eroare('valoaregresita',plang)||'-'||pcmd;
 raise exceptie;
end if;

if pnume is null or length(pnume)=0 then
 wmesaj:=eroare('lipsavalaore',plang)||'-'||pnume;
 raise exceptie;
end if;

if length(pnume) > 25 then
 wmesaj:=eroare('preamare',plang)||'25!-pnume';
end if;


if pvaloare1ro is null or length(pvaloare1ro)=0 then
 wmesaj:=eroare('lipsavaloare',plang)||'-'||pvaloare1ro;
 raise exceptie;
end if;

if pvaloare1en is null or length(pvaloare1en)=0 then
 wmesaj:=eroare('lipsavaloare',plang)||'-'||pvaloare1en;
 raise exceptie;
end if;

if length(pvaloare1ro) > 255 then
 wmesaj:=eroare('preamare',plang)||'255!-pvaloare1ro';
 raise exceptie;
end if;

if length(pvaloare1en) > 255 then
 wmesaj:=eroare('preamare',plang)||'255!-pvaloare1en';
 raise exceptie;
end if;

if (pvaloare2ro is null or length(pvaloare2ro)=0) and (pvaloare2en is not null and length(pvaloare2en) >0) then
 wmesaj:=eroare('lipsavaloare',plang)||'-pvaloare2ro';
 raise exceptie;
end if;
if (pvaloare2en is null or length(pvaloare2en)=0) and (pvaloare2ro is not null and length(pvaloare2ro) >0) then
 wmesaj:=eroare('lipsavaloare',plang)||'-pvaloare2en';
 raise exceptie;
end if;

if (pvaloare3ro is null or length(pvaloare3ro)=0) and (pvaloare3en is not null and length(pvaloare3en) >0) then
 wmesaj:=eroare('lipsavaloare',plang)||'-pvaloare3ro';
 raise exceptie;
end if;
if (pvaloare3en is null or length(pvaloare3en)=0) and (pvaloare3ro is not null and length(pvaloare3ro) >0) then
 wmesaj:=eroare('lipsavaloare',plang)||'-pvaloare3en';
 raise exceptie;
end if;

if pvaloare2ro is not null and length(pvaloare2ro)> 255 then
 wmesaj:=eroare('preamare',plang)||'255!-pvaloare2ro';
 raise exceptie;
end if;

if pvaloare2en is not null and length(pvaloare2en)> 255 then
 wmesaj:=eroare('preamare',plang)||'255!-pvaloare2en';
 raise exceptie;
end if;

if pvaloare3ro is not null and length(pvaloare3ro)> 255 then
 wmesaj:=eroare('preamare',plang)||'255!-pvaloare3ro';
 raise exceptie;
end if;
if pvaloare2en is not null and length(pvaloare2en)> 255 then
 wmesaj:=eroare('preamare',plang)||'255!-pvaloare2en';
 raise exceptie;
end if;


begin

select to_char(today,'dd/mm/yyyy') into wdatas from fcbov.sttm_dates where branch_code='300';

exception
when no_data_found then
 wmesaj:=eroare('lipsadataactiva',plang);
 raise exceptie;
end;


if not checkdate(wdatas) then
 wmesaj:=eroare('datanevalida',plang)|| wdatas;
 raise exceptie;
end if;

--wdata:=to_date(wdatas,'dd/mm/yyyy');
--wdata:=add_months(wdata,-1);
--wdata:=wdata-1;

wdata:=to_date(to_char(sysdate,'dd/mm/yyyy'),'dd/mm/yyyy');

-- am verificat validitatea datei

wverificare:=areverificare(pprogram,puser,wcodverificare);

if wverificare='-1' then
 wmesaj:=eroare('lipsaverificare',plang);
 raise exceptie;
end if;

wverificare:='0';

if wverificare='0' then -- nu are verificare
 wmesaj:=update_parametru_g(pparpk,pnume,pid,pvaloare1ro,pvaloare1en,pvaloare2ro,pvaloare2en,pvaloare3ro,pvaloare3en,pcmd, puser,sysdate,puser, plang);
 if wmesaj<> 'OK' then
  raise exceptie;
 end if;
 wmesaj:='';
end if;


if wverificare='1' then --  are verificare
 wtvverificare:=null;
 select bv_tranzactii_verificare_sq.nextval into wtvverificare.tv_id from dual;
 wtvverificare.tv_cod_verificare:=wcodverificare;
 case pcmd
  when 'nou' then
   wtvverificare.tv_stare:='1';
  when 'modificare' then
   wtvverificare.tv_stare:='2';
  when 'stergere' then
   wtvverificare.tv_stare:='3';
  else
   wtvverificare.tv_stare:='2';
 end case;
 wtvverificare.tv_creat_de:=puser;
 wtvverificare.tv_creat_la:=sysdate;
 wtvverificare.tv_data:=wdata;
 select a.DATA_LENGTH into wlungime from all_tab_columns a
 where a.OWNER='BOVASIG' and a.TABLE_NAME='BV_PARAMETRII' and a.COLUMN_NAME='PR_VALOARE1_RO';
 wtemp:=pvaloare1ro||rpad(' ',wlungime - length(pvaloare1ro));
 wtvverificare.tv_valoare1:=wtemp;
 select a.DATA_LENGTH into wlungime from all_tab_columns a
 where a.OWNER='BOVASIG' and a.TABLE_NAME='BV_PARAMETRII' and a.COLUMN_NAME='PR_VALOARE1_EN';
 wtemp:=pvaloare1en||rpad(' ',wlungime - length(pvaloare1en));
 wtvverificare.tv_valoare1:=wtvverificare.tv_valoare1||wtemp;
 select a.DATA_LENGTH into wlungime from all_tab_columns a
 where a.OWNER='BOVASIG' and a.TABLE_NAME='BV_PARAMETRII' and a.COLUMN_NAME='PR_VALOARE2_RO';
 wtemp:=pvaloare2ro||rpad(' ',wlungime - length(pvaloare2ro));
 wtvverificare.tv_valoare1:=wtvverificare.tv_valoare1||wtemp;
 select a.DATA_LENGTH into wlungime from all_tab_columns a
 where a.OWNER='BOVASIG' and a.TABLE_NAME='BV_PARAMETRII' and a.COLUMN_NAME='PR_VALOARE2_EN';
 wtemp:=pvaloare2en||rpad(' ',wlungime - length(pvaloare2en));
 wtvverificare.tv_valoare1:=wtvverificare.tv_valoare1||wtemp;
 select a.DATA_LENGTH into wlungime from all_tab_columns a
 where a.OWNER='BOVASIG' and a.TABLE_NAME='BV_PARAMETRII' and a.COLUMN_NAME='PR_VALOARE3_RO';
 wtemp:=pvaloare3ro||rpad(' ',wlungime - length(pvaloare3ro));
 wtvverificare.tv_valoare1:=wtvverificare.tv_valoare1||wtemp;
 select a.DATA_LENGTH into wlungime from all_tab_columns a
 where a.OWNER='BOVASIG' and a.TABLE_NAME='BV_PARAMETRII' and a.COLUMN_NAME='PR_VALOARE3_EN';
 wtemp:=pvaloare3en||rpad(' ',wlungime - length(pvaloare3en));
 wtvverificare.tv_valoare1:=wtvverificare.tv_valoare1||wtemp;
 wtvverificare.tv_valoare2:=pparpk;
 wtvverificare.tv_valoare3:=pid;
 --wtvverificare.tv_valoare4:=ptipclient;
 wtvverificare.tv_cod_client_in:=pnume;
 wtvverificare.tv_id_original:=wtvverificare.tv_id;
 wtvverificare.tv_id_nou:=wtvverificare.tv_id;
 insert into bv_tranzactii_verificare values wtvverificare;
 pcodverificare:=wtvverificare.tv_cod_verificare;
 pnumarverificare:=to_char(wtvverificare.tv_id);
end if;


return 'OK';

exception
 when exceptie then
 rollback;
 return wmesaj;
when others then
 rollback;
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return wmesaj;
end update_parametru;--_m;


-----------------------------------------------------------------------------------------------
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
----------------------------------------------------------------
function add_manual_process--_m
(
 pid in out number,-- pt creare proces nu se da, pt reluare proces se da si face doar un update
 ptype in number,-- tip (id proces)
 pbankdate in varchar2,--este pdate, data bancara pentru care se ruleaza procesul
 puser in varchar2,
 preason in varchar2,
 plang in varchar2,
 pbranch in varchar2,--nu mai trebuie la procese corona, la fw nu e folosit
 pruntype in varchar2,--manual, automatic,adhoc,batch
 pcontadhoc in varchar2, --trebuie pt procese extrase carmen
 pcmd in varchar2 --new, stergere, stop,rerun
)
return varchar2
is
exceptie exception;
wmesaj varchar2(4000);
wproces bv_processes%rowtype;
wdatatemp date;
wdata date;
weoystartdt date;--pt eoy fee
weoyenddt date;--pt eoy fee
EODrulat VARCHAR2(10):='false';
wbankdate date;
prevdt_fcbov date;
today_rap date;
---------------------------
begin
  
--get bank date
begin
  select prev_working_day into wbankdate from bv_sttm_dates where rownum=1;
exception
  when no_data_found then
    wmesaj:='Couldn`t get the system bank date!';
    raise exceptie;
end;

if plang is null or length(plang)=0 then
   wmesaj:=eroare('valoaregresita plang','EN')||'-'||plang;
  raise exceptie;
end if;
--verificari
if ptype is null or ptype<=0 or ptype>=13 then --10 este pentru fee
  wmesaj:=eroare('valoaregresita ptype',plang)||'-'||ptype;
  raise exceptie;
end if;

--daca nu se da branch pt  fee
/*
if (pbranch is null or length(pbranch)=0) and ptype=10 then
   wmesaj:=eroare('valoaregresita pbranch','plang')||'-'||pbranch;
  raise exceptie;
end if;
*/
--data data de utilizator
if pbankdate is null or length(pbankdate)=0 or checkdate(pbankdate)=false then
  wmesaj:=eroare('datanevalida pbankdate',plang)||'-'||pbankdate;
  raise exceptie;
end if;

if puser is null or length(puser)=0 then
  wmesaj:=eroare('valoaregresita puser',plang)||'-'||puser;
  raise exceptie;
end if;

if preason is null or length(preason)=0 then
  wmesaj:=eroare('valoaregresita preason',plang)||'-'||preason;
  raise exceptie;
end if;

if pruntype is null or length(pruntype)=0 then
  wmesaj:=eroare('valoaregresita pruntype',plang)||'-'||pruntype;
  raise exceptie;
end if;


if pcmd is null or length(pcmd)=0 then
  wmesaj:=eroare('valoaregresita pcmd',plang)||'-'||pcmd;
  raise exceptie;
end if;
wdata:=to_date(pbankdate,'dd/mm/yyyy');

begin
  select prev_working_day into prevdt_fcbov from fcbov.sttm_dates where branch_code=301 and rownum=1;
exception when no_data_found then
  null;
end;
begin
  select today into today_rap from fcbov.sttm_dates@fcrptprd where branch_code=301 and rownum=1;
exception when no_data_found then
  null;
end;
--verificare daca exista proces corona deja in desfasurare(status 2)
--sa nu poata insera un proces daca exista cu status 2
--altfel poate rula pachetul in acelasi timp, la fel si clasa care apeleaza pachetul
--statusul se schimba din 2 cand termina clasa sau cand se intampina o eroare ori in pachet ori in clasa
if pcmd='new' or pcmd='rerun' then
  
  --verificare data proces < sys bank date
  if (wdata>wbankdate) then
     wmesaj:='Process date cannot be higher than the current system bank date!';
     raise exceptie;
  end if;
  
  begin
    select * into wproces from bv_processes a
    where a.pr_type=ptype and (a.pr_status<>10) and rownum=1;--ptype=4 -> procese corona -- a.pr_status=2 OR a.pr_status=1
    wmesaj:='There is already a process defined : '|| wproces.pr_id;
    raise exceptie;
    exception
    when no_data_found then
    null;
  end;
  
  begin
  select case when count(*)>0 then 'true' else 'false' end as ready
  into EODrulat from (
  select * from bovasig.bv_run_log
  where lg_bank_date=prevdt_fcbov
  and lg_desc='End'
  and lg_program='is_eod'
  order by lg_date_created desc,lg_id desc
  );
  exception
  when no_data_found then
  null;
  end;
  --Verificare eroare 11/8/2019 true ca sa ne lase sa facem extrase chiar daca nu s-a rulat isEOD.
  if today_rap > prevdt_fcbov then
    EODrulat:='true';
  end if;
  
  if (EODrulat='false' AND upper(pruntype)<>'AUTOMATIC'
    and ptype IN (4,5,6,7,8,9,10,11,12)) then
    wmesaj:='Cant insert manual process, EOD didnt run for current bank date! : ';
    raise exceptie;
  end if; 
  
 
end if;


--data lucratoare din trecut
/*
if  ptype=10  then --ptype=4 or

  begin
     select today into wdatatemp from fcbov.sttm_dates where branch_code=pbranch
     and wdata>today;
     wmesaj:='Date is bigger than bank date!';
     raise exceptie;
    exception
    when no_data_found then
    if is_working_day(pbankdate,pbranch) <> 'true' then
           wmesaj:='Date is not a previous working day!';
           raise exceptie;
      end if;
   end;
 */  
   
  /*if pcontadhoc is null or length(pcontadhoc)=0 then
  wmesaj:=eroare('valoaregresita pcondadhoc',plang)||'-'||pcontadhoc;
  raise exceptie;
  end if;*/
   --verificare cont adhoc
   /*if pruntype='adhoc' then
     begin
       
     exception
     when no_data_found then
           wmesaj:='Adhoc account does not exist!';
           raise exceptie;
     end;
   end;*/
   
--end if;
  

--inserare proces
begin
 wproces.pr_id:=pid;--null sau dat
 wproces.pr_type:=ptype;
 wproces.pr_status:=1;--initiat
 wproces.pr_bank_date:=wdata;
 wproces.pr_errors:=0;
 wproces.pr_date_created:=sysdate;
 wproces.pr_reason:=preason;
 wproces.pr_created_by:=puser;
 wproces.pr_branch:=pbranch;
 
 wproces.pr_run_type:=pruntype;
 wproces.pr_cont_adhoc:=pcontadhoc;
 wproces.pr_eoy_start_dt:=null;
 wproces.pr_eoy_end_dt:=null;
 
 if wproces.pr_type=10 and wproces.pr_reason='EOY'
   and pcmd in ('new','rerun') then
   begin
     select add_months(trunc(wdata,'mm'),-12) 
     as start_date,
     add_months(last_day(wdata),-1)
     as end_date
     into
     wproces.pr_eoy_start_dt,
     wproces.pr_eoy_end_dt
     from dual;
   end;
 end if;
 
 

--insereaza proces daca nu sunt in desfasurare,adica status 2 sau 1

if pcmd='rerun' then
  update bv_processes 
  set pr_status=wproces.pr_status, 
  pr_bank_date=wproces.pr_bank_date,
  pr_branch=wproces.pr_branch,
  pr_started=null,
  pr_ended=null,
  pr_errors=wproces.pr_errors,
  pr_created_by=wproces.pr_created_by,
  pr_reason=wproces.pr_reason,
  pr_run_type=wproces.pr_run_type,
  pr_cont_adhoc=wproces.pr_cont_adhoc 
  where pr_id=pid;
  
  delete from bv_errors t where t.id_proces=wproces.pr_id;  
end if;

if pcmd='stop' then
  update bv_processes 
  set pr_status=10, 
  pr_ended=sysdate
  where pr_id=pid;
end if;

if pcmd='new' then
  wproces.pr_id:=bv_processes_sq.nextval;
  pid:=wproces.pr_id;
  insert into bv_processes values wproces;
end if;
/*
if pid is not null then--rerun un process ( IF COMANDA E STERGERE SAU STOP )
   update bv_processes set pr_status=wproces.pr_status, pr_bank_date=wproces.pr_bank_date,pr_branch=wproces.pr_branch,
   pr_started=null,pr_ended=null,pr_created_by=wproces.pr_created_by,pr_reason=wproces.pr_reason,pr_run_type=wproces.pr_run_type,pr_cont_adhoc=wproces.pr_cont_adhoc where pr_id=pid;
   --nu sunt toate coloanele cont_adhoc lipseste de ex
end if;
if pid is null then-- insert process
  

    begin
             select bv_processes_sq.nextval into pid from dual;
             wproces.pr_id:=pid;
    end;
    insert into bv_processes values wproces;
end if;


*/
end;
return 'OK';

exception
 when exceptie then
 rollback;
 return wmesaj;
when others then
 rollback;
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return wmesaj;
end add_manual_process;--_m;
--------------------------------------------------------------------------------------------------------------------

function update_account_class
(
 pid              in out varchar2,
 paccount_class   in  varchar2,
 pdesc            in  varchar2,
 pcmd             in varchar2,
 puser            in varchar2,
 plang            in varchar2
)
return varchar2
is
exceptie exception;
wmesaj varchar2(4000);
wbv_fees_acc bv_fees_account_classes%rowtype;
waccount_class fcbov.sttm_account_class.account_class%type;
wdesc fcbov.sttm_account_class.description%type;
wdatabancara fcbov.sttm_dates.today%type;

---------------------------
begin

 if pcmd is null or length(pcmd)=0 or pcmd not in ('nou','modificare','stergere') then
  wmesaj:=eroare('valoaregresita',plang)||'-'||pcmd;
  raise exceptie;
 end if;


if paccount_class is null or length(paccount_class)=0 then
 wmesaj:=eroare('lipsavalaore',plang)||'-'||paccount_class;
 raise exceptie;
end if;

if length(paccount_class) > 6 then
 wmesaj:=eroare('preamare',plang)||'6!-paccount_class';
end if;


if pdesc is null or length(pdesc)=0 then
 wmesaj:=eroare('lipsavaloare',plang)||'-'||pdesc;
 raise exceptie;
end if;

--get data bancara
begin
  select today into wdatabancara from fcbov.sttm_dates where branch_code='300';
  exception
  when no_data_found then
      wmesaj:=eroare('Bank date not found ',plang);
       raise exceptie;
   end;

if pcmd='nou' then 
  begin --verificare daca a mai fost introdus
  select * into wbv_fees_acc from bv_fees_account_classes  where  account_class=paccount_class and status=1;
  wmesaj:=eroare('Account class already exists: ',plang)||paccount_class;
   raise exceptie;
  exception
  when no_data_found then 
  null;
  end;
  
  begin --verificare daca exista in fcbov
  select account_class into waccount_class from fcbov.sttm_account_class  where  account_class=paccount_class;
  exception
  when no_data_found then 
   wmesaj:='Not found account class: '|| paccount_class;
   raise exceptie;
  end;
  
  begin --verificare daca exista desc in fcbov
  select description into wdesc from fcbov.sttm_account_class  where  account_class=paccount_class and description=pdesc;
  exception
  when no_data_found then 
   wmesaj:='Not found account class description: '|| pdesc;
   raise exceptie;
  end;
end if;




if pcmd='nou' then --daca pcmd=nou, se face insert
  wbv_fees_acc.id:=BV_fees_account_classes_SQ.nextval;
  wbv_fees_acc.account_class:=paccount_class;
  wbv_fees_acc.description:=pdesc;
  wbv_fees_acc.status:=1;
  wbv_fees_acc.start_date:=wdatabancara; --sysdate;
  wbv_fees_acc.end_date:=null;
  wbv_fees_acc.created_by:=puser;
  wbv_fees_acc.date_created:=sysdate;
  
  insert into bv_fees_account_classes values wbv_fees_acc;
  return 'OK';
end if;

if pcmd='modificare' then --daca pcmd=modifica
  begin
       select * into wbv_fees_acc from bv_fees_account_classes where id=pid;
  exception
    when no_data_found then 
     wmesaj:='Not found'|| pid;
     raise exceptie;
  end;
  wbv_fees_acc.id:=BV_fees_account_classes_SQ.Nextval; 
  wbv_fees_acc.status:=0;
  wbv_fees_acc.end_date:=wdatabancara; --sysdate;
  
  insert into bv_fees_account_classes values wbv_fees_acc; --se insereaza ce era
  
  update bv_fees_account_classes --se face update cu ce s-a modificat
  set account_class=paccount_class,
  description=pdesc,
  modified_by=puser,
  date_modified=sysdate
  where id=pid;
  return 'OK';
end if;

if pcmd='stergere' then --daca pcmd=stergere
  update bv_fees_account_classes
  set end_date=wdatabancara, --sysdate,
  status=0,
  modified_by=puser,
  date_modified=sysdate
  where id=pid;
  return 'OK';
end if;



return 'OK';

exception
 when exceptie then
 rollback;
 return wmesaj;
when others then
 rollback;
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return wmesaj;
end update_account_class;

---------------------------------------------------------------------------------------------------------------------
function update_account_class_trn_lim
(
 pid              in out varchar2,
 pstatus      in out varchar2,
 pend_date      in out varchar2,
 paccount_class           in  varchar2,
 ptrno_lim in varchar2,
 pstmt_freq in varchar2,--astea doua pot sa fie nul
 pday_in_month in varchar2,
 pdesc            in  varchar2,
 pstart_date      in varchar2,
 pcreatde      in varchar2,
 pcreatla      in varchar2,
 pcmd             in varchar2,
 pprogram         in varchar2,
 puser            in varchar2,
 plang            in varchar2
)
return varchar2
is
exceptie exception;
wmesaj varchar2(4000);
wbv_trn_lim BV_TRN_LIMIT_PARAMS%rowtype;
wdatabancara fcbov.sttm_dates.today%type;
wday_in_month number;

---------------------------
begin

 if pcmd is null or length(pcmd)=0 or pcmd not in ('nou','modificare','stergere') then
  wmesaj:=eroare('valoaregresita',plang)||'-'||pcmd;
  raise exceptie;
 end if;


if paccount_class is null or length(paccount_class)=0 then
 wmesaj:=eroare('lipsavalaore',plang)||'-'||paccount_class;
 raise exceptie;
end if;

if ptrno_lim is null or length(ptrno_lim)=0 then
 wmesaj:=eroare('lipsavalaore',plang)||'-'||ptrno_lim;
 raise exceptie;
end if;

if length(paccount_class) > 6 then
 wmesaj:=eroare('preamare',plang)||'6!-paccount_class';
end if;

if length(pday_in_month)>0  then
if checknumeric(pday_in_month)=false then
  wmesaj:=eroare('Day in month is not a valid day - ',plang)||pday_in_month;
  raise exceptie;
end if;
begin
select to_number(pday_in_month) into wday_in_month from dual where to_number(pday_in_month) between 1 and 31;
exception
  when no_data_found then
      wmesaj:=eroare('Day in month is not a valid day - ',plang)||pday_in_month;
       raise exceptie;
   end;

end if;

if pdesc is null or length(pdesc)=0 then
 wmesaj:=eroare('lipsavaloare',plang)||'-'||pdesc;
 raise exceptie;
end if;
--get data bancara
begin
  select today into wdatabancara from fcbov.sttm_dates where branch_code='300';
  exception
  when no_data_found then
      wmesaj:=eroare('Bank date not found ',plang);
       raise exceptie;
   end;

if pcmd='nou' then 
  begin --verificare daca a mai fost introdus
  select * into wbv_trn_lim from BV_TRN_LIMIT_PARAMS  where  account_class=paccount_class and status=1;
  wmesaj:=eroare('Account class already exists: ',plang)||paccount_class;
   raise exceptie;
  exception
  when no_data_found then 
  null;
  end;
  
end if;




if pcmd='nou' then --daca pcmd=nou, se face insert
  wbv_trn_lim.id:=BV_TRN_LIMIT_PARAMS_SQ.nextval;-- de folosit alta secventa mai tarziu
  wbv_trn_lim.account_class:=paccount_class;
  wbv_trn_lim.stmt_trnno_limit:=ptrno_lim;
  wbv_trn_lim.day_in_month:=pday_in_month;
  wbv_trn_lim.stmt_freq:=pstmt_freq;
  wbv_trn_lim.description:=pdesc;
  wbv_trn_lim.status:=1;
  wbv_trn_lim.start_date:=wdatabancara;
  wbv_trn_lim.end_date:=null;
  wbv_trn_lim.created_by:=puser;
 wbv_trn_lim.date_created:=sysdate;
  
  insert into BV_TRN_LIMIT_PARAMS values wbv_trn_lim;
  return 'OK';
end if;

if pcmd='modificare' then --daca pcmd=modifica
  begin
       select * into wbv_trn_lim from BV_TRN_LIMIT_PARAMS where id=pid;
  exception
    when no_data_found then 
     wmesaj:='Not found'|| pid;
     raise exceptie;
  end;
  wbv_trn_lim.id:=BV_TRN_LIMIT_PARAMS_SQ.Nextval; 
  wbv_trn_lim.status:=0;
  wbv_trn_lim.end_date:=wdatabancara;
  
  insert into BV_TRN_LIMIT_PARAMS values wbv_trn_lim; --se insereaza ce era
  
  update BV_TRN_LIMIT_PARAMS --se face update cu ce s-a modificat
  set account_class=paccount_class,
  STMT_TRNNO_LIMIT=ptrno_lim,
  DAY_IN_MONTH=pday_in_month,
  STMT_FREQ=pstmt_freq,
  description=pdesc,
  modified_by=puser,
  date_modified=sysdate
  where id=pid;
  return 'OK';
end if;

if pcmd='stergere' then --daca pcmd=stergere
  update BV_TRN_LIMIT_PARAMS
  set end_date=wdatabancara,
  status=0,
  modified_by=puser,
  date_modified=sysdate
  where id=pid;
  pstatus:='Inactiv';
  pend_date:=to_char(sysdate,'dd/mm/yyyy hh:mi:ss');
  return 'OK';
end if;



return 'OK';

exception
 when exceptie then
 rollback;
 return wmesaj;
when others then
 rollback;
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return wmesaj;
end update_account_class_trn_lim;
--
function update_tmpl_det
(
 pid              in out varchar2,
 ptrn_code      in  varchar2,
 ptmpl_desc      in  varchar2,
 pcmd             in varchar2,
 puser            in varchar2,
 plang            in varchar2
)
return varchar2
is
exceptie exception;
wmesaj varchar2(4000);
wbv_tmpl_det BV_TEMPLATE_DETAILS%rowtype;
wdatabancara fcbov.sttm_dates.today%type;
wday_in_month number;
wtemplateid bv_templates.tmpl_id%type;

---------------------------
begin

 if pcmd is null or length(pcmd)=0 or pcmd not in ('nou','modificare','stergere') then
  wmesaj:=eroare('valoaregresita',plang)||'-'||pcmd;
  raise exceptie;
 end if;


if ptrn_code is null or length(ptrn_code)=0 then
 wmesaj:=eroare('lipsavalaore',plang)||'-'||ptrn_code;
 raise exceptie;
end if;

if ptmpl_desc is null or length(ptmpl_desc)=0 then
 wmesaj:=eroare('lipsavalaore',plang)||'-'||ptmpl_desc;
 raise exceptie;
end if;


--get data bancara
begin
  select today into wdatabancara from fcbov.sttm_dates where branch_code='300';
  exception
  when no_data_found then
      wmesaj:=eroare('Bank date not found ',plang);
       raise exceptie;
   end;

if pcmd='nou' then 
  begin --verificare daca a mai fost introdus
  select * into wbv_tmpl_det from BV_TEMPLATE_DETAILS
    where  tmpldet_trn_code=ptrn_code and tmpldet_status=1;
  wmesaj:=eroare('Trn code already exists: ',plang)||ptrn_code;
   raise exceptie;
  exception
  when no_data_found then 
  null;
  end;
end if;


begin
  select tmpl_id into wtemplateid from BV_TEMPLATES where tmpl_description=ptmpl_desc;
  exception
  when no_data_found then 
       wmesaj:=eroare('Could not find any template id for given description: ',plang)||ptmpl_desc;
   raise exceptie;
 end;

if pcmd='nou' then --daca pcmd=nou, se face insert
  wbv_tmpl_det.tmpldet_id:=BV_TEMPLATE_DETAILS_SQ.nextval;-- de folosit alta secventa mai tarziu
  wbv_tmpl_det.tmpldet_trn_code:=ptrn_code;
  wbv_tmpl_det.tmpldet_template_id:=wtemplateid;
  wbv_tmpl_det.tmpldet_status:=1;
  wbv_tmpl_det.tmpldet_start_date:=wdatabancara;
  wbv_tmpl_det.tmpldet_end_date:=null;
  wbv_tmpl_det.tmpldet_created_by:=puser;
  wbv_tmpl_det.tmpldet_date_created:=sysdate;
  

  insert into BV_TEMPLATE_DETAILS values wbv_tmpl_det;
  pid:=wbv_tmpl_det.tmpldet_id;
  return 'OK';
end if;

if pcmd='modificare' then --daca pcmd=modifica
  begin
       select * into wbv_tmpl_det from BV_TEMPLATE_DETAILS where tmpldet_id=pid;
  exception
    when no_data_found then 
     wmesaj:='Not found'|| pid;
     raise exceptie;
  end;
  wbv_tmpl_det.tmpldet_id:=BV_TEMPLATE_DETAILS_SQ.Nextval; 
  wbv_tmpl_det.tmpldet_status:=0;
  wbv_tmpl_det.tmpldet_end_date:=wdatabancara;
  
  insert into BV_TEMPLATE_DETAILS values wbv_tmpl_det; --se insereaza ce era
  
  update BV_TEMPLATE_DETAILS --se face update cu ce s-a modificat
  set tmpldet_trn_code=ptrn_code,
  tmpldet_template_id=wtemplateid,
  tmpldet_updated_by=puser,
  tmpldet_date_updated=sysdate
  where tmpldet_id=pid;
  return 'OK';
end if;

if pcmd='stergere' then --daca pcmd=stergere
  update BV_TEMPLATE_DETAILS
  set tmpldet_end_date=wdatabancara,
  tmpldet_status=0,
  tmpldet_updated_by=puser,
  tmpldet_date_updated=sysdate
  where tmpldet_id=pid;
  return 'OK';
end if;



return 'OK';

exception
 when exceptie then
 rollback;
 return wmesaj;
when others then
 rollback;
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return wmesaj;
end update_tmpl_det;
-------------------------------------------
function update_account_class_exception
(paccountclass           in varchar2,
 pdescription          in varchar2,
 paccountclasstype           in varchar2,
 pcmd                 in varchar2,
 puser                in varchar2,
 plang                in varchar2
)
return varchar2
is
exceptie exception;
wmesaj varchar2(4000);
wchargeexception bv_charge_exceptions%rowtype;
--plang='EN'
-----------VERIFICARI-----------
begin
if pcmd is null or pcmd not in ('nou','modificare','stergere') then
   wmesaj:=eroare('valoarenedefinita',plang)||'-'||'pcmd='||pcmd;
   raise exceptie;
  end if;

if (paccountclass is null and length(paccountclass) = 0) and pcmd not in ('nou') then
   wmesaj:=eroare('valoaregresita',plang)||'-'||pcmd;
   raise exceptie;
  end if;
  
if pcmd <>'nou' then
   begin
   select * into wchargeexception from bv_charge_exceptions a
   where a.ACCOUNT_CLASS=paccountclass;
   exception
   when no_data_found then
    wmesaj:=eroare('nuexista',plang)||'-Account Class-'||paccountclass;
    raise exceptie;
   end;
  end if;

if pcmd ='nou' then
   begin
   select * into wchargeexception from bv_charge_exceptions a
   where a.ACCOUNT_CLASS=paccountclass;
    wmesaj:='Account class ' || paccountclass || ' it is already attached. ';
    raise exceptie;
   exception
   when no_data_found then
    null;
   end;
  end if;

if pdescription is null or length(pdescription)=0 then
   wmesaj:=eroare('lipsavaloare',plang)||'-pdescription';
   raise exceptie;
  end if;
  
if paccountclasstype is null or length(paccountclasstype)=0 then
   wmesaj:=eroare('lipsavaloare',plang)||'-paccountclasstype';
   raise exceptie;
  end if;
--------STERGERE---------
if pcmd='stergere' then
     delete from bv_charge_exceptions a where a.ACCOUNT_CLASS=paccountclass;
     return 'OK';
    end if;
    

---------SETARE VALORI--------
wchargeexception.ACCOUNT_CLASS:=paccountclass;
wchargeexception.DESCRIPTION:=pdescription;
wchargeexception.AC_CLASS_TYPE:=paccountclasstype;
wchargeexception.CREATED_BY:=puser;
wchargeexception.DATE_CREATED:=sysdate;

---------INSERT AND UPDATE---------
if pcmd='nou' then
   insert into bv_charge_exceptions values wchargeexception;
else
----modificare-----
   update bv_charge_exceptions set ROW=wchargeexception where ACCOUNT_CLASS=wchargeexception.ACCOUNT_CLASS;
end if;
-------------------
return 'OK';

--Commit da jsp-ul

exception
 when exceptie then
 rollback;
 return wmesaj;
when others then
 rollback;
 wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);
 return wmesaj;

end update_account_class_exception;




end actualizari;

/
