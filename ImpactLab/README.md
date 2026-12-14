# Impact Lab — Concrete Sandbox (Godot 4: Windows PC first)

An offline 3D physics, anatomy and medical sandbox set in **Concrete Works**, a large brutalist concrete complex. Spawn NPCs, test dummies, weapons, medical items, physics props and building blocks, then experiment with ragdolls, gravity, slow motion and injuries.

- Version **0.12.3**, engine Godot 4.7.2, Mobile renderer (Vulkan), Jolt physics. **Windows 10/11 64-bit is the main target** (installer or portable zip). The project still contains the Quest 3 VR layer (now with a virtual belt, see below) and a phone preset, but **no new Quest or phone APK was built for 0.6.0**; the Quest APK in `out/quest/` is the 0.5.0 build.
- Build instructions: `docs/BUILD_WINDOWS.md` (PC), `docs/BUILD_QUEST.md`, `docs/BUILD_ANDROID.md`. Change history: `CHANGELOG.md`. What was tested (and what was not): `docs/TEST_RESULTS.md`. Third-party assets: `ASSET_LICENCES.md`.

## Quest 3 (standalone VR) — 0.5.0
> **Never run on a headset.** The Quest APK is built and inspected, and the VR logic is tested with simulated controllers (`tests/vr.gd`), but nobody has launched it on a Quest 3. Frame rate and comfort are unmeasured. Details and risks: `docs/BUILD_QUEST.md`.

`ImpactLab-Quest3.apk` (`com.evan.impactlab.quest`, arm64, OpenXR via the Meta OpenXR Vendors plugin). Sideload it with Meta Quest Developer Hub or `adb install -r`, then start it from *Library → Unknown Sources*. The game is the same sandbox in first person with tracked controllers:

- **Right hand:** trigger = use / fire, grip = grab, A = jump, B = interact, stick = turn (snap or smooth) and item switch, stick click = crouch. **Left hand:** stick = walk (follows your head), trigger = aim, X = reload, Y = spawn menu, menu button = pause, stick click = sprint, **hold the left grip** for the second layer (A reset object, B undo, X cycle tool, Y pause simulation). Left-handed mode swaps hands.
- Your ray (shots, grab, interact, tools, placement) comes from the controller. You can walk around the real room (walls stop you). Menus float on a panel in front of you, operated with a laser; the HUD is a small panel above the left controller and pops out for medical readings.
- Comfort options (Settings → VR): snap / smooth turn, vignette, walk direction, foveation, refresh rate. First start applies the **Quest** graphics preset (no real-time shadows, 2 lights, MSAA 2×, reduced character / ragdoll / debris limits). These values are estimates, not measurements.

