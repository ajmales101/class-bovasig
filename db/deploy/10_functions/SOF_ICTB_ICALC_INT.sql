--------------------------------------------------------
--  DDL for Function SOF_ICTB_ICALC_INT
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."SOF_ICTB_ICALC_INT" (pidproces in out number, pstart_date in date, pend_date in date, puser in varchar2, pdate in date)
RETURN varchar2 is
-- pidproces si pstart_date si pend_date ca parametri
wmesaj varchar2(4000);
exceptie exception;

wcnt number;

-------------
-----------
-----------


begin

  if pidproces is null then
     select bv_processes_sq.nextval into pidproces  from dual;
  end if;


  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,pdate
  ,'Started function sof_ictb_icalc_int'
  ,puser
  ,'batch'
  ,'');

  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,pdate
  ,'Inserting into stg_sof_ictb_icalc_brn_cr'
  ,puser
  ,'batch'
  ,'');

  EXECUTE IMMEDIATE 'TRUNCATE TABLE stg_sof_ictb_icalc_brn_cr';
  INSERT INTO stg_sof_ictb_icalc_brn_cr(SOF_ACC, SOF_PROD, SOF_TO_DT, NO_OF_BRNS, PID, Creation_Date)
  select ACC, PROD, TO_DT, count(DISTINCT BRN) as NO_OF_BRNS, pidproces, sysdate
  from FCUBS.ictb_icalc_stmt_ee_cu
  where
  to_dt between pstart_date and
  pend_date
  group by acc, PROD, TO_DT;
  wcnt := SQL%ROWCOUNT;
  commit;


  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,pdate
  ,'Finished inserting into stg_sof_ictb_icalc_brn_cr lines ' || wcnt
  ,puser
  ,'batch'
  ,'');


  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,pdate
  ,'Inserting into STG_sof_brndif'
  ,puser
  ,'batch'
  ,'');


  EXECUTE IMMEDIATE 'TRUNCATE TABLE STG_sof_brndif';

  INSERT INTO STG_sof_brndif(BRANCH_code, VALUE_DT, SOF_PROD, SOF_AC_NO, CREA_DATE, PID)
  SELECT distinct ace.BRANCH_code,ace.VALUE_DT ,SUBSTR(ace.TRN_rEF_NO, 4, 4) sof_prod,ace.AC_NO sof_ac_no,sysdate crea_date, pidproces
  FROM bv_all_ac_entries ace
  ,stg_sof_ictb_icalc_brn_cr Br_sch
  WHERE 1=1
  and value_dt between pstart_date and pend_date
  and br_sch.no_of_brns>1
  and ace.AC_NO = Br_sch.sof_ACC
  AND ace.MODULE = 'IC'
  AND ace.EVENT_code = 'ILIQ';
  wcnt := SQL%ROWCOUNT;
  commit;


  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,pdate
  ,'Finished inserting into STG_sof_brndif lines ' || wcnt
  ,puser
  ,'batch'
  ,'');



  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,pdate
  ,'Inserting into sof_int_all_cr'
  ,puser
  ,'batch'
  ,'');


  EXECUTE IMMEDIATE 'TRUNCATE TABLE sof_int_all_cr';
  INSERT INTO sof_int_all_cr(TO_DT, BRN, ACC, UDE_ID, PRODUCT_DESCRIPTION, UDE_VALUE, RATE, SUMA, PID, CREATION_DATE)
  select to_dt,
