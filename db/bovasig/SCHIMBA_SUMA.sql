--------------------------------------------------------
--  DDL for Function SCHIMBA_SUMA
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."SCHIMBA_SUMA" ( sumaout in out number,
                       pcurs  in out number,
                       sumain  in number,
                       valutain in varchar2,
                       valutaout in varchar2,
                       pmaxvalute in number, pvalute1 in v_arrc, pvalute2 in v_arrc, pcursuri in v_cursuri )
return varchar2
is

windex integer:=0;

wcurs1 number(24,12);
wcurs2 number(24,12);

begin

pcurs:=null;

if valutain=valutaout then
 pcurs:=1.00;
 sumaout:=sumain;
 return 'OK';
end if;


for ii in 1 .. pmaxvalute
loop
if valutain=pvalute1(ii) and
   valutaout=pvalute2(ii) then
   pcurs:=pcursuri(ii);
  sumaout:=round(sumain* pcurs,2);
  return 'OK';
end if;

if valutain=pvalute1(ii) and pvalute2(ii)='EUR' then
 wcurs1:=pcursuri(ii);
end if;

if valutain='EUR' and pvalute2(ii)='EUR' then
 wcurs1:=1.00;
end if;

if valutaout=pvalute1(ii) and pvalute2(ii)='EUR' then
 wcurs2:=pcursuri(ii);
end if;

end loop;

pcurs:=wcurs1 / wcurs2;
sumaout:=round(sumain* pcurs,2);


return 'OK';

exception
when others then
 return substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

end schimba_suma;

/
