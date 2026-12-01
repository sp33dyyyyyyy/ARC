# Third-party models (all CC0 / public domain)

| Files | Source | Author | Licence |
|---|---|---|---|
| `tool_pack_1/handsaw.glb`, `tool_pack_1/tape_measure.glb` | https://opengameart.org/content/tool-pack-1 | LonesomeDucky | CC0 1.0 |
| `low_poly_tools/pencil02.gltf`, `leveling01.gltf`, `screwdriver01.gltf`, `clamp01.gltf` (G-clamp) | https://opengameart.org/content/low-poly-tools | Squareish Design | CC0 1.0 (see `Licence.txt`) |
| `innerscene/jigsaw.glb`, `innerscene/orbital_sander.glb`, `innerscene/hammer_b.glb` ("Curve Saw - Jigsaw", "Orbital Sander", "Claw Strike - Claw Hammer"; "Innerscene - original model", declared CC0, fetched Dec 2026) | https://www.innerscene.com/tools/library/3d-parts/curve-saw-jigsaw-9ecd0402 , /orbit-sand-orbital-sander-4cfe0083 , /claw-strike-claw-hammer-26f8dc4a | Innerscene | CC0 1.0 |
| `bench_vice_01/*` (1k textures) | https://polyhaven.com/a/bench_vice_01 | Poly Haven | CC0 1.0 |
| `drill_01/*` (1k textures) | https://polyhaven.com/a/Drill_01 | Poly Haven | CC0 1.0 |
| `assets/textures/masonry/*` (concrete grey, wool: crops and tints of Poly Haven textures) | https://polyhaven.com/a/large_red_bricks , /plaster_grey_04 , /concrete_wall_007 , /terry_cloth | Poly Haven | CC0 1.0 |
| `wooden_bucket_02/*` (1k textures) | https://polyhaven.com/a/wooden_bucket_02 | Poly Haven | CC0 1.0 |
| `hand_plane_no4/*`, `tool_cart/*`, `hand_truck/*` (1k textures) | https://polyhaven.com/a/hand_plane_no4 , /tool_cart , /hand_truck | Poly Haven | CC0 1.0 |
| `assets/textures/materials/*` (plasterboard, roof tile, felt, steel: resized Poly Haven textures) | https://polyhaven.com/a/white_plaster_02 , /grey_roof_tiles , /bitumen , /rusty_metal_03 | Poly Haven | CC0 1.0 |
| `low_poly_construction/wood_stand.glb` (sawhorse visual; converted from the pack's FBX) | https://lowpolyassets.itch.io/low-poly-construction-pack | Anker's Assets | CC0 1.0 |
| `low_poly_construction/helmet.glb`, `goggles.glb`, `headphones.glb` (safety kit; converted from the pack's FBX) | https://lowpolyassets.itch.io/low-poly-construction-pack | Anker's Assets | CC0 1.0 |
| `ratchet_wrench/*`, `combination_wrench/*`, `wooden_broom/*`, `garden_gloves_01/*` (1k textures) | https://polyhaven.com/a/ratchet_wrench , /combination_wrench , /wooden_broom , /garden_gloves_01 | Poly Haven | CC0 1.0 |
| `wooden_ladder/*`, `wooden_ladder_02/*`, `ladder_sectioned_01/*` (1k textures) | https://polyhaven.com/a/wooden_ladder , /wooden_ladder_02 , /ladder_sectioned_01 | Poly Haven | CC0 1.0 |

CC0 needs no attribution; it is given here for traceability. The tape measure case carries the brand text "MALAMUTE 25'" in its texture.
Collision, mass, moving parts and behaviour are written by this project; only the visual meshes come from these files.

## Tools with no usable CC0 model (built in this project)
No CC0 download exists for the power tools: Poly Haven has only the drill, Sketchfab only serves downloads to logged-in users, Poly Pizza, Kenney and Meshy refuse requests from the build environment, and the OpenGameArt and itch.io power-tool models are CC-BY or poor (a power saw with duplicated parts, a coffee grinder labelled as an angle grinder, a paintball-gun nailer). So these are modelled here from silhouettes (`scripts/tools/shape_kit.gd`, `scripts/power/tool_looks.gd`): circular saw, impact driver, angle grinder, plunge router, mitre saw, nail gun, battery pack, charger, hammer, tie-down strap, sharpening stone, test weight handles, rope. They have no outside licence. Still plain primitives: rebar (already ribbed), scaffold, bolts, nuts, washers, drill bits, blades, the dust mask and the bit case.

## Wider search (itch.io, Sketchfab, others)
- **Used:** Anker's Assets *Low Poly Construction Pack* (CC0, 81 FBX props) gave the sawhorse. Also in that pack but not used yet: wheelbarrow, cement mixer, scaffolding A/B, steel beams, pallets of bricks and blocks, work lights, toolbox, mallet, sledgehammer, shovel, rake.
- **Checked, nothing new for the tool list:** Maximal's LowPoly Tools (CC0, garden tools), voxeledphoton Low Poly Toolkit (swords, axes, pickaxes), gorlaks Low Poly Tools (CC-BY: axe, bucket, hammer, hoe, pickaxe, shovel), Mike Klubnika Low-Poly Tools & Weapons (hammers, hand saws, pliers, no power tools), OpenGameArt Tool Pack 2, Construction Site Kit and the Devil's Work.shop mechanic's set.
- **Not reachable without an account:** Sketchfab has many CC-BY models of exactly the missing tools (circular saw, impact driver, angle grinder, orbital sander, mitre saw, nail gun) but only serves downloads to logged-in users; no token was available in this build environment. Paid packs (Akochan 36 tools, Power & Repair Workshop, Pipework Garage pack) were not bought.
