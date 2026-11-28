# BUILT VR Fasteners, Hammering, Joint Strength and Structural Failure (Plan 4 of 5)

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline). Steps use checkbox syntax.

**Goal:** Nails and screws you drive by hand (claw hammer, screwdriver), real joints between timber with strength that depends on fastener type, count, embedment and wood, structural failure when a joint is overloaded (test weights, unsupported parts), pulling fasteners to dismantle, and a stress inspection view.

**Architecture:** Pure maths first, unit tested: fastener capacity, driving rules, a structure solver (loads on joints from what is supported). Then nodes: loose `FastenerItem`, an `Embedded` record per driven fastener stored on the host piece, a `StructureManager` that turns fasteners that pass through one piece into another into joints (6DOF: one fastener = hinge about its axis, two or more spread apart = rigid), steps the solver a few times a second, and breaks overloaded joints so the physics engine does the collapsing. Tools (`Hammer`, `Screwdriver`) call `Driving` with measured head speed / twist.

**Spec:** `docs/superpowers/specs/2026-11-28-built-vr-design.md` (sections 10, 16)

## Global Constraints
- Plans 1 to 3 constraints still apply. Only pieces with no embedded fasteners can be sawn ("Pull the nails and screws first").
- Numbers are game approximations, not engineering data. Capacities (N): nail 50 x 2.8 shear 380 / withdrawal 130; nail 75 x 3.1 520 / 210; screw 4 x 40 650 / 750; screw 5 x 60 950 / 1150. Scaled by embedment (full at 8 x diameter for nails, 6 x for screws), a per-material factor, and damage (split, bent, overdriven).
- A single fastener = hinge about its axis; two or more at least 30 mm apart = rigid.
- Load rule: a joint carries the weight (plus anything resting on it) of the part that would lose all support if that joint failed; held pieces and pieces touching ground, equipment or other supported pieces count as supported. Dynamic factor 1.5 while moving fast.
- Commit trailers as before.

## Review Focus
1. Nail struck at a steep angle or glancing: bends or skids, never embeds nonsense.
2. Fastener driven where no timber is under the tip: nothing happens, no crash.
3. Removing the last fastener of a joint frees both pieces; deleting a piece with joints leaves no dangling joints.
4. Joint solver with disconnected pieces, loops, and zero-capacity joints: no NaN, no infinite loop.
5. Tool used with nothing in reach: no error.

## Tasks
1. Logic: `FastenerSpec` (data + capacity), `Driving` (nail advance/bend, screw advance), `StructureSolver`, `ConvexSolid.ray_exit` + tests.
2. Nodes: `FastenerItem` (loose), `Embedded`, `StructureManager` (connect, joint type, failure, pruning), embed/drive/pull API + physics tests (two boards nailed lift together; overload breaks; pulled nails free the pieces).
3. Tools: `Hammer` (strike detect, claw pull), `Screwdriver` (twist drive/extract), `TestWeight`; premade claw hammer + screwdriver models; catalogue Fasteners page, Tools additions; spawner supports `fastener` kind.
4. Saw refuses fastened pieces; stress inspection overlay + Settings toggle; docs; full suite; build `BUILT-VR-m4.apk`; verify; push; send.
