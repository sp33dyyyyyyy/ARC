# Performance notes (milestone 1a)

Target: 72 FPS sustained on Quest 3. **Nothing has been measured on a headset yet.**

## Techniques in this build
- Forward Mobile (Vulkan) renderer, ASTC/ETC2 texture import enabled, XR shaders enabled.
- Foveated rendering via OpenXR (level per preset) with dynamic foveation, and per-preset render scale.
- Variable rate shading mode set for XR.
- 72 Hz display refresh requested at startup when the runtime offers it.
- Jolt physics at 72 ticks/second; bodies can sleep; continuous collision on all grabbables.
- Held objects are driven by capped velocity (no joints), with hand-held speed clamped by weight.
- `ObjectBudget` hard cap on spawned bodies (150 / 300 / 500 for Low / Balanced / High).
- Directional shadow distance and cascades per preset (20 m x1, 40 m x2, 60 m x4).
- Shared, cached materials per timber species; box meshes and box collision shapes (cheap).

## Presets
| | Low | Balanced | High |
|---|---|---|---|
| Shadow distance / cascades | 20 m / 1 | 40 m / 2 | 60 m / 4 |
| MSAA | off | 2x | 4x |
| Foveation level | 3 | 2 | 1 |
| Render scale | 0.8 | 1.0 | 1.2 |
| Max bodies | 150 | 300 | 500 |

## Stats overlay
Click both thumbsticks (F3 on desktop): FPS, frame ms, draw calls, spawned bodies, static memory.

## Known approximations
Hold speed vs weight is gameplay tuning, not real physics: a controller cannot push back, so weight is shown as lag and haptics.

## Models added in milestone 2.1
Saw (1.6k vertices) and tape measure (1.5k vertices) use 1024 px PBR textures (about 2.5 MB each, compressed at import); level and pencil are tiny; the bench vice is about 2.9k triangles with 1k textures. The tablet is a 1280x960 SubViewport only rendered while open; the item preview is a 256x200 SubViewport only rendered while the catalogue tab is showing. Nothing measured on a headset yet.

## Fasteners and joints (milestone 3)
Embedded fasteners are plain meshes on their host piece (no physics body each). A joint is one 6DOF joint per pair of connected pieces, however many fasteners. Pieces with joints keep contact reporting on and stay awake; the load estimate runs 4 times a second over the (small) joint graph. Nothing measured on a headset yet.

## Power tools (milestone 4)
The drill model is about 2.9k triangles with 1k textures. Battery packs and the charger are boxes. The hand saw and circular saw scan only the timber pieces within 3.6 m each physics frame (a handful of box-solid containment tests). Nothing measured on a headset yet.
