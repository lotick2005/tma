#!/usr/bin/env bash
# Сборка демо для itch.io: пресет «itch» (тот же веб, что «Web», но с тегом itch —
# в нём выключены отладочные клавиши 0–9, tma/debug/keys.itch=false в project.godot).
# Результат — build/descensus_itch.zip (index.html в корне архива, как просит itch.io).
#
#   ./tools/build_itch.sh
set -euo pipefail
cd "$(dirname "$0")/.."
G="$(./tools/get_godot.sh --templates | tail -1)"
"$G" --headless --path . --import >/dev/null 2>&1 || true
rm -rf build/itch build/descensus_itch.zip
mkdir -p build/itch
"$G" --headless --path . --export-release "itch" build/itch/index.html
(cd build/itch && zip -q -9 -r ../descensus_itch.zip .)
ls -la build/itch
du -h build/descensus_itch.zip
