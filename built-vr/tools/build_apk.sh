#!/usr/bin/env bash
# Build the Quest 3 APK. Usage: tools/build_apk.sh [out.apk]   (run tools/setup_toolchain.sh once first)
set -euo pipefail
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export PATH="$JAVA_HOME/bin:$PATH"
cd "$(dirname "$0")/.."
OUT="${1:-dist/BUILT-VR.apk}"
GODOT_VER="${GODOT_VER:-4.4.1}"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/android-sdk}"
TPL="$HOME/.local/share/godot/export_templates/${GODOT_VER}.stable"

# Meta OpenXR vendors plugin (git-ignored, installed from the setup cache)
if [ ! -d addons/godotopenxrvendors ]; then
  rm -rf /tmp/vend && unzip -oq "$HOME/cache/godotopenxrvendors.zip" -d /tmp/vend
  mkdir -p addons && cp -r /tmp/vend/asset/addons/godotopenxrvendors addons/
fi
# Android gradle build template
if [ ! -f android/build/build.gradle ]; then
  mkdir -p android/build && unzip -oq "$TPL/android_source.zip" -d android/build
  echo "${GODOT_VER}.stable" > android/.build_version
  touch android/build/.gdignore   # keep the editor from importing the gradle tree as project resources
fi
mkdir -p "$(dirname "$OUT")"
godot --headless --path . --import >/dev/null 2>&1 || true
godot --headless --path . --export-debug "Quest 3" "$OUT"
ls -la "$OUT"
