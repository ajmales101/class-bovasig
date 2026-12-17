--------------------------------------------------------
--  DDL for Function BANK_DATE_PLUS
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."BANK_DATE_PLUS" (pzileLucratoare IN NUMBER,--### Cate zile lucratoare sa adauge la data bancara
                                          pdata           IN varchar2,
                                          pbranch         IN VARCHAR2,
                                          dataResult OUT varchar2)
  return VARCHAR2 is

  exceptie exception;
  wmesaj                 varchar2(4000);
  dataTemp               DATE;
  wday                   number;
  wmonth                 number;
  wyear                  number;
  counter                NUMBER := 0;
  zileLucratoareAdaugate NUMBER := 0;
  holidayList            fcbov.STTM_LCL_HOLIDAY.holiday_list%TYPE; --### Sarbatorile dintr-o luna

begin

  --### Verificari parametrii
  if pzileLucratoare IS NULL then
    wmesaj := 'Parameter pzileLucratoare not defined!';
    raise exceptie;
  end if;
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

  dataTemp := to_date(pdata, 'dd/mm/yyyy');

  while zileLucratoareAdaugate < pzileLucratoare loop
    --### Adaugare zi
    dataTemp := dataTemp + 1;
  
    --### Daca ziua este 1 => s-a schimbat luna => preia o noua lista de holiday  
    SELECT to_number(to_char(dataTemp, 'dd')),
           to_number(to_char(dataTemp, 'mm')),
           to_number(to_char(dataTemp, 'yyyy'))
      into wday, wmonth, wyear
      FROM DUAL;
    if wday = 1 OR counter = 0 then
      --### Prima zi dintr-o luna ( daca e prima iteratie tot trebuie luat)
      begin
        SELECT HOLIDAY_LIST
          into holidayList
          FROM fcbov.STTM_LCL_HOLIDAY t
         WHERE t.month = wmonth
           AND t.year = wyear
           AND t.branch_code = pbranch; --### Update holiday list cand luna noua
      exception
        when no_data_found then
          wmesaj := 'No holiday list found for year:' || wyear ||
                    ' ,month:' || wmonth || ' ,branch:' || pbranch;
          raise exceptie;
      end;
    end if;
  
    --### Sarbatoare (Daca nu este sarbatoare si nu este weekend creste)
    if substr(holidayList, wday, 1) = 'W' then
      --### Weekend
      SELECT to_number(to_char(to_date(to_char(dataTemp, 'dd/mm/yyyy'),'dd/mm/yyyy'),'d'))
        into wday
        FROM DUAL; --### zi saptamana (7=sambata,1=duminica,2=luni)
      if wday <> 1 and wday <> 7 then
        zileLucratoareAdaugate := zileLucratoareAdaugate + 1;
      end if;
    end if;
    --### Daca este 'H' nu face nimic nu creste numarul de zile lucratoare
  
    counter := counter + 1;
  end loop;

  --### Returnare data rezultat ca varchar2
  dataResult:= to_char(dataTemp, 'dd/mm/yyyy');
  wmesaj := 'OK';
  return wmesaj;

EXCEPTION
  when exceptie then
    rollback;
    return wmesaj;
  WHEN OTHERS THEN
    rollback;
    wmesaj := substr(DBMS_UTILITY.format_error_backtrace || sqlerrm, 1, 255);
    return wmesaj;
end bank_date_plus;

/