> **Latest:** a **Meta Quest 3 APK of 0.12.3** (first-run warning dismissed with A/X, opaque menu panel, an in-headset status line; the white-view and "cannot grab" reports are still unconfirmed), which contains 0.12.2, which removes the body model in VR (only the hands remain) and hardens the headset rendering against a white view (cause not confirmed, never run on a headset), adds 53 recorded CC0 voice clips (cries for help, "Medic!", screams, pain grunts; see `ASSET_LICENCES.md`) and gives people a shaped head, face, torso, fingers and shoes. It contains 0.12.1, which fixes a black picture with sound only (XR shaders were off; not yet confirmed on a headset) and contains 0.12.0 (foot placement on stairs and paramedics that get round obstacles, NPCs dragging casualties out of the line of fire, a tourniquet you wrap by hand, a needle at the right rib gap, and an in-view performance readout and log for the headset; on top of 0.11.0: a second map, bag-valve mask and defibrillator pads, radio and paramedics, a scored CPR run, touch exams, NPC cover and a lever rifle; on top of 0.10.0: hands-on CPR by pumping with your hands, epinephrine, tourniquet, needle decompression, blood transfusion, seven body types, bystanders who give CPR; on top of 0.9.0's throw by hand motion, hold-to-hold grip, see-through hands and view height) is in `out/quest/` (join the two parts, see `out/quest/README.txt` and `docs/BUILD_QUEST.md`). It has never been run on a headset.

## New in 0.12.2: no body in VR, recorded voices, more human-looking people
- **White view on Quest:** the player body model is deleted in VR (hands only), glow/fog/colour-adjustment and occlusion culling are off in VR, and the menu panel waits for its first frames. I could not reproduce the white view here, so the cause is **not confirmed**; please report what you see (see `CHANGELOG.md`).
- **Voices:** 53 recorded CC0 clips (help, "No!", "Medic!", warnings, screams, pain and death sounds) are mixed in with the synthesised voices; licences in `ASSET_LICENCES.md`. I have not listened to them.
- **People:** shaped head with nose, ears, lips, eyes with irises, hairline hair; torso with waist and chest shaping, fingers, shoes. Judged from screenshots only.

## New in 0.12.0: the not-done list, plus headset measuring aids
- **NPC feet** plant on stair treads (mean error 5 cm to 2 cm in the stair test; a few centimetres of clipping remain, no ankle roll).
- **NPCs drag** an unconscious casualty who lies in the shooter's view behind cover, then treat them. **Paramedics and other NPCs now sidestep low walls and crates** instead of standing against them.
- **VR hands:** wrap a tourniquet around a limb with the item hand (about one turn); jab the needle into the 2nd or 5th rib gap (a miss hits a rib; the healthy side can nick the lung).
- **For the headset:** the performance overlay now shows two lines in view in VR, and *Write performance log* saves a CSV (`user://perf_log.csv`). Ranked ideas for what to do next: `docs/ROADMAP.md`.
- Not done: any real headset check, a Windows rebuild (still 0.8.0), carrying on stretchers. Details: `CHANGELOG.md`, tests: `docs/TEST_RESULTS.md`.

## New in 0.11.0: Harbour Street, more hands-on medicine, cover, lever rifle
- **Second map:** *Harbour Street* with a two-storey clinic, a warehouse with a mezzanine and an apartment block with outside stairs. Cross with the lit archways (aim, interact) at the plaza and at the street's south end.
- **Medicine:** bag-valve mask, defibrillator pads, pulse checks, a radio that calls two paramedics, a scored 120 s CPR run, and in VR exam tools read the body part you hold them against.
- **NPCs:** fleeing people look for cover out of the shooter's line of sight; paramedics treat anyone hurt.
- **Items:** lever-action rifle.
- Not done: foot placement on stairs, NPCs carrying patients, a real headset check. Nothing here has run on a headset. Details: `CHANGELOG.md`, tests: `docs/TEST_RESULTS.md`.

## 0.10.0: CPR, more treatments, more kinds of people
- **Hands-on CPR:** in VR put your hands over a patient's chest in cardiac arrest and pump (stroke depth = hand travel, controller buzz, 110/min metronome); flat play clicks with the *Chest compressions* item. Rate and depth are scored; quality changes blood pressure, oxygen and how long the brain survives. Rescue breaths (*Pocket mask*), epinephrine (a flat line needs good CPR plus epinephrine), hard compressions can crack ribs.
- **Treatments:** tourniquet, needle decompression, blood bag; three new scenarios (flat-line arrest, tension pneumothorax, arm bleed).
- **People:** seven body types, six hair styles, glasses, beards, hats; broken upper arms and thighs now bend in ragdolls; calm NPCs kneel and give CPR to someone in arrest.
- Tested headless with a simulated headset only (`tests/cpr.gd`, `tests/people.gd`); never felt on real controllers. Details: `CHANGELOG.md`.

## New in 0.8.0: medical depth, hit reactions, attachments, grenades, large props
- **Medical:** spinal-injury presets and ward, a **spine board** (moving a patient with an unprotected broken vertebra can damage the cord), and a timed **triage drill** with scoring.
- **Characters:** the walk/run stride follows speed (foot slide cut to roughly 0.07-0.17 m per step from 0.3-0.8 m), and hits make the body flinch before it ragdolls.
- **Items:** press **T** to cycle gun attachments (suppressor, extended magazine, laser, red dot). **Frag and smoke grenades** (blast and fragments are stopped by cover). Seven big props: car wreck, dumpster, shipping container, vending machine, park bench, generator, shopping cart.
- Details, numbers and what was *not* done: `CHANGELOG.md`. All tests ran headless on Linux; nothing was run on a headset or a Windows PC.

## New in 0.7.0: walking, running, falling, paralysis
- **Gait:** walking and running now use joint curves (hip, knee, pelvis rotation, counter-swinging arms, forward lean when running, hips bobbing); the knee never bends backwards. No foot bones or IK, so feet can slide a little.
- **Falling:** characters throw their arms out in the air and absorb small landings with bent knees; big falls still injure and ragdoll them.
- **Paralysis:** spinal cord injuries now have a level. Neck = tetraplegia (arms and legs), chest = paraplegia (legs, trunk), lower back = legs. A paralysed leg cannot bear weight; the person collapses, then drags themselves along by their arms (or lies still if the arms are paralysed too). The medical chart's overview lists everything disabled and why (cord level, a named nerve, a cut tendon, fracture, dislocation).

## New in 0.6.0: items, sound, blood, bones, ragdolls
Open the spawn menu (**Tab**) → *Weapons*, *Tools* or *Props*, spawn / equip, then number keys or the mouse wheel switch between hotbar slots (up to 8).

| Item | Notes |
|---|---|
| Pistol | 15 rounds, semi-auto, 34 damage |
| Revolver | 6 rounds, 62 damage, slow, heavy kick |
| SMG | 30 rounds, full-auto, 19 damage |
| Pump shotgun | 8 shells, 9 pellets of 13 damage each |
| Assault rifle | 30 rounds, full-auto, 29 damage, long range |
| Bolt-action sniper | 5 rounds, 96 damage, 500 m range, very loud |
| Knife, bat | Existing melee |
| Crowbar, machete, fire axe, sledgehammer, claw hammer, pipe wrench, steel pipe | Melee weapons (blunt or slashing), swing with the attack button |
| Flashlight | Attack button toggles a real spot light |
| 18 props | Traffic cone, fire extinguisher, jerry can, tyre, toolbox, bucket, cardboard box, office chair, stool, monitor, sandbag, road barricade, wheelie bin, anvil, dumbbell, kettlebell, bowling ball, brick. All physics objects with their own mass and surface sound. |

- Every gun keeps **its own magazine**: switching away and back does not refill it. **R** reloads (each gun has its own reload time); auto-reload still works. Right mouse aims down sights (tighter spread); automatic guns fire while the button is held.
- All models are **procedural** (no downloaded assets), the sounds are synthesised, the numbers are game values, not real ballistics. Hotbar icons are simple line drawings.
- **Sound:** per-surface bullet impacts, flesh hits by hit kind, bone cracks and snaps that vary with the fracture type, body thuds when a ragdoll lands.
- **Blood:** heavy bleeders spray in arterial pulses, drops leave satellite splatters, bullet hits throw a mist.
- **Bones and ragdolls:** a broken leg or arm is loose in a ragdoll (the knee or elbow bends further and the limb flops) until it is splinted; wounds are drawn per kind (bullet hole, stab, slash, open fracture with the bone showing); shattered bones throw bone chips.

### VR belt (Quest / VR build only)
In VR the hotbar hangs on a belt of up to 8 holsters at your waist, H3VR style: reach a hand to a holster and squeeze the grip to draw into that hand, squeeze near a holster to put it back, steady long guns with the other hand's grip, swing melee weapons (damage follows swing speed). It is tested only with simulated controllers and **has never been run on a headset**; the 0.5.0 Quest APK does not contain it (see `docs/BUILD_QUEST.md`).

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
| **Medical Wing** | South of the range, east of Hall B: ambulance bay, emergency department, exam rooms, radiology, theatre, rehab, ward, anatomy lab, observation rooms. |

Also: breakable glass windows and skylights, industrial doors (interact to open), metal railings, ~86 industrial lights with a ceiling-lamp, wall-lamp and floodlight mix, overcast HDRI sky, time of day, and per-zone ambience (outdoor wind, indoor hum with reverb).

## Update 03: Advanced physics & PC (0.4.0)
> **Fictional game simulation.** Not medical advice or training.

**Windows install (easiest).** Run `ImpactLab-0.6.0-Setup.exe`: it installs for the current user (no administrator prompt) to `%LOCALAPPDATA%\Programs\Impact Lab`, adds Start menu and desktop shortcuts, and can be removed from Windows Settings → Apps. Saves are kept when you uninstall. **Portable alternative:** unzip `ImpactLab-0.6.0-windows-x64.zip` anywhere and run `ImpactLab.exe` (single file, the game data is embedded; no installer, no emulator). `ImpactLab.console.exe` is the same game with a console window that prints the log, useful if something does not start. Saves and settings live in `%APPDATA%\Godot\app_userdata\Impact Lab\`. Needs a Vulkan-capable GPU driver. On its first start the game reads the GPU name, CPU threads and RAM and applies a matching graphics preset once (Settings → Graphics shows what was detected; *Apply recommended settings* re-applies it, and every value can be changed individually).

**Fractures** (`BoneMech`, `BoneGeo`): every bone has its own strength, toughness, size and healing rate. Five fracture types: **partial** (crack, bone still carries load), **complete** (clean break), **spiral** (twisting break), **compression** (vertebrae and short bones crushing) and **comminuted** (several fragments). Fragments are real pieces that are displaced and angled; the limb shows a visible deformity until the fracture is reduced. A fracture persists, and progresses through inflammation, soft callus, hard callus and remodelling, until it heals or the patient is reset. Settings → Medical: fracture system on/off, fragility, displacement, fragment count, open fractures, visible deformity, X-ray highlight, fragment budget. **X-ray view** highlights fractures with markers and a classification list (bone, type, displacement, location). Tools: **Examine fracture** (Diagnose tab: classification, displacement, visible deformity, crepitus), **Splint**, **Cast** and **Remove cast** (Treat tab; a cast holds a reduced fracture and draws a plaster sleeve), reduction, surgery, healing (time acceleration) and *Heal and reset characters* (Environment panel). Medical scenarios added: *Fracture types* showcase room, plus presets partial forearm, spiral tibia, comminuted femur, compression of the spine, and a multi-fracture set.

**Character physics** (`RagdollGuard`): ragdolls follow anatomical joint limits (soft torques from `AnatomyDB.BONE_LIMITS`: knees and elbows bend one way, the head and spine have cones), part mass follows the patient's weight, arms and legs collide with the body and each other, ragdolls fall asleep when still and wake on a hit or grab, a safety layer clamps runaway speeds and rebuilds or lifts a body that has fallen through the floor, and an oldest-first **ragdoll limit** keeps many bodies cheap. Standing ⇄ ragdoll ⇄ get-up transitions keep momentum. Physics accuracy (Settings → Graphics) selects 30/60/90/120 Hz and continuous collision.

**Sandbox tools:** gravity, slow motion, **pause and frame-by-frame stepping** (`N`, or the *Pause / step one frame* button: one physics tick per press), **R** resets the held / selected / aimed object (a character is healed and stood up at its spawn point), **F** grab and release, **Q** cycles tools, character spawning, object manipulation, six saved sandbox slots (older saves still load).

**Developer overlay (F3):** FPS (current, average, 1 % low), frame time, main-thread script + physics time ("CPU main"), GPU render time *when the driver reports it*, process RAM, active physics bodies and contacts, characters, ragdolls, bone fragments (total / moving), physics step time, draw calls, node count, render scale. A frame-time graph is drawn under the numbers. Note: "CPU main" is the main thread's script+physics time, not an operating-system CPU percentage.

**Performance work:** pooled debris (no allocation when glass or crates break, 40 bodies pre-built at start), idle doors and ~130 idle medical props no longer run per-frame scripts, light culling refreshes only when the player moves, ragdoll sleeping and limit, fragment and character caps, dynamic resolution (now up to 2× supersample and unlimited-FPS aware), fixed a leak that left ~150 orphan nodes after every reset.

### Controls (PC)
Click the window to capture the mouse. Every key below can be changed in **Settings → Controls** (click a binding, press the new key; `Esc` cancels; a key already in use is taken from its old action). *Reset key bindings* restores these.

| Input | Action |
|---|---|
| `W A S D` | Move |
| Mouse | Look (sensitivity and invert in Settings) |
| Left mouse | Primary action (use / fire / place / punch) |
| Right mouse | Secondary action (aim / alternate) |
| `E` | Interact (open the medical chart, doors, devices) |
| `F` | Grab / release (physics tool) |
| `Q` | Select tool (cycles the tools) |
| `R` | Reset the held, selected or aimed object |
| `Space` / `Shift` / `C` or `Ctrl` | Jump / sprint / crouch |
| `Tab` | Spawn / sandbox menu |
| `Esc` | Pause menu |
| `B` | Reload |
| `P` | Freeze / unfreeze the simulation |
| `N` | Step one physics frame (pauses first) |
| `U` | Undo spawn / removal |
| `Z` / `X`, `1`–`9`, wheel | Previous / next item, hotbar, item or push-pull |
| `,` / `.` | Rotate the placement ghost |
| `V` | First / third person |
| `F3` | Developer overlay |
| `F11` | Fullscreen toggle |

**Xbox / PlayStation controllers** (optional): left stick move, right stick look, RT/R2 primary, LT/L2 secondary, A/Cross jump, B/Circle crouch, X/Square reload, Y/Triangle interact, R3 grab, D-pad right tool, D-pad left reset object, D-pad up freeze, D-pad down undo, LB/RB (L1/R1) previous/next item, L3 sprint, Start pause, Back/Select menu, Share/Misc frame step. Button names in the help text follow the controller style setting (Xbox / PlayStation). Touch controls are drawn only on touch devices (or when forced on in Settings → Controls); the PC build needs none of them.

### Graphics settings
Presets **Low / Medium / High / Ultra** (+ *Custom* once anything is changed) and every value individually: window mode (windowed / fullscreen / borderless), resolution, VSync, FPS limit (30 / 60 / 120 / 144 / unlimited), render resolution (0.4–1.5×), dynamic resolution, shadow quality, anti-aliasing (off / FXAA / MSAA 2× / MSAA 4×), texture quality, particle density, physics accuracy, visual injury effects, and limits for characters, ragdolls, bone fragments, lights, decals and debris. First start detects the GPU, core count and RAM and applies a recommended preset once (a rough guess from the adapter name, not a benchmark: an unrecognised or software GPU gets *Low*).

### Estimated PC requirements
> **These are estimates, not measured results.** The game could only be run in this project's build container (4 shared Xeon cores at 2.1 GHz, software Vulkan, no GPU). It has not been run on a physical Windows PC, so no frame rate on real hardware is claimed. The numbers below come from how much work the game does per frame in that container (see `docs/TEST_RESULTS.md`) and from typical Godot Vulkan requirements.

| | Minimum (aim: Low preset, 30 FPS) | Recommended (aim: High preset, 60 FPS) |
|---|---|---|
| OS | Windows 10 64-bit | Windows 10 / 11 64-bit |
| CPU | 4 cores, about 2.5 GHz | 6 cores, about 3.5 GHz or faster |
| RAM | 4 GB | 8 GB |
| GPU | Vulkan 1.0 capable (for example an Intel UHD 620 class integrated GPU) | Dedicated GPU of the GTX 1650 / RX 580 class or better |
| Disk | 500 MB | 500 MB |
Process memory measured headless in the container: about 226 MB of script/engine memory after loading the map and repeated spawn/reset cycles; GPU memory use was not measurable there.

## Update 02: Anatomy & medical simulation (0.3.0)
> **Fictional game simulation.** Vitals, injuries, diagnoses and treatments are simplified for play. It is not medical advice and not medical training.

**What it is.** Every NPC (and the training mannequins) now carries a `Patient` (`scripts/medical/patient.gd`) that replaces the old single health number. `AnatomyDB` lists 153 structures (bones, muscles, tendons, ligaments, joints, nerves, vessels, organs) in 13 body regions with 14 joints. Hits, falls and weapons damage specific structures; the patient's heart rate, blood pressure, respiratory rate, SpO2, temperature, consciousness, mobility, circulation, severity and recovery progress follow from that and develop over simulated time (rate adjustable, can be paused). Treatments change the state: dressings, splints, collars, oxygen, IV, analgesia, reduction, surgery, rehabilitation, CPR, defibrillation.

**Using it.**
- Equip a medical item (menu → *Diagnostic equipment* / *Medical supplies*, or pick from a medical bag), aim at a patient and use it: the stethoscope, BP monitor, pulse oximeter, thermometer, ECG, ultrasound, exam torch, gauze, dressings, splints, collars, oxygen mask and the others play a use animation and sound, then show a reading card.
- Press interact on an injured, resting or posed NPC (or any mannequin) to open the **medical chart**: body diagram (13 clickable regions coloured by condition), vitals, the inspection view, and tabs for *Findings, Diagnose, View, Treat, Monitor, Gear, Log, Setup*.
- **Inspection view:** *External, Skeletal, Muscular, Nervous, Circulatory, Organs, Joints & ligaments, Combined*; **Anatomical** (enhanced visualisation, colour-coded) or **X-ray** (bone density only, with the banner saying which one you are looking at); orbit by dragging, zoom, per-layer checkboxes, opacity, tap a bone/muscle/organ for its name and condition. Internal anatomy is built only while the chart is open.
- Injuries are visible on the NPC: bruising and swelling, wounds (pink instead of red when blood is off), gauze, dressings, bandages, splints, collars, oxygen masks, IV tape. *Settings → Medical* has simulation complexity, full-detail distance, recovery speed, pause progression, anatomy render quality, injury visual intensity, wound visibility and the simulation notice; blood amount is under Accessibility, and *Audio* has separate **NPC voice** and **medical sounds** volumes.
- NPCs have an emotional state (calm, awareness, fear, panic, distress, confusion, fatigue, recovery): hurt NPCs limp, crawl, sit, lie, rest, ask for help, can be reassured, helped up, or walked (*Assist walking*).
- The **Medical Wing** is south of the range and east of Hall B (door in the range's south wall, or through Hall B's east wall): ambulance bay, emergency department, two exam rooms, radiology, operating theatre, storage, rehab room, recovery ward, anatomy lab and two observation rooms, with sliding doors, furniture, devices and up to four seated/lying patients.
- Sandbox categories added: *Diagnostic equipment, Medical supplies, Anatomical models, Training mannequins, Hospital furniture, Patient transport, Rehabilitation, Medical scenarios*. Scenarios (Uninjured, Chest pain, Displaced forearm fracture, Dislocated shoulder, Heavy thigh bleeding, Rib fractures and collapsed lung, Head injury, Healed leg fracture for rehab, Cardiac arrest, Multiple trauma) spawn a configured patient; the chart's *Setup* tab applies one to the current patient, resets a patient, pauses progression and changes recovery speed.

**What is not there / limits** (details in `docs/TEST_RESULTS.md`):
- All anatomy, equipment and furniture are **procedural low-poly shapes**, not premade anatomical meshes. No premade character rig or animation library is used; poses are procedural offsets on the 11-bone NPC rig.
- No IK for hands or feet. Ragdoll is the existing whole-body ragdoll; there is no true partial-ragdoll limb physics: injured limbs are posed/limped procedurally.
- Fractures and dislocations are visible in the anatomy/X-ray views, not as external limb deformity.
- Crutches and walkers exist as catalogue items without a held-by-NPC visual.
- Not run on a phone; the 60/30 FPS targets are unmeasured.

## Controls

### Touch (Android)
Multi-touch with a separate record per finger.
- **Left:** floating (or fixed) joystick. Push the stick to its edge to auto-sprint (can be turned off); a sprint button is also provided.
- **Right:** drag anywhere on the free area to look. Buttons: **fire**, **aim**, **reload**, **jump**, **crouch**, and a context **interact** button that appears only when there is something to interact with. Reload only appears with a weapon that can reload.
- **Bottom centre:** compact hotbar.
- **Top:** menu, pause, camera (first/third person), freeze, slow-motion.
- While holding something with the physics tool: push/pull, rotate, freeze and throw buttons appear.
- While placing an item: confirm, cancel and rotate-left/right buttons replace the combat buttons.
- **Layout editor** (Settings → Controls → *Edit button layout*; *Reset layout* restores defaults): drag any button, change its size, reset to default. Opacity, joystick size, button scale and the sensitivity sliders are in Settings → Controls.

### Keyboard and mouse
See the PC controls table above (every key is rebindable in Settings → Controls).

### Controller (Bluetooth on Android, USB / Bluetooth on PC)
Left stick move, right stick look, RT primary, LT secondary, A jump, B crouch, X reload, Y interact, R3 grab, D-pad right tool, D-pad left reset object, D-pad up freeze, D-pad down undo, LB/RB previous/next item, L3 sprint, Start pause, Back menu, Guide camera. Dead zone and vibration are in Settings → Controls.

## Gameplay systems
- **Player:** acceleration and momentum, camera-relative movement, sprint, smooth crouch, jump with coyote time and jump buffering, real step-up on stairs, slope handling, head bob (adjustable), footsteps that depend on the surface, real-time speed even during slow motion.
- **First-person arms:** procedural two-bone arms with layered animation: idle breathing, walk/sprint sway, crouch, draw/holster, recoil, reload, melee swing, interact and tool poses. Weapon aligns to the camera when aiming.
- **Aiming and shooting:** smooth ADS with FOV zoom and sway reduction, moving and looking stay free while aiming; recoil with recovery; muzzle flash and smoke; surface-dependent impacts (concrete, metal, wood, glass, flesh); exact ammo display (15-round pistol magazine); no firing while reloading, switching or a menu is open; controller vibration optional.
- **Third person:** works with camera collision.
- **Weapons:** pistol, revolver, SMG, pump shotgun, assault rifle, bolt-action sniper; knife (bleeding), baseball bat, crowbar, machete, fire axe, sledgehammer; flashlight.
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
Graphics (preset Low / Medium / High / Ultra / Custom, display mode, resolution, VSync, FPS limit, render resolution, dynamic resolution, shadows, anti-aliasing, level of detail, textures, particles, physics accuracy, visual injuries, limits for characters / ragdolls / fragments / lights / decals / debris, battery saver, FPS counter and the F3 overlay), Controls (key rebinding, controller style, touch layout), Controls, Gameplay (FOV, ADS zoom, head bob, camera shake, weapon sway, auto-reload, crosshair), Audio (master, effects, weapons, voices, ambient, UI, indoor reverb), Accessibility (blood amount, reduce flashes, screen shake, subtitles, UI scale, high contrast), Sandbox (limits, defaults) and Save management. Everything persists.

## Performance
Presets set render scale, shadows, AA, LOD bias, particle and debris caps, light budget, physics quality, fragment and ragdoll caps and the NPC limit. Further measures: batched map meshes with occluders, frustum and occlusion culling, textures compressed for the GPU (ETC2 in the APK, S3TC/BC in the Windows build), physics sleeping, pooled decals and debris, tiered NPC animation LOD (distant or off-screen NPCs animate every 2nd/4th frame), dynamic resolution to hold the FPS target, battery saver (30 FPS, reduced resolution, no ambient particles).

> Frame rates on real phones have **not** been measured. See `docs/TEST_RESULTS.md`.

## Project layout
```
project.godot            engine settings (Jolt, Mobile renderer, autoloads, input)
export_presets.cfg       Android preset (arm64, debug-signed) and Windows Desktop preset (x86_64, embedded pck)
scenes/main.tscn         single scene; the rest is built from code
scripts/main.gd          builds the world, player, UI and ambience; back/pause handling
scripts/autoload/        Settings, Game (sandbox state, undo, UI-block stack), Sfx, SaveSystem
scripts/core/            MeshKit, Mats, Layers, Perf, ModelLib
scripts/world/           Facility, MapBuilder + map_*.gd, glass, industrial doors, range targets
scripts/items/           ItemDB, Prop, Placement, Rope, Models, ArmsModels (new guns / melee / flashlight)
scripts/vr/              Vr, VrRig, VrBelt, VrUi (Quest layer)
scripts/npc/             Npc, NpcRig, NpcHealth, NpcMind, NpcVoice, InjuryVisuals, RagdollPart, RagdollGuard, Hitbox
scripts/medical/         AnatomyDB, Patient, BoneMech, BoneGeo, AnatomyView, MedActions, MedItems, MedModels, MedProp, MedScenario, VitalsTrace
scripts/player/          PlayerController, Viewmodel, PlayerCombat, PlayerTools
scripts/fx/              BloodSystem, Fx, Debris, AmbientDust
scripts/ui/              UIKit, Hud, PerfOverlay, MedPanel, SandboxMenu, EnvPanel, SavesPanel, SettingsPanel, PauseMenu, Thumbs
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
godot --headless --path . -- --test=guns       # new guns, melee weapons, flashlight, per-gun ammo (flat play)
godot --headless --path . -- --test=arms --vrsim   # VR belt, hand swapping, two-handed aim, swing melee
godot --headless --path . -- --test=vr --vrsim     # VR controller mapping, locomotion, comfort, menus
godot --headless --path . -- --test=settings   # persistence, presets, input bindings
godot --headless --path . -- --test=perf       # 150 props + 12 NPCs
godot --headless --path . -- --test=medical    # patient simulation, treatments, NPC integration
godot --headless --path . -- --test=anatomy    # inspection views, chart, equipment, scenarios
godot --headless --path . -- --test=fracture   # bone mechanics, fracture types, casts, X-ray, saves
godot --headless --path . -- --test=ragdoll    # joint limits, mass, sleeping, safety layer, piles
godot --headless --path . -- --test=pc         # input actions, frame step, reset, grab, overlay, pooling
godot --headless --path . -- --test=soak --cycles=10   # repeated spawn / break / reset: leaks and spawn times
godot --headless --path . -- --test=loadall    # compile every script
```
Screenshots: `godot --path . -- --shot=out.png --pos=0,1.7,20 --yaw=0 --pitch=0 --open=menu` (needs a display or xvfb).

## Adding content
- **New prop / construction piece:** add an entry to `ITEMS` in `scripts/items/item_db.gd`. Give it `box` (size) or `cyl` (`[radius, height]`), `pbr` (a texture set from `assets/textures`) or `visual` (a model from `assets/models`). Categories are listed in `CATEGORY_NAMES`.
- **New texture set / model:** drop `albedo/normal/orm.jpg` or a `.gltf` into `assets/`, then run `python3 -I tools/patch_imports.py` so textures are VRAM-compressed for Android.
- **Map changes:** edit `scripts/world/map_*.gd`; run `--test=walk` and `--test=fuzz` afterwards.

## Known limits
See `docs/TEST_RESULTS.md` → *Known issues*. In short: neither the Windows build nor the APK has been run on real hardware, the first-person arms and weapons are blocky procedural models, the anatomy is procedural low-poly, and the APK is signed with the Android debug key. The Windows exe is not code-signed, so Windows SmartScreen may warn on first start (*More info → Run anyway*).