i.brn,
i.acc,
i.ude_id,
t.product_description,
ude_value,
trim(rtrim(to_char(i.ude_value, 'FM999999999999990.9999999999'), '.')) as rate,
trim(to_char(i.suma_round, '99999999999999990.9999')) as suma,
pidproces,
sysdate
from (select *
from (select row_number() over(partition by acc, to_dt, ude_id, ude_value order by ude_value desc) rn,
round(t.suma, 4) as suma_round,
t.*
from (select sum(to_number(case
when substr(result, 1, 1) = '.' then
'0'
else
''
end ||
SUBSTR(result,
1,
INSTR(result, '.')) ||
SUBSTR(result,
INSTR(result, '.') + 1,
10)))
over(partition by acc, to_dt, ude_id, ude_value order by to_dt) as suma,
t.*
from FCUBS.ictb_icalc_stmt_ee_cu t, stg_sof_ictb_icalc_brn_cr BRANCH
where ude_id like 'CR%'
AND ACC = T.ACC
AND PROD = t.PROD
AND TO_DT = t.TO_DT
AND BRANCH.sof_ACC = T.ACC
AND T.PROD = BRANCH.sof_PROD
AND T.TO_DT = BRANCH.sof_TO_DT
AND t.brn = decode( BRANCH.NO_OF_BRNS , 1,  t.brn,--- NU SI A SCHIMBTAT SUCURSALA

              (SELECT distinct branch_code
FROM STG_sof_brndif
WHERE (1=1)
and sof_AC_NO = ACC
AND sof_prod = T.PROD
AND VALUE_DT = TO_DT + 1)))
t)
where rn = 1) i
inner join FCUBS.cstm_product t on i.prod = t.product_code
where (1=1)
and to_dt between pstart_date and pend_date;
wcnt := SQL%ROWCOUNT;
  commit;


  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,pdate
  ,'Finished inserting into sof_int_all_cr lines ' || wcnt
  ,puser
  ,'batch'
  ,'');




  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,pdate
  ,'Inserting into sof_int_all_dr'
  ,puser
  ,'batch'
  ,'');

  EXECUTE IMMEDIATE 'truncate table sof_int_all_dr';
  insert into sof_int_all_dr(BRN, ACC, PRODUCT_DESCRIPTION, RATE, Suma, PID, CREATION_DATE)
  select i.brn,
  i.acc,
  t.product_description,
  trim(rtrim(to_char(i.ude_value, 'FM999999999999990.9999999999'), '.')) as rate,
  trim(to_char(i.suma_result,'99999999999999990.9999')) as suma,
  pidproces,
  sysdate
  from (
    select round(sum(to_number(case when substr(result,1,1)='.' then '0' else '' end
    || SUBSTR(result,1,INSTR(result,'.'))|| SUBSTR(result,INSTR(result,'.')+1, 10))),4) as suma_result
    , acc, brn, prod, ude_value
    from (
      select row_number() over (partition by acc, value_date order by ude_value desc) rn,t.*
      from   FCUBS.ictb_icalc_stmt_ee_cu t
      where UDE_ID like 'DR%'
      and t.brn = decode ((select count(DISTINCT BRN)
      from   FCUBS.ictb_icalc_stmt_ee_cu
              where acc =t.acc AND PROD = T.PROD AND TO_DT=T.TO_DT
              group by acc,PROD,TO_DT)
              ,1,T.brn, (SELECT DISTINCT AC_BRANCH
                                         FROM FCUBS.ACVW_ALL_aC_ENTRIES
                                        WHERE AC_NO = ACC
                                          AND MODULE = 'IC'
                                          AND EVENT = 'ILIQ'
                                          AND SUBSTR(TRN_rEF_NO, 4, 4) = T.PROD
                                          AND VALUE_DT = TO_DT + 1) )  ---stmt_brn_code_prec
    )where rn=1
    and to_dt between pstart_date and pend_date --STATEMENT PERIOD
    group by acc,brn,prod ,ude_value
  )i
  inner join   FCUBS.cstm_product t on i.prod=t.product_code
  where (1=1)
  order by i.ude_value desc;
  wcnt := SQL%ROWCOUNT;
  commit;


  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,pdate
  ,'Finished inserting into sof_int_all_dr lines ' || wcnt
  ,puser
  ,'batch'
  ,'');



  wmesaj:='All tables were successfully populated!';


  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,pdate
  ,wmesaj
  ,puser
  ,'batch'
  ,'');



  message_log
  (pidproces
  ,1 --info
  ,'sof_ictb_icalc_int'
  ,pdate
  ,'Finished function sof_ictb_icalc_int'
  ,puser
  ,'batch'
  ,'');


  return 'OK';


  exception
  when exceptie then
  rollback;


   message_log
  (pidproces
  ,2  --error
  ,'sof_ictb_icalc_int'
  ,pdate
  ,wmesaj
  ,'admin'
  ,'batch'
  ,null);

  --return wmesaj;
when others then
  rollback;
  wmesaj:=substr(DBMS_UTILITY.format_error_backtrace || sqlerrm,1,255);

  message_log
  (pidproces
  ,2  --error
  ,'sof_ictb_icalc_int'
  ,pdate
  ,wmesaj
  ,'admin'
  ,'batch'
  ,null);

end sof_ictb_icalc_int;

/
