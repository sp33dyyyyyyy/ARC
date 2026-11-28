# BUILT VR Foundation (Plan 1 of 5) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Godot project in `built-vr/` that builds a Quest 3 APK: flat plot, sky, VR movement, physical grabbing, and data-driven timber you can pick up, throw and feel the weight of.

**Architecture:** GDScript on Godot 4.4+ (Forward Mobile, OpenXR, Jolt). Pure logic (data, locomotion, hold maths, budget, settings) lives in static classes with headless unit tests; scene scripts stay thin. Toolchain and a hello-XR APK come first to prove the pipeline before features pile on.

**Tech Stack:** Godot 4.4.x, godot-openxr-vendors plugin (Meta), Android SDK/NDK, OpenJDK 17, gradle export, bash.

**Spec:** `docs/superpowers/specs/2026-11-28-built-vr-design.md`

**Later plans (not this one):** 2 spawner + UI, 3 measuring/marking + hand saw cutting, 4 fastening + structure, 5 drill/battery + save/load + polish.

## Global Constraints

- Game project lives in `built-vr/`; Propwash Workshop at repo root is untouched.
- Godot 4.4 or later; renderer Forward Mobile (Vulkan); Android ARM64 (`arm64-v8a`); OpenXR; Quest 3 Touch Plus.
- Target 72 FPS sustained (90 Hz optional); object cap setting default 300 active bodies.
- No PC, Link, streaming or internet needed at runtime.
- No paid/third-party art: textures, meshes, sounds are procedural or licensed and listed in `built-vr/docs/LICENSES.md`.
- Snapping/assists default OFF. Timber sizes: nominal vs actual both stored (metric mm).
- Every commit message ends with:
  `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` and `Claude-Session: https://claude.ai/code/session_01GxXJPBRWdCjFsoNFkKozUQ`
- Headless tests run with: `godot --headless --path built-vr -s tests/run_all.gd` (exit code non-zero on failure).
- Honesty: only desktop/headless testing is possible here; never write "tested on Quest" in docs.

## Review Focus

1. Custom timber length 0, negative, or absurd (>6000 mm for timber): clamp or reject, never a zero-size body.
2. Many spawns: `ObjectBudget` refuses past the cap instead of crashing.
3. No XR runtime / controller lost: desktop fallback starts, no crash; a held object is released cleanly if a hand disappears.
4. Fast throw: object must not tunnel through the ground (CCD on, throw speed clamped).
5. Corrupt or missing `settings.cfg`: defaults load, game starts.

## File Structure

```
built-vr/
  project.godot, export_presets.cfg, .gitignore
  tools/setup_toolchain.sh, tools/build_apk.sh
  data/materials.json, data/items.json
  scenes/main.tscn
  scripts/data/material_db.gd, item_db.gd
  scripts/core/settings.gd, object_budget.gd
  scripts/world/world_clock.gd, world.gd
  scripts/vr/xr_bootstrap.gd, xr_rig.gd, locomotion.gd, desktop_rig.gd
  scripts/interaction/grabbable.gd, hold_controller.gd, hand.gd
  scripts/items/timber_factory.gd
  scripts/perf/perf_overlay.gd, quality.gd
  shaders/wood.gdshader
  tests/run_all.gd, tests/t.gd, tests/test_*.gd
  docs/INSTALL.md, TESTING.md, PERFORMANCE.md, LICENSES.md, RESEARCH.md
```

---

### Task 1: Toolchain script

**Files:** Create `built-vr/tools/setup_toolchain.sh`

**Interfaces:** Produces: `godot` on PATH (`$HOME/godot/godot`), `ANDROID_HOME=$HOME/android-sdk`, export templates installed, debug keystore at `$HOME/.android/debug.keystore`, openxr-vendors plugin zip at `$HOME/cache/godotopenxrvendors.zip`.

