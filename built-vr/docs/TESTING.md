# Testing status (milestone 2.1: spawner, measuring, hand-saw cutting, premade tool models, workbench)

| Area | Automated (headless Godot) | Desktop run | On a real Quest 3 |
|---|---|---|---|
| XR bootstrap falls back without a runtime | yes | yes | not done |
| Material / item data, nominal vs actual timber, mass | yes | n/a | n/a |
| Time-of-day maths | yes | n/a | n/a |
| Settings load/save, corrupt-file fallback | yes | n/a | n/a |
| Object budget cap | yes | n/a | not done |
| Locomotion maths (move, deadzone, snap turn) | yes | n/a | not done |
| Hold speed vs weight, throw clamp, drop-to-ground rest | yes | n/a | not done |
| Timber/sheet factory (sizes, clamps, budget) | yes | n/a | not done |
| Quality presets, stats text | yes | n/a | not done |
| Catalogue (42 entries), search, favourites, recents, stack layout | yes | n/a | not done |
| Spawn/undo/redo/delete/clear, object cap, budget returns to zero | yes | n/a | not done |
| Panel pointer maths (ray to UV) | yes | n/a | not done |
| Catalogue tab buttons, confirm-before-clear, length/quantity clamps | yes | n/a | not done |
| Settings tab (presets, weight feel, time of day, toggles) | yes | n/a | not done |
| Main scene boots and spawner works inside it | yes | yes (headless) | not done |
| Convex solid slicing: volume conserved, angled cuts, misses, slivers, re-cutting, mesh winding | yes | n/a | not done |
| Kerf progress: stroke length to finish a cut, push vs pull, resistance, binding, grain, resume | yes | n/a | not done |
| Cutter: two bodies, mass, budget, cap refusal, held pieces keep the bigger offcut, marks split | yes | n/a | not done |
| Hand saw end to end (strokes fed in by the test), kerf node, partial cut persists | yes | n/a | **not done: real sawing motion by a hand** |
| Tape: reading, 5 m limit, lock, retract; pencil marking; level bubble maths | yes | n/a | not done |
| Catalogue UI v2: chips, cards, tools, preview model builds, search, favourites | yes | n/a | not done |
| Pencil regression: tip pushed onto a 2x4 by a hand that goes into the wood still draws (physics sim) | yes | n/a | not done |
| Saw regression: 30 cm strokes with 10 mm / 5 deg hand wobble cut a 2x4 in under 10 s with at most 2 kerfs, halves equal (physics sim) | yes | n/a | not done |
| Kerf drawn as visible grooves on the faces | yes (mesh vertices) | n/a | not done: never seen rendered |
| Premade models load; placement/orientation in tool space (bounding boxes) | yes | yes (assembled tools exported and rendered in a headless browser: saw handle at grip with blade toward -Z, tape slot on the front underside, bench and sawhorse shapes) | not done |
| Workbench and sawhorse: mass, height, collision, spawning spread | yes | n/a | not done |
| Welcome sign text (Label3D) and tablet text | not testable | never rendered | **not done** |
| Wrist tablet readability, pointing accuracy, scrolling, delete-by-aim | **not done** | **not done** | **not done** |
| Whole scene runs 300 frames without script errors | n/a | yes (headless, no GPU) | not done |
| APK builds, manifest has VR/OpenXR/quest3 entries, signed, arm64 only | yes (aapt2, apksigner) | n/a | not done |
| APK installs and launches | **not done** | n/a | **not done** |
| VR tracking, controller input, grabbing feel, haptics | **not done** | n/a | **not done** |
| Frame rate (72 FPS target), memory, long sessions | **not done** | **not done** | **not done** |

Visual output (sky, grass, timber look, hand models, comfort vignette shader, Label3D text) has never been rendered by the developer tooling: this environment has no GPU or display. Treat all visuals and the vignette shader as unverified until run on the headset.

Run the suite: `bash built-vr/tests/run.sh` (exit code 1 on any failure).
