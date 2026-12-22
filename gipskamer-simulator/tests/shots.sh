#!/usr/bin/env bash
# tests/shots.sh <script zonder .gd> <uitvoermap> <deel...> : beeldcontrole, delen parallel (max 3 tegelijk)
cd "$(dirname "$0")/.."; X=$1; O=$2; shift 2
for d in "$@"; do timeout ${T:-85} xvfb-run -a godot --rendering-method forward_plus --audio-driver Dummy --fixed-fps 15 -s tests/$X.gd -- "$O" $d ${X2:-niveau=0} 2>&1 | grep -E "ERROR|at: |\[[0-9]+\]|MELD" | grep -v haper | head -30 & done; wait
