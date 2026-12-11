# Impact Lab — 3D physics and damage sandbox (Godot 4, Android)

An offline 3D sandbox set in a testing facility: spawn NPCs, test dummies, weapons, medical items and physics props, then experiment with ragdolls, gravity, slow motion and injuries.

**Build the APK:** see `docs/BUILD_ANDROID.md`.

## Features in this build
- **Player** – first/third person (camera button), walk/sprint/crouch/jump, fall damage, pushes props, normal speed during slow motion.
- **Weapons** – 15-round pistol (recoil, reload animation, casings, muzzle flash, bullet holes), knife (bleeding), baseball bat (heavy knockback).
- **Medical** – bandages, medical kit, healing / recovery / stabilisation injections. Use on NPCs or yourself.
- **Tools** – physics tool (grab, push/pull, rotate, throw, freeze), removal tool, rope tool (tie two things together), hanging ropes (cuttable).
- **NPCs** – passive, neutral, hostile and test dummies. Walk, run, limp, crawl, cower, plead, flee, defend, fight back, dodge thrown objects, help each other, fall unconscious and recover. Procedural faces with expressions, lip-sync, breathing and subtitled synthesised voices. Location-based damage (head, torso, arms, legs), fractures that change movement, bleeding and blood loss.
- **Ragdolls** – jointed physics bodies with limits, impact damage, smooth get-up blending, grab individual limbs.
- **Blood** – sprays, falling droplets, splats, wall streaks that run down, growing pools, surface-dependent look, persistent decals that move with props, adjustable amount, clean-up button.
- **Physics** – Jolt, breakable crates and glass (windows and panes), pendulum, ramps, drop platform, debris, adjustable gravity, simulation speed and freeze time.
- **Map** – testing facility: main hall with catwalk and stairs, west wing (corridor, office, medical room, storage), outdoor yard with ramp, physics test area, equipment area, adjustable indoor lights and daylight.
- **UI** – black-and-white, transparent rounded panels. Floating joystick, swipe look, context button, hotbar, searchable spawn catalogue with categories, sandbox controls, settings, 6 save slots, help. Buttons can be moved, resized and faded.
- **Performance** – Low/Medium/High/Custom presets with device auto-detection, dynamic resolution, LOD, occlusion culling, pooled effects, NPC animation LOD, NPC and decal limits, battery saver, FPS counter.
- **Content options** – first-run content warning, blood off/reduced/normal, reduce flashes, screen shake toggle, subtitles.

## Controls
**Touch:** left half drag = move, right half swipe = look, big button = attack/use, tap hotbar to switch, menu (grid icon, top right), camera, freeze-time and slow-motion buttons at the top. When holding something with the physics tool, + / − / rotate / freeze buttons and a throw button appear.

**Keyboard and mouse (for testing on the laptop):** click the game to capture the mouse, WASD, mouse look, left click attack, right click interact, R reload/throw, Space jump, C crouch, Shift sprint, V camera, Tab menu, P freeze, 1–9 hotbar, mouse wheel switch item or push/pull a held object, Esc release mouse.

**Bluetooth controller:** left stick move, right stick look, RT attack, A jump, B crouch, X reload, Y interact, LB/RB switch item, L3 sprint, D-pad up freeze, Back camera, Start menu.

## Project layout
```
project.godot            engine settings (Jolt, Mobile renderer, autoloads)
export_presets.cfg       Android preset
scenes/main.tscn         single scene; everything is built from code
scripts/main.gd          builds the world, player, UI and ambience
scripts/autoload/        Settings, Game (sandbox state), Sfx (audio + voices), SaveSystem
scripts/core/            MeshKit, Mats (PBR), Layers, Perf
scripts/world/           Facility map, glass windows
scripts/items/           ItemDB (catalogue), Models, Prop, Rope
scripts/npc/             Npc (AI), NpcRig (body + face), NpcHealth, RagdollPart, Hitbox
scripts/fx/              BloodSystem, Fx (particles, casings), Debris
scripts/player/          PlayerController (movement, camera, all equipment)
scripts/ui/              UIKit (theme + icons), Hud, SandboxMenu
assets/                  optional drop-in models and sounds (see ASSET_LICENCES.md)
```

## Adding content
- **New prop**: add an entry to `ITEMS` in `scripts/items/item_db.gd` (kind `prop`), a shape in `Prop._build` and a model function in `Models`.
- **New NPC line**: edit `LINES` in `scripts/npc/npc.gd`.
- **Tuning damage**: `damage` / `impulse` in `item_db.gd`; injury rules in `npc_health.gd`.

## Known limits of this first build
- Models, textures and sounds are generated in code (see ASSET_LICENCES.md); swap in premade assets for a more realistic look.
- Injuries are shown as darkened wound marks and blood, with no exposed anatomy by design.
