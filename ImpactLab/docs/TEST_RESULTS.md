# Test results — Impact Lab 0.4.0

All automated tests are in `tests/` and run **headless on Godot 4.7.2 on Linux x86-64 in a software-rendered container** (4 shared Xeon cores at 2.1 GHz, 16 GB RAM, no GPU). They drive the real game through its input actions. **Nothing was run on a physical Windows PC, a physical Android phone, or an emulator.** Physics, input and logic results transfer; frame rates, GPU time, controller feel and the look of effects on a real GPU do not. The Windows exe could not be started here (no Windows or Wine), so only its file headers and package contents were checked.

Everything below was run in this session on the final code unless noted. The medical simulation is a fictional game simulation; "tested" means the game's own rules behave as designed.

## Summary (0.4.0)
| Suite | Result |
|---|---|
| `loadall` — every script under `scripts/` compiles | 65 scripts, **0 script errors** |
| `fracture` — bone properties, five fracture types, fragment geometry, deformity, healing stages, casts, X-ray highlight, classification, scenarios, JSON save / reset | 71 checks, **0 failed** |
| `ragdoll` — joint limits, weight-based mass, limb collisions, sleeping / waking, runaway clamp, floor-escape recovery, falls from height, a pile of six ragdolls, ragdoll limit, standing → ragdoll → get-up, reset | 22 checks, **0 failed** |
| `pc` — input actions, frame-by-frame stepping, pause / slow motion / gravity, R reset (props and a character), F grab / release, Q tool cycling, LMB routing, debris pooling and limit, F3 overlay fields, fragment counts, visual-injury setting, touch UI toggles | 50 checks, **0 failed** |
| `soak` — 10 cycles of 8 characters + 24 props, fractures, ragdolls, glass breaking, reset; leak and spawn-time checks | 11 checks, **0 failed** |
| `settings` — persistence, presets (Low / Medium / High / Ultra), window / FPS / resolution options, key rebinding, hardware detection | 85 checks, **0 failed** |
| `medical` — patient simulation, treatments, NPC integration, old-save migration | 64 checks, **0 failed** |
| `anatomy` — inspection views, medical chart, diagnostics, equipment, devices, scenarios, mannequins, save / load | 36 checks, **0 failed** |
| `gameplay` — combat, UI, spawning, tools, saves, multi-touch | 65 checks, **0 failed** |
| `walk` — real-input traversal | 41 legs, **0 failed** |
| `fuzz` — random sprint / jump / crouch walking, 25 s per area | 18 areas (12 older + 6 in the Medical Wing), **0 fell through or escaped** after one fix (below); Hall B was additionally run with 4 different random seeds |
| Windows export | exported; headers and contents checked; **never run** (see *Windows build*) |
| APK export | rebuilt; package fields and signature checked; **never run** (see *APK build*) |

