#!/bin/sh
# Depuis un projet déjà importé. GODOT peut désigner un exécutable Godot 4.8.
set -eu
cd "$(dirname "$0")/.."
for fps in 30 60 120 144 240 360; do
    printf '%s FPS  ' "$fps"
    if [ "${1:-}" = "--real" ]; then
        "${GODOT:-godot}" --headless --script tests/combat_timing.gd -- "$fps"
    else
        "${GODOT:-godot}" --headless --fixed-fps "$fps" --script tests/combat_timing.gd
    fi
done
