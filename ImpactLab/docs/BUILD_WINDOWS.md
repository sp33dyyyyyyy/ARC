# Building the Impact Lab Windows version (Godot 4.7.2)

Version 0.4.0. The project has a ready-made **Windows Desktop** export preset (x86_64, 64-bit, data pack embedded in the exe, S3TC/BC textures). Windows 10 and 11, 64-bit only.

## From the editor (Windows, macOS or Linux)
1. Install Godot 4.7.2 and its export templates (**Editor → Manage Export Templates → Download and Install**, the version must match).
2. Open `project.godot` and let the first import finish.
3. **Project → Export… → Windows Desktop → Export Project**, e.g. to `build/windows/ImpactLab.exe`. Untick *Export With Debug* for the release build.
4. You get `ImpactLab.exe` (the game, about 175 MB with all data embedded) and `ImpactLab.console.exe` (the same game with a console window that prints the log; it must stay in the same folder as `ImpactLab.exe`).

## Command line (also works headless on Linux)
```
godot --headless --path . --import
godot --headless --path . --export-release "Windows Desktop" build/windows/ImpactLab.exe
```
Needs `windows_release_x86_64.exe` and `windows_release_x86_64_console.exe` from the 4.7.2 export templates. Check the result: the file starts with `MZ`, the PE header machine field is `0x8664` and the optional-header magic is `0x20b` (PE32+, 64-bit).

## What the preset does
- `binary_format/embed_pck=true`: one file to copy around.
- `texture_format/s3tc_bptc=true`, `etc2_astc=false`: desktop GPU texture compression (the project setting `import_s3tc_bptc` is on, so the import step creates the BC variants).
- Excluded from the package: `docs/`, `*.md`, `tests/`, `tools/`, `signing/`, `build/`.
- No icon, version resource or code signing is applied (`rcedit` is not required). Windows SmartScreen may therefore warn about an unrecognised publisher; choose *More info → Run anyway*. To sign the exe, use your own certificate with `signtool` after exporting.

## Distributing
Zip `ImpactLab.exe` and `ImpactLab.console.exe` together with `README-WINDOWS.txt`. No installer, no runtime redistributable is added by this project; the game needs a graphics driver with Vulkan support.

## Not verified
The exe was exported and its headers inspected on Linux. It has **not been started on Windows** (no Windows machine or Wine was available), so start-up, controller behaviour and frame rates on real PCs are untested.
