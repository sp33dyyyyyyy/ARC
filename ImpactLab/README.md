# Impact Lab — Concrete Sandbox (Godot 4, Android)

An offline 3D physics and damage sandbox set in **Concrete Works**, a large brutalist concrete complex. Spawn NPCs, test dummies, weapons, medical items, physics props and building blocks, then experiment with ragdolls, gravity, slow motion and injuries.

- Version **0.2.0** (versionCode 2), package `com.evan.impactlab`, engine Godot 4.7.2, Mobile renderer, Jolt physics.
- Build instructions: `docs/BUILD_ANDROID.md`. Change history: `CHANGELOG.md`. What was tested (and what was not): `docs/TEST_RESULTS.md`. Third-party assets: `ASSET_LICENCES.md`.

## The map: Concrete Works
All geometry is built from code by `MapBuilder` (about 3,200 boxes merged into ~400 meshes and 28 collision bodies, built in roughly 0.3 s). Collision is the exact set of boxes that is drawn, plus invisible smooth ramp hulls on stairs so the player glides up them.

| Area | What is there |
|---|---|
| **Plaza** | Large open courtyard and the spawn area. Tall perimeter walls, a stepped ziggurat, ramps, ledges, planters, lamp posts. |
| **Block A** | Three-storey block with a glazed atrium, switchback stairs, bridges, a stair tower, a rooftop and parapet. |
| **Hall B** | 62 × 32 m experiment hall. Physics test zone (ramps, drop platform, rope gantry), catwalks on both sides, storage rooms under a mezzanine, outside stair to the roof. |
| **West terrace** | Open yard above the sublevel with breakable skylights. |
| **Sublevel** | Underground experiment room, storage rooms and concrete tunnels. |
| **Range** | Six-lane shooting range with paper, steel, plate and popper targets, a canopy walkway, and an underground bunker reached by stairs. |
| **Skywalk** | Elevated walkway linking Block A, Hall B and the range. |

Also: breakable glass windows and skylights, industrial doors (interact to open), metal railings, ~86 industrial lights with a ceiling-lamp, wall-lamp and floodlight mix, overcast HDRI sky, time of day, and per-zone ambience (outdoor wind, indoor hum with reverb).

## Controls

### Touch
Multi-touch with a separate record per finger.
- **Left:** floating (or fixed) joystick. Push the stick to its edge to auto-sprint (can be turned off); a sprint button is also provided.
- **Right:** drag anywhere on the free area to look. Buttons: **fire**, **aim**, **reload**, **jump**, **crouch**, and a context **interact** button that appears only when there is something to interact with. Reload only appears with a weapon that can reload.
- **Bottom centre:** compact hotbar.
- **Top:** menu, pause, camera (first/third person), freeze, slow-motion.
- While holding something with the physics tool: push/pull, rotate, freeze and throw buttons appear.
- While placing an item: confirm, cancel and rotate-left/right buttons replace the combat buttons.
- **Layout editor** (Settings → Controls → *Edit button layout*; *Reset layout* restores defaults): drag any button, change its size, reset to default. Opacity, joystick size, button scale and the sensitivity sliders are in Settings → Controls.

### Keyboard and mouse
Click the game to capture the mouse. `W A S D` move, mouse look, left click or `F` fire, right click or `G` aim, `R` reload, `Space` jump, `C` / `Ctrl` crouch, `Shift` sprint, `E` interact, `V` camera, `Tab` sandbox menu, `Esc` pause, `P` freeze, `U` undo (spawn/removal), `Z` / `X` previous/next item, `1`–`9` hotbar, mouse wheel switches item (or pushes/pulls a held object), `Q` / `T` rotate while placing.

### Bluetooth controller
Left stick move, right stick look, RT fire, LT aim, A jump, B crouch, X reload, Y interact, LB/RB previous/next item, L3 sprint, D-pad up freeze, D-pad down undo, Back camera, Start menu. Dead zone and vibration are in Settings → Controls.

## Gameplay systems
- **Player:** acceleration and momentum, camera-relative movement, sprint, smooth crouch, jump with coyote time and jump buffering, real step-up on stairs, slope handling, head bob (adjustable), footsteps that depend on the surface, real-time speed even during slow motion.
- **First-person arms:** procedural two-bone arms with layered animation: idle breathing, walk/sprint sway, crouch, draw/holster, recoil, reload, melee swing, interact and tool poses. Weapon aligns to the camera when aiming.
- **Aiming and shooting:** smooth ADS with FOV zoom and sway reduction, moving and looking stay free while aiming; recoil with recovery; muzzle flash and smoke; surface-dependent impacts (concrete, metal, wood, glass, flesh); exact ammo display (15-round pistol magazine); no firing while reloading, switching or a menu is open; controller vibration optional.
- **Third person:** works with camera collision.
- **Weapons:** pistol, knife (bleeding), baseball bat (heavy knockback).
- **Medical:** bandage, medical kit, healing / recovery / stabilisation injections.
- **NPCs:** passive, neutral, hostile and test dummies with the full existing AI, injury and ragdoll systems unchanged.

