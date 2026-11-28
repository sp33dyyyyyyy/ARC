# Asset and dependency licences

- **Imported 3D models (all CC0 1.0, no attribution required; listed for traceability):**
  - Hand saw and tape measure: "Tool Pack 1" by LonesomeDucky, https://opengameart.org/content/tool-pack-1 (files `assets/models/tool_pack_1/`).
  - Pencil, spirit level, claw hammer and screwdriver: "Low Poly Tools" by Squareish Design, https://opengameart.org/content/low-poly-tools (files `assets/models/low_poly_tools/`, licence text included).
  - Bench vice: "Bench Vice 01" by Poly Haven, https://polyhaven.com/a/bench_vice_01, 1k textures (files `assets/models/bench_vice_01/`).
  - Cordless drill: "Drill 01" by Poly Haven, https://polyhaven.com/a/Drill_01, 1k textures (files `assets/models/drill_01/`). The model carries "18V 1.3Ah LITHIUM-ION" text in its texture.
  - Stepladders and straight ladder: "Wooden Ladder", "Wooden Ladder 02" and "Ladder Sectioned 01" by Poly Haven (https://polyhaven.com/a/wooden_ladder, https://polyhaven.com/a/wooden_ladder_02, https://polyhaven.com/a/ladder_sectioned_01), 1k textures (files `assets/models/wooden_ladder/`, `wooden_ladder_02/`, `ladder_sectioned_01/`).
  - See `assets/models/README.md`. The tape measure case texture carries the brand text "MALAMUTE 25'".
- **Everything else:** meshes are primitives; textures (wood, grass, tape ticks) are generated at runtime from noise or code; all sounds are synthesised in code at runtime (no audio files). The app icon (`icon.svg`) is original.
- **Godot Engine 4.4.1** - MIT licence. https://godotengine.org/license
- **Godot OpenXR Vendors plugin 4.0.0-stable** (GodotVR/godot_openxr_vendors) - MIT licence, with vendor SDK licences in its `meta/`, `khronos/` folders. It is installed at build time and not committed to this repository.
- **Meta OpenXR / Khronos OpenXR loader** are bundled by the plugin under their own licences (see the plugin's LICENSE files).
