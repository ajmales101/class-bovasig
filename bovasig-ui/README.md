# BOVASIG Operations Console (`bovasig-ui`)

Standalone Spring Boot 3 (Java 17 + `ojdbc17`) + React (Vite + TypeScript + Tailwind CSS + TanStack Query) operations UI for BOVASIG.

## Capabilities
1. **Quartz Scheduler (Replaces Linux Crontab):** Replaces `scripts/EOD_Cron.sh` and `scripts/XmlBov_Adhoc_Cron.sh` with 4 non-overlapping `@DisallowConcurrentExecution` Quartz jobs (`EOD_PROCESS_HANDLER_JOB`, `ADHOC_CASA_XMLBOV_JOB`, `ADHOC_FEE_REPORTS_JOB`, `ADHOC_LOAN_STATEMENTS_JOB`) plus custom schedules, EOD ↔ Adhoc mutual exclusion, live cron expression validation, global Standby mode, and Start / Stop / Restart / Pause / Resume controls. Triggers boot **PAUSED** by default (`BOVASIG_AUTO_START_CRON=false`) for safe crontab cutover.
2. **DB Job & Process Monitoring:** `BV_PROCESSES` lifecycle, `BV_RUN_LOG` / `BV_RUN_ONLINE_LOG`, `BV_STTM_DATES`, and Oracle `USER_SCHEDULER_JOBS` / `USER_SCHEDULER_RUNNING_JOBS` / `USER_SCHEDULER_JOB_RUN_DETAILS`.
3. **Running Java Job Monitoring & Live File Progress:** UI-managed `class-bovasig.jar` subprocesses with real-time SSE `stdout`/`stderr` console streaming, **live file generation & concatenation progress tracking** (currently active file, processed/completed file feed, `LOCAL`/`FOREIGN` concatenation breakdown, output batch file cards, completion %, live throughput `files/sec`, ETA, and CSV manifest export), plus automatic host JVM discovery via Java 17 `ProcessHandle`.
4. **Parameter Administration:** Search, create, edit, and deactivate/delete across `BV_PARAMETRII`, `BV_TRN_LIMIT_PARAMS`, `BV_TEMPLATE_DETAILS`, `BV_FEES_ACCOUNT_CLASSES`, and `BV_CHARGE_EXCEPTIONS` via `ACTUALIZARI`.
5. **Full Start / Stop / Restart Controls:** Start, stop, force-kill, and restart across Quartz cron jobs, Java subprocesses, `BV_PROCESSES`, and Oracle `DBMS_SCHEDULER` jobs.

## Roles
- `VIEWER` (`viewer / viewer123`): Read-only monitoring across all pages.
- `OPERATOR` (`operator / operator123`): `VIEWER` + start/stop/rerun DB & Java jobs.
- `ADMIN` (`admin / admin123`): `OPERATOR` + modify all parameter tables.

Override passwords with `BOVASIG_ADMIN_PASS`, `BOVASIG_OPERATOR_PASS`, and `BOVASIG_VIEWER_PASS`. Swap `SecurityConfig.userDetailsService(...)` when ready to connect `BOVSECURITY.H_UTILIZATORI` or LDAP.

## Build Single Deployable JAR
```bash
cd bovasig-ui/frontend
npm install
npm run build

cd ..
mvn clean package
```
This outputs a single self-contained JAR at `bovasig-ui/target/bovasig-ui.jar` with the React frontend embedded.

## Run Locally (Mock Mode — No Oracle Required)
```bash
java -jar bovasig-ui/target/bovasig-ui.jar
# Open http://localhost:8085
```

## Run Against Live Oracle (Linux Production / GSIT / TEST)
```bash
export BOVASIG_DB_URL="jdbc:oracle:thin:@//<host>:1521/<service>"
export BOVASIG_DB_USER="BOVASIG"
export BOVASIG_DB_PASSWORD="<password>"
export BOVASIG_ENV="GSIT"
export BOVASIG_FCUBS_SCHEMA="FCUBS"
export BOVASIG_BOVSECURITY_SCHEMA="BOVASIG"
export BOVASIG_JAR="/u01/app/bovasig_home/CLASE/class-bovasig.jar"
export BOVASIG_WORK_DIR="/u01/app/bovasig_home/CLASE"

java -jar bovasig-ui.jar --spring.profiles.active=oracle
```
