#!/usr/bin/env bash
# Vérification Linux sur une copie sans cache, sans toucher aux sauvegardes locales.
set -euo pipefail
cd "$(dirname "$0")/.."
engine="$(command -v "${GODOT:-godot}")"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
mkdir "$tmp/project"
git ls-files -co --exclude-standard -z | tar --null -T - -cf - | tar -xf - -C "$tmp/project"
export HOME="$tmp/profile" XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"

run_check() {
    local marker="$1"
    shift
    if ! timeout 120 "$engine" --headless "$@" >"$tmp/log" 2>&1 ||
        grep -Eq 'ERROR|WARNING|FAIL' "$tmp/log" ||
        ! grep -Fq "$marker" "$tmp/log"; then
        cat "$tmp/log" >&2
        exit 1
    fi
    printf 'OK %s\n' "$*"
}

cd "$tmp/project"
run_check 'Godot Engine v4.8' --import
run_check 'TYPAGE OK' --script tests/check_types.gd
run_check 'ARCHITECTURE OK' --script tests/check_architecture.gd
run_check 'DATA OK' --script tests/validate_data.gd
run_check 'ROUTER 0' --fixed-fps 60 --script tests/router_tests.gd
run_check 'PASS Chargement, sol et déplacement' --fixed-fps 60 --script tests/boot_level.gd
run_check 'CAMPAGNE 0' --fixed-fps 60 --script tests/campaign.gd
run_check 'SALLES OK' --fixed-fps 60 --script tests/resume_rooms.gd -- write
run_check 'SALLES OK' --fixed-fps 60 --script tests/resume_rooms.gd -- read
run_check 'RÉGRESSIONS 0' --fixed-fps 60 --script tests/regressions.gd
for fps in 30 60 120 144 240 360; do
    run_check 'TOUS LES TESTS PASSENT' --fixed-fps "$fps" --script tests/run_tests.gd
    run_check 'slow_ticks=90' --fixed-fps "$fps" --script tests/combat_timing.gd
done
run_check 'LOW TPS 0' --fixed-fps 60 --script tests/low_tps_probe.gd
run_check 'SONDE UI 0' --fixed-fps 60 --script tests/ui_probe.gd
run_check 'Godot Engine' --export-pack Linux "$tmp/game.pck"
run_check 'Godot Engine' --export-pack "Linux Debug" "$tmp/tools.pck"
cd "$tmp"
run_check 'PACK OK tools=false' --main-pack "$tmp/game.pck" --script "$tmp/project/tests/check_pack.gd" -- game
run_check 'PACK OK tools=true' --main-pack "$tmp/tools.pck" --script "$tmp/project/tests/check_pack.gd" -- tools
