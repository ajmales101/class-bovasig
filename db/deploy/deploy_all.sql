-- ============================================================================
-- BOVASIG Local DB — Master Deployment Script (SQL*Plus / SQLcl / SQL Dev)
-- ============================================================================
-- Connect as BOVASIG to your target local Oracle database and run:
--   @deploy_all.sql
--
-- Before running, edit config.sql if you want a custom password or explicit
-- LOCAL_CONNECT_STRING (default 'AUTO' points all 3 DB links back to the exact
-- local DB service you are connected to).
--
-- For automated CLI deployment (including optional DBA setup), use:
--   Windows:  .\deploy_local.ps1
--   Linux:    ./deploy_local.sh
-- ============================================================================

SET DEFINE ON
@@config.sql
@@_deploy_core.sql
