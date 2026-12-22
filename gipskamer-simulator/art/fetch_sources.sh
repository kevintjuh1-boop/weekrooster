#!/usr/bin/env bash
# Haalt de open bronbestanden op die de Blender-pijplijn nodig heeft (geen installatiescripts).
#  - ara3d-data          CC0  : MakeHuman-lichaam, morph targets, huid, kleding, haar
#  - abussola-med-models CC-BY: BodyParts3D-skelet/spieren (zie CREDITS.md)
set -euo pipefail
cd "$(dirname "$0")"; mkdir -p _cache/glb _cache/npm; cd _cache/npm
for p in ara3d-data@1.4.0 abussola-med-models@1.2.0; do
  n=${p%@*}; [ -d "$n" ] || { mkdir "$n"; (cd "$n" && npm pack "$p" --ignore-scripts --silent && tar xzf ./*.tgz); }
done
[ -d node_modules/@gltf-transform ] || npm i --ignore-scripts --silent @gltf-transform/core@4 @gltf-transform/extensions@4 @gltf-transform/functions@4 meshoptimizer
cp ../../decode_glb.mjs .
node decode_glb.mjs abussola-med-models/package/detail/skeleton-male.glb ../glb/skeleton.glb
node decode_glb.mjs abussola-med-models/package/models/anatomy-male.glb ../glb/anatomy.glb
cp abussola-med-models/package/detail/skeleton-catalog.json ../glb/

# Geluid: echte opnames uit het Ubuntu-pakket minetest-data en SFX Kit (CC0) via npm; licenties per bestand in CREDITS.md
cd ..; mkdir -p geluid/minetest geluid/sfxkit geluid/tmp; cd geluid/tmp
apt-get download minetest-data; dpkg -x minetest-data_*.deb deb; find deb -name "*.ogg" -exec cp {} ../minetest/ \;
npm pack @fastmotion/sfx@0.7.0 --ignore-scripts --silent; tar xzf fastmotion-sfx-*.tgz; find package/sounds -name "*.flac" -exec cp {} ../sfxkit/ \;
