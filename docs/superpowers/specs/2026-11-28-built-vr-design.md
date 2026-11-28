# BUILT VR: design (first milestone)

Status: draft for approval. Nothing is built yet.

## Intent and why
A standalone Meta Quest 3 construction sandbox. The player starts on an empty flat plot and
builds with their hands: measure, mark, cut, fasten, assemble. Nothing auto-builds. The full
brief is 32 sections; it is far too large for one pass, so this document covers the **first
milestone** and the architecture that lets the rest be added as data.

Owner priorities, in their words: keep it smooth running, cut down on pouring physics, keep
graphics good, still have physics and performance.
Rank: (1) stable frame rate, (2) real physical behaviour, (3) good-looking graphics.

## Goals (milestone 1: "deep first slice")
- Godot project that exports a Quest 3 Android ARM64 APK (OpenXR, Touch Plus controllers).
- Flat grass plot, sky, adjustable time of day, sun light.
- VR locomotion (smooth + teleport, snap/smooth turn, seated/standing, left-handed).
- Physical grabbing: one- and two-handed, throw, weight conveyed by inertia and haptics.
- Wrist spawner: category list, search, favourites, recents, quantity, custom dimensions,
  undo/redo, delete, clear-world with confirmation. Spawns never auto-attach.
- Starter catalogue (~15 items): CLS / C16 / C24 timber in several nominal sizes and lengths
  (nominal vs actual size shown), plywood/OSB/MDF sheets 2440x1220 in several thicknesses,
  screws, nails, plus the tools below. All defined in data files.
- Material database: mass/density, friction, stiffness, strength, cutting resistance, grain.
- Tools: tape measure, carpenter's pencil, spirit level, hand saw, claw hammer, cordless
  drill/driver with battery and bits. Each has moving parts animated procedurally from
  researched real mechanisms.
- Cutting: manual sawing at arbitrary angle and position; progress from stroke length, speed,
  blade orientation, material hardness, grain; visible kerf; resumable partial cuts; offcuts
  fall; collision, dimensions, mass and centre of mass recomputed; sawdust and sound.
- Fastening: screws (rotate, penetrate, pilot hole, strip/overdrive), nails (hammer strikes,
  bending), connections as strength-limited joints, many fasteners = stronger, removable.
- Structural: load paths on a joint graph, beam deflection, joint/fastener failure,
  progressive collapse, optional inspection overlay and test weights.
- Settings: gravity, structural failure on/off, snapping (default off), units, haptics,
  graphics presets, physics object cap, dev performance overlay.
- Save/load: slots, autosave, positions, cut geometry, holes, joints, tool/battery state.

## Non-goals (this milestone)
Cement/mortar/bricklaying, membranes, insulation, ropes/cables, terrain excavation, glass,
plumbing/electrical, vehicles and machinery, blueprint system, weather, full tool catalogue.
They come later as separate milestones on the same data-driven systems.
Never in scope: multiplayer, currency, progression, multiple maps.

## Anti-goals (failure even if it "works")
- Frame rate below 72 FPS in representative scenes.
- Placeholder tools that look right but do nothing, or "complete" claims on stubs.
- Auto-construction, one-button cuts, or objects that stay up with no real support.
- Claiming Quest on-device testing was done when it was not.

## Constraints
- Standalone: no PC, link, streaming or internet for normal play.
- Quest 3: Android ARM64, OpenXR, 72 Hz target (90 Hz optional), mobile GPU budget.
- This dev environment has no headset. Verification here = automated tests (headless) and
  desktop runs. On-device behaviour stays unverified until the user tests the APK.
- The structural system is an entertainment simulation, not engineering software.

## Approaches considered
1. **Deep first slice, then widen (chosen by owner).** Few items, all genuinely working,
   catalogue grows as data. Safest for performance and honesty.
2. Wide and shallow. Rejected: forces placeholders, breaks the brief's own rule.
3. All simulation engines first, content later. Rejected: nothing playable or testable
   for a long time; systems get designed without real use.

## Decisions (my calls, not agreed items; owner may override)
- **Engine: Godot 4.4+** (OpenXR + Quest export, built-in Jolt physics, headless CLI for
  tests/export, free). Unity needs a licensed editor; Unreal is too heavy for this setup.
- **Renderer: Forward Mobile (Vulkan)** with multiview and foveated rendering; baked/
  simple lighting, compressed textures, LOD on small parts.
- **Language: GDScript** for gameplay; drop to a C++ extension only if profiling demands.
- **Location:** new project in `built-vr/` so Propwash Workshop at repo root is untouched.
- **Cutting:** timber/sheet are prismatic, so cut by analytic plane slicing of boxes into
  convex pieces (not general mesh booleans). Partial cuts stored as kerf records on the
  object; geometry only rebuilt on completion. Curved cuts (jigsaw) come in a later milestone.
- **Fasteners:** joints between rigid bodies with strength from fastener count, type,
  engagement and material; stable assemblies merge into one body and split on failure.
- **Structure:** joint graph, recomputed only when something changes, never per frame.
- **Concrete (later milestone):** fill-level model in formwork with cure states, no fluid sim
  (per owner request). Mortar compresses by a thickness value.
- **Data-driven:** items, materials, tools in JSON/Resource files; no per-item code paths
  except tool behaviours.
- **Modules:** vr/, interaction/, data/, spawner/, cutting/, fastening/, structure/, tools/,
  audio/, save/, ui/, perf/. Each testable on its own.

## Research and documentation
Per tool/material: short research note (mechanism, dimensions, real sizes), sources and any
performance approximations recorded in `built-vr/docs/`. Assets are generated procedurally
or licensed; licences listed. (Web research happens as each system is built.)

## Verification plan
- Automated (headless Godot): material database, nominal/actual sizes, plane slicing
  (mass/volume conservation), joint strength, structure solver, save/load round-trip.
- Desktop: simulated-XR scene runs, scripted scenarios, frame-time capture.
- APK: built and signature-checked here if toolchain allows; install and 72 FPS check
  require a real Quest 3 and will be reported as untested until the owner runs them.

## Left to the builder
Exact tuning constants, UI layout details, tool model proportions from research, texture
and sound generation methods, test-weight values.
