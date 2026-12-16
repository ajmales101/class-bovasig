#!/bin/sh
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
JAR_FILE="${BOVASIG_JAR:-/u01/app/bovasig_home/CLASE/class-bovasig.jar}"
if [ ! -f "$JAR_FILE" ]; then
    if [ -f "$SCRIPT_DIR/class-bovasig.jar" ]; then
        JAR_FILE="$SCRIPT_DIR/class-bovasig.jar"
    elif [ -f "$SCRIPT_DIR/../target/class-bovasig.jar" ]; then
        JAR_FILE="$SCRIPT_DIR/../target/class-bovasig.jar"
    fi
fi
exec java -Xms1G -Xmx5G -cp "$JAR_FILE" "$@"
