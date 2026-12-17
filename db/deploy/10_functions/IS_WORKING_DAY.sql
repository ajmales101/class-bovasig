--------------------------------------------------------
--  DDL for Function IS_WORKING_DAY
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."IS_WORKING_DAY" (pdata IN varchar2,pbranch IN VARCHAR2)
  return varchar2 is

  exceptie exception;
  wmesaj                 varchar2(4000);
  dataTemp               DATE;
  wday                   number;
  wmonth                 number;
  wyear                  number;
  holidayList            FCUBS.STTM_LCL_HOLIDAY.holiday_list%TYPE; 

begin

  --### Verificari parametrii
  if pdata IS NULL then
    wmesaj := 'Parameter pdata not defined!';
    raise exceptie;
  end if;
  if pbranch IS NULL then
    wmesaj := 'Parameter pbranch not defined!';
    raise exceptie;
  end if;
  if checkdate(pdata) = FALSE then
    wmesaj := 'Parameter pdata is not in the right date format!';
    raise exceptie;
  end if;

    dataTemp := to_date(pdata, 'dd/MM/yyyy');
  
    SELECT to_number(to_char(dataTemp, 'dd')),
           to_number(to_char(dataTemp, 'MM')),
           to_number(to_char(dataTemp, 'yyyy'))
      into wday, wmonth, wyear
      FROM DUAL;
    
      begin
        SELECT HOLIDAY_LIST
          into holidayList
          FROM FCUBS.STTM_LCL_HOLIDAY t
         WHERE t.month = wmonth
           AND t.year = wyear
           AND t.branch_code = pbranch; 
      exception
        when no_data_found then
          wmesaj := 'No holiday list found for year:' || wyear ||
                    ' ,month:' || wmonth || ' ,branch:' || pbranch;
          raise exceptie;
      end;
  
    --### Sarbatoare (Daca  este sarbatoare )
    if substr(holidayList, wday, 1) = 'H' then
      wmesaj:='false';
      return wmesaj;
    end if;
    
    --### Weekend
      SELECT to_number(to_char(to_date(to_char(dataTemp, 'dd/mm/yyyy'),'dd/mm/yyyy'),'d'))
        into wday
        FROM DUAL; --### zi saptamana (7=sambata,1=duminica,2=luni)
      if wday = 1 OR wday = 7 then
         wmesaj:='false';
         return wmesaj;
      end if;

      wmesaj := 'true';
      return wmesaj;

EXCEPTION
  when exceptie then
    rollback;
    return wmesaj;
  WHEN OTHERS THEN
    rollback;
    wmesaj := substr(DBMS_UTILITY.format_error_backtrace || sqlerrm, 1, 255);
    return wmesaj;
end is_working_day;

/
