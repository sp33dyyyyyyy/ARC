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
| Left stick | Move (head-relative); push forward and release for teleport if smooth locomotion is turned off |
| Right stick | Snap turn (30 degrees) |
| Both stick clicks | Toggle performance stats |
| Two hands on one object | Carry heavy items more easily |
| Desktop fallback | WASD move, mouse look, left mouse = grab, F3 = stats |

Settings (smooth vs teleport, snap vs smooth turn, seated, left-handed, speed, quality) are stored in `user://settings.cfg`; an in-VR settings panel arrives with the spawner/UI plan.

## Rebuilding from source
```
bash built-vr/tools/setup_toolchain.sh   # Godot 4.4.1, Android SDK, export templates, JDK 17, Meta OpenXR plugin
bash built-vr/tools/build_apk.sh dist/BUILT-VR.apk
bash built-vr/tests/run.sh               # headless unit tests
```
