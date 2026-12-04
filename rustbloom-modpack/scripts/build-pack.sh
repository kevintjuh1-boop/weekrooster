#!/usr/bin/env bash
# Bouwt het Rustbloom-modpack: haalt de mods op en exporteert een .mrpack
# Nodig: packwiz (https://packwiz.infra.link) en internet.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/pack"

if ! command -v packwiz >/dev/null 2>&1; then
  echo "packwiz niet gevonden. Installeer het met:  go install github.com/packwiz/packwiz@latest"
  exit 1
fi

failed=()
while read -r source slug; do
  [[ -z "${source:-}" || "$source" == \#* ]] && continue
  if [[ -f "mods/$slug.pw.toml" ]]; then
    echo "= $slug staat er al"
    continue
  fi
  case "$source" in
    mr) cmd=(packwiz modrinth add "$slug" -y) ;;
    cf) cmd=(packwiz curseforge add "$slug" -y) ;;
    *)  echo "Onbekende bron: $source"; continue ;;
  esac
  echo "+ $slug ($source)"
  "${cmd[@]}" || failed+=("$source $slug")
done < "$ROOT/mods.txt"

packwiz refresh
packwiz modrinth export -o "$ROOT/Rustbloom-$(grep '^version' pack.toml | cut -d'"' -f2).mrpack"

if (( ${#failed[@]} )); then
  echo
  echo "Deze mods konden niet worden toegevoegd (controleer de slug of 1.21.1-versie):"
  printf '  - %s\n' "${failed[@]}"
fi
