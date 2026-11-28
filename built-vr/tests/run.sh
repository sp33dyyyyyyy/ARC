#!/usr/bin/env bash
# Import (builds the global class cache) then run the whole headless suite.
set -u
cd "$(dirname "$0")/.."
godot --headless --path . --import >/dev/null 2>&1
godot --headless --path . -s tests/run_all.gd
