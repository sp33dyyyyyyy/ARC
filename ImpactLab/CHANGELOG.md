# Changelog

## 0.12.3 — Headset: first-run warning can be dismissed with a button, opaque menu panel, status line

Reported on a Quest 3 with 0.12.2: **"I can't grab anything and after 2 minutes the white/black blur knocks out my vision."**

- **I could not reproduce either problem and the cause is not confirmed.** The best explanation from reading the code: on a first run the game opens a **content-warning panel** and blocks everything (grabbing included) until its "continue" button is clicked with the laser. If that panel is not drawn properly on the headset (a blurry white/black sheet) you cannot see the button, cannot grab, and see only the sheet. The "after 2 minutes" part is not explained by anything in the code; it may be something else (a stall in the app, for example).
- **Dismiss with a button:** while the warning is up, pressing **A or X (or any trigger or grip)** continues, after 1.5 s so a press while putting the headset on does not skip it. The warning says so. (`tests/vrwarn.gd`, 10 checks.)
- **Opaque menu panel:** the floating menu / warning panel is now drawn as an opaque sheet (no alpha blending of the render target), which removes one thing that could go wrong on a mobile GPU.
- **Status line in the headset:** for the first 2 minutes a small text line (low in the view, above the panel when a menu is open) shows the version, frame rate, whether a menu is blocking the game, whether each controller is tracked, and the live trigger and grip values. If it freezes, the number stops changing; if grip and trigger stay 0.0 while you squeeze, the controller input is not reaching the game. Please read it out when you report back.
- Quest APK versionCode 16 / 0.12.3.

## 0.12.2 — Still white on a Quest: body removed in VR, recorded voices, more human-looking people

Reported on a Quest 3 with the 0.12.1 APK: a picture now appears but it is **"just white"**, with the suspicion that the body is in the way, plus requests for more realistic people and real voice recordings.

### White view (not confirmed fixed)
- **I could not reproduce it.** On the desktop software renderer with the simulated headset the scene draws normally, and the player's own body model was already hidden in VR. So the cause is **not found**; the changes below remove the plausible suspects. Treat this as unverified until it has been tried on a headset.
- The body model is now **deleted** in VR (not just hidden): only the hands/controllers remain. `tests/vrbody.gd` (6 checks) confirms there is no body node, no small mesh within 40 cm of the head, and that holding a pistol still works.
- In VR the environment no longer uses glow, fog or the colour-adjustment pass, and occlusion culling is off (all three are post effects or culling paths that are cheap to drop and have been trouble spots on mobile XR).
- The menu / content-warning panel is shown only after its viewport has drawn three frames, so an undrawn texture can never appear as a white sheet in front of the eyes.
- If it is still white, please send what the first seconds look like (white from the very start, or only after the content warning? do the hands show? does it change when you look around?) and the log (`docs/BUILD_QUEST.md`, "If it does not start").

### Recorded voices
- 53 new NPC voice clips from **CC0 (public domain) packs on OpenGameArt**, listed with author and source in `ASSET_LICENCES.md` (74 voice clips in total). They add: women calling "Please help somebody!" and "No!", men and women shouting "Medic!", "Get down!", "Look out!", "Cover me!", "Watch your back!", "Backup!", screams, and ten extra male pain grunts / death cries and nine extra female pain clips.
- Spoken lines (help, plea, scream, warnings, calls for a medic, witness and dodge lines) use a recording about 85% of the time when one fits that line and that voice; the rest of the time, and for every other line, the existing synthesised voice is used. Subtitles and mouth movement follow the recording (a 30 Hz volume envelope saved per clip).
- `tools/voice_import.py` turns a folder of downloaded files into the project clips (mono, 22.05 kHz, loudness-matched) and writes `assets/audio/voice/envelopes.json`. Tested in `tests/voice.gd` (12 checks).
- **I have not listened to the clips.** The words come from the file and page names; some may sound different from their description. Men saying "help" is still the synthesised voice (no matching recording was found).

### More realistic people
- New `scripts/npc/npc_detail.gd`. **Head**: a shaped skull and jaw about 15 cm wide (it was a wide sphere), chin, nose with bridge, tip and wings, shaped ears, brow ridge (men), lips (two pads that open with speech), eyes with a coloured iris, pupil and a highlight, lashes (women). Hair and hats are caps that follow the skull with a hairline, instead of a sphere that covered the eyes.
- **Body**: torso is a lathe with a waist, chest and hip curve (different for men and women), a collar and sloping shoulder muscle, chest shaping, rounded deltoids, rear, calf bulges; **hands** have four fingers and a two-segment thumb; **shoes** have a rounded toe cap, heel and collar.
- Cost control for the headset: fine detail has a distance cut-off (face 14 m, hands 9 m, shoes 16 m, body shaping 20 m, all scaled by the level-of-detail setting). Hit boxes, bones, fracture deformation and the mannequin/dummy models are unchanged.
- Judged only from screenshots on the desktop renderer; they are better than before but are still stylised low-poly people, not scans.

### Other
- Dev tool: `--open=npc:<dist>:<female 0/1>` (one frozen NPC facing the camera) and `--open=warning`.
- Quest APK versionCode 15 / 0.12.2.

## 0.12.1 — Fix: nothing visible in the headset (only sound)

Reported on a Quest 3 with the 0.12.0 APK: **only audio, no picture.** This is the first report from a real headset; every earlier Quest APK (0.5.0 to 0.12.0) has the same problem.

