#!/bin/sh
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
JAR_FILE="${BOVASIG_JAR:-$SCRIPT_DIR/../target/class-bovasig.jar}"
if [ ! -f "$JAR_FILE" ] && [ -f "$SCRIPT_DIR/class-bovasig.jar" ]; then
    JAR_FILE="$SCRIPT_DIR/class-bovasig.jar"
fi
exec java -cp "$JAR_FILE" "$@"