- [ ] **Step 1:** Write the idempotent script. It downloads Godot 4.4.x-stable Linux zip and export templates `.tpz` from the godot-builds GitHub release (reachable), unpacks templates to `~/.local/share/godot/export_templates/<version>/`, installs Android cmdline-tools from `dl.google.com`, accepts licenses, installs `platform-tools`, `platforms;android-34`, `build-tools;34.0.0`, `cmake;3.10.2.4988404` and the NDK version named in Godot's "Exporting for Android" docs for that release (verify in docs, record in `docs/RESEARCH.md`), creates the debug keystore with `keytool`, and downloads the godot-openxr-vendors release whose notes name Godot 4.4 compatibility. Check `java -version` is 17; install `openjdk-17-jdk` with apt if not.
- [ ] **Step 2: Verify.** Run `bash built-vr/tools/setup_toolchain.sh`, then `godot --version` prints a `4.4.*` string; `ls $ANDROID_HOME/build-tools/34.0.0/aapt2` exists; `ls ~/.local/share/godot/export_templates/*/android_release.apk` exists. Expected: all succeed. If a download is blocked by the proxy, stop and report the host.
- [ ] **Step 3: Commit** `git add built-vr/tools && git commit -m "build: Quest toolchain setup script"`

---

### Task 2: Project skeleton, test runner, hello-XR APK

**Files:** Create `built-vr/project.godot`, `export_presets.cfg`, `.gitignore` (ignore `.godot/`, `dist/`, `android/build/`, `*.apk`), `scenes/main.tscn`, `scripts/vr/xr_bootstrap.gd`, `tools/build_apk.sh`, `tests/run_all.gd`, `tests/t.gd`, `tests/test_bootstrap.gd`

**Interfaces:** Produces:
- `T.eq(a, b, msg)`, `T.near(a, b, eps, msg)`, `T.truthy(v, msg)` in `tests/t.gd`; each failure increments `T.failures`. `run_all.gd` loads every `tests/test_*.gd` (each has `func run()`), prints results, `quit(1)` if `T.failures > 0`.
- `XRBootstrap.try_start(iface: XRInterface) -> bool`: false if `iface == null`, else initialises it, sets `get_viewport().use_xr = true`, returns true.
- `tools/build_apk.sh <out.apk>`: imports project, installs Android build template if missing (extract `android_source.zip` from the templates into `built-vr/android/build`, add the vendors plugin to `addons/`), runs `godot --headless --export-debug "Quest 3"`.

- [ ] **Step 1: Write failing test** `test_bootstrap.gd`: `T.eq(XRBootstrap.try_start(null), false, "null interface falls back")`.
- [ ] **Step 2:** Run the test command. Expected: FAIL (XRBootstrap missing).
- [ ] **Step 3:** Implement `XRBootstrap`; `main.tscn` has a `WorldEnvironment`, one `DirectionalLight3D`, an `XROrigin3D` with camera and two `XRController3D` (`left_hand`, `right_hand`), and a main script that calls `try_start(XRServer.find_interface("OpenXR"))`.
- [ ] **Step 4:** Configure `project.godot`: renderer `mobile`, `xr/openxr/enabled=true`, `xr/openxr/default_action_map`, `xr/shaders/enabled=true`, `rendering/vrs/mode=2` (XR), `rendering/textures/vram_compression/import_etc2_astc=true`, physics engine Jolt, `display/window/vsync/vsync_mode=0`. `export_presets.cfg` preset **"Quest 3"**: Android, `gradle_build/use_gradle_build=true`, `gradle_build/export_format=0` (APK), `architectures/arm64-v8a=true` only, `xr_features/xr_mode=1` (OpenXR), `meta_xr_features/quest_3_support=true`, plugin `godotopenxrvendors` enabled, package `com.builtvr.sandbox`, min SDK 29, target 34.
- [ ] **Step 5:** Run tests; expected PASS. Run `bash built-vr/tools/build_apk.sh dist/BUILT-VR-hello.apk`; expected file exists and `unzip -l` lists `lib/arm64-v8a/libgodot_android.so`; `aapt2 dump badging` shows the package name and an OpenXR/`oculus` feature entry.
- [ ] **Step 6: Commit** `feat: project skeleton, XR bootstrap, hello-XR Quest export`. Send `dist/BUILT-VR-hello.apk` to the user with SendUserFile, labelled untested on device.

---

### Task 3: Data layer (materials, items, timber sizes)

**Files:** Create `data/materials.json`, `data/items.json`, `scripts/data/material_db.gd`, `scripts/data/item_db.gd`, `tests/test_data.gd`

