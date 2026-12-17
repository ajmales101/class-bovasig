-- ============================================================================
-- BOVASIG Local DB Deployment Configuration
-- ============================================================================
-- Edit these defaults when running deploy_all.sql directly from SQL Developer,
-- SQL*Plus, or SQLcl. When using deploy_local.ps1 / deploy_local.sh, command
-- line parameters override these values automatically.
--
-- LOCAL_CONNECT_STRING:
--   'AUTO' -> automatically resolves to:
--             localhost:1521/<current SYS_CONTEXT('USERENV','SERVICE_NAME')>
--   Or set explicitly, e.g.:
--             localhost:1521/FREEPDB1
--             localhost:1521/XEPDB1
--             localhost:1521/ORCLPDB1
-- ============================================================================

DEFINE BOVASIG_USER         = 'BOVASIG'
DEFINE BOVASIG_PASS         = 'bovasig123'
DEFINE FCUBS_SCHEMA         = 'FCUBS'
DEFINE BOVSECURITY_SCHEMA   = 'BOVASIG'
DEFINE LOCAL_CONNECT_STRING = 'AUTO'
