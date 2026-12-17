-- ============================================================================
-- BOVASIG Local DB — BOVSECURITY Object Grants to BOVASIG (Interactive Wrapper)
-- ============================================================================
-- Optional script for environments where BOVSECURITY is a separate schema.
-- Run as BOVSECURITY owner or as SYS AS SYSDBA / SYSTEM connected to your PDB:
--   @00c_bovsecurity_grants.sql
--
-- Grants SELECT / INSERT / UPDATE on all 6 referenced security/config tables
-- from &BOVSECURITY_SCHEMA to &BOVASIG_USER. When &BOVSECURITY_SCHEMA equals
-- &BOVASIG_USER (default: both 'BOVASIG'), no cross-schema grants are needed.
-- ============================================================================

SET DEFINE ON
@@config.sql
@@_bovsecurity_grants_core.sql