- **Cause (found by reading the engine, not by seeing it on a headset):** the project never set `xr/shaders/enabled`. The Godot binary contains the message *"XR shaders are not enabled in project settings. Stereoscopic output is not supported unless they are enabled."* The OpenXR session still starts (so tracking and sound work) but no stereo image is drawn. The export also launches with `--xr_mode_openxr`, which is why the session began without `xr/openxr/enabled`.
- **Fix:** `xr/shaders/enabled=true`, and `xr/openxr/enabled=true` for Android builds only (a feature override, so desktop tests and the editor do not look for a headset). The new suite `xrconfig` checks these settings and the Quest export preset.
- **Not verified:** that this is the only cause. I cannot see the headset, so the fix is untested on one. If the picture is still black, the log is needed (see `docs/BUILD_QUEST.md`, "If it does not start").
- Quest APK versionCode 14 / 0.12.1.

## 0.12.0 — The not-done list: foot placement, dragging casualties, hand-motion tourniquet, rib-gap needle, headset measuring aids

Saves still load. Tested with the headless suites and a simulated headset (hands moved by script). **None of it has been felt with real controllers or run on a headset, a Windows PC or Wine.** Windows is not rebuilt (still 0.8.0); only the Quest APK is.

### Foot placement on stairs (NPCs)
- Walking NPCs now plant their feet on the real stair treads. Two short rays per walking NPC per frame (only for NPCs within 30 m of the player) measure the floor height under each foot; a two-bone leg solve in the walking plane bends the hip and knee to reach it, and the pelvis drops to the lower foot (at most a quarter of the body height). Idle, walk, run and limp only; mannequins, posed patients and anything lying, kneeling or ragdolled are untouched.
- Measured on the Harbour Street apartment stairs (`tests/feet.gd`): mean foot-to-tread error going up 5.1 cm with the solver off, 2.2 cm on; going down 5.0 cm off, 2.4 cm on. Frames with a foot more than 5 cm inside a tread: up 9% to 5%, down 40% to 9%. **It is not perfect:** the worst single-frame clip is still about 19 cm (a foot can pass a tread edge for a moment), and the rig has no foot bones, so there is no ankle or toe roll.
- An NPC walking those stairs stops about 0.4 m short of the top landing. The same happens with the solver off; the cause was not found.

### NPCs drag casualties to cover
- A conscious, non-hostile NPC who has a threat on its mind (a medic, or a bystander who is not too frightened) now notices an unconscious or non-walking casualty lying where the shooter can see them, runs to them, lays them down, and **drags them backwards at 1.1 m/s** to the nearest hiding place found by the cover search (3 to 12 m), then treats them (a medic) or stays with them. It gives up when the casualty is not reachable in 20 s, it is blocked for a second, or (non-medics) its fear passes 60.
- Not dragged: people who can still walk, patients in cardiac arrest, mannequins, the dead, anyone already being dragged, and anyone when no cover spot is found. A medic already treating a safe patient switches to an exposed one.
- Ragdolled casualties are settled and laid on the floor first. This also fixes an old bug where a body that settled on the ground was placed 0.9 m too low and could be sent back to its spawn point by the fall check.
- Tested in `tests/drag.gd` (14 checks).

### VR: tourniquet wrapped by hand motion
- Hold a tourniquet in the item hand, bring that hand within 13 cm of a limb and **sweep it around the limb**. Turn accumulates around the limb axis; at 85% of a full turn the tourniquet goes on that limb (it never removes an existing one). It resets if you slide more than 45 cm along the limb or take the hand away for more than 1.2 s. A short haptic pulse marks each quarter turn. The aim-and-click route in the menu still works.

### Needle decompression at a chosen rib gap
- New `ChestSite` builds a chest frame from the rig bones (shoulder line, head, pelvis) and defines two sites: the **2nd intercostal space, mid-clavicular line** and the **5th intercostal space, anterior axillary line**, each on both sides. A needle within 4.5 cm of a site works; anywhere else on the chest hits a rib (pain, no effect); the healthy side has a 35% chance to nick the lung (a pneumothorax appears). Thin air does nothing.
- VR: a **jab** (hand moving at 0.9 m/s or more along the needle, tip within 10.5 cm of the chest surface, 2.5 s between jabs) does it by hand. Slow pushes do nothing. The aim-and-trigger route (flat and VR) uses the same rib-gap rule. The old region-only call (no site) behaves as before.
- Tested in `tests/handtreat.gd` with scripted hands (25 checks).

### Characters: getting round obstacles
- **Found by the hands suite flaking** about half the time: paramedics come in from a random side, and from the south they walked straight into a 0.9 m concrete block and stood there for the rest of the run (they only ever slid along walls). NPCs that are walking to a place (helping, seeking, attacking, fleeing, crawling) now notice being blocked for half a second and sidestep around the obstacle for about a second, picking the side with more room. `tests/detour.gd` reproduces it deterministically (3 starts south of the block; with the fix off all three stall at z 11.4). The hands suite passed 8 of 8 repeated runs afterwards.

### Measuring on a headset (tools only: nothing was measured on one)
- **In-view readout:** with *Developer performance overlay* on (Settings, or F3 on a PC), VR shows two lines at the top left of the view: fps (and average), frame time (average, worst), CPU main-thread ms, GPU ms when the driver reports it, draw calls and active physics bodies. Hidden while a menu is open.
- **CSV log:** *Write performance log* writes `user://perf_log.csv` (a row every 2 s: time, fps, frame ms, worst ms, CPU ms, GPU ms, draw calls, nodes, physics bodies, characters, awake ragdolls, RAM, player x and z), capped at 5400 rows (about 3 hours, under 0.6 MB). Whether the file can be pulled with `adb` on a Quest was not verified; see `docs/BUILD_QUEST.md`.
- Startup in this container (4 cores, headless, no GPU): about 1.1 s to the test hook and 1.9 s to the first physics frame, with about 8,000 nodes. A Quest CPU will be slower by an unknown factor.
- Tested in `tests/perflog.gd` (14 checks).

