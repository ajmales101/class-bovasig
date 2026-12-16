--------------------------------------------------------
--  DDL for Procedure TEST_LONG_JOB
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "BOVASIG"."TEST_LONG_JOB" IS
    v_proces      NUMBER;
    v_start_time  DATE := SYSDATE;
BEGIN
    SELECT seq_test_long_job.NEXTVAL
      INTO v_proces
      FROM dual;

    message_online_log(
        v_proces,
        1,
        'test_long_job',
        SYSDATE,
        'START test_long_job',
        'TEST_USER',
        'ONLINE'
    );

    WHILE SYSDATE < v_start_time + (20 / 1440) LOOP
        NULL;
    END LOOP;

    message_online_log(
        v_proces,
        1,
        'test_long_job',
        SYSDATE,
        'END test_long_job',
        'TEST_USER',
        'ONLINE'
    );

EXCEPTION
    WHEN OTHERS THEN
        message_online_log(
            NVL(v_proces, -1),
            2,
            'test_long_job',
            SYSDATE,
            SQLERRM,
            'TEST_USER',
            'ONLINE'
        );
END;

/