**Interfaces:** Produces:
- `MaterialDB.get_material(id: String) -> Dictionary` with keys `density_kg_m3, friction_static, friction_dynamic, stiffness_mpa, bending_strength_mpa, cutting_resistance, grain_axis`; returns `{}` for unknown id.
- `ItemDB.get_item(id: String) -> Dictionary` (`name, category, material, sizes`); `ItemDB.timber_actual_mm(grade: String, nominal: String) -> Vector2` returning `(thickness_mm, width_mm)`; `Vector2.ZERO` if unknown; `ItemDB.piece_mass_kg(material_id: String, size_mm: Vector3) -> float` (density x volume; unknown material returns 0).
- Data starts with materials `c16`, `c24`, `cls` (densities 370, 420, 450 kg/m3), `plywood` (600), `osb` (620), `mdf` (750) and grades `cls`, `c16`, `c24`; nominal sizes `2x1, 2x2, 3x2, 4x2, 4x4, 6x2, 8x2` (CLS 4x2 = 38x89, CLS 3x2 = 38x63; C16/C24 4x2 = 47x100, 3x2 = 47x75, 6x2 = 47x150, 8x2 = 47x200, 4x4 = 100x100); sheets 2440x1220 mm with thicknesses 3, 6, 9, 12, 15, 18, 22, 25.

- [ ] **Step 1: Write failing tests** in `test_data.gd`: `T.eq(ItemDB.timber_actual_mm("cls","4x2"), Vector2(38,89))`; `T.eq(ItemDB.timber_actual_mm("c16","4x2"), Vector2(47,100))`; `T.eq(ItemDB.timber_actual_mm("c16","9x9"), Vector2.ZERO)`; `T.near(ItemDB.piece_mass_kg("c16", Vector3(47,100,2400)), 4.17, 0.05)`; `T.eq(MaterialDB.get_material("nope"), {})`; plywood sheet 2440x1220x18 mass about 32.1 kg (tolerance 0.2).
- [ ] **Step 2:** Run tests; expected FAIL.
- [ ] **Step 3:** Implement both classes (static, load JSON once, cache).
- [ ] **Step 4:** Run tests; expected PASS. **Step 5: Commit.**

---

### Task 4: World (ground, sky, time of day)

**Files:** Create `scripts/world/world_clock.gd`, `scripts/world/world.gd`, `tests/test_world.gd`; modify `scenes/main.tscn`

**Interfaces:** Produces `WorldClock.sun_elevation_deg(hour: float) -> float` (`90 - abs(hour - 12) * 15`, hour wrapped into 0..24); `WorldClock.sun_rotation_deg(hour: float) -> Vector3` (x = `-sun_elevation_deg`, y = -30, z = 0); `World.set_time_of_day(hour: float)` applies to the light and sky energy (light energy 0 below -4 degrees elevation).

- [ ] **Step 1: Failing tests:** elevation at 12 is 90, at 6 and 18 is 0, at 0 is -90, at 25 equals at 1.
- [ ] **Step 2:** Run; FAIL. **Step 3:** Implement. Ground: 200 m x 200 m `StaticBody3D` with `BoxShape3D` top at y=0 and a grass material (noise-based albedo/normal, ASTC-friendly size 1024), `ProceduralSkyMaterial` sky, baked-free simple lighting: one directional light with 2 shadow cascades max (Balanced), shadow distance 40 m.
- [ ] **Step 4:** Tests PASS. **Step 5: Commit.**

---

### Task 5: Settings and object budget

**Files:** Create `scripts/core/settings.gd` (autoload `Settings`), `scripts/core/object_budget.gd`, `tests/test_core.gd`

**Interfaces:** Produces:
- `Settings.get_value(key: String)`, `Settings.set_value(key: String, v)`, `Settings.load_from(path: String)`, `Settings.save_to(path: String)`. Defaults: `units="metric", smooth_locomotion=true, snap_turn=true, snap_degrees=30.0, move_speed=2.0, left_handed=false, seated=false, haptics=1.0, snapping=false, max_objects=300, quality="balanced", time_of_day=12.0`.
- `ObjectBudget.limit: int` (default 300), `try_acquire() -> bool`, `release()`, `active() -> int`.

