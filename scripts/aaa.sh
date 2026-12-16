#!/bin/sh
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
exec "$SCRIPT_DIR/javarun2.sh" STATEMENTS.XmlBOV GSIT batch
