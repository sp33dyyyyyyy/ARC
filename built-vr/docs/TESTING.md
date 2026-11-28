# Testing status (milestone 1a, foundation)

| Area | Automated (headless Godot) | Desktop run | On a real Quest 3 |
|---|---|---|---|
| XR bootstrap falls back without a runtime | yes | yes | not done |
| Material / item data, nominal vs actual timber, mass | yes | n/a | n/a |
| Time-of-day maths | yes | n/a | n/a |
| Settings load/save, corrupt-file fallback | yes | n/a | n/a |
| Object budget cap | yes | n/a | not done |
| Locomotion maths (move, deadzone, snap turn) | yes | n/a | not done |
| Hold speed vs weight, throw clamp, drop-to-ground rest | yes | n/a | not done |
| Timber/sheet factory (sizes, clamps, budget) | yes | n/a | not done |
| Quality presets, stats text | yes | n/a | not done |
| Whole scene runs 300 frames without script errors | n/a | yes (headless, no GPU) | not done |
| APK builds, manifest has VR/OpenXR/quest3 entries, signed, arm64 only | yes (aapt2, apksigner) | n/a | not done |
| APK installs and launches | **not done** | n/a | **not done** |
| VR tracking, controller input, grabbing feel, haptics | **not done** | n/a | **not done** |
| Frame rate (72 FPS target), memory, long sessions | **not done** | **not done** | **not done** |

Visual output (sky, grass, timber look, hand models, comfort vignette shader, Label3D text) has never been rendered by the developer tooling: this environment has no GPU or display. Treat all visuals and the vignette shader as unverified until run on the headset.

Run the suite: `bash built-vr/tests/run.sh` (exit code 1 on any failure).
