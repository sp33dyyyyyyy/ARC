# Research notes (milestone 1a)

## Toolchain (verified by building)
- Godot 4.4.1-stable, export templates 4.4.1.stable.
- Android gradle export needs **JDK 17** (JDK 21 is rejected by the template's build.gradle), Android SDK platform 34, build-tools 34.0.0, cmake 3.10.2.4988404. No NDK needed with the prebuilt templates.
- Meta Quest export uses the Godot OpenXR Vendors plugin 4.0.0-stable. Export option names were read from the plugin binary: `xr_features/xr_mode=1` (OpenXR), `xr_features/enable_meta_plugin=true`, `meta_xr_features/quest_3_support=true`. The resulting manifest was inspected for `com.oculus.intent.category.VR`, `org.khronos.openxr.intent.category.IMMERSIVE_HMD` and `com.oculus.supportedDevices=quest3`.
- The gradle template folder must contain a `.gdignore`, or the editor imports it as project resources and the build fails.

## Timber sizes
Nominal vs finished sizes use common UK stock sizes (CLS 38 x 63/89 mm; regularised C16/C24 47 x 75/100/150/200 mm; 4x4 as 100 x 100 mm). Densities are typical mean values (C16 370, C24 420, CLS 450, plywood 600, OSB 620, MDF 750 kg/m3). These came from general knowledge of common merchant stock sizes and EN 338 strength-class values and have **not** been checked against supplier datasheets in this milestone; treat them as approximations and verify before relying on them.

## Not yet researched
Hand saw mechanics, screw/nail behaviour, structural limits and tool animations are researched when those systems are built (later plans).
