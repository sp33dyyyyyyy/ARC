# Test results — Impact Lab 0.12.3 (first-run warning button, opaque menu panel, status line; 0.12.2 and older content below)

All automated tests run **headless on Godot 4.7.2 on Linux x86-64 in a software-rendered container** (no GPU). **Nothing was run on a physical Windows PC, a Quest, a phone, Wine or an emulator.** Logic and physics results transfer; frame rates, GPU time, how the effects look on a real GPU, and the feel of the controls do not. The Windows exe and installer were built here but **never started**; only the file headers and package contents were checked.

## 0.12.3 (headset: warning dismissed by a button, opaque panel, status line)
Reported from a Quest 3 on 0.12.2: cannot grab, and a white/black blur takes over after about 2 minutes. **Not reproduced; cause not confirmed.** New suite `vrwarn` (10 checks, 0 failed): opaque menu viewport and material, status line text, warning blocks the game, A closes it and clears `first_run`, grip grabs afterwards. Re-run after the change: `loadall` 0 failures (84 scripts), `vr` 85, `arms` 92, `vrhands` 19, `vrbody` 6. **The other suites were not re-run for 0.12.3** (they passed on 0.12.2, below, apart from the flaky `feet`).
- **Quest APK 0.12.3**: versionCode 16, arm64-v8a, 128,489,474 bytes, SHA-256 of the joined parts `e60f7be859a5a4113a513fd378ccdd9c04122f0b4e378c2c45169d2b82ff85e1`, debug-key signed. **Not run on a headset.**

## 0.12.2 (body removed in VR, recorded voices, more realistic people)
Full run of 34 suites one after another (settings file cleared before each): **1,132 checks, 1 failed**. `loadall` 84 scripts · `settings` 85 · `medical` 64 · `anatomy` 36 · `fracture` 71 · `ragdoll` 22 · `care` 31 · `cpr` 67 · `people` 22 · `hands` 44 · `handtreat` 25 · **`feet` 6 of 7 in the full run (one failure, see below)** · `drag` 14 · `detour` 4 · `perflog` 14 · **`xrconfig` 6** · **`vrbody` 6 (new)** · **`voice` 12 (new)** · `world` 27 · `vrhands` 19 · `pc` 53 · `gameplay` 65 · `guns` 41 · `gear` 55 · `items` 13 · `sfx` 20 · `blood` 12 · `bones` 16 · `gait` 49 · `walk` 44 legs · `soak` 11 · `vr` 85 · `arms` 92 · `perf` 1 (86 of 150 props asleep; threshold is more than 75).
- **`feet` is flaky.** In the full run the check "fewer frames have a foot sunk more than 5 cm into a tread" failed on the way up (6% with the solver vs 7% without; it needs under 70% of that). Run twice more alone it passed (5% vs 8%, 6% vs 10%). The people-model change moved the shoe geometry slightly, so this may be noise or may be a small regression; not separated.
- `vrbody`: body model absent in VR, no small mesh within 40 cm of the head, equipping works, headset environment has no glow/fog/adjustment, occlusion culling off. These pass on the desktop renderer; **they do not show that the white view is gone**, which could not be reproduced here.
- `voice`: 53 envelopes load, all clip groups load, spoken lines get a recording about 85% of the time with matching subtitle and mouth movement, men saying "help" stay synthesised, no clip is silent, 42 s total. **No one has listened to the clips.**
- The `vr` test now waits 8 frames after opening the menu (the panel appears after 3 drawn frames).
- Appearance of the new people was checked only in desktop screenshots (software renderer).
- **Quest APK 0.12.2**: versionCode 15, arm64-v8a, 128,487,810 bytes, SHA-256 of the joined parts `22a18cdb4d2b2ece938be1a7c6f69f7aea198dac26c1dadc5111a8880d770125`, debug-key signed; the exported package contains the XR shader setting and the 75 voice files/imports. **Not run on a headset.**

