--------------------------------------------------------
--  DDL for Function CHECKNUMERIC
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."CHECKNUMERIC" (sir in varchar2) return boolean is
  Result boolean;
  aa Number;
begin

  Result:=false;
  aa:=to_number(sir,'999999999999999.999999');

  Result:=true;

  return(Result);

exception
when others then
return false;
end checknumeric;

/