## What was found and fixed while testing
- **Leak (found by the soak test):** the first soak run failed three checks: +1,737 orphan nodes and +2,088 objects over 10 cycles, +12 MB. Cause: barrel, chair and table props built a procedural model and then replaced it with a library model without freeing the first, so every spawn (including the facility's ~150 default props at start-up and on every reset) orphaned a mesh tree. Fixed; now 1 orphan throughout, +31 objects and +0.7 MB from cycle 1 to cycle 10. This also removes ~150 orphan nodes at start-up.
- **Freed debris body (found while chasing the leak):** after resets the pool could hand out a body that had been freed, producing script errors when glass broke. Fixed (`Debris._acquire`).
- **Hole in the map (found by `fuzz`):** in the first full run `hall_b` failed: the sprinting walker went out of Hall B's south door and fell out of the world (y = −46, then the kill-plane respawn). The door had opened onto nothing since the hall was built; 0.3.0's run simply never took that path. Fixed by adding a small walled service yard behind the door (`map_hall_b.gd`); the same start now ends inside the yard, and Hall B passed with three other seeds (the test now takes `--seed=`). The other 17 areas passed in the same run.
- **Flaky checks tightened:** `ragdoll`'s joint-limit check measured every frame of a violent 25 m/s throw and occasionally saw a shoulder 65–103° past its cone. The guard now applies a progressively stronger correction to joints far past their limit, and the test checks that joints are back within 35° once settled (peak bound 90°). 6 of 6 repeated runs passed afterwards. `anatomy`'s "aimed at patient" check failed in two runs right after another test and passed in five others; the aim ray is only updated every few frames, so the test now waits (up to 90 ticks) for it instead of assuming the first frame. I did not find a deeper cause for those two failures.
- **A stale settings file skews tests:** any plain (non-test) headless run of the game, including the editor import, writes `settings.cfg` with the hardware-detected preset (Low in this container), and tests read it. That made some timing checks fail and some timings unrepresentative. The suite was therefore re-run from scratch test by test with the file deleted first; the numbers in this document are from that clean run.
- **Test expectation:** the soak test first assumed no props remain after a reset; reset deliberately respawns the facility's default props, so it now checks that exactly the default set remains.
- Earlier in the session: ragdoll joint limits had the wrong sign and ignored the start pose (knees now measure −148…−30°, elbows −10…114°); mass-follows-weight and the ragdoll limiter first skipped conscious dummies; the settings test wrote a stale preset to the user's `settings.cfg` (tests now never persist settings or touch the window); the render-scale clamp stopped 1.25× from applying; the `medical` and `anatomy` suites needed two expectation updates for the new open-fracture wound and the X-ray highlight layer.

## Soak / stutter measurements (container)
From the 10-cycle `soak` run after the leak fix (80 character spawns, 240 prop spawns; the only failing check in that run was the wrong test expectation described above, and the run after correcting it, 4 cycles, passed all 11 checks):
- Character spawn: average 1.7 ms, worst 2.5 ms. Prop spawn: average 0.4 ms, worst 5.1 ms (debris pool pre-built: 40 bodies at start, grows by at most 1 per cycle, capped at 160).
- Worst single physics frame during the soak: 28 ms (8 characters ragdolling and 24 props shattering at once).
- Per-cycle counts after reset: nodes 6,387 → 6,391, orphans 1 → 1, resources 156 → 156, process memory 225.5 → 226.2 MB.

## Performance (what is and is not known)
- Timings come from the software-rendered container and swing by about 2× between identical runs, so they are **not** PC numbers. "CPU" below means main-thread script + physics time per frame from the engine's own monitors, not an operating-system percentage, and not rendering time.
- `perf` (final code, default Medium settings, test run alone): map only 23–27 ms average per frame across two runs (single-frame reading: about 1.5 ms process + 1.0 ms physics; the average is dominated by spikes and varied 13–27 ms between runs); 150 props + 12 characters settling 53–84 ms average (worst 97–130 ms); resting 36–38 ms average (87–90 of 150 props asleep, none fell through). The two runs differ by up to 2×, so treat these as order of magnitude only. Earlier in the session the resting case read 31–35 ms, but those runs were made with a stale *Low* settings file on disk (30 Hz physics, found later and deleted), so they are not comparable; I have not shown a clean before/after improvement for the idle-prop / door changes.
- Where the time goes (a separate 200-frame A/B, measured with that stale Low preset, i.e. per 30 Hz physics tick): 150 resting props cost about 3 ms of physics in total; **12 walking characters cost about 35 ms (about 3 ms each)**, of which about 1.1 ms per character is script time (movement 0.6, animation 0.2, thinking 0.1, health 0.1, mind 0.1) and the rest is engine-side physics (per-limb hitbox areas moving every tick, character collision). Characters are the dominant cost and I did not find a safe fix: caching the ledge raycast and skipping `move_and_slide` for idle characters did not help walking characters and were reverted. The presets therefore cap characters (Low 6, Medium 10, High 16, Ultra 24), and distance LOD lowers their animation and simulation rate.
- **The 60 FPS target on mid-range PCs is therefore not demonstrated.** What is known: with the default prop set the script + physics cost per frame is small; many simultaneous characters are the expensive case; on a real desktop core (usually 2–3× faster than this container core) a dozen characters is plausible at 60 FPS but unmeasured. Use the F3 overlay and the character / ragdoll / fragment limits on real hardware.
- GPU cost could not be measured (no GPU). The overlay shows GPU time only when the driver reports it.
- Not measured at all: multi-threaded physics (deliberately **not** enabled: the game raycasts from `_process`), real-hardware dynamic resolution behaviour, VRAM use.

## Screenshots reviewed (software Vulkan)
Fracture set in the X-ray chart (highlight markers and classification list), Settings → Controls page, Settings → Graphics page (preset, detected hardware, display, FPS / resolution rows), performance overlay on screen (software rendering shows ~10–12 FPS and dynamic resolution dropped the render scale to 0.41, which is expected there), plus the 0.3.0 screens listed below. Not individually reviewed: the clinical (non-X-ray) view of every fracture type, the Settings → Medical fracture options on screen, the Ultra preset visuals, MSAA 4× and borderless / fullscreen modes (no display).

## Windows build
- Exported with `godot --headless --export-release "Windows Desktop" build/windows/ImpactLab.exe` using the official 4.7.2 templates. No export warnings.
- Checked: file starts `MZ`, PE signature present, machine `0x8664` (x86-64), PE32+ optional header, ends with the embedded `GDPC` pack; textures are S3TC/BC variants, no ETC2; `tests/` and `docs/` are not in the pack; the overlay script is. `ImpactLab.console.exe` is produced next to it.
- Size: `ImpactLab.exe` 175 MB, zipped package 85 MB, installer 68 MB (valid PE, 32-bit NSIS stub; its file list was checked with 7-Zip: game exe, console exe, readme, uninstaller). **The installer was never run**, so shortcuts, the uninstall entry and the per-user install path are untested.
- **Never run on Windows**: not started, not tested with a controller, fullscreen / borderless / resolution changes unobserved, SmartScreen behaviour unknown (the exe is unsigned). Vulkan driver compatibility on real PCs is unverified; whether the engine falls back when Vulkan is missing was not tested.

## APK build
- Built with `build.sh` (import, texture patch, import, `--export-debug Android`, Godot 4.7.2 templates, build-tools 34.0.0).
- Verified with `aapt` and `apksigner`: package `com.evan.impactlab`, versionCode 4, versionName 0.4.0, minSdk 24, signature verifies, signed with the same Android Debug certificate as earlier APKs (SHA-256 `218dc245…c11c9`), ETC2 textures, overlay script included. Size about 94 MB.
- The install-over upgrade was not tried. **Never installed or launched on a device or emulator.**

# Earlier results (0.3.0), kept for reference

## What the new tests cover (0.3.0)
- **medical (64):** anatomy database (153 structures, valid regions and rig bones); healthy baseline vitals; fracture → no weight bearing, limp, splint gives partial bearing, healing over time; bleeding lowers volume and pressure and raises pulse, dressing slows it, IV restores volume, untreated major bleed → arrest; resuscitation window, ventricular fibrillation shockable and converted by defibrillation, asystole not shockable; pneumothorax lowers SpO2 and oxygen raises it; concussion and head-gunshot consciousness; sciatic nerve injury (motor and sensory loss, mobility); dislocation and reduction; ligament sprain; rehabilitation and fatigue; paused progression; bullet and blunt hit wounds/bruising; fracture-on-impact probability; save/restore of fractures, splints, dressings, blood and wounds; the legacy damage facade; v1 (0.2.0) NPC health migration.
- **anatomy (36):** anatomy meshes are built only when inspecting and removed afterwards; view and layer toggles change what is built; picking a bone/organ returns its name; a fracture changes the model; X-ray mode builds bone/heart/lung batches only; the chart opens and closes and blocks game input while open; diagnostics (stethoscope, BP, SpO2, temperature, ECG, ultrasound, torch, neuro exam, X-ray) return readings; splint, collar and oxygen change the patient; atlas opens without a patient; the equipment catalogue, devices, 10 scenarios and mannequins spawn; stethoscope, oximeter and gauze used on an aimed patient give a reading card; handheld models exist for all 19 equipment items; **save → clear → load restores a patient's fracture, a mannequin and its injury, and two devices/furniture props**.
- **walk (20 new legs):** from the range door into the ED, ED to corridor, Hall B to the ambulance bay and back, bay to ED, the west passage end to end, corridor to every room (exam 1 and 2, radiology, theatre, storage, observation 1 and 2, second ED door), and corridor 2 to rehab, ward and anatomy lab. Two legs failed on first run (no floor under the range doorway; a Hall B window overlapped the new doorway and left a wall piece in it); both were fixed and the whole suite re-run.
- **fuzz (6 new areas):** ED, corridor, ward, lab, rehab room, ambulance bay.

## Screenshots reviewed (software Vulkan)
Medical chart (muscular view, X-ray view with collapsed lung), injury visuals on a mannequin (bruising, collar, mask, bandage, splint), Medical Wing entrance and interior of the ED, the recovery ward and the anatomy lab with seven anatomical models. Not individually reviewed: the other eight inspection views on a patient (the muscular and X-ray views were), the exam rooms, theatre, radiology and rehab room interiors, the Settings → Medical page, and the new sandbox categories' thumbnails.

## Performance (what is and is not known)
- The test machine is a shared CPU-only container; timings swung about 2× between identical runs, so they are **not** phone numbers.
- `perf` runs: baseline (map only, no props or NPCs) 13.8–32.3 ms per frame of script+physics CPU across runs (one single-frame reading: 2.0 ms process + 2.3 ms physics); 150 props + 12 NPCs settling 54–78 ms; resting 38–48 ms; 88–97 of 150 props asleep. Disabling the Medical Wing for one run gave a baseline of 13.8 ms, versus 19.9–32.3 ms with it, so the wing's extra doors, lights and nodes (3,270 nodes in the map) cost something on this machine; I did not profile which part. I also changed `Prop` so sleeping props skip their physics callback; its effect was not separable from the noise.
- In one of five `perf` runs the check "nothing fell through the map" reported 1 prop below y = −1 (the run reported FAIL); the next runs reported 0. I did not find which prop or why. Treat the perf test as non-deterministic.
- The optimisations that exist (distance-based patient tick rate, sleeping NPC simulation, inspection meshes built only while the chart is open and only for the inspected patient, anatomy render quality setting, complexity setting, NPC limit, voice cooldowns) were exercised by the functional tests above but **their frame-time effect was not measured**. The 60 FPS / 30 FPS targets are **unmeasured on any device**.

## APK build
- Built with `godot --headless --export-debug Android build/ImpactLab.apk` (Godot 4.7.2 official export templates, Android SDK build-tools 34.0.0).
- Verified with `aapt` and `apksigner`: package `com.evan.impactlab`, versionCode 3, versionName 0.3.0, minSdk 24, `arm64-v8a` libraries only, APK Signature Scheme v2 verifies, 21 voice clips included, no tests/docs in the package. (`aapt` also prints a harmless-looking manifest attribute warning, `android:required`, from its old parser; the package fields above were still read.)
- Signed with the same Android Debug certificate as the earlier APKs (SHA-256 `218dc245…c11c9`), so it should install over 0.2.0. This was compared by certificate only; **the install-over upgrade itself was not tried.**
- Size about 94 MB.
- **Never installed or launched on a device or emulator.** Everything in this document that touches the APK is a package check, not a run.

## Known issues and limits
1. **Not run on hardware**, so touch feel, real frame rate, thermals, and Android-specific problems (GPU driver quirks, audio latency, back button) are unverified. Controller support is verified only at input-map level.
2. **Blocky first-person arms and weapons.** Arms, pistol, knife and bat are procedural meshes; the ADS pistol is chunky. No premade weapon models or animations are included (none with a clear licence were bundled).
3. **Third-person arm pose** looks spread when holding a weapon.
4. **Pistol bullets barely push props** (about 0.1–0.3 m/s on a crate). Bat and physics tool are strong. Tuning `impulse` in `item_db.gd` would change NPC ragdoll reactions too, so it was left alone.
5. **NPC cost:** each NPC carries per-limb hitbox areas whose transform updates dominate CPU cost; animation LOD only reduces script cost.
6. **Debug-signed APK** with the standard Android debug key. Fine for sideloading, not suitable for Play Store distribution.
7. **Procedural sound** is synthesised at start-up; quality is functional, not studio recorded.
8. Coverage of door, ramp and tunnel connectivity beyond the stair legs and fuzz runs is by random walking only, not an exhaustive scripted route.

### Added in 0.3.0 (anatomy and medical update; items 10–11 updated for 0.4.0)
9. **Procedural, blocky anatomy and equipment.** All 153 anatomical structures, 19 hand-held tools and all hospital furniture/devices are code-built primitives. No premade anatomy, rig, animation or hospital model was bundled (see `ASSET_LICENCES.md`). The anatomy is schematic and not anatomically exact.
10. **No hand or foot IK.** (0.4.0 adds joint limits, limb collisions and sleeping to the whole-body ragdoll; there is still no partial-ragdoll limb physics.) Injured NPCs limp, crawl, sit or lie through procedural pose offsets; knocked-down NPCs use the old whole-body ragdoll. Smooth blending between pose and ragdoll is the previous get-up logic, not new.
11. *(Superseded in 0.4.0: fractures now show a visible limb deformity; dislocations still show only in the anatomy / X-ray views.)*
12. **Crutches and walking frames** exist as catalogue items and an "aid" flag that changes an NPC's walking, but no held visual is drawn.
13. **Not every medical sandbox item has a bespoke icon:** new items get a cross-plus-initials icon on the hotbar. Sandbox cards use the rendered thumbnails; I did not review all of them.
14. **Medical Wing not visually reviewed in every room** (see Screenshots). Walk and fuzz tests prove the rooms are reachable, not that they look right.
15. **Ward ambience** (a ventilation hum and a slow monitor beep) was added and compiles and loads; I did not listen to it.
16. **Performance work is not measured** (see Performance). The baseline per-frame cost with the Medical Wing is higher than without it in this container.
17. **Patient simulation is a game model.** It is not validated against clinical data and must not be used as medical training.
