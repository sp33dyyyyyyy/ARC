#!/usr/bin/env bash
# Idempotent toolchain setup for building BUILT VR as a Quest 3 APK on Linux.
set -euo pipefail

GODOT_VER="${GODOT_VER:-4.4.1}"
VENDORS_TAG="${VENDORS_TAG:-4.0.0-stable}"
CMDLINE_ZIP="commandlinetools-linux-11076708_latest.zip"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/android-sdk}"
CACHE="$HOME/cache"; GODOT_DIR="$HOME/godot"
TPL_DIR="$HOME/.local/share/godot/export_templates/${GODOT_VER}.stable"
GH="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VER}-stable"
JDK17=/usr/lib/jvm/java-17-openjdk-amd64
[ -x "$JDK17/bin/javac" ] || { apt-get update -qq; apt-get install -y -qq openjdk-17-jdk-headless; }
mkdir -p "$CACHE" "$GODOT_DIR" "$ANDROID_HOME" "$HOME/.android"

fetch() { [ -s "$2" ] || curl -fL --retry 4 -o "$2.part" "$1" && mv -f "$2.part" "$2" 2>/dev/null || true; [ -s "$2" ]; }

# Godot editor (headless-capable)
if [ ! -x "$GODOT_DIR/godot" ]; then
  fetch "$GH/Godot_v${GODOT_VER}-stable_linux.x86_64.zip" "$CACHE/godot.zip"
  unzip -oq "$CACHE/godot.zip" -d "$GODOT_DIR"
  mv "$GODOT_DIR/Godot_v${GODOT_VER}-stable_linux.x86_64" "$GODOT_DIR/godot"; chmod +x "$GODOT_DIR/godot"
fi
ln -sf "$GODOT_DIR/godot" /usr/local/bin/godot 2>/dev/null || true

# Export templates
if [ ! -f "$TPL_DIR/android_source.zip" ]; then
  fetch "$GH/Godot_v${GODOT_VER}-stable_export_templates.tpz" "$CACHE/templates.tpz"
  mkdir -p "$CACHE/tpl" && unzip -oq "$CACHE/templates.tpz" -d "$CACHE/tpl"
  mkdir -p "$TPL_DIR" && cp -r "$CACHE/tpl/templates/." "$TPL_DIR/"
fi

# Android SDK
if [ ! -x "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" ]; then
  fetch "https://dl.google.com/android/repository/$CMDLINE_ZIP" "$CACHE/cmdline.zip"
  rm -rf "$CACHE/cmd" && mkdir -p "$CACHE/cmd" && unzip -oq "$CACHE/cmdline.zip" -d "$CACHE/cmd"
  mkdir -p "$ANDROID_HOME/cmdline-tools" && rm -rf "$ANDROID_HOME/cmdline-tools/latest"
  mv "$CACHE/cmd/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"
fi
SDKM="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
yes | "$SDKM" --licenses >/dev/null 2>&1 || true
"$SDKM" "platform-tools" "platforms;android-34" "build-tools;34.0.0" "cmake;3.10.2.4988404"

# Debug keystore
[ -f "$HOME/.android/debug.keystore" ] || keytool -genkeypair -v -keystore "$HOME/.android/debug.keystore" \
  -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 \
  -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1

# Meta OpenXR vendors plugin
fetch "https://github.com/GodotVR/godot_openxr_vendors/releases/download/${VENDORS_TAG}/godotopenxrvendorsaddon.zip" "$CACHE/godotopenxrvendors.zip"

# Godot editor settings so headless export finds the SDK/JDK/keystore
mkdir -p "$HOME/.config/godot"
cat > "$HOME/.config/godot/editor_settings-4.4.tres" <<EOT
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JDK17"
export/android/debug_keystore = "$HOME/.android/debug.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
EOT
echo "toolchain ready: godot $(godot --version 2>/dev/null | head -1)"
