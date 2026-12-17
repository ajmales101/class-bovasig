#!/usr/bin/env bash
set -euo pipefail

# ============================================================================
# BOVASIG Local Oracle Deployment (Linux / macOS / Docker)
# ============================================================================
# Usage:
#   ./deploy_local.sh --connect localhost:1521/FREEPDB1 --pass bovasig123
#   ./deploy_local.sh --connect localhost:1521/FREEPDB1 --run-dba-setup --dba-pass Oracle123
# ============================================================================

CONNECT_STRING="localhost:1521/FREEPDB1"
BOVASIG_USER="BOVASIG"
BOVASIG_PASS="bovasig123"
FCUBS_SCHEMA="FCUBS"
BOVSECURITY_SCHEMA="BOVASIG"
RUN_DBA_SETUP="false"
RUN_FCUBS_GRANTS="false"
RUN_BOVSECURITY_GRANTS="false"
DBA_USER="SYS"
DBA_PASS=""
DBA_SYSDBA="true"
CLIENT_TOOL=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --connect)          CONNECT_STRING="$2"; shift 2 ;;
    --user)             BOVASIG_USER="$2"; shift 2 ;;
    --pass)             BOVASIG_PASS="$2"; shift 2 ;;
    --fcubs-schema)            FCUBS_SCHEMA="$2"; shift 2 ;;
    --bovsecurity-schema)      BOVSECURITY_SCHEMA="$2"; shift 2 ;;
    --run-dba-setup)           RUN_DBA_SETUP="true"; shift ;;
    --run-fcubs-grants)        RUN_FCUBS_GRANTS="true"; shift ;;
    --run-bovsecurity-grants)  RUN_BOVSECURITY_GRANTS="true"; shift ;;
    --dba-user)         DBA_USER="$2"; shift 2 ;;
    --dba-pass)         DBA_PASS="$2"; shift 2 ;;
    --no-sysdba)        DBA_SYSDBA="false"; shift ;;
    --client)           CLIENT_TOOL="$2"; shift 2 ;;
    -h|--help)
      echo "Usage: $0 [--connect host:port/service] [--user BOVASIG] [--pass bovasig123] [--fcubs-schema FCUBS] [--bovsecurity-schema BOVASIG] [--run-dba-setup] [--run-fcubs-grants] [--run-bovsecurity-grants] [--dba-user SYS --dba-pass <pw>]"
      exit 0
      ;;
    *) echo "Unknown argument: $1"; exit 1 ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOGS_DIR="${SCRIPT_DIR}/logs"
mkdir -p "${LOGS_DIR}"
LOG_FILE="${LOGS_DIR}/deploy_$(date +%Y%m%d_%H%M%S).log"

if [[ -z "${CLIENT_TOOL}" ]]; then
  if command -v sql >/dev/null 2>&1; then
    CLIENT_TOOL="sql"
  elif command -v sqlplus >/dev/null 2>&1; then
    CLIENT_TOOL="sqlplus"
  else
    echo "Error: Neither 'sql' (SQLcl) nor 'sqlplus' found in PATH." >&2
    exit 1
  fi
fi

echo "========================================================================"
echo " BOVASIG Local Oracle Deployment"
echo "========================================================================"
echo " Client Tool    : ${CLIENT_TOOL}"
echo " Target DB      : ${CONNECT_STRING}"
echo " Target Schema  : ${BOVASIG_USER}"
echo " Loopback Links : FCRPTPRD, PHUB, PHUB_BOVASIG_LINK -> ${CONNECT_STRING}"
echo " Log File       : ${LOG_FILE}"
echo "========================================================================"

cd "${SCRIPT_DIR}"

if [[ "${RUN_DBA_SETUP}" == "true" || "${RUN_FCUBS_GRANTS}" == "true" || "${RUN_BOVSECURITY_GRANTS}" == "true" ]]; then
  if [[ -z "${DBA_PASS}" ]]; then
    read -r -s -p "Enter password for DBA user ${DBA_USER}: " DBA_PASS
    echo
  fi
  if [[ "${DBA_SYSDBA}" == "true" ]]; then
    DBA_CONN="${DBA_USER}/${DBA_PASS}@${CONNECT_STRING} AS SYSDBA"
  else
    DBA_CONN="${DBA_USER}/${DBA_PASS}@${CONNECT_STRING}"
  fi

  if [[ "${RUN_DBA_SETUP}" == "true" ]]; then
    echo "[Step 0a] Running DBA setup..."
    "${CLIENT_TOOL}" -S "${DBA_CONN}" <<EOF | tee -a "${LOG_FILE}"
SET DEFINE ON
DEFINE BOVASIG_USER = '${BOVASIG_USER}'
DEFINE BOVASIG_PASS = '${BOVASIG_PASS}'
DEFINE FCUBS_SCHEMA = '${FCUBS_SCHEMA}'
DEFINE BOVSECURITY_SCHEMA = '${BOVSECURITY_SCHEMA}'
DEFINE LOCAL_CONNECT_STRING = '${CONNECT_STRING}'
@_dba_setup_core.sql
EXIT
EOF
  fi

  if [[ "${RUN_DBA_SETUP}" == "true" || "${RUN_FCUBS_GRANTS}" == "true" ]]; then
    echo "[Step 0b] Granting ${FCUBS_SCHEMA} objects to ${BOVASIG_USER}..."
    "${CLIENT_TOOL}" -S "${DBA_CONN}" <<EOF | tee -a "${LOG_FILE}"
SET DEFINE ON
DEFINE BOVASIG_USER = '${BOVASIG_USER}'
DEFINE FCUBS_SCHEMA = '${FCUBS_SCHEMA}'
@_fcubs_grants_core.sql
EXIT
EOF
  fi

  if [[ "${RUN_DBA_SETUP}" == "true" || "${RUN_BOVSECURITY_GRANTS}" == "true" ]]; then
    echo "[Step 0c] Granting ${BOVSECURITY_SCHEMA} objects to ${BOVASIG_USER} (if separate schema)..."
    "${CLIENT_TOOL}" -S "${DBA_CONN}" <<EOF | tee -a "${LOG_FILE}"
SET DEFINE ON
DEFINE BOVASIG_USER = '${BOVASIG_USER}'
DEFINE BOVSECURITY_SCHEMA = '${BOVSECURITY_SCHEMA}'
@_bovsecurity_grants_core.sql
EXIT
EOF
  fi
fi

echo "[Step 1-14] Deploying loopback DB links, BOVASIG units, and BV_PARAMETRII seed..."
"${CLIENT_TOOL}" -S "${BOVASIG_USER}/${BOVASIG_PASS}@${CONNECT_STRING}" <<EOF | tee -a "${LOG_FILE}"
SET DEFINE ON
DEFINE BOVASIG_USER = '${BOVASIG_USER}'
DEFINE BOVASIG_PASS = '${BOVASIG_PASS}'
DEFINE FCUBS_SCHEMA = '${FCUBS_SCHEMA}'
DEFINE BOVSECURITY_SCHEMA = '${BOVSECURITY_SCHEMA}'
DEFINE LOCAL_CONNECT_STRING = '${CONNECT_STRING}'
@_deploy_core.sql
EXIT
EOF

echo "Deployment finished! Full log saved to: ${LOG_FILE}"
