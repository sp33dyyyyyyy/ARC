#!/usr/bin/env bash
# Import (builds the global class cache) then run the whole headless suite.
# Fails on test failures AND on any GDScript runtime/parse error in the output.
set -u
cd "$(dirname "$0")/.."
godot --headless --path . --import >/dev/null 2>&1
OUT=$(mktemp)
godot --headless --path . -s tests/run_all.gd 2>&1 | tee "$OUT"
RC=${PIPESTATUS[0]}
if grep -qE "SCRIPT ERROR|Parse Error" "$OUT"; then
	echo "RUN FAILED: GDScript errors in output"
	RC=1
fi
rm -f "$OUT"
exit $RC
