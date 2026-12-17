-- ============================================================================
-- BOVASIG Local DB — Core Ordered Deployment Runner
-- ============================================================================
-- Expects DEFINEs: BOVASIG_USER, BOVASIG_PASS, LOCAL_CONNECT_STRING
-- (loaded automatically by deploy_all.sql via config.sql, or injected by
-- deploy_local.ps1 / deploy_local.sh).
-- ============================================================================

SET ECHO OFF
SET FEEDBACK ON
SET VERIFY OFF
SET SERVEROUTPUT ON SIZE UNLIMITED
SET SQLBLANKLINES ON
SET TIMING ON
WHENEVER SQLERROR CONTINUE

PROMPT ========================================================================
PROMPT BOVASIG Local Database Deployment Starting
PROMPT ========================================================================
SELECT USER                                       AS connected_user,
       SYS_CONTEXT('USERENV', 'DB_NAME')          AS db_name,
       SYS_CONTEXT('USERENV', 'SERVICE_NAME')     AS service_name,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS')  AS started_at
  FROM dual;

-- Step 1: Loopback Database Links (requires DEFINE ON for credentials/connect string)
SET DEFINE ON
@@01_dblinks/create_dblinks.sql

-- Disable substitution variable prompts for all DDL/PLSQL units (3+ files contain '&')
SET DEFINE OFF

-- Step 2: Sequences (30)
@@02_sequences/_run_sequences.sql

-- Step 3: Types — object types before collection types (11)
@@03_types/_run_types.sql

-- Step 4: Tables (193)
@@04_tables/_run_tables.sql

-- Step 5: Indexes (126 — created before constraints so PK/UK reuse unique indexes)
@@05_indexes/_run_indexes.sql

-- Step 6: Table Constraints (113 — excludes 38 orphan constraints archived separately)
@@06_constraints/_run_constraints.sql

-- Step 7: Foreign Key Ref Constraints (1)
@@07_ref_constraints/_run_ref_constraints.sql

-- Step 8: Views (6 — CREATE OR REPLACE FORCE)
@@08_views/_run_views.sql

-- Step 9: Package Specifications (23)
@@09_package_specs/_run_package_specs.sql

-- Step 10: Functions (40)
@@10_functions/_run_functions.sql

-- Step 11: Procedures (14)
@@11_procedures/_run_procedures.sql

-- Step 12: Package Bodies (22)
@@12_package_bodies/_run_package_bodies.sql

-- Step 13: Seed Parameters (BV_PARAMETRII: FCUBS_SCHEMA='FCUBS', BOVSECURITY_SCHEMA='BOVASIG')
@@13_seed_data/seed_bv_parametrii.sql

-- Step 14: Recompile schema & print verification report
@@99_post_deploy/compile_and_verify.sql

SET TIMING OFF
SET DEFINE ON
