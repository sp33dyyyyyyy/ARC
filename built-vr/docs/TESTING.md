# Testing status (milestone 13: + clamps, vice, plane, mitre saw, carts, rebar, plasterboard and roofing)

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
| Fastener capacity, embedment, load angle, damage; hammer and screw driving rules; structure solver (chains, branches, loops, resting loads, no NaN) | yes | n/a | not done |
| Nail driven through a board into another by hammer strikes: embed, ~10 mm per blow, joint forms, hinge vs rigid, holds under a shove | yes (physics sim) | n/a | not done |
| Crooked blow bends; soft tap ignored; nothing under the tip ignored; claw pulls nails and frees the joint; fastened piece refuses the saw | yes | n/a | not done |
| More screws and lag screws (hex head, thread and tip visuals, power-only driving, hex socket bit, edge rules, self-tapping, joining through a stack of boards, 120 mm lag capacity) | yes | yes (rendered) | **not done: driving a 300 mm lag by hand-held tool** |
| Start sign and tablet layout (text blocks wrap inside columns, card text fits or ellipsises, settings fit the panel) | n/a | yes (rendered at 1600x1000 and 1280x960) | **not done: legibility inside the headset** |
| Screwdriver: magnetic pickup, drives one pitch per turn, refuses a misaligned driver, backs out onto the bit | yes (twist fed in directly) | n/a | **not done: real wrist twisting** |
| Overload: shelf on two shallow nails holds 10 kg, fails under 50 kg and falls; failure announced; stress view marker | yes (physics sim) | n/a | not done |
| Supports and loads read from contact direction (ground listed as support) | yes | n/a | not done |
| Hammer and screwdriver model placement (face, claw, tip) | yes | yes (rendered) | not done |
| Saw rework: blade rests on wood, stays on its line against 3 cm drift and 12 degree twist, torn out by a hard yank, resumes the same kerf, freed by lifting (physics sims with a fake hand) | yes | n/a | **not done: real arm movement** |
| Smooth hold maths: no overshoot, accel under 90 m/s2, gentler first frame, heavy eases slower | yes | n/a | **not done: how it feels** |
| Powered screwdriver: trigger spins, half trigger half speed, flush stop, reverse, back on the bit | yes | n/a | not done |
| Batteries (drain, swap, flat, infinite), charger, driver bits (comes fitted, load, angle, eject, hex swap; no drilling exists), hole records and pilot fit rules (set up by hand), the driver driving screws | yes | n/a | not done |
| Circular saw: depth steps, spin gating, parts a sheet from its edge, too shallow, mid-board start, speed limit | yes | n/a | not done |
| Drill and circular saw models in tool space (rendered) | yes | yes | not done |
| Sounds: every recording loads (all variations), loops repeat and are long enough, voice pool never exceeds 12, impacts and volume setting | yes | partly (loop spectrograms checked by eye; nothing listened to) | **not done: how it sounds, whether each recording fits its tool, spatial placement, loudness balance** |
| Climbing maths and rig: hand pull lifts the rig, hand stays put, letting go drops you, stands on boards and decks, steps off and falls | yes (headless rig with simulated hands) | n/a | **not done: real arm climbing, comfort of falling and stepping up** |
| Ladders (CC0 models, hull collision, sizes, lean spawn, auto-freeze) and scaffold (sections, decks, snap-locking, joints, unlocking when grabbed, trigger+grip carries) | yes (physics sims) | yes (assembled items rendered) | **not done: leaning ladders by hand, tall towers (a joined tower of several sections can tip)** |
| Compound solids (hidden internal walls, volume, centroid, slice, ray, translate) | yes | n/a | not done |
| Path cuts: S curve, closed loop (cut-out disc), straight path, mid-board and unfinished paths do not part the wood, recut of a curved piece, kerf volume, pencil marks follow their pieces | yes | n/a | not done |
| Jigsaw: spin gating, S curve and circle through a sheet (simulated hand), tear-out, feed limit, blade length | yes (physics sims with a fake hand) | n/a | **not done: steering by hand, feel of the feed limit** |
| Tie-off strap: two clicks, joint holds, cut, dies with its bodies | yes (physics sim) | n/a | not done |
| Impact driver, nail gun (joins boards, flush, reload, angle/battery/empty refusals), angle grinder (cuts nail, timing, sparks), sander (rate, smoothness, carried through cuts), router (groove volume, shape, sawable afterwards, circular groove with an island) | yes | n/a | **not done: feel, sparks and dust, how the router follows a hand** |
| Circular saw cannot outrun its cut: 4x2 crosscut at 0.5, 0.9 and 1.5 m/s with a simulated hand parts the board, blade stays within a few cm of the cut | yes (physics sim) | n/a | **not done: real pushing speed and feel** |
| Angled cuts: circular saw at 45 and 30 degrees across a 4x2 (simulated hand) parts the board and loses only the kerf; cut length is measured along where the plane crosses the wood | yes (physics sim) | n/a | **not done: mitre and bevel cuts by hand** |
| Saw shoes, sander pad and router plate ride up onto a board edge instead of shoving it | partly (the loose-board jigsaw sim) | n/a | not done |
| Insulation sheets (mass, soft, sawable, low nail hold), mineral wool and PIR on the Sheets page | yes | n/a | not done: how it feels to fit between studs |
| Concrete: four mixes with set times 15 / 20 / 30 / 40 s (clock starts on pour, bucket keeps indefinitely, label, set state), pouring into the mould, quicker-batch rule, cast-in objects fixed and ungrabbable, soft concrete slows a falling weight | yes | n/a | **not done: pouring by hand, whether 15 s is playable** |
| Clamp grips two boards and lets go when picked up; vice grips wood in its jaws; plane takes 0.8 mm shavings and smooths; mitre saw (square, 45 degrees, chop sequence, too wide); carts carry a load and stay on the ground; rebar reinforces a slab; plasterboard, tile and felt masses and behaviour; tile snaps onto rafters | yes | n/a | **not done: how the clamp and vice feel to use, whether the mitre saw handle area is easy to find, how the cart pulls by hand** |
| Wrist tablet readability, pointing accuracy, scrolling, delete-by-aim | **not done** | **not done** | **not done** |
| Whole scene runs 300 frames without script errors | n/a | yes (headless, no GPU) | not done |
| APK builds, manifest has VR/OpenXR/quest3 entries, signed, arm64 only | yes (aapt2, apksigner) | n/a | not done |
| APK installs and launches | **not done** | n/a | **not done** |
| VR tracking, controller input, grabbing feel, haptics | **not done** | n/a | **not done** |
| Frame rate (72 FPS target), memory, long sessions | **not done** | **not done** | **not done** |

