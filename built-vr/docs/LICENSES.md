# Asset and dependency licences

- **Imported 3D models (all CC0 1.0, no attribution required; listed for traceability):**
  - Hand saw and tape measure: "Tool Pack 1" by LonesomeDucky, https://opengameart.org/content/tool-pack-1 (files `assets/models/tool_pack_1/`).
  - Pencil, spirit level, claw hammer and screwdriver: "Low Poly Tools" by Squareish Design, https://opengameart.org/content/low-poly-tools (files `assets/models/low_poly_tools/`, licence text included).
  - Bench vice: "Bench Vice 01" by Poly Haven, https://polyhaven.com/a/bench_vice_01, 1k textures (files `assets/models/bench_vice_01/`).
  - Cordless drill: "Drill 01" by Poly Haven, https://polyhaven.com/a/Drill_01, 1k textures (files `assets/models/drill_01/`). The model carries "18V 1.3Ah LITHIUM-ION" text in its texture.
  - Stepladders and straight ladder: "Wooden Ladder", "Wooden Ladder 02" and "Ladder Sectioned 01" by Poly Haven (https://polyhaven.com/a/wooden_ladder, https://polyhaven.com/a/wooden_ladder_02, https://polyhaven.com/a/ladder_sectioned_01), 1k textures (files `assets/models/wooden_ladder/`, `wooden_ladder_02/`, `ladder_sectioned_01/`).
  - Hard hat, safety goggles and ear defenders: "Helmet", "Goggles" and "Headphones" from "Low Poly Construction Pack" by Anker's Assets (CC0), https://lowpolyassets.itch.io/low-poly-construction-pack (files `assets/models/low_poly_construction/`).
  - Sawhorse: "Wood Stand" from "Low Poly Construction Pack" by Anker's Assets (CC0), https://lowpolyassets.itch.io/low-poly-construction-pack (file `assets/models/low_poly_construction/wood_stand.glb`, converted from the pack's FBX).
  - Mortar-grey concrete and mineral wool surface textures are crops and tints of Poly Haven textures `plaster_grey_04`, `concrete_wall_007` and `terry_cloth` (CC0), in `assets/textures/masonry/`.
  - Ratchet, combination spanner, wooden broom and garden gloves: Poly Haven (https://polyhaven.com/a/ratchet_wrench, /combination_wrench, /wooden_broom, /garden_gloves_01), CC0, 1k textures (files `assets/models/ratchet_wrench/`, `combination_wrench/`, `wooden_broom/`, `garden_gloves_01/`).
  - Hand plane, tool cart and hand truck: Poly Haven (https://polyhaven.com/a/hand_plane_no4, /tool_cart, /hand_truck), 1k textures. G-clamp: "Low Poly Tools" by Squareish Design (`clamp01.gltf`). Plasterboard, roof tile, felt and steel textures are resized Poly Haven textures `white_plaster_02`, `grey_roof_tiles`, `bitumen`, `rusty_metal_03` (CC0), in `assets/textures/materials/`.
  - See `assets/models/README.md`. The tape measure case texture carries the brand text "MALAMUTE 25'".
- **Everything else:** meshes are primitives; textures (wood, grass, tape ticks) are generated at runtime from noise or code; sound effects are CC0 recordings from OpenGameArt (see `assets/audio/README.md`: "68 Workshop Sounds", "100 CC0 metal and wood SFX", "Saw or Wood Impact", "Buzzsaw Sound Effect", "Mechanical Sounds", "8 wet squish, slurp impacts"), except the spawn pop and the charger beep, which are synthesised in code. The app icon (`icon.svg`) is original.
- **Godot Engine 4.4.1** - MIT licence. https://godotengine.org/license
- **Godot OpenXR Vendors plugin 4.0.0-stable** (GodotVR/godot_openxr_vendors) - MIT licence, with vendor SDK licences in its `meta/`, `khronos/` folders. It is installed at build time and not committed to this repository.
- **Meta OpenXR / Khronos OpenXR loader** are bundled by the plugin under their own licences (see the plugin's LICENSE files).
