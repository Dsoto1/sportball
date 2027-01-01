#!/usr/bin/env bash
# Runs the headless test suite. GODOT defaults to `godot` on PATH.
# Fails on any test failure *or* any GDScript error printed by the engine,
# since script errors inside a test do not abort it.
set -uo pipefail
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$GODOT" --headless --path . --import >/dev/null 2>&1
run_suite() {
  local out code
  out="$("$GODOT" --headless --path . -s "$@" 2>&1)"
  code=$?
  echo "$out"
  if grep -qE "SCRIPT ERROR|Parse Error|Failed to load script" <<<"$out"; then
    echo "Engine reported script errors." >&2
    return 1
  fi
  return "$code"
}

run_suite res://tests/run_tests.gd -- "$@" || exit $?
if [[ test_arcade_pose.gd == *"${1:-}"* ]]; then
  run_suite res://tests/check_player_rig.gd || exit $?
  run_suite res://tools/field_throw_check.gd --fixed-fps 60 -- --web-playtest --seed=3575 || exit $?
fi
if [[ test_mocap.gd == *"${1:-}"* ]]; then
  run_suite res://tests/check_wrist_fit.gd || exit $?
fi
