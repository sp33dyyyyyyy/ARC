# Research notes (milestone 1a)

## Toolchain (verified by building)
- Godot 4.4.1-stable, export templates 4.4.1.stable.
- Android gradle export needs **JDK 17** (JDK 21 is rejected by the template's build.gradle), Android SDK platform 34, build-tools 34.0.0, cmake 3.10.2.4988404. No NDK needed with the prebuilt templates.
- Meta Quest export uses the Godot OpenXR Vendors plugin 4.0.0-stable. Export option names were read from the plugin binary: `xr_features/xr_mode=1` (OpenXR), `xr_features/enable_meta_plugin=true`, `meta_xr_features/quest_3_support=true`. The resulting manifest was inspected for `com.oculus.intent.category.VR`, `org.khronos.openxr.intent.category.IMMERSIVE_HMD` and `com.oculus.supportedDevices=quest3`.
- The gradle template folder must contain a `.gdignore`, or the editor imports it as project resources and the build fails.

## Timber sizes
Nominal vs finished sizes use common UK stock sizes (CLS 38 x 63/89 mm; regularised C16/C24 47 x 75/100/150/200 mm; 4x4 as 100 x 100 mm). Densities are typical mean values (C16 370, C24 420, CLS 450, plywood 600, OSB 620, MDF 750 kg/m3). These came from general knowledge of common merchant stock sizes and EN 338 strength-class values and have **not** been checked against supplier datasheets in this milestone; treat them as approximations and verify before relying on them.

## Hand saw cutting model (milestone 2) - approximations, not measured data
- A cut is the plane of the blade through the wood. Pieces stay convex (a plane cuts a convex solid into two convex solids), so every offcut is a valid rigid body with correct mass, centre of mass and collision. This is how any-angle cuts work without mesh booleans.
- Cutting depth grows with distance sawed: 0.012 m of depth per metre of stroke divided by the material's cutting resistance. For a 2x4 (89 mm) in softwood that is about 3.5 m of sawing, roughly 12 strokes of 30 cm. This is a gameplay tuning chosen to feel plausible; it was not measured against real saws.
- Push stroke 100%, pull stroke 25%, because a Western hand saw cuts on the push.
- Blade twist: up to 2 degrees cuts normally, 2 to 6 degrees binds (30% speed), beyond 6 degrees does not cut. Ripping along the grain is 60% as fast as crosscutting.
- The saw does not collide with timber; resistance is communicated by progress, haptics, kerf and sawdust. Kerf width is 2.5 mm and that wood is removed.
- Not modelled yet: blade wear/sharpness, other saw types, curved cuts, saw binding that traps the blade, splintering, per-species grain tearing.

## Fasteners, joints and failure (milestone 3): approximations, not engineering data
- Capacities (N) are game values loosely in the range of published figures for small nails and screws in softwood, not taken from a standard or datasheet and not checked against one: nail 50 x 2.8 shear 380 / withdrawal 130; nail 75 x 3.1 520 / 210; screw 4 x 40 650 / 750; screw 5 x 60 950 / 1150.
- Full holding power needs penetration into the second piece of 8 x diameter (nails) or 6 x diameter (screws); less scales it down (withdrawal linearly, shear with the square root). Load direction mixes the two with 1 / (cos/withdrawal + sin/shear). Wood factors: C16 1.0, C24 1.1, CLS 1.05, plywood 1.1, OSB 0.9, MDF 0.6.
- Hammering: a blow drives 0.4 x (speed along the nail)^1.5 / cutting resistance millimetres; slower than 0.6 m/s along the nail does nothing; more than 15 degrees off bends it by (angle-15) x 0.5 degrees scaled by speed; 45 degrees is stuck. Screws advance one thread pitch per turn.
- Joints: one fastener leaves rotation about its own axis free (a hinge); two at least 30 mm apart lock all rotation. Joint load is the weight of the part that loses all support if that joint fails, plus things resting on it, times 1.5 while moving fast. It does not share load between parallel paths, so redundant paths read as zero load, and it does not model bending moments or fastener rotation: a rigid joint holds as long as its total capacity is not exceeded.
- Not yet modelled: pilot holes, drill torque, bolts and brackets, glued joints, impact damage from falling pieces, splitting along the grain from driving, creaking and warning sounds.

## Not yet researched
Hand saw mechanics, screw/nail behaviour, structural limits and tool animations are researched when those systems are built (later plans).
