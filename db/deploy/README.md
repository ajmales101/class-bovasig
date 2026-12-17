# BOVASIG Local Oracle Database Deployment (`db/deploy`)

Structured, dependency-ordered deployment package built from all 620 Oracle DDL units in `db/bovasig/`, configured for **local Oracle deployment** with **self-pointing (loopback) database links**.

## What Was Fixed vs. Raw SQL Developer Export
1. **Dependency-ordered execution**:
   - `01_dblinks` → `02_sequences` → `03_types` (base `OBJECT` types before `TABLE OF` collection types) → `04_tables` → `05_indexes` → `06_constraints` → `07_ref_constraints` → `08_views` → `09_package_specs` → `10_functions` → `11_procedures` → `12_package_bodies` → `99_post_deploy`.
2. **Loopback Database Links pointing to the same local DB**:
   - All 3 referenced DB links — **`FCRPTPRD`** (36 refs), **`PHUB`** (10 refs), and **`PHUB_BOVASIG_LINK`** (4 refs) — are created by `01_dblinks/create_dblinks.sql` pointing back to the **exact same local Oracle database** you are deploying into (replacing the masked `IDENTIFIED BY VALUES ':1'` and remote TNS aliases in the original export).
   - Automatically verifies all 3 links via `SELECT ... FROM DUAL@<link>`.
3. **Relative `@@` paths & `SET DEFINE OFF`**:
   - Replaces hardcoded `C:\Users\...\Desktop\bovasig\...` paths with relative `@@` includes, and sets `SET DEFINE OFF` before DDL/PLSQL so `&` characters in source files never prompt or fail.
4. **Standardized Tablespace (`BOVASIG`)**:
   - All tables, indexes, constraints, LOB segments, and PL/SQL dynamic DDL clauses have been standardized to `TABLESPACE "BOVASIG"` (zero remaining `USERS` tablespace references).
5. **Orphan Constraints Isolated**:
   - 38 constraint scripts referencing unexported dated backup tables (e.g., `BV_ALL_AC_ENTRIES_20260911`, `STG_ACTB_DAILY_LOG_20260907`) were moved to `optional_orphan_constraints/` so they don't raise spurious `ORA-00942` errors during local deployment.

## Folder Structure

| Folder / File | Units | Description |
|---|---:|---|
| `config.sql` | — | Local defaults (`BOVASIG_USER`, `BOVASIG_PASS`, `FCUBS_SCHEMA='FCUBS'`, `BOVSECURITY_SCHEMA='BOVASIG'`, `LOCAL_CONNECT_STRING='AUTO'`) |
| `00_dba_setup.sql` | 1 | Run once as `SYS`/`SYSTEM`: creates `BOVASIG` tablespace, `BOVASIG` user, grants, and sets `GLOBAL_NAMES=FALSE` |
| `00b_fcubs_grants.sql` | 107 | Run as `FCUBS` or `SYS`/`SYSTEM`: grants `SELECT` / `INSERT` / `UPDATE` / `EXECUTE` on all 107 referenced `FCUBS.*` objects to `BOVASIG` |
| `00c_bovsecurity_grants.sql` | 6 | Optional — run as `BOVSECURITY` or `SYS`/`SYSTEM` when security tables live in a separate schema (no-op when `BOVSECURITY_SCHEMA = BOVASIG`) |
| `01_dblinks/create_dblinks.sql` | 3 | Creates loopback DB links `FCRPTPRD`, `PHUB`, `PHUB_BOVASIG_LINK` -> same local DB |
| `02_sequences/` | 30 | Sequences |
| `03_types/` | 11 | Object types first, then `TABLE OF` collection types |
| `04_tables/` | 193 | Tables |
| `05_indexes/` | 126 | Indexes (before constraints so PK/UK reuse unique indexes) |
| `06_constraints/` | 113 | Valid table constraints (PK, UK, NOT NULL) |
| `07_ref_constraints/` | 1 | Foreign key constraint (`VAT_TRANSACTION_STATEMENT` → `VAT_STATEMENTS`) |
| `08_views/` | 6 | `FORCE` views |
| `09_package_specs/` | 23 | Package specifications |
| `10_functions/` | 40 | Standalone functions |
| `11_procedures/` | 14 | Standalone procedures |
| `12_package_bodies/` | 22 | Package bodies |
| `13_seed_data/seed_bv_parametrii.sql` | 1 | Idempotent `MERGE` seeding `BV_PARAMETRII` with `FCUBS_SCHEMA = 'FCUBS'` and `BOVSECURITY_SCHEMA = 'BOVASIG'` |
| `99_post_deploy/compile_and_verify.sql` | 1 | Recompiles schema, verifies DB links, prints VALID/INVALID summary |
| `optional_orphan_constraints/` | 38 | Archived constraints for unexported dated backup tables (not run by default) |