### Not done
- **A real headset check.** There is none here.
- Windows is still 0.8.0.
- Foot placement is NPC-only and has no ankle or toe roll; transient clips remain (above).
- Dragging works for exposed unconscious or non-walking casualties only; one person drags one casualty; no carrying on a stretcher, no two-person lift.
- The tourniquet turn and the needle jab thresholds are guessed from scripted motion; real hands will need tuning.

## 0.11.0 — Second map, hands-on medical round two, NPC cover, lever rifle

Saves still load. Tested with the headless suites and a simulated headset (hands moved by script). **None of it has been felt with real controllers or run on a headset, a Windows PC or Wine.** Windows is not rebuilt (still 0.8.0); only the Quest APK is.

### World: Harbour Street (second area)
- A new area north of the plaza (x -45..45, z -215..-125): a street with an **apartment block** (outside stairs to a landing), a **two-storey clinic** (interior stairs, beds, monitor, defibrillator cart, medical bags), a **warehouse with a mezzanine** (stairs up), jersey barriers, low walls, car wrecks, dumpsters, a shipping container, a vending machine, benches and street lights. About 34 default props and 540 mesh instances (an estimate of cost, not a frame-time measurement).
- Two **travel gates** (lit archways): aim at one and press interact to cross between Concrete Works and Harbour Street. They teleport the player; nothing streams or loads.
- All three staircases were walked with the real player controller in the `walk` suite (44 legs now).

### Hands-on medical, round two
- **Bag-valve mask** (`bvm`): rescue breaths with a stronger oxygen effect than the pocket mask; in the world it has to be held at the head or neck, and it will not squeeze a patient who breathes well.
- **Defibrillator pads** (`defib_pads`): stick on thorax/abdomen; with pads on, the automatic defibrillator works and its shock odds are a little better. The handheld AED refuses until pads are on.
- **Pulse checks**: neck (needs systolic about 50 or more) and wrist (about 80 or more); an arrested patient has none. In VR an empty hand held on the neck or wrist for 1.2 s takes a pulse.
- **Touch exams (VR only)**: hold a stethoscope, oximeter, thermometer, torch, ECG, neuro kit or BP cuff against a body part for about a second and it reads that part. Hands pumping on the chest do not trigger it.
- **Needle decompression** now only works on the chest (thorax), not any region.
- **Radio** (`radio`): call an ambulance. Two paramedics (green shirt, cap) walk in after about 60 s (setting `ambulance_eta`), look for anyone hurt, put on pads, shock a shockable rhythm, give epinephrine in asystole, do compressions (only one at a time), start IVs and oxygen and dress bleeding. They are not scared by gunfire past a cap.
- **Scored CPR run** (scenario *CPR run*): a mannequin in arrest and a medical bag; the 120 s clock (setting `cpr_run_seconds`) starts at the first compression and the result is scored out of 100: rate (95 to 125 per minute) 35, depth (4.8 to 6.3 cm) 30, hands-on time 20, breaths (2 per 30) 15. Under five compressions scores 0.

### Characters
- **Cover:** a fleeing NPC that has a threat now looks 2.5, 5 and 8 m around for a spot that no ray from the threat reaches (walls, barriers, cars, crates) and runs to it, then crouches. It does not look at all if nothing is in range. This is a simple line-of-sight rule, not tactics: no peeking, no flanking, no leaving cover when the shooter moves.
- NPC medics (above) are new NPC behaviour.

### Items
- **Lever-action rifle** (`lever_rifle`): 9 rounds, 58 damage, 0.55 s between shots, laser and red dot only; model, ADS pose and a lever animation (reuses the slide animation).
- New equipment: `bvm`, `defib_pads`, `radio`, `scn_cpr_run`.

### Fixed
- A default prop (`sofa`) in the new street was not a real item and silently did not spawn, which the soak suite caught (239 of 240 props after a reset); replaced and a test now checks that every default prop id exists.
- Paramedics fell through glass skylights and ragdolled because their spawn probe hit things characters fall through; it now uses the same layers as characters and skips glass.
- A leftover bug in the test for the CPR stroke counter: clearing only half of the patient's rolling window desynced it. The product code was not at fault.

### Not done
- **Foot placement on stairs** (foot IK): not attempted; the rig has no foot bones to solve.
- **NPCs carrying or dragging patients**, and cover tactics beyond a hiding spot.
- **Tourniquet wrap by hand motion** and **needle at a chosen rib gap** in VR: the equipment-click route still works; only the thoracic region is checked.
- **A real headset check.** There is none here. Hand tracking noise of +-3 mm is simulated in the CPR test, nothing more.

## 0.10.0 — Hands-on CPR, more treatments, more kinds of people

Saves still load. Tested with the headless suites and a simulated headset (hands moved by script). **None of it has been felt with real controllers or run on a headset or PC.** Windows is not rebuilt; only the Quest APK is.

### CPR and resuscitation
- **Compressions are a skill now.** `Patient.compress(depth_cm, time)` scores each press: rate (full marks at 100 to 120 a minute, falling to nothing at 60 or about 165) and depth (full marks at 5 to 6 cm, nothing at 1.5 cm or less). Quality is the product of the two over the last eight presses. Good CPR keeps some blood pressure going (about 50 to 70 systolic at full quality in the sim), slows the oxygen fall and slows the clock on brain damage; poor CPR does little. The numbers are game values, not clinical figures.
- **VR: pump with your hands.** Put one or both hands above a patient's chest in cardiac arrest and push down and up. A stroke of 2 to 14 cm counts, its depth is how far your hand travelled, the controller buzzes on each, and a metronome ticks at 110 a minute (Settings -> VR -> *CPR metronome*). Two hands on one chest count once per stroke; waving a hand or a 1 cm wiggle does not count. No item is needed.
- **Flat play:** hold the new *Chest compressions* item and click once per compression. Button mashing faster than about 140 a minute gives shallower presses.
- **Feedback:** every five compressions a toast shows rate, depth and quality, with "faster / slower / push harder / less force" hints, and a prompt for rescue breaths after 30.
- **Rescue breaths** (*Pocket mask*): raise oxygen, blocked by a destroyed airway, refused when the patient is breathing.
- **Hard compressions can crack ribs** (more than 6 cm; chance rises with depth).
- **Epinephrine** (fictional adrenaline): lasts about 60 s of real time. A flat line (asystole) cannot be shocked; it needs good CPR *and* epinephrine for about 25 s of real time (roughly 55 compressions in the test) and enough blood (45 % or more) to restart. Defibrillation odds now rise with good CPR and epinephrine and fall with time in arrest.
- **Unchanged:** the chart's old "CPR (2 s)" button still works (it counts as fair-quality CPR).