Visual output (sky, grass, timber look, hand models, comfort vignette shader, Label3D text) has never been rendered by the developer tooling: this environment has no GPU or display. Treat all visuals and the vignette shader as unverified until run on the headset.

Run the suite: `bash built-vr/tests/run.sh` (exit code 1 on any failure).

| Safety kit: wearing and taking off, dust haze, muffled hearing (master-bus low-pass), spark flash, splinters, kickback, head knocks, the five kit items with premade models | yes | yes (rendered) | **not done: how the effects feel; whether the overlay is comfortable in the headset** |
| Sawdust piles from cuts, shaves and sanding; broom clears and stirs dust; merge cap | yes | yes (rendered) | **not done: sweeping by hand** |
| Blade wear: slower cutting, spare-blade swap, sharpening stone | yes | n/a | **not done: whether the wear rates feel right** |
| Steel connectors: nail through plates, join to two pieces, hanger / bracket / strap placement | yes | yes (rendered) | **not done: placing a hanger by hand** |
| Bolts, nuts, washers, ratchet and spanner: bolts boring their own clearance holes, sliding through several pieces, stack and nut fit, tightening, stripping, removal, joint strength | yes | yes (rendered) | **not done: working a ratchet by hand** |

| Stacks of sheets and timber, shared physics materials, thin fast objects not tunnelling, Jolt tuning | yes | n/a | **not done: how a stack feels in the hand; frame cost of 40 velocity steps on the Quest** |
| Two-handed carrying pivot maths | yes | n/a | **not done: carrying a long board by hand** |
| Joint flex, creep, creak, acceleration load | yes | n/a | **not done: how a swaying frame feels** |
| Beam sag (against the formula), bending break, squash, loads that have moved away | yes | n/a | **not done: whether the sag is easy to see** |
| Rope: twelve segments, tying and untying, hanging a 20 kg weight, clean-up | yes | n/a | **not done: handling the rope; the Quest cost of twelve bodies** |
| Physics budget levels, flight log, stress test, Clear all after cuts | yes | n/a | **not done: the stress test on the headset (that is the point of it)** |
| Tool silhouettes (rendered by software GL and looked at from two angles each; collisions unchanged, all tests pass) | n/a | yes (rendered) | not done: how they look in the headset |
| Online play: codes and PINs, hosting and joining (real ENet connections on the loopback address, host plus three joiners in one process), PIN challenge (none / wrong / right), full world, leaving, host closing, finding a world by its code over UDP, avatars following head and hands, the Online page keypad | yes | n/a | **not done: two real headsets on a real Wi-Fi (broadcast discovery may be blocked by a router; typing the address is the fallback); latency; Quest network permissions** |
| Held-board feel: the beam solve against textbook beam formulas (two supports, cantilever), flexing while held (one end, two hands, swinging, sheet vs board), ringing and springback, stress limit, wrist droop (pure function and in the world), controller thump / rumble / silence, a dropped board rings | yes | yes (rendered, software GL) | **not done: whether the bend, droop and haptics feel right in the hands; the bend is exaggerated 6x and untuned** |
| Premade jigsaw and sander models in tool space (front toward -Z, shoe on Y = 0, own blade hidden), the modern hammer's face and claw where the tool strikes and pulls, hands drawn mostly transparent | yes | yes (rendered) | not done: how they look in the headset |
| End of a cut: the saw eases into and out of its guide with no jump (hand saw, circular saw, jigsaw; torn out of the cut too) | yes | n/a | **not done: whether it feels smooth by hand** |
| Cut quality (sharpness, feed rate, twist, burn), cut face looks, ragged pieces and splinters, sanding removes the fuzz, offcut support / pinching / tear-out on posts, the ground and in hand | yes | yes (face colours reasoned, not rendered) | not done |
| Cut line on the wood, snap to a pencil line (distance, angle, wobbly strokes, setting off), saw rail (alignment, sides, distance, stick and release) | yes | partly (rail rendered) | **not done: how the line and the rail feel in the hand** |
| Slots from a shallow circular saw cut (depth, width, one piece) | yes | n/a | **not done: making a real half-lap by hand** |
| Circular saw pitch and buzz under load, dust direction, hand saw effort | yes | n/a | **not done: whether it sounds and feels right** |
| Table saw: switch, fence, rip at 25 cm/s and fast, 75 / 25 mm split, kickback when crooked, too thick, not flat, set down upright stays | yes (boards moved by script) | partly (table saw rendered) | **not done: feeding a board by hand; I rendered the saw from one angle and saw the blade standing up out of the table, not from the operator side** |
| Frame winch (trigger from a metre away, crank by gripping the handle and turning it, either way): hook clips and follows, assembly = nailed pieces, flat check, 220 kg limit, raises at ~10 deg/s, stops, lowers, waits for hands, holds at 90 deg until the hook is taken off, then fixes the foot, relowers from upright, real nail joints survive | yes (hand and boards scripted) | partly (winch rendered) | **not done: any of it by hand. Reaching the hook to the frame, holding the trigger near the drum, how the swing looks, whether pieces nailed to the plates feel steady, and whether 5 deg/s is too slow or fast** |
| Racking: butt joints pinned (nails 25, screws 8 degrees), laps and parallel boards rigid; unbraced frame leans when pushed, braced stays square; winch stands a real nailed frame up, only the sole plate fixed; unbraced goes over, braced stands | yes (real joints and nails, shoved by script) | n/a | **not done: pushing a frame by hand. Whether 25 degrees looks and feels right, how the leaning frame looks, how violent the collapse is, and performance with a full wall of joints** |
| Rafter square (pitch, plumb cut at the end, birdsmouth geometry, refusals, B / Y and trigger by stub hand) | yes | partly (rafter square rendered) | **not done: using the square on a real rafter; whether the notch it marks cuts well with the saw** |
| Shared pieces online (three headsets, loopback): numbering, late join, host moves a piece, tool, joiner spawns from tablet (keeps its number), joiner grabs the host's piece and puts it down, delete from host and from a joiner, Clear all | yes (real ENet connections in one process; each headset has its own objects node) | n/a | **not done: two real headsets. Smoothness of the frozen copies over Wi-Fi, how a held piece feels when the host is across a room, bandwidth with a full yard of timber, and a cut piece vanishing for the others** |
| Bar clamp (opening steps, grip zone, grips two boards, ignores far ones, B / Y by hand); sheet nailed over a frame stays square; blade wear a fifth of before; flight log notes and the "Show recent events" button | yes | partly (clamp rendered) | **not done: using any of them by hand** |
| Save and load: pieces, cut shapes, sanding, marks, blade wear, nails and joints, sawdust through a file; slots, three rolling autosaves, the autosaver (skips unchanged and empty), broken and wrong-version files refused | yes (real files, headless) | partly (Worlds page rendered) | **not done: saving and loading a big build on the headset (time, the world settling afterwards), the autosave hitch on a Quest, and loose nuts and washers not being saved** |
| Worlds page, quick row (Save now, Again), toast, rail group gaps, title save time, host-only loading online | yes | partly (rendered) | **not done: pointing at it with the controller; whether the rail still fits and reads well on the headset** |
| Shared cuts and nails online (three headsets, loopback): cut halves with the right wood, a nail's piece, second piece and joint on every headset, driven deeper, a joiner's nail, pulling it out | yes | n/a | **not done: two real headsets over Wi-Fi** |
| Stair stringers (profile height and length, convex blocks, treads at five heights, cut, save and load, a weight dropped on a stair) | yes | not rendered | **not done: building and walking up a real stair** |
| Joint check speed: linear-time solver agrees with the old slow one on 300 random structures, 1000 joints in under 40 ms; fastener embed length cached and re-worked when driven or the second piece changes | yes | n/a | **not done: the frame rate of a full house on the Quest itself** |
| Full audit (m35): random play on seeds 1-8 (spawn, cut, nail, un-nail, delete, shove, save/load, clear; 3000 frames each), every catalogue item exercised in hand with trigger / B-Y / grip, the whole catalogue saved and loaded, spawn-and-clear leak check per item, rebound and resting-jitter audits | yes (headless; found and fixed a budget leak, freed-instance errors, pieces spawned inside each other being flung at 60-200 m/s) | n/a | **not done: any of it on the headset; the fuzz uses scripted hands, not real ones** |
| True-scale board bend, per-material bounce, support-damped ringing; spawn into clear space; speed limits | yes | n/a | **not done: how a real board looks and feels in the hand at true scale** |
| Surface-aware impacts, scrapes, footsteps by surface, wind and birds, saw cutting layer, new recordings present | yes (the right sound is chosen and played) | n/a | **not done: how any of it sounds. I cannot listen: levels, mix, loop points of wind and birds, and whether footsteps and scrapes are annoying are all untested by ear** |
| Nail gun fastener selector, bottomless magazine (80 shots across all types, loose fasteners left alone; finite magazine behind a switch) | yes | n/a | **not done: using them by hand** |