## How to Deploy Locally

### Option A — Windows PowerShell (One Command)
```powershell
cd D:\BOV\BOVASIG_APP\class-bovasig\db\deploy

# Fresh local DB (creates BOVASIG tablespace + schema + grants as SYS, then deploys everything):
.\deploy_local.ps1 -ConnectString "localhost:1521/FREEPDB1" -RunDbaSetup -DbaPass "<sys_password>"

# If BOVASIG schema already exists:
.\deploy_local.ps1 -ConnectString "localhost:1521/FREEPDB1" -BovasigPass "bovasig123"
```
*(Replace `FREEPDB1` with your local PDB/service name, e.g. `XEPDB1` or `ORCLPDB1`.)*

### Option B — Linux / macOS / Docker
```bash
cd db/deploy
chmod +x deploy_local.sh

./deploy_local.sh --connect localhost:1521/FREEPDB1 --run-dba-setup --dba-pass "<sys_password>"
```

### Option C — Oracle SQL Developer / SQL*Plus / SQLcl (Interactive)
1. *(Optional)* Edit `config.sql` to set `BOVASIG_PASS` and `LOCAL_CONNECT_STRING` (leave `'AUTO'` to auto-detect `localhost:1521/<current_service_name>`).
2. Connect as **`SYS AS SYSDBA`** (or `SYSTEM`) to your local PDB and run:
   ```sql
   @D:\BOV\BOVASIG_APP\class-bovasig\db\deploy\00_dba_setup.sql
   @D:\BOV\BOVASIG_APP\class-bovasig\db\deploy\00b_fcubs_grants.sql
   @D:\BOV\BOVASIG_APP\class-bovasig\db\deploy\00c_bovsecurity_grants.sql
   ```
3. Connect as **`BOVASIG`** to the same local PDB and run:
   ```sql
   @D:\BOV\BOVASIG_APP\class-bovasig\db\deploy\deploy_all.sql
   ```

## Notes on Loopback DB Links & Invalid Objects
- **`GLOBAL_NAMES`**: `00_dba_setup.sql` sets `GLOBAL_NAMES = FALSE` so Oracle allows DB links named `FCRPTPRD`, `PHUB`, and `PHUB_BOVASIG_LINK` to point to your local PDB service (e.g. `FREEPDB1` / `XEPDB1`) without `ORA-02085`.
- **Docker Oracle Host/Port**: If you run SQL*Plus *inside* the Oracle container, `localhost:1521/<service>` works out of the box. If your local Oracle listener uses a non-default port (e.g. `1522`), pass `-ConnectString "localhost:1522/FREEPDB1"` (or set `LOCAL_CONNECT_STRING` in `config.sql`).
- **External Schema References**: All 3 DB links resolve cleanly to your local database; views or PL/SQL units that query external Core Banking / Payment Hub schemas (`FCUBS.*`, `PHBOV.*`, `BOVASIG_PHUB.*`) over those links will be created and listed in the post-deploy report until those external schemas/tables are also created locally.