### More treatments
- **Tourniquet** (arm or leg, toggle): stops that limb's bleeding while on, hurts, the chart shows how long it has been on, and two hours of simulated time damages the muscles and nerves below it once.
- **Needle decompression kit:** relieves a tension pneumothorax; on a healthy chest it hurts and does nothing.
- **Blood bag:** 500 ml of whole blood at 250 ml a minute with full retention (IV fluids are less effective).
- New scenarios: *Flat-line arrest (CPR drill)*, *Tension pneumothorax*, *Arm bleed (tourniquet)*; presets `asystole`, `tension_pneumo`, `arm_bleed`. The medical chart's treatment page and equipment page list all the new items; the chart shows tourniquet time, CPR count and quality, epinephrine and transfusion state. Saves keep all of it.

### Characters
- **Seven body types** (average, slim, stocky, heavy, tall, short, athletic) with their own height, build, torso girth, limb thickness and head size, plus random variation: 200 sampled people span heights 0.83 to 1.11 (relative scale), girth 0.79 to 1.54 and limb thickness 0.79 to 1.40. Girth feeds body weight (124 kg vs 70 kg in the test).
- **Faces and hair:** six hair styles (short, buzz cut, long, bun, bald), older people with grey hair, glasses (about 17 %), beards (about 13 % of everyone), caps and beanies (about 38 %). Saved with the person.
- **Ragdoll deformity:** a broken upper arm or thigh now shows its bend on the shaft in a ragdoll too (before, it showed only when standing); the lower limb is a separate body there, so it is left alone.
- **Bystanders give CPR.** A calm neutral NPC who sees someone in arrest goes to them, kneels and gives compressions at 100 to 125 a minute (4.5 to 6 cm, uneven like a person), two breaths after each 30, for up to two minutes. They stop if the heart restarts or they are frightened. Only one person at a time. Frightened or passive NPCs shout "Somebody call an ambulance!" instead. (There is no ambulance.)
- **Not done:** foot placement on stairs (foot IK), a second map, NPCs hiding behind cover, NPCs using a defibrillator or other treatments. The bystander's kneeling pose is simple (a crouch with arms out and a rocking pump) and was only seen in one low-resolution screenshot.

### Tests
- New `tests/cpr.gd` (64 checks, simulated headset) and `tests/people.gd` (22 checks). Full list in `docs/TEST_RESULTS.md`.
- Bugs found by the new tests and fixed: CPR "effect time" was counted in simulated seconds (10x faster than real time) so it expired between compressions; compressions capped oxygen at 65 %.

## 0.9.0 — VR focus: throwing, holding, seated play

From here the work is VR first (Quest 3). Windows is not rebuilt for this version. All of this is tested only with the simulated headset, where hands are moved by script; **none of it has been felt with real controllers.**

- **Throw with your hand.** The rig tracks each hand's world-space motion over the last ~0.12 s (`VrRig.hand_velocity`, slow motion undone). Letting go of a held object while swinging sends it off at that speed (capped at 16 m/s; heavier objects keep less: a 40 kg barrel kept about 75 % in the test).
- **Hold things in your hand.** The grip is now *hold to hold, release to let go* in VR (before, each squeeze toggled, so you had to squeeze again to drop). Held objects can sit right at the hand (minimum 0.12 m) instead of being pushed out to 1.2 m; the old floating ray grab for far objects still works. A stronger buzz on grab.
- **Grenades in VR:** pull the grenade from the belt, **hold the trigger, let go to throw**. It leaves the hand along the way the hand is moving (up to 22 m/s); a still hand just drops it with a small push. Flat play still throws on click.
- **Seated / height setting:** Settings -> VR -> *View height offset* (-0.5 to +1.0 m; about +0.45 for sitting).
- **Headset trims:** the explosion fireball uses half the particles when a headset is active.
- Controls help updated (hold-grip, grenade, attachment chord).
- New `tests/vrhands.gd` (19 checks, simulated headset): hand velocity (still, sideways, forward, slow motion), grab in the hand, hold distance, throw speed, heavy object, grenade hold and release, still-hand drop, view height.
- Not done: hand tracking (bare hands), real hand models, two-handed object grabbing, holster haptics tuning, measuring frame rate. Nothing was run on a headset.

## 0.8.1 — See-through hands

- New setting **Hand opacity** (Settings, gameplay page; default **0.35**, 1 = solid, 0 = invisible). It makes the first-person arms and gloves transparent and, in VR, the drawn controller models. Both follow the slider live. Tested by property checks (`pc`, `vr`) and one low-resolution screenshot of the flat view; **not seen in a headset**. The VR hands are the simple controller primitives, not modelled hands.
- Only the Quest APK was rebuilt (versionCode 9). The Windows exe, installer and zip are still 0.8.0 and do **not** have this change.

## 0.8.0 — Medical depth, character animation, attachments, grenades and large props

Saves still load. The three areas below were the user's picks (3 medical depth, 4 characters and animation, 5 items and world). A Quest 3 APK and the Windows exe/installer were rebuilt from this source; **neither was ever run on real hardware.**

