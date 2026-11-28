# BUILT VR Measuring, Marking and Hand-Saw Cutting + Spawner UI v2 (Plan 3 of 5)

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline). Steps use checkbox syntax.

**Goal:** Tape measure, carpenter's pencil, spirit level and a hand saw that really cuts timber at any angle (kerf, partial cuts, offcuts that fall), plus a clearer, bigger spawner tablet with a Tools category and a 3D preview.

**Architecture:** Pure geometry/logic first, all unit-tested headless: `ConvexSolid` (convex polyhedron with plane slicing, volume, centroid, mesh, collision), `CutProgress` (kerf bookkeeping from stroke length, resistance, grain, alignment), `Cutter` (slices a Grabbable into two recentred rigid bodies), `Measure`/`SpiritLevel` maths. Tools are procedural-model Grabbables that call those. Cut pieces are convex, so arbitrary-angle cuts need no mesh booleans.

**Spec:** `docs/superpowers/specs/2026-11-28-built-vr-design.md`

## Global Constraints
- Plan 1 and 2 constraints still apply (Forward Mobile, arm64, 72 Hz, object cap, assists default off, honest testing claims; test runner fails on GDScript errors).
- Godot front faces are clockwise: mesh triangles from outward-CCW polygons are emitted reversed.
- Cutting is geometry-only on convex solids; no per-frame mesh rebuilds. Kerf preview rebuilt at most every 2 mm of depth.
- The saw passes through timber (it is on its own collision layer and only collides with the ground); resistance is shown by progress, haptics and kerf, not by blocking.
- Push stroke cuts at full rate, pull stroke at 25%. Cutting rate = 0.012 m of depth per metre of stroke divided by material cutting_resistance.
- Commit trailers as before.

## Review Focus
1. Cut plane that misses the piece, touches only a face, or leaves a sliver: no new bodies, no crash, no zero-volume body.
2. Cutting at the object cap: refuse cleanly; piece untouched.
3. Cutting a piece that is held by one or two hands: the hands keep holding the bigger offcut and release works.
4. Cutting an already-cut (non-box) piece, and cutting the same piece repeatedly.
5. Tape at zero length / pencil with no surface / level at 90 degrees: no NaN, no crash.

## Tasks
1. `ConvexSolid` + tests (box, slice conserves volume, angled slice, miss, face-touch, centroid, contains, mesh triangle count and surfaces).
2. `CutProgress` + tests (complete after expected stroke length, push vs pull, resistance, binding, grain, resume, mismatch starts new kerf).
3. `Cutter` + tests (two pieces, mass conserved, budget, cap refusal, repeat cut, holders adopt, marks split).
4. `Measure` and `SpiritLevel` maths + tests.
5. Tools: `ToolFactory` with `HandSaw`, `TapeMeasure`, `Pencil`, `SpiritLevel`; catalogue Tools category; spawner supports kind `tool` (+ tests).
6. Spawner UI v2: bigger tablet, category rail, grade/size chips, two-line cards, 3D preview, Tools (+ updated tests).
7. Wire into main, docs, full suite, build `BUILT-VR-m2.apk`, verify, push, send.
