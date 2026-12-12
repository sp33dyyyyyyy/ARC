#!/bin/bash
# Re-creates the generated parts of android/build (the Godot Android gradle template) after a fresh checkout.
# The tracked files in android/build (build.gradle, src/main/AndroidManifest.xml, ...) already carry the Quest changes,
# so only the template's binary libs are restored: they are copied from the export templates zip WITHOUT overwriting tracked files.
set -e
T="${1:-$HOME/.local/share/godot/export_templates/4.7.2.stable}"
cd "$(dirname "$0")/.."
mkdir -p android/build
unzip -n -q "$T/android_source.zip" -d android/build
printf "%s" "$(cat "$T/version.txt")" > android/.build_version
touch android/build/.gdignore
echo "android/build ready"
