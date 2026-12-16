--------------------------------------------------------
--  DDL for Function TEST_UPDATE_STTM_CUST_ACCOUNT
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."TEST_UPDATE_STTM_CUST_ACCOUNT" (pbranch varchar2, pcont varchar2, pstmt_no int)
return varchar2 is
exceptie exception;
wmesaj varchar2(4000);

pdate date;

  begin

  begin
    select today into pdate from fcbov.sttm_dates where branch_code=301;
  exception
  when no_data_found then
    wmesaj:='Banking date not found in fcbov.sttm_dates!';
    raise exceptie;
  end;


  fcbov.global.pr_init(pbranch,'SYSTEM');

  update fcbov.STTM_CUST_ACCOUNT
  set last_statement_no=pstmt_no,
  last_generation_date=pdate
  where cust_ac_no=pcont;

  commit;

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
end test_update_sttm_cust_account;

/