- [ ] **Step 1: Failing tests:** save then load round-trips `move_speed = 3.5`; loading a file containing garbage returns defaults and does not error; loading a missing path returns defaults; `ObjectBudget` with limit 2: acquire, acquire true, third false; after `release()` acquire true again; `release()` never makes `active()` negative.
- [ ] **Step 2:** FAIL. **Step 3:** Implement with `ConfigFile`; unknown/invalid-type values fall back to the default. **Step 4:** PASS. **Step 5: Commit.**

---

### Task 6: VR rig, locomotion, desktop fallback

**Files:** Create `scripts/vr/locomotion.gd`, `xr_rig.gd`, `desktop_rig.gd`, `tests/test_locomotion.gd`

**Interfaces:** Produces:
- `Locomotion.smooth_move(stick: Vector2, head_yaw_rad: float, speed: float, dt: float) -> Vector3` (stick y up = forward = -Z rotated by head yaw; deadzone 0.15 returns `Vector3.ZERO`).
- `Locomotion.snap_turn(stick_x: float, armed: bool, step_deg: float) -> float` returns signed degrees (positive = turn right, i.e. negative yaw) when `abs(stick_x) > 0.7 and armed`, else 0.
- `XRRig` (extends `XROrigin3D`): `get_hand(side: StringName) -> XRController3D`, `head() -> XRCamera3D`; reads Settings for speed/turn mode; physical body capsule so you cannot walk through timber? (keep: moves with `CharacterBody3D` below origin, radius 0.25 m).
- `DesktopRig`: WASD + mouse look, two virtual hands (mouse buttons grab) used when `try_start` returns false.

- [ ] **Step 1: Failing tests:** `smooth_move(Vector2(0,1), 0, 2.0, 0.5)` approx `Vector3(0,0,-1.0)`; with head yaw `PI/2` approx `Vector3(-1,0,0)`; `smooth_move(Vector2(0.1,0.1), ...)` is zero (deadzone); `snap_turn(0.9, true, 30)` is `-30`... (right stick right = turn right, define returns +30 meaning clockwise from above; test asserts `30.0`), `snap_turn(0.9, false, 30)` is 0, `snap_turn(0.5, true, 30)` is 0.
- [ ] **Step 2:** FAIL. **Step 3:** Implement the static functions and the rigs; left-handed setting swaps which hand turns/moves; teleport: thumbstick forward-hold shows arc and releases to teleport (ground-only raycast), toggled by `smooth_locomotion=false`. Comfort vignette shown while smooth moving. **Step 4:** PASS. **Step 5: Commit.**

---

### Task 7: Grabbing and weight

**Files:** Create `scripts/interaction/hold_controller.gd`, `grabbable.gd`, `hand.gd`, `tests/test_hold.gd`

**Interfaces:** Produces:
- `HoldController.max_hold_speed(mass_kg: float, hands: int) -> float` = `max(0.3, 8.0 / (1.0 + mass_kg / (hands * 6.0)))`.
- `HoldController.hold_velocity(current: Vector3, target: Vector3, mass_kg: float, hands: int, dt: float) -> Vector3`: velocity toward target `(target - current) / max(dt, 0.001)`, length-clamped to `max_hold_speed`.
- `Grabbable` (extends `RigidBody3D`): `var holders: Array`, `grab(hand: Node3D)`, `release(hand: Node3D)`, `static clamp_throw_velocity(v: Vector3) -> Vector3` (max 12 m/s), CCD on, `can_sleep` true, contact monitor on for impact sounds later. Held body moves by setting `linear_velocity`/`angular_velocity` from `hold_velocity` each physics frame (inertia felt; no teleporting); with two holders the target pose is the midpoint with orientation aligned to the vector between hands.
- `Hand`: grip button grabs the nearest `Grabbable` in a 0.12 m `Area3D`; trigger unused here; haptic pulse scaled by `Settings haptics` and by mass on pickup; if the hand node is freed or controller tracking lost, calls `release`.

