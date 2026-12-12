# Building the Impact Lab APK (Godot 4.7 on Windows)

> Version 0.5.0 (`version/code=5`). The same project also exports a Windows build: see `docs/BUILD_WINDOWS.md`. To install over an existing build the package (`com.evan.impactlab`) and the signing key must match. `signing/debug.keystore` is the debug key the earlier APKs were signed with. Godot's export reads its debug keystore from Editor Settings → Export → Android → *Debug Keystore* (it does not read the preset), so point that setting at `signing/debug.keystore` (user `androiddebugkey`, password `android`) to keep the same signature; switching keys later means everyone must uninstall first. The exports exclude `docs/`, `tests/`, `tools/`, `signing/` and `*.md` from the APK.

The project is ready to export. You only need the Android tools once.

## 1. Open the project
1. Unzip `ImpactLab.zip` somewhere simple, e.g. `C:\Games\ImpactLab`.
2. Start Godot 4.7.2 → **Import** → pick `ImpactLab\project.godot` → **Import & Edit**.
3. Wait for the first import to finish (it builds the script class list).
4. Press **F5** to play on the laptop first. Mouse + keyboard work (see README). Fix any red errors in the **Output / Debugger** panel before exporting.

If Godot asks to convert or upgrade the project for 4.7, say **yes**.

## 2. Install the Android tools (one time)
1. **Java JDK 17** – install Eclipse Temurin JDK 17 (adoptium.net).
2. **Android SDK** – easiest is Android Studio. In its SDK Manager install:
   - Android SDK Platform-Tools
   - Android SDK Build-Tools 34 or newer
   - Android SDK Platform 34 or newer
   - Android SDK Command-line Tools (latest)
3. In Godot: **Editor → Editor Settings → Export → Android**
   - *Java SDK Path*: e.g. `C:\Program Files\Eclipse Adoptium\jdk-17...`
   - *Android SDK Path*: e.g. `C:\Users\<you>\AppData\Local\Android\Sdk`
   - Godot creates a debug keystore automatically. Leave it as is for testing.

## 3. Export templates
**Editor → Manage Export Templates → Download and Install** (version must match 4.7.2).

## 4. Export the APK
1. **Project → Export…** – the **Android** preset is already there (`com.evan.impactlab`, arm64, landscape, immersive).
2. Click **Export Project**, untick *Export With Debug* for a smaller, faster build, save as `build/ImpactLab.apk`.
3. Copy the APK to the phone and open it (allow "install unknown apps"), or with USB debugging on:
   `adb install -r build\ImpactLab.apk`

You can also use the little Android icon at the top-right of the editor ("Remote Debug / One-click deploy") to run directly on a phone plugged in by USB.

## 5. Release signing (only for sharing/Play Store)
Create a keystore:
```
keytool -genkeypair -v -keystore impactlab.keystore -alias impactlab -keyalg RSA -keysize 2048 -validity 10000
```
Then in the export preset fill **Keystore → Release / User / Password** and export without debug.

## Notes
- Renderer: Mobile (Vulkan). Godot falls back to OpenGL on phones without Vulkan.
- Physics: Jolt (built into Godot 4.4+).
- Saves and settings are stored in the app's private storage (`user://`), nothing online.
- If the build fails with "invalid package name" or similar, check the preset's *Package → Unique Name*.

## Command-line build (Linux / CI)
```
godot --headless --path . --import
python3 -I tools/patch_imports.py      # VRAM-compress textures for Android (re-run after adding textures)
rm -rf .godot && godot --headless --path . --import
godot --headless --path . --export-debug Android build/ImpactLab.apk
```
Needs Godot export templates 4.7.2, JDK 17 and the Android SDK configured in the editor settings. Check the result with `aapt dump badging build/ImpactLab.apk | head -3` and `apksigner verify --print-certs build/ImpactLab.apk`.

## Asking Codex on the laptop to do it
A prompt that works:
> Open C:\Games\ImpactLab in Godot 4.7.2, run it, report any errors from the Output panel, then export the "Android" preset to build/ImpactLab.apk using docs/BUILD_ANDROID.md.