## 0.12.1 (fix: sound but no picture on a Quest 3)
Reported from a real Quest 3 running 0.12.0: only audio. Cause found by reading the engine: `xr/shaders/enabled` was never set and Godot refuses stereo output without it. Fixed (`xr/shaders/enabled=true`, `xr/openxr/enabled=true` for Android builds). New suite `xrconfig` (6 checks, 0 failed) checks the settings and the Quest preset. After the change, `loadall` 83, `settings` 85, `vr` 85, `arms` 92, `vrhands` 19 and `pc` 53 all pass; the other suites were not re-run for this one-setting change (they ran on 0.12.0, below). The exported APK's project data was checked to contain the setting.
- **Quest APK 0.12.1**: versionCode 14, arm64-v8a, 128,054,717 bytes, SHA-256 of the joined parts `b7733f0b6edff742c23809191cc94ff26214659facf9a810bbf089616d4b2043`, debug-key signed. **Whether it now shows a picture is not verified: no headset here.**

## 0.12.0 (foot placement, dragging, hand-motion tourniquet and needle, obstacle sidestep, measuring aids)
Full run of 31 suites one after another (settings file cleared before each), 1,109 checks, **0 failed**: `loadall` 83 scripts · `settings` 85 · `medical` 64 · `anatomy` 36 · `fracture` 71 · `ragdoll` 22 · `care` 31 · `cpr` 67 · `people` 22 · `hands` 44 · **`handtreat` 25 (new)** · **`feet` 7 (new)** · **`drag` 14 (new)** · **`detour` 4 (new)** · **`perflog` 14 (new)** · `world` 27 · `vrhands` 19 · `pc` 53 · `gameplay` 65 · `guns` 41 · `gear` 55 · `items` 13 · `sfx` 20 · `blood` 12 · `bones` 16 · `gait` 49 · `walk` 44 legs · `soak` 11 · `vr` 85 · `arms` 92 · `perf` 1 (79 of 150 props asleep; the threshold is more than 75).

**A flaky test was a real bug.** `hands` failed in 4 of the 8 runs I made after the NPC changes (including the full run) (41/44: the paramedics never reached the arrest). Cause, found by logging where they spawned: `Ambulance` picks a random side to enter from; from the south they walk into a 0.9 m concrete block of the test arena and, with no obstacle handling (they only slid along walls), stood there for the rest of the run. It was probably always possible and not caused by the foot or drag changes; that was **not** checked against 0.11.0. Fixed with a blocked-then-sidestep rule for walking NPCs; `detour` reproduces it deterministically (with the rule switched off, all three starts stall at z 11.4 and the test fails 1 of 4; on, 4 of 4) and `hands` then passed 8 of 8 repeated runs and the full run.

What the new tests cover:
- `handtreat` (25, `--vrsim`): the chest frame points the right way for a standing and a lying body; rib-gap sites on both sides; a slow push is not a jab; a jab at a rib hurts and fails; a healthy side is nicked 16 of 40 times (35% by design); both sites relieve tension; thin air does nothing; the aim-and-click route uses the same rule; the old region-only call is unchanged; tourniquet: half a turn does nothing, a full turn on the upper arm applies, a repeat does not remove it, sliding along the limb resets, an empty hand does nothing. Hands are scripted, so this proves the logic, not the feel.
- `feet` (7): on the Harbour Street apartment stairs with the solver off and on: mean foot error going up 5.1 cm off, 2.2 cm on; down 5.0 cm off, 2.4 cm on; frames with a foot more than 5 cm inside a tread, up 9% to 5%, down 40% to 9%. The worst single-frame clip stayed about 19 cm. The walker stops about 0.4 m short of the top landing with the solver off too (cause unknown).
- `drag` (14): a medic on its own decides to drag an unconscious casualty who lies in view of the shooter, the casualty follows within about 1.15 m, ends out of sight and lying down, and is then treated; the same for a ragdolled unconscious casualty; a person who can walk is not dragged; no cover means no drag; a patient in arrest is not dragged.
- `detour` (4) and `perflog` (14, `--vrsim`): above; the readout appears at about 1.3 m in front of the head, hides in menus, and the CSV has a header and 14 columns on every row.

Bugs the tests caught while building this (fixed before this run): the foot solver fed on its own output and lifted legs (fixed by remembering the pre-solver pose); a lying body settled 0.9 m too low and was returned to its spawn point by the fall check; the dragger was turned into a helper one second in by the witness loop; a needle jab fired 12 cm above the chest; several test-setup mistakes.

Measured here, not on a headset: 1.1 s to the test hook and 1.9 s to the first physics frame at start-up with about 8,000 nodes (4-core container, no GPU, 3 runs); this says little about a Quest.

