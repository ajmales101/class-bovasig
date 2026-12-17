-- ============================================================================
-- BOVASIG Local DB Deployment — Procedures (14 units)
-- ============================================================================
PROMPT
PROMPT >>> Deploying Procedures (14 files)...

@@DELETE_STG_TABELS.sql
@@INSERT_CLOSE_FLAG_BV_FEES_ACCOUNT_SET.sql
@@INSERT_STG_AUDIT_COL_SCHEDULE.sql
@@INSERT_TRN_268325.sql
@@INSERT_TRN_INTO_STG_CASA.sql
@@IS_EOD.sql
@@KILL_JOB.sql
@@MESSAGE_LOG.sql
@@MESSAGE_ONLINE_LOG.sql
@@RUN_SOF_EOY_AUX.sql
@@RUN_SOF_EOY_OLD.sql
@@RUN_SOF_EOY.sql
@@TEST_LONG_JOB.sql
@@TRN_TO_UPDATE_268325.sql

PROMPT <<< Completed Procedures.
