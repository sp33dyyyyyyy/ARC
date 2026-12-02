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

## Power tools and the saw rework (milestone 4): approximations
- Hand saw: the blade collides with timber, so it rests on the wood. A groove starts on a push stroke with the teeth on the surface (within 4 mm); from then on the saw is steered by the groove (plane and depth) and released only by lifting out or a 6 cm / 28 degree pull. Progress needs the teeth at the bottom of the cut.
- Smooth materials: boards, sheets and equipment follow the hand with a critically damped spring (gain 12 per second light, 6 heavy), acceleration-limited (60 m/s2 light, 25 heavy) and the same weight-based speed cap. Tools keep the stiff grip.
- Battery: a full 2 Ah pack gives 720 s of full trigger; 4 Ah doubles it. Charger 1% per second. These are game values.
- Drilling: 14 mm/s x trigger x sqrt(6 mm / bit diameter) / (cutting resistance / 0.45). Not measured against real drills. Holes are cylinders recorded on the piece with a dark mouth drawn; they are lost if the piece is cut. A pilot hole 45-90% of a screw's diameter prevents splitting and keeps full hold; bigger than the screw leaves it loose (40%).
- Drill driver 8 turns per second at full trigger; manual screwdriver 3 turns per second. Both stop with the screw head flush.
- Circular saw: feed limit 0.6 m/s x (40 mm / thickness) / (resistance / 0.45); the blade plane through its origin; the cut parts the piece only if the blade depth is at least the wood thickness and the cut started within 2 cm of the piece's end (a travelling cut cannot yet part a piece from the middle). A jigsaw is not included: curved cuts need non-convex pieces, which the cutting system does not support yet.

## Not yet researched
Hand saw mechanics, screw/nail behaviour, structural limits and tool animations are researched when those systems are built (later plans).