Not verified: how anything feels or looks on a headset (hand tracking is scripted), frame time on a Quest, the sidestep and drag in a real firefight, the tourniquet and needle thresholds with real hands, the in-view readout's legibility, and whether `user://perf_log.csv` can be pulled from a Quest.
- **Quest APK 0.12.0**: Gradle release export, `aapt` shows package `com.evan.impactlab.quest`, versionCode 13 / 0.12.0, arm64-v8a, 127,995,761 bytes, SHA-256 of the joined parts `38fceacb02d15013f8a4a7a5bd8a57f37c12191f4bc30b62c8f88e6e6cd40eab`, debug-key signed. Never installed or run on a headset.

## 0.11.0 (second map, medical round two, cover, lever rifle)
Full run of 26 suites one after another (settings file cleared before each): `loadall` 81 scripts/0 failed · `settings` 85/0 · `medical` 64/0 · `anatomy` 36/0 · `fracture` 71/0 · `ragdoll` 22/0 · `care` 31/0 · `cpr` 67/0 · `people` 22/0 · **`hands` 44/0 (new)** · **`world` 27/0 (new)** · `vrhands` 19/0 · `pc` 53/0 · `gameplay` 65/0 · `guns` 41/0 · `gear` 55/0 · `items` 13/0 · `sfx` 20/0 · `blood` 12/0 · `bones` 16/0 · `gait` 49/0 · `walk` 44 legs/0 · `soak` 11/0 · `vr` 85/0 · `arms` 92/0 · `perf` **failed in the full run**, see below.

**`perf` is a flaky threshold, not a clean pass.** It requires more than half of 150 spawned props to be asleep after a fixed settle time. In the two full runs it failed (75/150 and 70/150 asleep, so not more than half) and run alone it passed 6 times out of 6 (88 to 94 of 150 asleep, no prop fell through, resting 21 to 27 ms in a software-rendered container). I did not find the cause; I did not check whether 0.10.0 also does this under the same load, and I did not change the threshold. Timings are from CPU rendering and say nothing about a Quest.

What the new tests cover:
- `hands` (44): bag-valve mask vs pocket mask, the head/neck rule in the world, slow breather vs breathing patient, defibrillator pads vs handheld AED rules and odds, pulse checks (healthy neck/wrist, low pressure, arrest), needle decompression only on the chest, new items registered with models, the CPR run scoring (good run excellent, slow/shallow below 45, long pauses, no breaths, fewer than 5 compressions not scored), the CPR run scenario flow, radio and paramedics (ETA 2 s in the test, second call refused, two arrive, one victim in asystole treated with compressions, pads, epinephrine; another with an arm bleed dressed; only one paramedic does compressions) and VR touch exams (pulse at the neck, cooldown, nothing when far, stethoscope at the chest, hands pumping do not take a pulse).
- `world` (27): the two gates exist and each lands at its destination on the ground, prompts name the destination, floors under the street, clinic, warehouse and apartments, the mezzanine (3.2 m) and clinic first floor (3.4 m) exist, the player walks down the street with the real controller, an NPC stands on the street, every default prop id exists in the item database, the street has at least 20 default props, the street's mesh count is under 900 (540 measured, 19 lights), and an NPC with a wall between it and the shooter finds cover behind it, ends up out of line of sight, and no cover is reported in the open.
- `walk` (44 legs, up from 41): the clinic, warehouse and apartment staircases are climbed with the real controller.
- `guns` / `arms`: the lever rifle (9 rounds, 58 damage, one click one round, model with muzzle, spawn catalogue).
- `cpr` (67, up from 64): +-3 mm random tracking noise on a resting hand is not a compression (0 of 200 frames), and 10 real 5 cm strokes with the same noise on top all count (10 of 10) and read 5.4 cm.

Bugs the tests caught, fixed before this run: the street's `sofa` default prop was not a real item (soak: 239 of 240 props after reset), paramedics fell through skylights (spawn probe hit the wrong layers), and several test-setup mistakes (a "stable" posed patient stood up after 6 s, a shocked patient ends CPR so the "one paramedic does compressions" check saw none, half-cleared CPR window in the new noise test).

