#!/usr/bin/env bash
# Snelle parsercontrole van alle scripts (parallel per map). Exit 1 bij fouten.
cd "$(dirname "$0")/.."; G=${GODOT:-godot}
O=$(timeout 60 $G --headless -s tests/check.gd 2>&1); echo "$O" | grep -E "Parse Error|Compile Error|SCRIPT ERROR|ERROR:|at: GDScript|OK|FOUT" | head -${1:-40}; ! echo "$O" | grep -qE "SCRIPT ERROR|ERROR:"
