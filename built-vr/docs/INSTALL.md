# Installing BUILT VR on a Meta Quest 3

The APK is **debug-signed** and arm64 only. It has not been tested on a physical headset by the developer tooling used here.

## One-time headset setup
1. Put the Quest 3 in **Developer Mode** (Meta Horizon phone app > Devices > Headset settings > Developer mode). A Meta developer account is required.
2. Connect the headset to a PC by USB-C and accept the "Allow USB debugging" prompt inside the headset.

## Install with adb
```
adb devices                          # headset should be listed as "device"
adb install -r BUILT-VR-m1a.apk
```
## Install with SideQuest
Open SideQuest, connect the headset, then drag the `.apk` onto the window (or use *Install APK from folder*).

## Launch
Apps > top-right dropdown > **Unknown Sources** > **BUILT VR**.

## Controls (this build)
| Input | Action |
|---|---|
| Grip (either hand) | Grab the nearest object within reach; release to let go / throw |
| Left stick | Move (head-relative); teleport instead if you switch Locomotion to Teleport in Settings |
| Right stick | Snap turn (30 degrees). While pointing at the tablet it scrolls the list instead |
| X (left controller) | Show / hide the spawner tablet on your left wrist (A on the right controller if left-handed) |
| Right trigger | Click on the tablet. Point the right controller at it (an orange line shows the aim) |
| Both stick clicks | Toggle performance stats |
| Two hands on one object | Carry heavy items more easily |
| Desktop fallback | WASD move, mouse look, left mouse = grab, right mouse = trigger, F3 = stats, keys 1-7 spawn C16 4x2 / CLS 3x2 / 18 mm ply / saw / tape / pencil / level |

## The spawner tablet
The tablet floats above your left wrist (X shows or hides it). Point your right controller at it and pull the trigger to click; the right stick scrolls lists while you are pointing at it.
- **Rail on the left:** Timber, Sheets, Tools, Fasteners, Bench, Saved (favourites), Recent, Search, Settings.
- **Timber and Sheets:** pick a material (CLS / C16 / C24, or Plywood / OSB / MDF) and then a size button. Changing material keeps your size.
- **Tools and the other pages** show cards with the name, size and weight. **Search** has an on-screen keyboard.
- **Detail pane:** a spinning 3D preview (drag it to turn it), name, material, density, size, mass, then length (-100 / +100 or 0.6 to 6.0 m), quantity (1 to 50) and a big **Spawn** button. Several pieces spawn as stacks four high; spawning stops at the object cap and says so.
- **Bottom bar:** Undo, Redo, **Delete: ON** (aim at an object and pull the trigger), **In hand** (spawn straight into your pointing hand), **Clear all** (asks first).
- **Settings:** locomotion, turning, seated, handedness, units, move speed, haptics, weight feel, time of day, Low / Balanced / High graphics.

## The tools (Tools page) and equipment (Bench page)
Models are CC0 meshes; how they work is this project's own code.
- **Hand saw:** hold it by the handle with the blade upright, the teeth edge down and the blade running along the line you want to cut. Put the teeth into the wood and push. A **dark groove** grows through the wood and a label by the handle shows the progress ("Cutting 34%"). It also tells you when the blade is binding or twisted. The push stroke cuts at full speed, the pull barely cuts. Hand wobble is forgiven (the cut follows the groove you started), but twist the blade more than about 10 degrees and it stops. Cutting along the grain is slower than across it. If you stop, the cut stays where it is and you can carry on later. Any angle works. When it goes through you get two separate pieces that drop. **Cut speed** in Settings (default 2.5x; 1.0x is the slow "real" pace).
- **Tape measure (7.5 m / 25 ft):** hold the case, pull the hook with your other hand; a yellow blade with centimetre marks stretches between them. The reading shows at the hook and above the case, in metric or imperial. Trigger locks the blade; a released hook zips back.
- **Carpenter's pencil:** hold the trigger with the tip touching timber and move to draw. Marks stay on the wood and travel with each piece when you cut it.
- **Spirit level:** the bubble in the top slot moves to the high end; centred means level. Stand it upright and the end bubble shows plumb. The label shows the angle.
- **Workbench:** 1.8 m, 900 mm high, heavy (80 kg) with a lower shelf and a bench vice on the front left. Timber rests on it.
- **Sawhorse:** 750 mm trestle. Lay a bar across two of them and saw so the offcut can fall.

## Nails, screws and joints
- **Nails** (Fasteners page): stand a nail on the wood with its tip down, then hit the head **face-first** with the claw hammer. A good swing drives it about 10 mm, so a 75 mm nail goes in with 6 to 10 blows. A feather-light tap does nothing; a crooked blow (more than about 15 degrees off the nail) bends it, and a badly bent nail won't go further. Nails near an edge (under 6 mm) split the timber and hold half as well.
- **Pulling nails:** hold the hammer trigger with the claw on a nail head and lever the hammer away along the nail. The nail comes out as a loose nail you can use again.
- **Screws:** touch a screw head with the screwdriver tip and it jumps onto the magnetic bit. Press the screw square to the wood, hold the trigger and turn your wrist clockwise; release the trigger and turn back to re-grip, repeat. One full turn drives one thread pitch. Anticlockwise backs a screw out and it goes back on the bit. Driving past flush strips the thread (weaker hold).
- **Joints:** when a nail or screw goes through one piece and into another, the two are joined. **One fastener is a hinge** (the pieces can swing about it). **Two or more at least 30 mm apart make a rigid joint.** Strength depends on the fastener, how deep it is in the second piece (nails need about 8 x their thickness, screws 6 x), the wood (MDF is poor, plywood good), and damage. Embedded pieces can't be sawn: pull the fasteners first.
- **Failure:** a joint carries the weight of whatever would fall if it let go, including weights resting on it, and it breaks when overloaded: the physics then drops the shelf. Pieces you hold, or that sit on the ground, a bench or other supported pieces, count as supported. Moving fast adds load.
- **Test weights** (Bench page): 10, 25 and 50 kg steel blocks. **Settings > Stress view** puts a marker on every joint: green is fine, red is about to fail, with the load and capacity in newtons.
- Numbers are game approximations (see `RESEARCH.md`), not engineering data.

## Rebuilding from source
```
bash built-vr/tools/setup_toolchain.sh   # Godot 4.4.1, Android SDK, export templates, JDK 17, Meta OpenXR plugin
bash built-vr/tools/build_apk.sh dist/BUILT-VR.apk
bash built-vr/tests/run.sh               # headless unit tests
```
