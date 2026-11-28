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
| Desktop fallback | WASD move, mouse look, left mouse = grab, F3 = stats, keys 1/2/3 spawn a C16 4x2 / CLS 3x2 / 18 mm plywood |

## The spawner tablet
- **Catalogue tab:** filter All / Timber / Sheets / Fav / Recent, **Keys** opens an on-screen keyboard for search. Tap an item to see its name, size, material, density and mass.
- Set **length** (-100 / +100 or presets 0.6 to 6.0 m) and **quantity** (1 to 50), then **Spawn**. Several pieces spawn as a stack of 4 high. Spawning stops at the object cap and the panel tells you.
- **Star** favourites the item. **In hand** spawns the piece straight into your pointing hand.
- **Undo / Redo** the last spawn batch. **Delete: ON** then pull the trigger while aiming at an object to delete it. **Clear all** asks for confirmation.
- **Settings tab:** locomotion, turning, seated, handedness, units, move speed, haptics, **weight feel** (0.5 = lighter, 2.0 = much heavier), time of day, and Low / Balanced / High graphics. Everything saves immediately.

## Rebuilding from source
```
bash built-vr/tools/setup_toolchain.sh   # Godot 4.4.1, Android SDK, export templates, JDK 17, Meta OpenXR plugin
bash built-vr/tools/build_apk.sh dist/BUILT-VR.apk
bash built-vr/tests/run.sh               # headless unit tests
```