## Sandbox menu (Tab / menu button)
Categories: **NPCs, Test dummies, Weapons, Medical, Physics props, Construction, Tools, Environment, Saved setups**, plus **Favourites** (star any item), **Recent**, and a search box. Each card has a rendered thumbnail, a name, and a **SPAWN** (or **EQUIP**) button.

Spawning opens a **placement preview**: a ghost of the item snaps to the surface you look at, turns green when valid and red when blocked (inside a solid, out of range, or over the prop/NPC limit), and rotates in 15° steps. Confirm to place; cancel to abort.

**Tools:**
- *Physics tool* – grab, move, change distance, rotate, freeze/unfreeze in place, throw.
- *Rope tool* – aim at one object and use it, then at a second, to tie them together.
- *Removal tool* – remove what you aim at; **Undo** (menu header, the HUD undo button that appears when there is something to undo, or `U`) restores it, and also undoes spawns.

**Environment panel** (inside the menu): simulation speed, slow motion, freeze, gravity, NPC and prop limits, light brightness, time of day, blood and VFX settings, clean-up and reset. Destructive actions (remove all, reset) ask for confirmation. Menus and touch stay responsive under slow motion and freeze.

**Saved setups:** six slots with save, load and delete. v1 saves migrate automatically.

## Settings
Graphics (preset Low / Medium / High / Custom, render resolution, dynamic resolution, shadows, anti-aliasing, level of detail, textures, particles, debris, decals, NPC and light limits, FPS target 30/60, battery saver, FPS counter), Controls, Gameplay (FOV, ADS zoom, head bob, camera shake, weapon sway, auto-reload, crosshair), Audio (master, effects, weapons, voices, ambient, UI, indoor reverb), Accessibility (blood amount, reduce flashes, screen shake, subtitles, UI scale, high contrast), Sandbox (limits, defaults) and Save management. Everything persists.

## Performance
Presets set render scale, shadows, AA, LOD bias, particle and debris caps, light budget, physics quality and NPC limit. Further measures: batched map meshes with occluders, frustum and occlusion culling, textures compressed for mobile GPUs (ETC2 in the APK), physics sleeping, pooled decals and debris, tiered NPC animation LOD (distant or off-screen NPCs animate every 2nd/4th frame), dynamic resolution to hold the FPS target, battery saver (30 FPS, reduced resolution, no ambient particles).

> Frame rates on real phones have **not** been measured. See `docs/TEST_RESULTS.md`.

## Project layout
```
project.godot            engine settings (Jolt, Mobile renderer, autoloads, input)
export_presets.cfg       Android preset (arm64, debug-signed)
scenes/main.tscn         single scene; the rest is built from code
scripts/main.gd          builds the world, player, UI and ambience; back/pause handling
scripts/autoload/        Settings, Game (sandbox state, undo, UI-block stack), Sfx, SaveSystem
scripts/core/            MeshKit, Mats, Layers, Perf, ModelLib
scripts/world/           Facility, MapBuilder + map_*.gd, glass, industrial doors, range targets
scripts/items/           ItemDB, Prop, Placement, Rope, Models
scripts/npc/             Npc, NpcRig, NpcHealth, RagdollPart, Hitbox
scripts/player/          PlayerController, Viewmodel, PlayerCombat, PlayerTools
scripts/fx/              BloodSystem, Fx, Debris, AmbientDust
scripts/ui/              UIKit, Hud, SandboxMenu, EnvPanel, SavesPanel, SettingsPanel, PauseMenu, Thumbs
scripts/dev/             DevTools (screenshot / test harness; inert unless started with flags)
assets/                  Poly Haven textures, models, sky; Barlow fonts (see ASSET_LICENCES.md)
tests/                   headless test scripts (see docs/TEST_RESULTS.md)
tools/                   import patcher (texture compression)
```

## Running the tests
```
godot --headless --path . -- --test=walk       # traverse every staircase with real input
godot --headless --path . -- --test=fuzz       # random walking for 25 s in 12 areas
godot --headless --path . -- --test=gameplay   # combat, UI, spawn/undo, tools, save/load, multi-touch
godot --headless --path . -- --test=settings   # persistence, presets, input bindings
godot --headless --path . -- --test=perf       # 150 props + 12 NPCs
```
Screenshots: `godot --path . -- --shot=out.png --pos=0,1.7,20 --yaw=0 --pitch=0 --open=menu` (needs a display or xvfb).

## Adding content
- **New prop / construction piece:** add an entry to `ITEMS` in `scripts/items/item_db.gd`. Give it `box` (size) or `cyl` (`[radius, height]`), `pbr` (a texture set from `assets/textures`) or `visual` (a model from `assets/models`). Categories are listed in `CATEGORY_NAMES`.
- **New texture set / model:** drop `albedo/normal/orm.jpg` or a `.gltf` into `assets/`, then run `python3 -I tools/patch_imports.py` so textures are VRAM-compressed for Android.
- **Map changes:** edit `scripts/world/map_*.gd`; run `--test=walk` and `--test=fuzz` afterwards.

## Known limits
See `docs/TEST_RESULTS.md` → *Known issues*. In short: not run on a real device yet, the first-person arms and weapons are blocky procedural models, and the APK is signed with the Android debug key.
