# Impact Lab on Meta Quest 3 (standalone VR)

> **0.12.3.** First-run warning can be dismissed with A/X, opaque menu panel, status line for the first 2 minutes. 0.12.2 was: Still-white-view hardening (body removed in VR, glow/fog/adjustment/occlusion off in VR, menu panel waits for its first frames; cause not confirmed), recorded voices, more realistic people. 0.12.1 was: fixes a black picture with sound only (XR shaders were never enabled, see `CHANGELOG.md`); not confirmed on a headset yet. 0.12.0 was: the APK in `out/quest/` is now the **0.12.0** build: 0.11.0 plus NPC foot placement on stairs, NPCs that drag casualties and get round obstacles, a tourniquet wrapped by hand motion, a needle at a chosen rib gap, and an in-view performance readout and CSV log. The 0.11.0 build was 0.10.0 plus a second map (Harbour Street, two travel gates), bag-valve mask, defibrillator pads, pulse checks, a radio that calls paramedics, a scored CPR run, VR touch exams, NPC cover and a lever rifle. The 0.10.0 build was: 0.9.0 plus hands-on CPR (pump with your hands over a patient's chest), epinephrine, tourniquet, needle decompression, blood bags, new body types and bystander CPR. The 0.9.0 build was (0.8.1 plus throwing by hand motion, hold-to-hold grip, hold-and-release grenades and a view height setting) (adds spine board and triage drill, stride-matched gait and hit reactions, gun attachments, grenades and large props; attachments are cycled with grip + left stick click): it includes the hip-holster **belt**, all the new guns and melee weapons, two-handed aiming, swing melee, the aim-camera fix, the new walk/run/fall animation and the paralysis system. Belt and gun handling are tested only with simulated hands (`tests/arms.gd`, `tests/vr.gd`).

> **Status: built, never run on a headset.** The Quest APK was produced and inspected (manifest, native libraries, signature), and the VR logic (controller mapping, locomotion, turning, room-scale walking, menu laser, wrist HUD) is covered by an automated test that drives the game with *simulated* controller input (`tests/vr.gd`). Nobody has put the APK on a Quest 3 yet, so OpenXR start-up, tracking, rendering in the headset, comfort and **frame rate are unverified**. Expect to adjust things on the first real run (see "Known risks").

Impact Lab runs the same sandbox in VR: Concrete Works, the medical wing, ragdolls, fractures, the physics tools, all in first person with tracked hands. It is one Godot project: the same code also builds the Windows and phone versions, which are unchanged.

The repository holds the APK as two parts in `out/quest/` (it is 127.9 MB); join them with `cat ImpactLab-Quest3.apk.part00 ImpactLab-Quest3.apk.part01 > ImpactLab-Quest3.apk` (Windows: `copy /b part00 + part01 ImpactLab-Quest3.apk`) and check the SHA-256 in `out/quest/README.txt`.

## What you need on the Quest
1. A Quest 3 (also declared for Quest 2, Quest Pro and Quest 3S; those are untested too).
2. **Developer mode** on: create a (free) developer organisation at developer.oculus.com, then in the Meta Horizon phone app → Devices → Headset settings → Developer mode → on.
3. A way to install the APK: **Meta Quest Developer Hub** (drag and drop the APK onto the device), or `adb`:
   ```
   adb devices                       # the headset must list as "device"; accept the prompt inside the headset
   adb install -r ImpactLab-Quest3.apk
   ```
4. Start it from **Library → Unknown Sources** in the headset. (The APK is signed with a debug key, which is fine for sideloading; it cannot be published to the Meta store as is.)

The APK is `com.evan.impactlab.quest`, versionCode 16 / 0.12.3, arm64-v8a only. It installs next to the phone and PC versions without touching them.

## If it does not start
Please send the log. With the headset connected by USB and developer mode on:
```
adb logcat -c
(start Impact Lab from Library > Unknown Sources)
adb logcat -d -s godot:V GodotApp:V OpenXR:V openxr:V AndroidRuntime:E DEBUG:V > impactlab_log.txt
```
Lines starting `E`, anything with "XR shaders", "OpenXR", "Vulkan" or "FATAL" show where it stops. Say also what you see: black, a flat window, a frozen frame, or a crash back to Home.

## Measuring on the headset (new in 0.12.0)
Nothing here has been measured on a headset; these are the tools to do it.
1. In the VR menu, Settings: switch on *Developer performance overlay*. Two lines float at the top left of your view: fps (current, average), frame time (average, worst), CPU main-thread ms, GPU ms (only if the driver reports it, else "n/a"), draw calls and active physics bodies. The Quest at 72 Hz has **13.9 ms** per frame; 90 Hz has 11.1 ms. The readout hides while a menu is open.
2. Switch on *Write performance log* to save `user://perf_log.csv`: a row every 2 s (time, average fps, frame ms average and worst, CPU ms, GPU ms, draw calls, nodes, physics bodies, characters, awake ragdolls, RAM MB, player x and z), capped at 5400 rows (under 0.6 MB). On Android `user://` is the app's private data folder; **whether `adb pull` can read it on a retail Quest was not verified** (`adb shell run-as com.evan.impactlab.quest` only works for debuggable builds). If it cannot, use the in-view readout.
3. Walk the same route in each area: Concrete Works plaza, medical wing, Harbour Street (three staircases, the clinic, the warehouse mezzanine), with 4 NPCs (the Quest preset) and again with more, and read the worst-frame column against the budget.
4. Start-up: in the build container the game takes about 1.9 s to the first physics frame (4-core CPU, no GPU, about 8,000 nodes). The Quest will be slower by an unknown factor, so time the black screen at launch.

## Controls
The game starts with every item **holstered**; the belt hangs at your waist (up to 8 holsters, in hotbar order).

| Input | Action |
|---|---|
| Reach a hand to a hip holster + grip | Draw that item into the hand (grip again near a holster puts it back) |
| Trigger (hand holding the item) | Use / fire / click a menu |
| Other hand's grip on a long gun | Steady it: aim along both hands |
| Grip (item hand, away from the belt) | Grab / release an object (physics tool) |
| Left stick | Walk (direction follows your head) |
| Left stick click | Sprint |
| Right stick left / right | Turn (snap by default, or smooth) |
| Right stick up / down | Next / previous holster (while holding an object: push / pull it) |
| Right stick click | Crouch |
| **A** / **B** | Jump / interact (doors, pick up, open the patient chart) |
| **X** / **Y** | Reload / spawn menu |
| Left menu button | Pause |
| Free hand's grip held + A / B / X / Y | Reset object / undo / cycle tool / pause the simulation |
| Swing a melee weapon | Hit strength follows swing speed |

In a menu: point with either controller and pull its trigger; move a stick up/down to scroll; **B** closes the menu; the left grip brings the panel back in front of you. Settings → **VR** lists this table and the comfort options.

Left-handed mode swaps the roles of the two controllers (Settings → VR).

## How it works in VR
- You walk in the real room: the capsule follows your head, and walls stop it (the view is pulled back to the wall and the comfort vignette appears). The stick moves you in addition.
- The aim ray, the physics grab, the interact ray and shots all come out of your **dominant hand** (the aim pose of the controller). The held item sits in that hand; a laser sight and dot show where you point (can be turned off).
- Menus are drawn on a flat panel about 1.35 m in front of you; the laser is the mouse.
- The HUD (health, hotbar, medical readings) is a small panel above your **left controller**; look at it (tilt the controller towards your face) to see it. A medical reading pops it out in front of you while the reading is up. Toasts and the "[B] Open door" prompt are floating text.
- Comfort: snap turn (30°, adjustable) or smooth turn, a vignette while moving or turning, no camera shake or bob, the view fades to black when your character is knocked out, foveated rendering (Settings → VR).
- The game pauses when you open the Quest system menu.

## Quest performance profile (all estimates)
The first start on a headset applies the **Quest** preset: no real-time shadows, 2 lights, MSAA 2×, render target 0.8× of the runtime's recommended size, fog / bloom / ambient dust off, 4 active characters, 3 active ragdolls, 6 bone fragments, 20 debris, 72 Hz target, fixed foveation level Medium. These numbers are educated guesses for a mobile GPU in stereo, not measurements. The scene is heavy for a standalone headset (about 3,400 boxes in ~480 meshes, 100 lights in the facility, ragdolls). If it stutters:
1. Settings → VR → Refresh rate stays at 72 Hz; foveation High.
2. Settings → Graphics → drop *Render resolution*, characters, lights, debris.
3. Stay out of the busiest areas (Hall B with many props) or spawn fewer characters.
Dynamic resolution scaling is disabled in VR (the headset render size is fixed for a session).

## Building the APK yourself (Windows, macOS or Linux)
This is a Godot **gradle build** (needed for the Meta OpenXR plugin).
1. Godot 4.7.2 with its Android export templates, JDK 17+, the Android SDK (platform 36, build-tools 36.1 and NDK 29 are downloaded by gradle on first use), and an internet connection for Maven (`org.godotengine:godot-openxr-vendors-meta:5.2.1-stable` and `org.khronos.openxr:openxr_loader_for_android`).
2. The template is already in the project (`android/build`, installed from Godot's `android_source.zip`; `tools/quest_template.sh` restores the generated parts after a clean checkout).
3. Editor Settings → Export → Android: Java SDK path, Android SDK path, debug keystore.
4. Project → Export → **Quest 3** (the third preset: gradle build, OpenXR mode on, custom features `quest,vr`). Command line:
   ```
   godot --headless --export-release "Quest 3" build/ImpactLab-Quest3.apk
   ```
   (set `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `..._USER`, `..._PASSWORD` for a release build, or use `--export-debug`).
Notes from getting the build to work:
- Meta's own loader AAR conflicts with the vendors plugin's manifest, so the build uses the Khronos loader (`libopenxr_loader.so`) as a normal dependency.
- Horizon OS opens an app as a flat window unless its launcher activity has the `com.oculus.intent.category.VR` category. Godot regenerates its manifest on every export, so `android/build/build.gradle` has a small task that adds the category (and the Khronos immersive category) to the merged manifest.
- OpenXR is started at runtime by `Vr.start()` (not by a project setting) so the PC and phone builds never try it.

## Known risks (things to check first on a real headset)
- OpenXR start-up on this Godot + Meta plugin combination has not been run. If the app opens as a 2D window or crashes at launch, collect `adb logcat -s godot` and check whether `Vr: OpenXR failed to initialise` appears.
- Frame rate. 72 Hz is the target; the scene was not measured on Quest hardware.
- Physics runs at 60 Hz while the display runs at 72 Hz; props may show slight judder.
- Hand-and-arm models are replaced by the controllers and the held item (no hand tracking, no arm IK in VR).
- Melee weapons are swung by hand (the hit is detected along the weapon tip).
- The wrist panel and menu placement are designed from the OpenXR controller pose conventions; their comfort distances may need tuning.
- Text size on the menu panel is roughly 0.85° tall at 16 px (an estimate), readable but small; Settings has no UI scale slider in VR yet.