### Medical and anatomy
- **Spinal presets and scenario:** `paraplegia`, `tetraplegia`, `lumbar_cord` patient presets and a "Spinal injury ward" scenario (bed, patient, bag, monitor, wheelchair).
- **Spine board and secondary injury:** new *Spine board* supply (orange board with two straps, drawn on the patient). An unheld broken vertebra is "unstable": **moving the patient** (carrying, walking, dragging) can damage the cord that is still intact (`Patient.spine_stress`); a board holds every level, a cervical collar holds the neck only. The chance per second is a game value (roughly `speed x dt x 1.2%` per unheld broken vertebra), not a medical statistic. The chart says "Unstable spine: moving the patient may injure the cord" or "On a spine board". Boarded patients cannot stand. Saved and loaded.
- **Triage drill:** a scenario item that lays out four casualties (blood loss, chest trauma, head injury, forearm fracture), a bag and a trolley and starts a timer (`Drill`, default 300 s, `drill_seconds` setting). When time is up, or when you stop it, casualties are scored by triage category (Uninjured 100, Minor 90, Delayed 60, Immediate 25, Expectant/dead 0) and the result is shown. Starting a second drill ends the first.
- **Bug fixed along the way:** scenario patients that had a `start_preset` or `start_pose` but were not "mannequin" kind were **spawned uninjured and standing** (only mannequins applied them). They now get their injuries and pose. This changes how some older scenarios look when spawned.

### Characters and animation
- **Stride-matched gait:** the stride length and leg swing now come from the speed (`NpcRig.amp_for_speed` / `cycle_length`) so a planted foot slides far less. Measured on frozen poses at five speeds (0.8 to 4.3 m/s), the slide per step dropped from 0.27-0.80 m to **0.07-0.17 m**. It is **not zero**: there are still no foot bones or IK, and at about 6 m/s the old and new strides are equally off (amplitude clamp).
- **Hit reactions:** a bullet or blow now moves the body before any ragdoll: the head snaps, an arm is pulled across the chest, a leg lifts and buckles, a trunk hit doubles the person over and throws the arms out. Strength follows the damage; it decays in about half a second.
- Not done: foot bones, IK, stair matching, body-shape or face variety, new NPC behaviours (fleeing smarter, calling for help).

### Items and world
- **Gun attachments**, cycled with **T** (rebindable; in VR: hold the left grip and click the left stick): suppressor, extended magazine, laser sight, red dot. Each gun accepts only some (a revolver takes no suppressor or extended mag; a shotgun no suppressor; the sniper no red dot). The loadout is kept per gun for the session (not saved to disk). Effects are **game values, not ballistics**: suppressor = a separate muffled sound, a small muzzle flash, damage x0.92, and NPCs hear it only at 27 % of the normal range; extended magazine = +50 % rounds (15 -> 23 for the pistol) and a 12 % slower reload; laser = a red dot on what you aim at and 22 % less hip-fire spread; red dot = 30 % less aimed spread. Models are drawn on the gun; the extended-magazine and laser parts are placed by approximation and were only looked at in one low-resolution screenshot.
- **Frag grenade** (3 s fuse) and **smoke grenade** (1.4 s fuse, about 22 s of smoke), thrown with the attack button. The frag blast is a **pressure wave plus 160 fragments** cast from the centre: bodies, props, glass and the player are hurt by line of sight, so a wall really stops it. The wave pushes props (heavy ones barely move) and ragdolls NPCs; fragments cause bullet-type wounds; NPCs within 70 m are frightened. The smoke is cosmetic: it does **not** block NPC sight or aim.
- **Seven large props with procedural models:** car wreck (900 kg), dumpster, shipping container (2.2 t), vending machine, park bench, generator, shopping cart. The car is a prop, **not drivable**.
- New sounds: suppressed shot, explosion, grenade pin, smoke hiss. New hotbar icons and hand poses for both grenades.

### Not done
Drivable vehicles, new maps or areas, level saving, visible limb deformity in ragdolls, foot IK, headset verification, VR hand or physics grabbing work (the user did not select those).

### Tests
New `tests/care.gd` (31 checks) and `tests/gear.gd` (55 checks); `tests/gait.gd` grew to 49. `items` now excludes the large props (they are covered by `gear`). All 21 suites pass; see `docs/TEST_RESULTS.md`.

## 0.7.0 (Quest 3 APK) — back to VR

The PC build could not be got running on the user's side, so the Quest 3 APK is rebuilt from the 0.7.0 source (`out/quest/`, two parts, SHA-256 in `out/quest/README.txt`). Package `com.evan.impactlab.quest`, versionCode 7, arm64-v8a, release export signed with a debug key. It contains the belt, new guns and melee, gait and paralysis work below. **Never run on a headset.** The Windows files from earlier in 0.7.0 are unchanged.

## 0.7.0 — Walking, running, falling and paralysis

Windows PC. Saves still load (old saves with a spinal cord injury are treated as a thoracic-level injury, as before: legs only).

### Gait
- New walk and run animation built from joint curves (`NpcRig.gait_pose`, `leg_cycle`): hip flexed at heel strike and extending through stance, knee bending slightly on loading, straight at mid stance and folding in swing (about 57° walking, 100° running), pelvis turning against the shoulders, arms swinging against the legs with the elbow bending more when running, trunk lean and head counter-pitch, hips bobbing twice per cycle (lowest in double support when walking, highest in flight when running). Stride scales with speed; injured legs take shorter steps.
- All curves stay inside the anatomical ranges in `AnatomyDB.BONE_LIMITS`, and the knee never bends backwards (tested).
- This is procedural animation with no foot or ankle bones and no inverse kinematics: feet can still slide a little on the ground and stairs are not matched by the legs.

