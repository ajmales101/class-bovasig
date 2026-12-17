--------------------------------------------------------
--  DDL for Procedure KILL_JOB
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "BOVASIG"."KILL_JOB" IS
    wflag        number;
    idproces     number;
    v_start_date DATE;
    v_end_date   DATE;
    wmesaj VARCHAR2(4000);
    exceptie EXCEPTION;

/*
--Andreea - NCHR-15806 - kill stuck sessions from the online job
*/

BEGIN

wflag:=0;

---PASUL 1: selectam ultimul id de proces
    begin
      select max(LG_PROCES) INTO idproces
            FROM bovasig.bv_run_online_log
            WHERE LG_PROGRAM ='test_long_job';
            DBMS_OUTPUT.put_line('aICI' || IDPROCES);
    exception
      when no_data_found
        then wmesaj:='No idproces found';
          raise exceptie;
         end;

if idproces is null
  then wmesaj:='No idproces found';
          raise exceptie;
end if;

--PASUL 2: selectez data de inceput
    begin
      select
           MIN(lg_date_created)
      into v_start_date
      FROM bovasig.bv_run_online_log
      WHERE LG_PROCES = idproces
      and LG_PROGRAM ='test_long_job'
      and lg_desc='START test_long_job';
DBMS_OUTPUT.put_line('aici strat date ' || v_start_date);

    exception
      when no_data_found
        then wmesaj:='No Start record found for the selected process' || idproces;
          raise exceptie;
          end;
          
if v_start_date is null
  then wmesaj:='Start date is null for process' || idproces;
          raise exceptie; 
end if;

--PASUL 3: selectez data de sfarsit
    begin
      select
           lg_date_created
      into v_end_date
      FROM bovasig.bv_run_online_log
      WHERE LG_PROCES = idproces
      and LG_PROGRAM ='test_long_job'
      and lg_desc='END test_long_job';
 RETURN; --ne oprim daca avem linie cu end, procesul nu ruleaza

    exception
      when no_data_found 
        then v_end_date := sysdate;
      WHEN TOO_MANY_ROWS THEN
        RETURN; --ne oprim daca avem mai multe linii cu end
    END;
          
    if v_end_date is null then 
      wmesaj:='End date is null for process' || idproces || ' si exista linie cu end';
              raise exceptie; 
    end if;
DBMS_OUTPUT.put_line('aici end date ' || v_end_date);
--PASUL 4: verificam daca jobul principal dureaza mai mult de 10 minute

       if round((v_end_date -v_start_date)* 24 * 60, 2) >= 1 THEN
             wflag:=1;
             DBMS_OUTPUT.put_line('DURATA');
       end if;

--PASUL 5: verificam daca trebuie oprit jobul

     IF wflag = 1 THEN

    message_online_log(
                idproces,
                1,
                'kill_obpm_daily_trn',
                SYSDATE,
                'LG_PROCES=' || idproces || ' will be stopped because of long time processing.',
                'admin',
                'ONLINE'
            );

begin
    DBMS_SCHEDULER.stop_job
    (
          job_name => 'BOVASIG.TEST_LONG_JOB11',
          force => TRUE
    );
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -27366 THEN
            wmesaj:='The job is not running';
            raise exceptie;
        ELSE
            RAISE;
        END IF;
END;

     message_online_log
    (
    idproces
    ,1  --error
    ,'kill_obpm_daily_trn'
    ,sysdate
    ,'LG_PROCES=' || idproces || ' has been stopped because of long time processing.'
    ,'admin'
    ,'ONLINE'
    );


    END IF;

 exception
    when exceptie then
        rollback;
        message_online_log
        (
            idproces,
            2,
            'kill_obpm_daily_trn',
            SYSDATE,
            wmesaj,
            'admin',
            'ONLINE'
        );
        RETURN;

  when others then
        rollback;
        wmesaj := SUBSTR(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE || ' - ' || SQLERRM, 1, 255);

         message_online_log
        (
            NVL(idproces, 0),
            2,
            'kill_OBPM_daily_trn',
            SYSDATE,
            wmesaj,
            'admin',
            'ONLINE'
        );
        RETURN;

END kill_job;

/
