#!/usr/bin/env bash
# Bouwt alle modellen en geluiden opnieuw uit de bronnen. Vereist: blender >= 4.0, node, python3 + numpy.
set -euo pipefail
cd "$(dirname "$0")"; A=../assets; [ -f _cache/glb/anatomy.glb ] || ./fetch_sources.sh
B() { blender -b --factory-startup -P "$@" 2>&1 | grep -E "KLAAR|Error|Traceback|PROFIEL" || true; }
mkdir -p $A/models $A/audio
for c in patient_ria patient_henk patient_sanne patient_daan patient_els patient_amir patient_noor patient_sem ouder_karin arts_yilmaz bezoeker_joost bezoeker_mevr_bos handen; do B blender/build_characters.py -- $c $A/models & done
B blender/build_hospital.py -- $A/models & B blender/build_saw.py -- $A/models & python3 make_audio.py $A/audio & wait
blender -b --factory-startup -P art/blender/build_chest.py -- assets/models/patient_ria.glb assets/models/borstkas.glb
B blender/build_crutch.py -- $A/models