Not verified: how anything feels or looks on a headset (hand-tracking noise is simulated, positions are scripted), draw cost and frame rate of the street on a Quest (540 meshes is a count, not a timing), the look of the street beyond one low-resolution screenshot, cover behaviour in a real firefight (one wall, one NPC), and whether paramedics get stuck in tight interiors beyond the plaza tests. No foot placement on stairs (not attempted).
- **Quest APK 0.11.0**: Gradle release export, `aapt` shows package `com.evan.impactlab.quest`, versionCode 12 / 0.11.0, arm64-v8a, 127,978,619 bytes, SHA-256 of the joined parts `22f65d658b9061b17ea8e1012f2b8a944a06fc3421de4a90b2edcf87c4f8f0d8`, debug-key signed. Never installed or run on a headset.

## 0.10.0 (CPR, treatments, characters)
Full run of 24 suites one after another (settings file cleared before each): `loadall` 76 scripts/0 · `settings` 85/0 · `medical` 64/0 · `anatomy` 36/0 · `fracture` 71/0 · `ragdoll` 22/0 · `care` 31/0 · **`cpr` 64/0 (new)** · **`people` 22/0 (new)** · `vrhands` 19/0 · `pc` 53/0 · `gameplay` 65/0 · `guns` 37/0 · `gear` 55/0 · `items` 13/0 · `sfx` 20/0 · `blood` 12/0 · `bones` 16/0 · `gait` 49/0 · `walk` 41 legs/0 · `soak` 11/0 · `vr` 85/0 · `arms` 89/0 · `perf` 1/0.

What changed in the tests, honestly:
- `cpr` failed in that full run (VR part), then failed again on its own: the test patient was being given compressions by **another NPC** (calm NPCs now do CPR on anyone in arrest), which doubled the counts and the rate. That is the new behaviour working, not a bug; the test now clears the scenario NPCs before the VR section. `cpr` was then re-run on its own and passes 64/64; the other suites were **not** re-run after that test-only edit (nothing in the game code changed with it).
- Bugs the new tests caught in the new code, fixed before the run above: the CPR effect time was counted in simulated seconds (10x too fast, it expired between compressions); compressions capped SpO2 at 65 %; a rescue-breath test needed a lower start oxygen; the three new scenarios returned nothing when the NPC cap was reached (now they also return the medical bag).
- Game values chosen by me, not from medicine: 25 s of real-time good CPR plus epinephrine to restart a flat line, epinephrine lasting 60 s, the rib crack chance (about 2.5 % per cm over 5.5 cm per compression), the VR stroke limits (2 to 14 cm).

What the new tests cover:
- `cpr` (64): scoring at 110 / 70 / 170 per minute and shallow or deep, refusing compressions on a conscious patient, pressure/oxygen/brain-clock effect of good vs poor vs no CPR, ribs under deep vs normal compressions, rescue breaths (blocked airway, breathing patient, 30:2 cycle), asystole (shock useless, CPR alone useless, epinephrine alone useless, both together restart it, not with too little blood), defibrillation odds with and without CPR (60 patients each), tourniquet (site check, bleeding stops, hurts, off means bleeding again, two hours damages the limb, toggle through the action), needle decompression (relieves tension, hurts on a healthy chest), transfusion, saving and loading, healing clears them, all new items and scenarios exist, flat clicks at 110/min vs mashing, and in VR (simulated hands): hands far away give nothing, 14 strokes at 110/min counted, depth follows hand travel (about 5 cm), two hands count once, a 4 mm wiggle and a waving hand do not count.
- `people` (22): 200 sampled people (all seven body types, hair styles, size ranges, hats/glasses/beards), the rig follows girth/limb/head scale and accessories, weight follows girth, saving keeps the look, ragdoll bend on a broken upper arm and thigh without dragging the forearm, standing carries the forearm again, a neutral bystander kneels and does CPR at a decent quality with breaths after 30, only one helper at a time, they stop when the heart restarts.

Not verified: how the CPR pumping feels with real controllers (the stroke detector uses the hand height only, with 0.02 m minimum travel), the look of the kneeling CPR pose (one low-resolution screenshot: arms forward, crouched, but the patient looked odd on a ledge), the new faces up close on a real GPU, any frame cost of the extra head meshes, foot placement and stairs, a second map.
- **Quest APK 0.10.0**: Gradle release export, `aapt` shows package `com.evan.impactlab.quest`, versionCode 11 / 0.10.0, arm64-v8a, 127.95 million bytes, SHA-256 of the joined parts `c8e71f2278e17d66941369bb25244de9c21ab6723bf26abaa17f1c5ac80f9ce4`, debug-key signed (same as earlier builds, whose signature and launcher categories were checked then; not re-checked in detail this time). Inspected only. **Never installed or run on a Quest.** The Windows exe and installer are still 0.8.0.

