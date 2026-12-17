--------------------------------------------------------
--  DDL for Function CHECKDATE
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."CHECKDATE" (sir in varchar2) return boolean is
  Result boolean;
  aa date;
begin


  Result:=false;
  aa:=to_date(sir,'yyyymmdd');
  Result:=true;

  return(Result);
exception
when others then
 begin
  Result:=false;
  aa:=to_date(sir,'dd.mm.yyyy');
  Result:=true;
  return(Result);
 exception
 when others then
  begin
   Result:=false;
   aa:=to_date(sir,'dd/mm/yyyy');
   Result:=true;
   return(Result);
  exception
  when others then
   begin
    Result:=false;
    aa:=to_date(sir,'dd-mm-yyyy');
    Result:=true;
    return(Result);
   exception
    when others then
    return false;
   end;
   return false;
  end;
 return false;
end;
return false;
end checkdate;

/