### Falling and landing
- Airborne characters throw their arms out and scissor their legs (`fall_pose`); a landing from a small drop plays a knee-and-hip absorbing crouch scaled by the impact speed (`land_pose`) with a footstep sound. Hard falls still injure the legs and ragdoll as before.

### Where people get disabled or paralysed
- **Spinal cord injury has a level** (`Patient.sci_level`): cervical = tetraplegia (both arms, both legs, trunk), thoracic = paraplegia (legs, pelvis, abdomen), lumbar = legs and pelvis. Severity is how much of the cord is left; below 10% nothing gets through. The vertebra at that level fractures. The highest level wins.
- Where it happens: neck (blunt fractures; bullets and deep cuts), chest (bullets, very hard blows or falls), lower back (bullets, very hard blows or falls). Probabilities are game values, not medical statistics.
- Sensation follows the same level. A leg with almost no motor function (cord, nerve, or both) **cannot bear weight at all** (before, it still held 30%).
- New `Patient.disabilities()` list: paralysed / weak arms and legs, legs that cannot bear weight, dislocated joints, with the cause (cord level, the named nerve, a cut tendon, fracture, dislocation). It is shown as "Disabled or paralysed" in the medical chart overview.
- Characters whose legs stop working while standing or walking **collapse** (ragdoll fall in the direction they were moving) and then crawl; paralysed legs are dragged without swinging; **a character with no working arms cannot crawl and lies where they fell.**

### Tests
- `anatomy` flaky test: probable cause (level aim over the head of a short random character) fixed in the test. `fracture` test updated because broken legs now collapse first.
- New `tests/gait.gd` (40 checks): joint ranges, knee never backwards, hip and knee curves, left/right half-cycle symmetry, hip bob, run versus walk, arm and pelvis counter-rotation, fall and landing poses, spinal cord level effects, weight bearing, disability report, nerve and dislocation causes, save and load, collapse, crawling, lying still, and a real landing.

## 0.6.0 — PC: more items, better sound, blood, broken bones and ragdolls

Windows PC (keyboard and mouse) is the target. Everything from 0.5.0 still works; saves still load. No new Quest or phone APK was built (the Quest APK in `out/quest/` is still 0.5.0).

### Items
- Guns are data driven (`gun`, `auto`, `pellets`, `recoil`, `sound`, `two_handed`, `reload_time`) and **every gun keeps its own magazine**.
- New guns: revolver, SMG, pump shotgun, assault rifle, bolt-action sniper. New melee: crowbar, machete, fire axe, sledgehammer, **claw hammer, pipe wrench, steel pipe**. New gear: flashlight (real spot light, the attack button toggles it).
- **18 new physics props with procedural models** (`PropModels`): traffic cone, fire extinguisher, jerry can, tyre, toolbox, bucket, cardboard box, office chair, stool, monitor, sandbag, road barricade, wheelie bin, anvil, dumbbell, kettlebell, bowling ball, brick. Props can now use `sphere` shapes and a `proc` model id in `ItemDB`.
- All models are procedural (no downloaded assets); first-person poses, hotbar line icons and thumbnails for each.

### Sound
- New synthesised sounds: five gunshots (`shot_revolver/smg/shotgun/rifle/sniper`), bone crack and snap, body thud and flop, per-surface bullet impacts (flesh, metal, concrete, wood), wound squelch. Helpers `Sfx.bullet_impact`, `Sfx.bone_break` (varies with the fracture type), `Sfx.body_impact` (loudness follows impact speed).
- Hits on characters now play a flesh sound by hit kind (bullet, stab, blunt); a fracture plays a bone sound; ragdolls make body sounds when they land and break bones on hard impacts.

### Blood
- **Arterial spurts:** a wound that bleeds heavily sprays in pulses for a few seconds, following the body if it moves (up to 6 at once; stops if the body is removed).
- Landing drops leave small **satellite splatters** around the main stain; bullet hits also throw a fine mist backwards. Live-drop cap per quality level raised to 90 / 200 / 320.

### Bones and ragdolls
- **Broken limbs are loose in a ragdoll:** the physical knee/elbow hinge range opens by up to about 20 degrees each side and the soft joint limit is relaxed (`RagdollGuard.softness`, `soften`); a splint or cast holds the limb firm.
- **Wounds look different by kind:** bullet holes (dark hole in a red ring), stab slits, long slash cuts with pale lips, and **open fractures with the bone end showing**; wounds are smaller and sit on the front of the body segment. Dressings hide them.
- Shattered bones (a bullet fracture or a comminuted fracture) throw a few bone chips as pooled debris (setting `fx_bone_chips`).

### VR (source only, no new APK)
- `VrBelt`: H3VR-style holsters for the hotbar around the waist, swing melee, two-handed aiming. Tested only with simulated controllers; **never run on a headset**.
- **Fix:** in VR the aim camera was a child of the third-person `SpringArm3D`, which reset its transform every physics tick. The camera is now reparented when VR starts. (The 0.5.0 Quest APK still has this bug.)

### Tests
- New `guns` (37), `arms` (89, simulated VR), `items` (13), `sfx` (20), `blood` (12), `bones` (16). `vr` updated for the new hand roles.
- Known flaky test: `anatomy` ("equipment aimed at patient" and the three checks that depend on it) failed in about 1 of 3 runs earlier in this work; its cause was not found.

## 0.5.0 — Meta Quest 3 (standalone VR)

Same game, new headset build. Nothing was removed; the PC and phone builds behave as before (the VR code only runs when a headset session starts). Saves still load.

> The Quest APK has **not** been run on a headset. See `docs/BUILD_QUEST.md` for what was and was not verified.

