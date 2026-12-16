#!/bin/sh
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
FILENAME="${BOVASIG_NEWUSER_FILE:-/u01/app/bovasig_home/CLASE/newuser.txt}"
"$SCRIPT_DIR/javarun2.sh" UTILS.BOV_USER_MANAGER "$@" > "$FILENAME"