## 0.9.0 (VR focus)
All 22 suites run one after another after the changes: `loadall` 75/0 · `settings` 85/0 · `medical` 64/0 · `anatomy` 36/0 · `fracture` 71/0 · `ragdoll` 22/0 · `care` 31/0 · **`vrhands` 19/0 (new)** · `pc` 53/0 · `gameplay` 65/0 · `guns` 37/0 · `gear` 55/0 · `items` 13/0 · `sfx` 20/0 · `blood` 12/0 · `bones` 16/0 · `gait` 49/0 · `walk` 41/0 · `soak` 11/0 · `vr` 85/0 · `arms` 89/0 · `perf` 1/0. The VR grip now holds instead of toggling; no existing VR test needed changing. `vrhands` moves simulated hands by script, so it proves the logic (velocity, hold distance, release speed, grenade hold and release, height offset), **not** how throwing feels with real controllers; the 0.12 s hand-speed window, 16 m/s cap and mass scaling are guesses. The Quest APK 0.9.0 was inspected, not run. The Windows files are still 0.8.0.

## 0.8.0

### Full run (all suites one after another, settings file cleared before each)
`loadall` 75 scripts 0 failed · `settings` 85/0 · `medical` 64/0 · `anatomy` 36/0 · `fracture` 71/0 · `ragdoll` 22/0 · `care` 31/0 (new) · `pc` 50/0 · `gameplay` 65/0 · `guns` 37/0 · `gear` 55/0 (new) · `items` 13/0 · `sfx` 20/0 · `blood` 12/0 · `bones` 16/0 · `gait` 49/0 · `walk` 41 legs/0 · `soak` 11/0 (`--cycles=10`) · `vr` 83/0 · `arms` 89/0 · `perf` 1/0.

