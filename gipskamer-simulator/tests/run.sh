#!/usr/bin/env bash
# Draait parsercontrole en alle suites parallel.  tests/run.sh
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; T=$(mktemp -d); tests/check.sh || exit 1
for s in cast sim traject opslag data sessie letsel been kind wacht; do (timeout 90 $G --headless -s tests/run_tests.gd -- $s >$T/$s 2>&1; echo $? >$T/$s.rc) & done
(timeout 90 $G --headless -s tests/test_bediening.gd >$T/bediening 2>&1; echo $? >$T/bediening.rc) & wait
R=0; for s in cast sim traject opslag data sessie letsel been kind wacht bediening; do grep -vE "^Godot|^$" $T/$s; { [ "$(cat $T/$s.rc)" = 0 ] && ! grep -q "SCRIPT ERROR" $T/$s; } || R=1; done; rm -r "$T"; [ $R = 0 ] && echo "ALLES GESLAAGD" || echo "ER ZIJN FOUTEN"; exit $R
