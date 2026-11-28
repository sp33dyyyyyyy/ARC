# BUILT VR Spawner, UI and Weight Feel (Plan 2 of 5) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (inline) or superpowers:subagent-driven-development. Steps use checkbox syntax.

**Goal:** Heavier-feeling objects, a wrist-mounted spawner (search, categories, quantity, custom length, stack, undo/redo, delete, clear) and an in-VR settings panel, shipped as a new APK.

**Architecture:** Spawner logic (history, layout, favourites, filtering) is plain tested GDScript. The wrist panel is a Control tree rendered in a SubViewport on a quad; a pointer ray from the right controller converts to viewport mouse events. Catalogue entries come from `data/items.json`.

**Tech Stack:** Godot 4.4, GDScript, existing built-vr project.

**Spec:** `docs/superpowers/specs/2026-11-28-built-vr-design.md`

## Global Constraints
- All Plan 1 constraints still apply (Forward Mobile, arm64, OpenXR, 72 Hz, object cap, assists default OFF, honest testing claims).
- UI palette: black `#141414`, white `#f2f2f2`, grey `#3a3a3a`, construction orange `#ff7a1a`. Buttons at least 64 px high in a 1024x768 panel; font size at least 28.
- Spawns never auto-attach to anything.
- Commit trailers as in Plan 1.

## Review Focus
1. Quantity or stack larger than the object cap: spawn only what fits, report how many.
2. Custom length 0 / huge / non-numeric: clamp, never an invalid body.
3. Undo after the spawned object was moved, held or already deleted: no crash, no stale references.
4. Clear-world with a held object: held object released first, budget returns to 0.
5. Panel pointer ray parallel to or behind the panel: no hit, no event.

## Tasks

### Task 1: Heavier weight feel
**Files:** Modify `scripts/interaction/hold_controller.gd`, `grabbable.gd`, `scripts/core/settings.gd`, `tests/test_hold.gd`, `tests/test_core.gd`
**Interfaces:** `HoldController.max_hold_speed(mass_kg, hands, feel := 1.0)` = `max(0.3, 7.0 / (1.0 + mass_kg * feel / (max(hands,1) * 4.0)))`; same `feel` parameter on `hold_velocity` and `hold_angular_velocity`; Settings key `weight_feel` default 1.0 (clamped 0.5..2.0 on use). Grabbable reads `Settings.get_value("weight_feel")`.
- [ ] Tests first: 4.17 kg bar one hand speed between 3.0 and 3.8; 32.1 kg sheet one hand below 0.9 and two hands between 1.1 and 1.6; `feel=2.0` slower than `feel=1.0`; floor 0.3 holds; Settings default `weight_feel` is 1.0. Watch RED, implement, GREEN, full suite.
- [ ] Commit.

### Task 2: Catalogue and spawn service
**Files:** Create `scripts/spawner/spawner.gd`, `tests/test_spawner.gd`; modify `data/items.json` (add `catalogue` list)
**Interfaces:** `ItemDB.catalogue() -> Array` entries `{id, name, category, kind ("timber"|"sheet"), grade|sheet_id, nominal|thickness_mm, default_length_mm}`; `Spawner` (RefCounted, instance): `spawn(entry: Dictionary, length_mm: float, quantity: int, parent: Node, at: Vector3) -> Array[Grabbable]` (stops at the object cap), `stack_positions(count: int, piece_size_m: Vector3, origin: Vector3) -> Array[Vector3]` (columns of 4 pieces high, 0.02 m gaps), `undo() -> bool`, `redo() -> bool`, `delete(obj: Grabbable) -> void`, `clear_all() -> int`, `search(query: String) -> Array`, `toggle_favourite(id)`, `favourites() -> Array`, `recents() -> Array` (max 8, newest first, no duplicates).
- [ ] Tests first: catalogue has timber and sheet categories and every entry's size resolves; spawn quantity 5 yields 5; with limit 3 and quantity 5 yields 3; length 0 clamps; undo removes the last spawn batch and frees budget; undo after the object was freed does not error; redo respawns same entry; clear_all returns count and budget active is 0; search "4x2" finds timber; search is case-insensitive; recents capped at 8 without duplicates; stack_positions(5, ...) puts piece 5 above piece 1.
- [ ] Implement; full suite; commit.

### Task 3: Panel pointer maths
**Files:** Create `scripts/ui/panel_pointer.gd`, `tests/test_panel_pointer.gd`
**Interfaces:** `PanelPointer.hit_uv(ray_origin: Vector3, ray_dir: Vector3, panel_xform: Transform3D, panel_size_m: Vector2) -> Vector2` returns UV in 0..1 or `Vector2(-1,-1)` for no hit (parallel, behind, outside).
- [ ] Tests first: ray straight at panel centre gives (0.5,0.5); ray offset by +quarter width gives u 0.75; parallel ray misses; ray from behind misses; ray outside bounds misses.
- [ ] Implement; commit.

### Task 4: Wrist spawner panel
**Files:** Create `scripts/ui/wrist_panel.gd`, `scripts/ui/theme.gd`; modify `scripts/main.gd`
Left-wrist quad (0.30 x 0.225 m) tilted toward the face, showing a 1024x768 SubViewport with: category/favourites/recents tabs, scrolling item list (name, dimensions, mass, material), quantity -/+, length -/+ with preset lengths, Spawn, Stack, Undo, Redo, Clear (confirm dialog), delete mode toggle and a Settings tab. Right trigger clicks via `PanelPointer`; pointer ray drawn as a thin orange line. Panel toggles with the left menu button; spawned items appear 0.6 m in front of the right hand or directly in hand (toggle). On-panel search keyboard (QWERTY button grid).
- [ ] Build the Control tree in code with `theme.gd`; verify headless that the scene instantiates and a simulated button press spawns an object (test `test_wrist_panel.gd`).
- [ ] Commit.

### Task 5: Settings tab and persistence
**Files:** Modify `scripts/ui/wrist_panel.gd`
Tab with: smooth/teleport, snap/smooth turn, move speed, seated, left-handed, haptics, weight feel, time of day slider, quality preset (applies immediately), units. Changes call `Settings.set_value` and `Settings.save_to()`.
- [ ] Test: pressing the quality "low" button changes `ObjectBudget.limit` to 150 and saves.
- [ ] Commit.

### Task 6: Build, verify, document
- [ ] Remove temporary test pieces from `main.gd` (spawner replaces them). Update help label text.
- [ ] Full suite, 300-frame headless run, build `dist/BUILT-VR-m1b.apk`, verify manifest/signature as in Plan 1, update `docs/INSTALL.md` controls and `docs/TESTING.md`, push, send APK.