- [ ] **Step 1: Failing tests:** `max_hold_speed(1,1) > max_hold_speed(40,1)`; `max_hold_speed(40,2) > max_hold_speed(40,1)`; `max_hold_speed(500,1) >= 0.3`; `hold_velocity` of a 1 kg body 10 m from target for dt 0.016 has length `max_hold_speed(1,1)` (near); `clamp_throw_velocity(Vector3(100,0,0)).length()` is 12; a `Grabbable` spawned at y=3 (mass 5, box 0.1) rests with `position.y < 0.2` after 180 physics frames on the ground collider (use `await get_tree().physics_frame`).
- [ ] **Step 2:** FAIL. **Step 3:** Implement. **Step 4:** PASS. **Step 5: Commit.**

---

### Task 8: Timber factory and test pieces

**Files:** Create `scripts/items/timber_factory.gd`, `shaders/wood.gdshader`, `tests/test_timber.gd`; modify `scenes/main.tscn` (temporary rack of test pieces near spawn, removed when Plan 2's spawner lands)

**Interfaces:** Consumes `ItemDB.timber_actual_mm`, `ItemDB.piece_mass_kg`, `ObjectBudget.try_acquire`. Produces `TimberFactory.build(grade: String, nominal: String, length_mm: float) -> Grabbable` (returns `null` if size unknown or budget refused); `TimberFactory.sheet(material: String, thickness_mm: int, size_mm: Vector2 = Vector2(2440,1220)) -> Grabbable`. Length clamped to `[50, 6000]` mm. Mass from `piece_mass_kg`; `BoxMesh` + `BoxShape3D` exactly the actual size; wood shader uses grain along the length axis (procedural noise stretched along length, ASTC-friendly 512 px).

- [ ] **Step 1: Failing tests:** `build("c16","4x2",2400)` has `mass` near 4.17 and shape extents `(0.047,0.1,2.4)/2`; `build("c16","4x2",0)` length clamps to 50 mm (extent z 0.025); `build("c16","4x2",99999)` clamps to 6.0 m; `build("c16","9x9",1000)` is null; with `ObjectBudget.limit = 1` the second `build` returns null; `sheet("plywood",18)` mass near 32.1.
- [ ] **Step 2:** FAIL. **Step 3:** Implement. Test pieces in `main.tscn` are created by the main script from three `TimberFactory.build` calls and one `sheet` call, so they obey the budget. **Step 4:** PASS. **Step 5: Commit.**

---

### Task 9: Performance overlay, quality presets, final APK, docs

**Files:** Create `scripts/perf/perf_overlay.gd`, `scripts/perf/quality.gd`, `tests/test_quality.gd`, `docs/INSTALL.md`, `TESTING.md`, `PERFORMANCE.md`, `LICENSES.md`, `RESEARCH.md`

**Interfaces:** Produces `Quality.preset(name: String) -> Dictionary` with keys `shadow_distance_m, shadow_cascades, msaa, foveation_level, render_scale, max_objects` for `low | balanced | high` (balanced: 40, 2, 2, 2, 1.0, 300; low: 20, 1, 0, 3, 0.8, 150; high: 60, 4, 4, 1, 1.2, 500); unknown name returns the balanced values. `Quality.apply(name: String, viewport: Viewport, env: Node)` sets them and `ObjectBudget.limit`. `PerfOverlay` shows FPS, frame ms, draw calls, active bodies, static memory; toggled by pressing both thumbsticks (F3 on desktop).

- [ ] **Step 1: Failing tests:** presets have the values above; unknown name equals balanced; `high.max_objects > balanced.max_objects > low.max_objects`.
- [ ] **Step 2:** FAIL. **Step 3:** Implement and hook `Settings.quality` at startup. **Step 4:** PASS (full suite via `run_all.gd`).
- [ ] **Step 5:** Desktop run: `godot --path built-vr --headless --quit-after 300` exits cleanly with no script errors in output; capture frame time with the overlay in a non-headless run if a display is available, otherwise state it was not measured.
- [ ] **Step 6:** Write docs: INSTALL (SideQuest and `adb install -r`), TESTING (table of automated / desktop / on-device with on-device = NOT DONE), PERFORMANCE (presets, techniques used, nothing measured on Quest yet), LICENSES (all assets procedural), RESEARCH (Godot/NDK/vendors versions, timber size sources, hold-speed formula marked as a gameplay tuning, not physics).
- [ ] **Step 7:** `bash built-vr/tools/build_apk.sh dist/BUILT-VR-m1a.apk`; verify as in Task 2. Commit, push, send the APK to the user.
