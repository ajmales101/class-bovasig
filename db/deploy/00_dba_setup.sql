-- ============================================================================
-- BOVASIG Local DB — Step 0: DBA Setup (Interactive / SQL Developer Wrapper)
-- ============================================================================
-- Run ONCE as SYS AS SYSDBA or SYSTEM connected to your target local PDB
-- (e.g. FREEPDB1, XEPDB1, ORCLPDB1):
--   @00_dba_setup.sql
--
-- Reads BOVASIG_USER and BOVASIG_PASS from config.sql.
-- ============================================================================

SET DEFINE ON
@@config.sql
@@_dba_setup_core.sql
