# Test results — Impact Lab 0.2.0

All automated tests are in `tests/` and run **headless on Godot 4.7.2 on Linux x86-64 in a software-rendered container**. They drive the real game through its input actions and touch events. **No test was run on a physical Android phone or an Android emulator.** Physics, input and logic results transfer to Android; frame rates and touch feel do not.

## Summary
| Suite | Result |
|---|---|
| `walk` — real-input traversal | 21 legs, **0 failed** |
| `fuzz` — random sprint/jump/crouch walking, 25 s per area | 12 areas, **0 fell through or escaped** |
| `gameplay` — combat, UI, spawning, tools, saves, multi-touch | 65 checks, **0 failed** |
| `settings` — persistence, presets, bindings | 42 checks, **0 failed** |
| `perf` — 150 props + 12 NPCs | nothing fell through; 68–98 of 150 props asleep after settling (varies by run). Timings reported only (see below) |
| Script compile / run | no script errors; only Godot's usual shutdown leak warnings in headless |
| APK export | exports; package, version and signing certificate checked (see below) |

## walk (movement and map traversal)
- Basic movement: walk 1.3 s = 4.75 m, sprint 1.3 s = 7.31 m, jump height 1.18 m, crouch capsule 1.80 → 1.20 m.
- All 17 staircases climbed with simulated input: plaza ziggurat (2 flights), plaza ledge steps, skywalk, Block A (west, upper, east 1 and 2), Hall B (east and west catwalks, mezzanine, roof 1 and 2), range canopy, bunker, and both sublevel stairs.

## fuzz (can the player leave or fall out of the map?)
Random walking with sprint, jump and crouch from 12 start areas: plaza (3 starts), Block A ground / level 2 / roof, Hall B floor and catwalk, range, canopy, sublevel room, tunnel. 91–128 m travelled per area; none fell through the floor or left the map.

## gameplay (65 checks)
- **Weapons:** pistol ammo count, semi-auto, reload (blocks firing, completes while moving), ADS and look/move while aiming, switching blocks firing, bullet moves a prop, knife and bat swings.
- **UI:** menus block shooting and movement and release cleanly on close; no stuck action buttons.
- **Spawning:** 21 prop and construction items spawn and come to rest on the floor; spawn limits enforced; undo of spawn and of removal; remove-all.
- **NPCs:** limit respected, NPCs stand.
- **Tools:** physics tool grab/move/look, removal tool and its undo.
- **Placement:** valid placement, refusal when blocked, rotation, cancel.
- **Saves:** save, load (no duplicated default props), v1 migration, delete.
- **Time:** slow motion and freeze with the player staying in real time.
- **Multi-touch:** joystick + camera finger + fire button at once; a stray extra finger does not break movement; dragging from a button does not turn the camera; opening a menu while fingers are down leaves no stuck input.

## settings (42 checks)
Values persist and reload; presets set the expected values and switch to Custom on manual change; battery saver; v1 settings migration; every input action exists with keyboard/mouse and controller bindings.

## Screenshots reviewed
Rendered with software Vulkan (lavapipe) and inspected: HUD at 1280×720, 2400×1080 and 1024×768, placement ghost, ADS view, third person, layout editor, sandbox menu (props and environment pages), settings (Graphics). Not individually reviewed after the last changes: pause menu, NPC page, Controls and Gameplay settings pages.

## Performance (what is and is not known)
- Map build: about 0.3 s, ~3,230 boxes merged into ~400 meshes, 28 collision bodies, 86 lights.
- `perf` timings come from a CPU-only container and varied about 2× between runs (empty scene 9.6–12.5 ms; 150 props + 12 NPCs settling 33–40 ms, resting 11–23 ms). They are **not** phone numbers and no FPS target is claimed. Most of the cost with NPCs is their per-body hitbox areas; script cost per NPC is small (animation ~9 µs, AI ~55 µs).
- **60 FPS / 30 FPS targets have not been measured on any real device.** The presets, dynamic resolution and battery saver exist to reach them, but are untested on hardware. On weak phones use Low (NPC limit 6).

## APK build
- Built with `godot --headless --export-debug Android build/ImpactLab.apk` (Godot 4.7.2 official export templates, Android SDK build-tools).
- Verified with `aapt`/`apksigner`: package `com.evan.impactlab`, versionCode 2, versionName 0.2.0, minSdk 24, arm64-v8a only.
- Signed with the same Android Debug certificate as the previous APK (SHA-256 `218dc245…c11c9`), so it should install over the earlier build. This was compared by certificate only; **the install-over upgrade itself was not tried.**
- Size about 94 MB (the debug engine library is 76 MB uncompressed; premade textures and models make up the rest).
- **Never installed or launched on a device or emulator.**

## Known issues and limits
1. **Not run on hardware**, so touch feel, real frame rate, thermals, and Android-specific problems (GPU driver quirks, audio latency, back button) are unverified. Controller support is verified only at input-map level.
2. **Blocky first-person arms and weapons.** Arms, pistol, knife and bat are procedural meshes; the ADS pistol is chunky. No premade weapon models or animations are included (none with a clear licence were bundled).
3. **Third-person arm pose** looks spread when holding a weapon.
4. **Pistol bullets barely push props** (about 0.1–0.3 m/s on a crate). Bat and physics tool are strong. Tuning `impulse` in `item_db.gd` would change NPC ragdoll reactions too, so it was left alone.
5. **NPC cost:** each NPC carries per-limb hitbox areas whose transform updates dominate CPU cost; animation LOD only reduces script cost.
6. **Debug-signed APK** with the standard Android debug key. Fine for sideloading, not suitable for Play Store distribution.
7. **Procedural sound** is synthesised at start-up; quality is functional, not studio recorded.
8. Coverage of door, ramp and tunnel connectivity beyond the stair legs and fuzz runs is by random walking only, not an exhaustive scripted route.