### VR
- New `Vr` / `VrRig` / `VrUi` (`scripts/vr/`): OpenXR session started at run time, XR origin with tracked head and two controllers (grip and aim poses), simple controller models, laser sight and dot.
- Room-scale: the player capsule follows the tracked head, walls stop it, the view is pulled back and a vignette shows when your head is pushed into a wall. Stick locomotion follows your head (or the left hand). Snap turn (default 30°) or smooth turn, comfort vignette while moving or turning, no camera shake or bob, black fade when knocked out.
- The player's aim camera is the dominant controller, so shots, grab, interact, tools and placement all come from your hand. Held items sit in the hand; recoil and use animations still play.
- Full controller mapping (see `docs/BUILD_QUEST.md`): triggers, grips, A/B/X/Y, sticks, left grip as a second layer for reset / undo / tool / pause-sim / step. Left-handed mode.
- 2D interface in VR: menus on a floating panel with a controller laser (hover, click, scroll); HUD panel above the left controller that appears when you look at it, and pops out in front of you for medical readings; toasts and interact prompts are floating text. Pause when the Quest system menu opens.
- Settings: **Quest** preset (shadows off, 2 lights, MSAA 2×, 4 characters, 3 ragdolls, 6 fragments, 20 debris, 72 Hz), a **VR** settings page (turning, snap angle, vignette, walk direction, foveation, refresh rate, handedness, laser, recenter, controller list). Dynamic resolution is off in VR; render size uses the OpenXR render-target multiplier.

