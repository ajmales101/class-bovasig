-- ============================================================================
-- BOVASIG Local DB — FCUBS Object Grants to BOVASIG (Interactive Wrapper)
-- ============================================================================
-- Run as FCUBS or as SYS AS SYSDBA / SYSTEM connected to your target local PDB:
--   @00b_fcubs_grants.sql
--
-- Grants SELECT / INSERT / UPDATE / EXECUTE on all 107 FCUBS objects
-- referenced by BOVASIG SQL units and Java batch jobs to BOVASIG.
-- ============================================================================

SET DEFINE ON
@@config.sql
@@_fcubs_grants_core.sql