## Analysis pass (m16)
Run in this container, software-rendered (no headset): every catalogue entry (120) spawned into the real scene and settled (none fell through the floor, flew off, had no collider, a zero mass or a NaN position); six full spawn-everything / clear-all cycles with node count, object count and memory flat (no leak, object budget back to 0); per-item node and mesh counts ranked (the heaviest was 2.4 m rebar at 31 meshes, now merged to 2); the start sign and every tablet page rendered and read for overlapping or clipped text; a randomised cutting check (`tests/test_cut_fuzz.gd`: 400 random multi-slice cases conserve volume and space, 60 random jigsaw paths never create material) and a scan for missing resource paths, dead assets and stale feature references (none found). Frame rate on the Quest itself, and how any of it feels in the hand, are **not** measured.

## Second pass (m17)
After the safety, dust, wear, connector and bolt work: 153 catalogue entries all spawn and settle with no problems, six spawn-everything / clear-all cycles show flat node and memory counts (no leak), and the tablet's 13-button rail, the new Safety page and the start sign were re-rendered and read for clipped or overlapping text. **Not measured:** Quest frame rate (the dust field is one MultiMesh, but this is untested on the device), and how any of the new effects feel in the headset.

## Physics pass (m18)
Found and fixed by looking, not just adding: **tall stacks sank** (12 plywood sheets compressed to 70% because the default solver iterations are too few for a deep stack; 40 velocity steps fix it, found by sweeping the setting), **the tape measure pushed itself around** (its hook collided with its own case; fixed by moving the hook to the tools layer), **long pieces dropped supports from their contact list** (8 reported contacts is too few for a sheet on two blocks with a weight on it; now 24), **"Clear all" left cut pieces behind** with their object slots, and **a sleeping piece kept a stale list of what rests on it** (so a lifted weight still counted as load). All 155 catalogue items spawn and settle with nothing flying off, and repeated spawn/clear cycles keep the node count flat and the object budget at 0. Frame cost on the headset is still **not measured**: use Settings > Diagnostics > Physics stress test.
