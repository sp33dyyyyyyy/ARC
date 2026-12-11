# Changelog

## 0.2.0 — Concrete Sandbox & Gameplay Overhaul

Major update. Item IDs, NPC, medical, rope and ragdoll systems carry over; v1 saves migrate.

### Map
- Replaced the testing facility with **Concrete Works**: plaza, three-storey Block A with atrium and rooftop, 62 m Hall B with catwalks, mezzanine and physics test zone, west terrace, underground sublevel with tunnels, six-lane shooting range with bunker, elevated skywalk.
- New `MapBuilder` kit: boxes batched into ~400 meshes, world-space UVs, vertex-colour grime, exact box collision, stairs with real treads plus an invisible smooth ramp hull, rails, openings for doors and windows.
- 17 staircases, ramps, ledges, industrial doors, breakable glass windows and skylights, concrete tunnels, storage rooms.
- 11 Poly Haven PBR concrete/metal sets, 9 Poly Haven models (props and lamps), overcast HDRI sky, ~86 industrial lights, per-zone ambience with indoor reverb, subtle drifting dust.

### Player and camera
- Rewrote the controller: acceleration and momentum, camera-relative movement, sprint, smooth crouch, jump with coyote time and input buffer, step-up, slopes and stairs, surface-dependent footsteps, adjustable head bob.
- Movement input no longer leaks while a menu is open; touch release on menu open leaves nothing stuck.
- Camera collision in third person; FOV, shake and sensitivity settings; movement, aim and look sensitivities separate.
- New first-person viewmodel with IK arms and layered animation (idle breathing, walk/sprint, crouch, draw/holster, recoil, reload, melee, interact).

### Combat
- State machine for idle / aim / fire / reload / switch: no firing during reload, switching or menus; reload completes while moving; ADS with smooth FOV and weapon alignment; moving and looking stay available when aiming.
- Recoil, muzzle flash and smoke, surface-dependent impact effects, new sounds, optional controller vibration.
- Pistol, knife and bat retained.

### Touch HUD
- Rebuilt with per-finger records: joystick (floating or fixed), auto-sprint at the stick edge, sprint, look area, fire, aim, reload, jump, crouch, context interact, hotbar, menu/pause/camera/freeze/slow-mo buttons.
- Presses on UI never move the camera or fire; a second finger never stops movement; the HUD releases all fingers when a menu opens or the app is paused.
- Layout editor: drag, scale, opacity, reset. Placement mode reuses the gameplay button slots.
- HUD shows only crosshair, equipment, ammo, compact health, context actions and optional FPS; buttons hide when irrelevant.

### UI
- New industrial black/white/dark-grey kit (Barlow fonts, thin line icons, translucent dark panels, press feedback).
- Pause menu, settings panel, sandbox menu, environment panel and saves panel rebuilt.

### Sandbox
- Categories: NPCs, Test dummies, Weapons, Medical, Physics props, Construction, Tools, Environment, Saved setups; plus Favourites, Recent and search; rendered thumbnails.
- **Placement preview** with surface snapping, 15° rotation, green/red validity and no spawning inside solids or over limits.
- New items: military crate, plastic crate, propane tank, cinder block, plank, pallet, concrete slab, wall panel, jersey barrier, pillar, beam, steel plate, steel / paper / plate / popper targets, work lamp.
- Tools: physics tool with distance, rotate and freeze; rope tool with live preview; removal tool; **undo** for spawn and removal; remove-all and reset ask for confirmation.
- Environment panel: simulation speed, slow-mo, freeze, gravity, limits, light, time of day, VFX, clean-up. Menus stay responsive in slow-mo and freeze.

### Settings and saves
- Settings pages: Graphics, Controls, Gameplay, Audio, Accessibility, Sandbox, Saves. All persisted.
- Presets Low/Medium/High/Custom; render scale, dynamic resolution, shadows, AA, LOD, textures, particles, debris cap, decals, NPC cap, light budget, FPS target, battery saver.
- Keyboard/mouse and controller bindings in the input map.
- Save format v2; v1 saves are migrated (props shifted into the new map). Loading no longer duplicates the default props.

### Performance
- Textures VRAM-compressed (ETC2), batched map meshes with occluders, tiered NPC animation LOD, debris cap setting, pooled decals, physics sleeping, ambient dust scaled by particle setting.

### Build
- Version 0.2.0 (code 2), same package and same debug signing key as the 0.1 APK so it installs over the previous build. `docs/`, `tests/`, `tools/`, `signing/` and `*.md` are excluded from the APK.

### Fixed
- Seven GDScript parse errors in the original project.
- Stairs that put the player's head into the slab above; a bunker stairwell with a bottomless gap; a missing bunker door opening.
- Duplicate default props after loading a save.
- Movement continuing under open menus; stuck inputs after menus; HUD with zero size.

### Not changed / not done
- No premade weapon or arm models or animations (still procedural).
- Not run on a physical Android device.

## 0.1.x
Original single-facility sandbox and first APK build (see git history).