What changed in the tests, honestly:
- On the first full pass `anatomy` failed ("all scenarios spawn: scn_drill"): the drill scenario handed back a plain `Node` where the spawn code expects a positioned node. That was a real bug in the new code, fixed (the first casualty, or a marker, is returned) and `care` gained a check for spawning the drill from the item list. `anatomy` and `care` were re-run after the fix and pass; the other suites had already finished before that one-function change and were **not** re-run after it.
- `items` no longer counts the seven large props (they fall on each other in that test's grid); `gear` covers them.
- The `gear` large-prop check first failed because the spots I picked in the arena slope; the test now spawns them on flat spots. Not a game bug.
- The `gait` slide check for a 6 m/s run was removed: the matched stride is no better than the old one there (amplitude clamp). The slide is reported in the changelog for 0.8 to 4.3 m/s only.

### What the new tests cover
- `care` (31): spinal presets, spine board and collar logic, secondary cord injury (statistical, with a fixed seed), save/load, board drawn on the patient, the spinal scenario, drill (four casualties, clock, scoring, treating raises the score, arrest counts as dead, end, second drill ends the first, spawn from the item list).
- `gear` (55): T bound and rebindable; every gun cycles a closed loop of accepted loadouts; suppressor (model, damage x0.92, NPC at 25 m does not hear it, at 8 m does, separate shorter sound); extended magazine (15 -> 23, +12 % reload, refill, trim when removed); laser dot at the target; spread changes for laser and red dot; loadout per gun survives a swap; grenades (catalogue, model, pose, throw, velocity, fuse, cool-down, detonation); blast (exposed NPC hurt, NPC behind a wall and one 14 m away not; crate pushed; 2.2 t container barely moves; player hurt close up, not behind a wall, not 30 m away); smoke (pops, emits, harmless, cleans up); seven large props (spawn, mass, 8+ meshes, rest on the floor, visual inside its collision box, shove moves the cart).
- `gait` (49): the 40 from 0.7.0 plus stride/slide, joint ranges for matched strides, longer stride, five hit-reaction checks.

### Not verified
- How any of it looks or feels in motion on a real GPU. Looked at: low-resolution screenshots of the large props (recognisable), the suppressor and red dot on the pistol, the held grenade and the hotbar icon. Not looked at: the extended magazine (hidden under the grip), the laser beam (only a dot exists; the dot is small at long range and the screenshot did not show it clearly), the explosion flash and smoke, hit reactions in motion, the drill result toast.
- Blast and fragment numbers, attachment effects and the secondary-injury chance are balance values chosen here, not measurements.
- **Quest APK 0.9.0** (below) and the **Windows exe and installer** were built but never launched anywhere.
- Not selected by the user, so not done: drivable vehicles, new maps, level saving, visible limb deformity, foot IK, VR hands.

## Quest 3 APK 0.8.0
Gradle release export, inspected with `aapt` / `apksigner`: package `com.evan.impactlab.quest`, versionCode 10 / 0.9.0, arm64-v8a only, native libraries `libgodot_android.so`, `libgodotopenxrvendors.so`, `libopenxr_loader.so`, launcher categories `com.oculus.intent.category.VR` and `org.khronos.openxr.intent.category.IMMERSIVE_HMD`, `com.oculus.supportedDevices`, debug-key signature (`CN=Android Debug`), 127.9 million bytes, SHA-256 of the joined parts `90022fbe6f3b2eeebc2fba5ef954eea7e33119a12839f09e01522cefcd54e535`. **Package inspection only: never installed or run on a Quest or any OpenXR runtime.** In VR the attachment key is "hold the left grip, click the left stick" (simulated only).

## Windows exe 0.8.0
Exported with Godot 4.7.2 from Linux. The files start with the `MZ` header and the NSIS installer built without error; **nothing was run, not even under Wine.**

## Quest 3 APK 0.7.0 (superseded)
Built with the gradle release export and inspected with `aapt` / `apksigner`: package `com.evan.impactlab.quest`, versionCode 7 / 0.7.0, arm64-v8a only, native libraries `libgodot_android.so`, `libgodotopenxrvendors.so`, `libopenxr_loader.so`, launcher categories `com.oculus.intent.category.VR` and `org.khronos.openxr.intent.category.IMMERSIVE_HMD`, `com.oculus.supportedDevices`, `--xr_mode_openxr`, debug-key signature verifies, 127.9 MB. **A package inspection only: it was never installed or run on a Quest or any OpenXR runtime.** OpenXR start-up, tracking, stereo rendering, comfort, controller feel and frame rate are unknown. The VR logic is covered only by the simulated-controller suites (`vr` 83/0, `arms` 89/0).

## 0.7.0 additions
`gait` (new, 40 checks): see the changelog. Not verified: how the new walk and run look in motion. Frozen poses were looked at in one low-resolution side-on screenshot (knees fold forward, arms swing, the runner leans with bent elbows); the animation itself was not watched. The collapse and landing checks only confirm that the states happen. 

### 0.7.0 re-run (all suites, run one after another, settings file cleared before each)
`loadall` 71 scripts 0 failed · `settings` 85/0 · `medical` 64/0 · `anatomy` 36/0 · `fracture` 71/0 · `ragdoll` 22/0 · `pc` 50/0 · `gameplay` 65/0 · `guns` 37/0 · `items` 13/0 · `sfx` 20/0 · `blood` 12/0 · `bones` 16/0 · `gait` 40/0 · `walk` 41 legs/0 · `soak` 11/0 · `vr` 83/0 · `arms` 89/0 · `perf` 1/0.

Two suites failed on the first 0.7.0 pass and were changed, not just re-run:
- `fracture` ("a bent thigh carries the lower leg", "rig bone rotation state"): a character with broken legs now **collapses into a ragdoll** instead of switching straight to crawling, and the test measured the rig while it was ragdolled. The test now waits until the character crawls. This is a real behaviour change, not a test glitch.
- `anatomy` ("equipment aimed at patient" and the three checks that depend on it): this was the flaky test mentioned in the 0.6.0 notes. A probable cause: characters are randomly up to 12 % shorter and the test aimed level at head height, so the ray could pass over a short character. The test now aims slightly downward and passed 4 times in a row (it had failed in 2 of the last ~4 runs before). Probable, not proven.

The full-suite table below is the 0.6.0 run.

## 0.6.0 run (final code, settings file cleared before each suite, run one after another)
| Suite | Result |
|---|---|
| `loadall` (every script compiles) | 71 scripts, 0 failed |
| `settings` | 85 / 0 |
| `medical` | 64 / 0 |
| `anatomy` | 36 / 0 (see flaky note) |
| `fracture` | 71 / 0 |
| `ragdoll` | 22 / 0 |
| `pc` | 50 / 0 |
| `gameplay` | 65 / 0 |
| `guns` (new: per-gun ammo, firing modes, pellets, melee, flashlight) | 37 / 0 |
| `items` (new: the 18 props and 3 hand tools build, collide, have mass, spawn) | 13 / 0 |
| `sfx` (new: every new sound generates, has length and is not silent or clipped; helpers) | 20 / 0 |
| `blood` (new: spray, landing, satellite splatters, arterial pulses, caps, clean-up) | 12 / 0 |
| `bones` (new: loose broken limbs, splint, wound shapes, bone spur, bone chips) | 16 / 0 |
| `walk` | 41 legs / 0 |
| `soak` (10 cycles) | 11 / 0 |
| `vr` (simulated headset, `--vrsim`) | 83 / 0 |
| `arms` (simulated VR belt and weapons, `--vrsim`) | 89 / 0 |
| `perf` | 1 / 0 |

**Flaky test (fixed in 0.7.0, see above):** earlier in this work `anatomy` ("equipment aimed at patient", "stethoscope reading", "oximeter used", "gauze used") failed in roughly 1 of 3 runs; the NPC aim ray sometimes missed. The cause was not found. It passed 36/0 in the final run above. `fuzz` was not re-run.

## What these new tests do not show
- The sounds are checked as data (length, level, not silent). **Nobody listened to them**; how they sound is unknown.
- Blood, wounds, bone spurs and the new props were looked at in software-rendered screenshots at low resolution only. The wound shapes are small and were judged by eye at roughly 1.6 m.
- Whether a broken limb "feels" right in a ragdoll is not measured; the tests check that the joint range is wider, the unbroken leg is unchanged, a splint restores firmness and the body stays together after a hard throw.
- Performance with many blood drops, spurts and chips on a real GPU is unknown (caps exist and are tested).

## VR belt (source only)
`tests/arms.gd` and `tests/vr.gd` drive simulated controllers. The belt, two-handed aiming and the camera fix were **never run on a headset**, and the Quest APK in `out/quest/` is still 0.5.0 (it does not have them).

---

# Earlier: Impact Lab 0.5.0 (Quest 3 VR layer on top of the 0.4.0 test base)

All automated tests are in `tests/` and run **headless on Godot 4.7.2 on Linux x86-64 in a software-rendered container** (4 shared Xeon cores at 2.1 GHz, 16 GB RAM, no GPU). They drive the real game through its input actions. **Nothing was run on a physical Windows PC, a physical Android phone, or an emulator.** Physics, input and logic results transfer; frame rates, GPU time, controller feel and the look of effects on a real GPU do not. The Windows exe could not be started here (no Windows or Wine), so only its file headers and package contents were checked.

Everything below was run in this session on the final code unless noted. The medical simulation is a fictional game simulation; "tested" means the game's own rules behave as designed.

## Quest 3 / VR (0.5.0): what was and was not verified
**Not verified (the important part):** the Quest APK was **never installed or run on a Quest, an emulator or any OpenXR runtime**. OpenXR start-up, controller tracking and bindings on a real Touch controller, stereo rendering, the comfort vignette on a real headset, text legibility, and **frame rate** are all unknown. The container has no headset and no Android device, and software rendering says nothing about a Quest GPU.

**Verified here:**
- `tests/vr.gd` (**83 checks, 0 failed**, run with `--vrsim`, which builds the VR rig without a headset): the player is wired to the rig; the head stays above the capsule at the right height; left stick walks where the head looks and strafes relative to it; snap turn (once per push, both directions) and smooth turn; the head stays over the body after turning; trigger / grip / A / X / stick-click mapping with trigger hysteresis, the left-grip second layer (reset, undo), stick flicks switch the item, and release matches the action that was pressed; the aim camera, aim ray and held item follow the controller; physical walking of 1 m moves the body 1 m, a wall stops it and the comfort vignette rises; the wrist HUD alpha follows whether it faces the head, a medical reading pops it out about 0.7 m ahead and it returns; the menu panel is about 1.35 m away, faces the player, maps a controller ray to panel pixels to ±1.5 px, hover and trigger click reach a button, the other trigger switches the pointer hand, B / Y / menu button close, open and pause; the VR settings page exists; toasts appear as world text; left-handed swap (dominant hand and wrist panel); the Quest preset values; haptic calls are safe without a runtime; knocked-out fade and recovery. **These tests call the same functions the OpenXR controller signals call; they do not test the signals, the runtime or real tracking data.**
- The rest of the suites were re-run on the 0.5.0 code with the settings file cleared before each: `loadall` 68 scripts 0 errors, `settings` 85/0, `medical` 64/0, `anatomy` 36/0, `fracture` 71/0, `ragdoll` 22/0, `pc` 50/0, `gameplay` 65/0, `walk` 41 legs/0, `soak` 11/0 (10 cycles). `fuzz` was not re-run for 0.5.0 (no map or movement change outside VR).
- Screenshots (software Vulkan, simulated head): the world seen through the tracked camera with the laser sight, the spawn menu drawn on the floating panel, and the comfort vignette (corner brightness fell by roughly 45 % at strength 0.7, measured before a final tweak that made the vignette stronger; the stronger version was not re-photographed). The wrist panel and pop-out were not reviewed visually, only by the test above.
- Quest APK (`build/ImpactLab-Quest3.apk`, gradle release export): `aapt` shows package `com.evan.impactlab.quest`, versionCode 5 / 0.5.0, arm64-v8a only; native libraries `libgodot_android.so`, `libgodotopenxrvendors.so` (Meta OpenXR Vendors 5.2.1), `libopenxr_loader.so`; `android.hardware.vr.headtracking`, Khronos OpenXR permissions, `com.oculus.supportedDevices` = quest2 / questpro / quest3 / quest3s, `com.oculus.vr.focusaware`; launcher categories include `com.oculus.intent.category.VR` and `org.khronos.openxr.intent.category.IMMERSIVE_HMD`; the Godot command line contains `--xr_mode_openxr`; the OpenXR action map and `scripts/vr/*` are in the package; v2 signature verifies (Android Debug certificate). Size 127.8 MB (does not fit one git file; stored as two parts in `out/quest/`, SHA-256 in `out/quest/README.txt`). A package inspection, not a run.
- Not tested at all in VR: hand-off between the Quest system menu and the game (pause on `session_visible`), recentre, haptics, refresh-rate and foveation changes, the Settings → VR sliders in a headset, every sandbox feature in stereo (X-ray chart, placement ghost, spawn thumbnails), sustained play, thermals, battery.

## Summary (0.4.0 baseline, re-run for 0.5.0 as listed above)
| Suite | Result |
|---|---|
| `loadall` — every script under `scripts/` compiles | 68 scripts, **0 script errors** |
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
| `vr` — simulated-headset test of the VR layer (new in 0.5.0) | 83 checks, **0 failed** |
| Windows export | exported (0.5.0); headers and contents checked; **never run** (see *Windows build*) |
| Phone APK export | rebuilt (0.5.0); package fields and signature checked; **never run** (see *APK build*) |
| Quest APK export | built (gradle, release); manifest, libraries and signature checked; **never run** |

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
- Size (0.5.0): `ImpactLab.exe` 175 MB, zipped package about 85 MB, installer about 68 MB (valid PE, 32-bit NSIS stub; its file list was checked with 7-Zip: game exe, console exe, readme, uninstaller). **The installer was never run**, so shortcuts, the uninstall entry and the per-user install path are untested.
- **Never run on Windows**: not started, not tested with a controller, fullscreen / borderless / resolution changes unobserved, SmartScreen behaviour unknown (the exe is unsigned). Vulkan driver compatibility on real PCs is unverified; whether the engine falls back when Vulkan is missing was not tested.

## APK build
- Built with `build.sh` (import, texture patch, import, `--export-debug Android`, Godot 4.7.2 templates, build-tools 34.0.0).
- Verified with `aapt` and `apksigner`: package `com.evan.impactlab`, versionCode 5, versionName 0.5.0, minSdk 24, signature verifies, signed with the same Android Debug certificate as earlier APKs (SHA-256 `218dc245…c11c9`), ETC2 textures, overlay script included. Size about 94.5 MB.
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
