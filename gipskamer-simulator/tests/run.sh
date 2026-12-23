#!/usr/bin/env bash
# Draait parsercontrole en alle suites parallel.  tests/run.sh
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; T=$(mktemp -d); tests/check.sh || exit 1
for s in cast sim traject opslag data sessie letsel been kind wacht vorm gesprek breuk plek val persoon; do (timeout 90 $G --headless -s tests/run_tests.gd -- $s >$T/$s 2>&1; echo $? >$T/$s.rc) & done
(timeout 90 $G --headless -s tests/test_bediening.gd >$T/bediening 2>&1; echo $? >$T/bediening.rc) &
(timeout 110 $G --headless -s tests/test_val.gd -- niveau=0 vlug >$T/valspel 2>&1; echo $? >$T/valspel.rc) &
(timeout 110 $G --headless -s tests/test_bed.gd >$T/bed 2>&1; echo $? >$T/bed.rc) &
(timeout 110 $G --headless -s tests/test_mikken.gd >$T/mikken 2>&1; echo $? >$T/mikken.rc) &
(timeout 90 $G --headless -s tests/test_stem.gd >$T/stem 2>&1; echo $? >$T/stem.rc) &
(timeout 90 $G --headless -s tests/test_beweging.gd >$T/beweging 2>&1; echo $? >$T/beweging.rc) &
for k in knie enkel elleboog kern; do (timeout 110 $G --headless -s tests/test_rom.gd -- $T $k niveau=0 vlug >$T/rom_$k 2>&1; echo $? >$T/rom_$k.rc) & done
for k in daan sanne amir; do (timeout 110 $G --headless -s tests/test_sling.gd -- niveau=0 vlug wie=$k >$T/sling_$k 2>&1; echo $? >$T/sling_$k.rc) & done
(timeout 110 $G --headless -s tests/test_trap.gd -- $T trap niveau=0 vlug >$T/trap 2>&1; echo $? >$T/trap.rc) &
for k in krukken mitella draagband; do (timeout 90 $G --headless -s tests/test_lopen.gd -- $k >$T/lopen_$k 2>&1; echo $? >$T/lopen_$k.rc) & done; wait
R=0; for s in cast sim traject opslag data sessie letsel been kind wacht vorm gesprek breuk plek val persoon bediening beweging lopen_krukken lopen_mitella lopen_draagband valspel bed mikken stem trap rom_knie rom_enkel rom_elleboog rom_kern sling_daan sling_sanne sling_amir; do grep -vE "^Godot|^$" $T/$s; { [ "$(cat $T/$s.rc)" = 0 ] && ! grep -q "SCRIPT ERROR" $T/$s; } || R=1; done; rm -r "$T"; [ $R = 0 ] && echo "ALLES GESLAAGD" || echo "ER ZIJN FOUTEN"; exit $R
