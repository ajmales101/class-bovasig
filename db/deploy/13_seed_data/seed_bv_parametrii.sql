-- ============================================================================
-- BOVASIG Local DB — Seed Parameters (BV_PARAMETRII)
-- ============================================================================
-- Idempotently inserts/updates the default schema parameters used dynamically
-- by REPORT_UTILS in Java batch jobs (and editable via the BOVASIG Operations
-- Console Parameters screen):
--   - FCUBS_SCHEMA       = 'FCUBS'   (fallback if unconfigured: 'FCUBS')
--   - BOVSECURITY_SCHEMA = 'BOVASIG' (fallback if unconfigured: 'BOVASIG')
-- ============================================================================

PROMPT
PROMPT >>> Seeding BV_PARAMETRII (FCUBS_SCHEMA = 'FCUBS', BOVSECURITY_SCHEMA = 'BOVASIG')...

MERGE INTO BOVASIG.BV_PARAMETRII dst
USING (
    SELECT 'FCUBS_SCHEMA'       AS pr_nume,
           1                    AS pr_id,
           'FCUBS'              AS pr_valoare1_ro,
           'FCUBS'              AS pr_valoare1_en
      FROM dual
    UNION ALL
    SELECT 'BOVSECURITY_SCHEMA' AS pr_nume,
           1                    AS pr_id,
           'BOVASIG'            AS pr_valoare1_ro,
           'BOVASIG'            AS pr_valoare1_en
      FROM dual
) src
ON (dst.pr_nume = src.pr_nume AND dst.pr_id = src.pr_id)
WHEN MATCHED THEN
    UPDATE SET dst.pr_valoare1_ro  = src.pr_valoare1_ro,
               dst.pr_valoare1_en  = src.pr_valoare1_en,
               dst.pr_verificat_de = 'DEPLOY',
               dst.pr_verificat_la = SYSDATE
WHEN NOT MATCHED THEN
    INSERT (
        pr_par_pk,
        pr_nume,
        pr_id,
        pr_valoare1_ro,
        pr_valoare1_en,
        pr_creat_de,
        pr_creat_la,
        pr_data_i
    )
    VALUES (
        BOVASIG.BV_PARAMETRII_SQ.NEXTVAL,
        src.pr_nume,
        src.pr_id,
        src.pr_valoare1_ro,
        src.pr_valoare1_en,
        'DEPLOY',
        SYSDATE,
        TRUNC(SYSDATE)
    );

COMMIT;

COLUMN pr_nume        FORMAT A22
COLUMN pr_valoare1_en FORMAT A20
COLUMN pr_valoare1_ro FORMAT A20
SELECT pr_par_pk, pr_nume, pr_id, pr_valoare1_en, pr_valoare1_ro
  FROM BOVASIG.BV_PARAMETRII
 WHERE pr_nume IN ('FCUBS_SCHEMA', 'BOVSECURITY_SCHEMA')
 ORDER BY pr_nume;

PROMPT <<< Completed BV_PARAMETRII seed.