### Build
- Android gradle template in `android/build`, Quest export preset (OpenXR mode, `quest`/`vr` feature tags, `com.evan.impactlab.quest`), Meta OpenXR Vendors plugin (`godot-openxr-vendors-meta` 5.2.1 from Maven Central) and the Khronos OpenXR loader as gradle dependencies, a build step that adds the Horizon OS VR launch category to the manifest, `tools/quest_template.sh`.
- `openxr_action_map.tres` (Godot's default action map, includes the Oculus Touch profile) and `[xr]` project settings (local-floor reference space, foveation).

### Tests
- New `tests/vr.gd` (83 checks) driving the game with simulated controllers and head movement.

## 0.4.0 — Medical Sandbox: Advanced Physics & PC Update

Continues 0.3.0: nothing was removed. Saves from 0.2.0 and 0.3.0 still load (fractures migrate to the new per-bone model). The Android build is kept (versionCode 4).

### Fractures
- New `BoneMech`: per-bone properties (strength, toughness, size, healing rate) and five fracture types: partial, complete, spiral, compression, comminuted. Type is chosen from the force, the bone and the bone's condition; it can also be set directly (scenarios, tools).
- New `BoneGeo`: each fracture is built as real fragment geometry (wedges, spiral ends, butterfly pieces, crushed vertebra). Fragments are displaced and angled independently inside anatomical limits, and the limb shows a visible deformity (`NpcRig.set_deform`) until reduced. Fracture progression: inflammatory, soft callus, hard callus, remodelling.
- Persistence: fractures survive until healed or the patient is reset, and are part of the save file (older saves migrate).
- Settings → Medical: fracture system, fragility, displacement, fragment count, open fractures, visible deformity, X-ray highlight, fragment budget.
- X-ray view highlights fractures and lists type, location and displacement; clinical view shows the pieces.
- New tools: *Examine fracture*, *Cast* / *Remove cast* (plaster sleeve on the limb, holds a reduced fracture). New scenarios: fracture showcase room and presets (partial forearm, spiral tibia, comminuted femur, spinal compression, multi-fracture set).

### Character physics
- New `RagdollGuard`: anatomical joint limits on every ragdoll joint (soft torques, knees/elbows one-way, cones for head, spine, shoulder, hip), anti-explosion clamps, floor-escape recovery (rebuilds a broken body from the rig pose), sleeping when still, waking on hit or grab.
- Joints far past their limit get a progressively stronger correction.
- Part mass follows the patient's weight; limbs now collide with the body and each other (excluding joint neighbours and start-pose overlaps); continuous collision on fast parts (all parts at physics accuracy 2+).
- Ragdoll limit (oldest unconscious / dummy ragdolls sleep first). Better standing ⇄ ragdoll ⇄ get-up transitions. Fixed hinge limits (sign and start-pose offset).
- Physics accuracy setting: 30 / 60 / 90 / 120 Hz and collision quality.

### Windows PC build
- `ImpactLab-0.4.0-Setup.exe`: per-user installer (Start menu / desktop shortcuts, uninstaller), built from `tools/installer.nsi`; the portable zip is still provided.
- Windows 10/11 64-bit export preset (`ImpactLab.exe`, embedded data, plus `ImpactLab.console.exe` that shows a log). S3TC/BC textures.
- Controls: WASD, mouse look, LMB primary, RMB secondary, E interact, F grab/release, Q tool select, R reset object, Space jump, Shift sprint, Tab spawn menu, Esc pause, N frame step, F3 overlay, F11 fullscreen. Full key rebinding page, adjustable sensitivity, reset-to-default.
- Window mode (windowed / fullscreen / borderless), resolution, VSync, FPS limit 30/60/120/144/unlimited. MSAA 4×, render scale up to 1.5× (2.0 internal clamp).
- Optional Xbox and PlayStation controller support with matching button labels; touch UI is drawn only on touch devices.
- Graphics presets Low / Medium / High / **Ultra** + individual settings (shadows, AA, textures, particles, physics accuracy, fragment / character / ragdoll limits, visual injuries, dynamic resolution). Hardware detection (GPU name, CPU threads, RAM) picks a preset on first start and offers *Apply recommended settings* afterwards.

### Tools
- Pause and **frame-by-frame stepping** (`N` / button): exactly one physics tick per press. R reset for the held / selected / aimed object (characters are healed and returned to spawn). F grab/release, Q tool cycling. *Heal and reset characters* button; ragdoll and fragment limit sliders in the Environment panel.
- **Developer overlay (F3):** FPS current / average / 1 % low, frame time, main-thread script+physics time, GPU time (when the driver reports it), RAM, physics bodies and contacts, characters, ragdolls, bone fragments, physics step time, draw calls, nodes, orphans, frame graph.

### Performance and stability
- Pooled debris (no allocation when glass or crates break); idle doors sleep; ~130 idle medical props no longer process every frame; light culling refreshes only when needed; dynamic resolution supports unlimited FPS and super-sampling.
- **Fixed a leak:** barrels, chairs and tables built a throw-away procedural model each time and orphaned it (about 150 orphan nodes after each reset, +12 MB per 10 spawn/reset cycles). Now 0 orphans and +0.2 MB per 10 cycles.
- Fixed an error when breaking glass after the debris pool had been trimmed.
- Hall B's south door opened onto empty space and a player could walk out of the world; it now leads to a small walled service yard.
- Visual injury effects setting now switches bruising / swelling / dressings / casts off.

### Tests added
`fracture` (71 checks), `ragdoll` (22), `pc` (50), `soak` (11), plus new checks in `settings`. See `docs/TEST_RESULTS.md`.

## 0.3.0 — Update 02: Anatomy & Medical Simulation

Continues 0.2.0: map, movement, weapons, touch controls, sandbox tools and menus are kept. Saves from 0.2.0 still load (NPC health migrates to the patient model).

### Simulation
- New `AnatomyDB`: 153 structures (skeleton, muscles, tendons, ligaments, joints, nerves, vessels, organs, skin/soft tissue) over 13 regions and 14 joints, with a condition/function value per structure.
- New `Patient`: structure damage, fractures (hairline/displaced/open), dislocations, bleeding, pneumothorax, nerve damage, pain, shock; derived heart rate, blood pressure, respiratory rate, SpO2, temperature, consciousness, mobility, circulation, severity and recovery progress, developing over simulated time. Cross-system effects (a rib fracture can collapse a lung, blood loss lowers pressure and consciousness, leg injuries reduce mobility).
- Treatments: gauze, dressing, bandage, splint, fracture/dislocation reduction, cervical collar, oxygen, IV fluids, analgesia, sedation, defibrillation, CPR, surgery, rehabilitation. Treatment history is logged.
- Simulation time can be paused or sped up (Settings → Medical, chart → Setup). `NpcHealth` is now a facade over `Patient`, so existing weapons, falls and ragdoll damage still work.
- The simulation is labelled as a fictional game simulation (setting can hide the notice).

### Inspection and medical chart
- Medical chart panel: 13-region body diagram coloured by condition, vitals, recovery bar, structure info, and tabs Findings, Diagnose, View, Treat, Monitor, Gear, Log, Setup.
- Inspection views: external, skeletal, muscular, nervous, circulatory, organ, joint & ligament, combined. Anatomical mode (clinical colours) and X-ray mode (bone density, fracture gaps, collapsed-lung outline) with a banner stating which one is shown. Orbit, zoom, per-layer toggles, opacity, tap to pick and name a structure. Internal anatomy meshes are built only while the chart is open and only for the inspected patient.
- Standalone anatomy atlas for the anatomical models in the lab.

### Equipment and scenarios
- 19 hand-held items (stethoscope, BP monitor, pulse oximeter, thermometer, ECG, ultrasound, exam torch, portable X-ray, gauze, dressing, bandage, splint, cervical collar, oxygen mask, reflex hammer and others): aim at a patient, use animation and sound, a reading card from the patient's real state.
- 42 new sandbox entries in eight categories: diagnostic equipment, medical supplies, anatomical models, training mannequins, hospital furniture, patient transport, rehabilitation, medical scenarios. Ten scenario presets. Devices (monitor, ECG, X-ray, ultrasound, defibrillator, IV stand, oxygen) act on the nearest patient.
- All equipment models are procedural.

### NPCs
- `NpcMind`: calmness, awareness, surprise, fear, panic, confusion, fatigue, distress and recovery with smooth transitions; NPCs seek help, move away from danger, sit, rest, can be reassured, helped up or walked (assisted walking).
- New postures: limp, crawl, sit, sit-up, lie; mobility follows the patient's injuries.
- Persistent injury visuals on the NPC: bruising, swelling, wounds (pink with blood off), gauze, dressings, bandages, splints, collar, oxygen mask, IV tape. Intensity adjustable.
- 21 CC0 voice clips (pain, startle, cough, laboured breathing) with spatialisation, volume and pitch variation, cooldowns and no continuous distress loop. New *Medical* audio bus and sliders for NPC voices and medical sounds.

### Map
- **Medical Wing** south of the range and east of Hall B: ambulance bay with ambulance, emergency department, two exam rooms, radiology, operating theatre, equipment storage, rehabilitation room, recovery ward, anatomical research lab, two observation rooms, sliding doors, lighting, signs, wayfinding lines, furniture and devices; up to four patients seated, lying or standing, subject to the NPC limit.
- Range south wall and Hall B east wall gained doorways; a window in Hall B moved to stop it blocking one.

### Settings
- *Medical* page: simulation complexity, full-detail distance, recovery speed, pause progression, anatomy render quality, injury visual intensity, wound visibility, simulation notice. Presets Low/Medium/High set these.

### Tests
- New `medical`, `anatomy` and `loadall` suites; `walk` gained 20 medical-wing legs (41 total). See `docs/TEST_RESULTS.md`.

### Not done / limits
- No premade anatomy, character, rig or animation libraries were bundled (see `ASSET_LICENCES.md`); everything anatomical is procedural and blocky.
- No hand/foot IK, no partial-ragdoll limb physics, no external fracture deformity, no held visual for crutches or walkers.
- Not run on a device; frame rates unmeasured.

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
