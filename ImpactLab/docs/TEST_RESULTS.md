# Test results — Impact Lab 0.3.0

All automated tests are in `tests/` and run **headless on Godot 4.7.2 on Linux x86-64 in a software-rendered container**. They drive the real game through its input actions and touch events. **No test was run on a physical Android phone or an Android emulator.** Physics, input and logic results transfer to Android; frame rates, touch feel and the look of the anatomy views on a real GPU do not.

Everything below was run in this session on the final code unless noted. The medical simulation is a fictional game simulation; "tested" here means the game's own rules behave as designed, not that they are medically accurate.

## Summary
| Suite | Result |
|---|---|
| `loadall` — every script under `scripts/` compiles | 61 scripts, **0 script errors** |
| `medical` — patient simulation, treatments, NPC integration, old-save migration | 64 checks, **0 failed** |
| `anatomy` — inspection views, medical chart, diagnostics, equipment use, devices, scenarios, mannequins, **save/load of patients, mannequins and devices** | 36 checks, **0 failed** |
| `walk` — real-input traversal | 41 legs (21 from 0.2.0 + 20 through the Medical Wing), **0 failed** |
| `fuzz` — random sprint/jump/crouch walking, 25 s per area | 18 areas (12 older + 6 in the Medical Wing), **0 fell through or escaped** |
| `gameplay` — combat, UI, spawning, tools, saves, multi-touch | 65 checks, **0 failed** |
| `settings` — persistence, presets, bindings | 42 checks, **0 failed** |
| `perf` — 150 props + 12 NPCs | see *Performance*; no timing target claimed |
| APK export | see *APK build* |

Notes on how these were run: the `fuzz` suite takes longer than a single tool call, so its 12 older areas were run as one job (11 finished within the 280 s limit I set, `tunnel_T1` was re-run on its own and passed) and the six new areas were run one at a time with `--only=`.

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

### Added in 0.3.0 (anatomy and medical update)
9. **Procedural, blocky anatomy and equipment.** All 153 anatomical structures, 19 hand-held tools and all hospital furniture/devices are code-built primitives. No premade anatomy, rig, animation or hospital model was bundled (see `ASSET_LICENCES.md`). The anatomy is schematic and not anatomically exact.
10. **No hand or foot IK, no partial-ragdoll limb physics.** Injured NPCs limp, crawl, sit or lie through procedural pose offsets; knocked-down NPCs use the old whole-body ragdoll. Smooth blending between pose and ragdoll is the previous get-up logic, not new.
11. **No external fracture deformity.** Fractures and dislocations show in the anatomy and X-ray views and as splints/bruising/swelling; the limb outside is not bent.
12. **Crutches and walking frames** exist as catalogue items and an "aid" flag that changes an NPC's walking, but no held visual is drawn.
13. **Not every medical sandbox item has a bespoke icon:** new items get a cross-plus-initials icon on the hotbar. Sandbox cards use the rendered thumbnails; I did not review all of them.
14. **Medical Wing not visually reviewed in every room** (see Screenshots). Walk and fuzz tests prove the rooms are reachable, not that they look right.
15. **Ward ambience** (a ventilation hum and a slow monitor beep) was added and compiles and loads; I did not listen to it.
16. **Performance work is not measured** (see Performance). The baseline per-frame cost with the Medical Wing is higher than without it in this container.
17. **Patient simulation is a game model.** It is not validated against clinical data and must not be used as medical training.
