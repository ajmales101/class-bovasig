#!/bin/sh
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
exec mvn -f "$SCRIPT_DIR/../pom.xml" clean package "$@"
