-- ============================================================================
-- BOVASIG Local DB — Post-Deploy Recompile & Verification Report
-- ============================================================================

PROMPT
PROMPT ========================================================================
PROMPT Recompiling BOVASIG schema objects...
PROMPT ========================================================================

BEGIN
    DBMS_UTILITY.COMPILE_SCHEMA(schema => USER, compile_all => FALSE, reuse_settings => TRUE);
END;
/

PROMPT
PROMPT --- 1. Database Links Created (pointing to local DB) ---
COLUMN db_link  FORMAT A24
COLUMN username FORMAT A18
COLUMN host     FORMAT A48
SELECT db_link, username, host
  FROM user_db_links
 ORDER BY db_link;

PROMPT
PROMPT --- 2. Deployed Object Summary (VALID vs INVALID) ---
COLUMN object_type FORMAT A22
SELECT object_type,
       COUNT(*)                                                AS total_count,
       SUM(CASE WHEN status = 'VALID'   THEN 1 ELSE 0 END)     AS valid_count,
       SUM(CASE WHEN status = 'INVALID' THEN 1 ELSE 0 END)     AS invalid_count
  FROM user_objects
 GROUP BY object_type
 ORDER BY object_type;

PROMPT
PROMPT --- 3. Remaining Invalid Objects (if any) ---
PROMPT Note: Views/PLSQL referencing external schemas (FCUBS.*, PHBOV.*, BOVASIG_PHUB.*)
PROMPT       over the loopback DB links will remain INVALID until those schemas/stubs exist locally.
COLUMN object_name FORMAT A36
COLUMN status      FORMAT A10
SELECT object_type, object_name, status
  FROM user_objects
 WHERE status <> 'VALID'
 ORDER BY object_type, object_name;

PROMPT
PROMPT ========================================================================
PROMPT BOVASIG Local DB Deployment Finished.
PROMPT ========================================================================
