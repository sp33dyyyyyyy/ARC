# Installing BUILT VR on a Meta Quest 3

The APK is **debug-signed** and arm64 only. It has not been tested on a physical headset by the developer tooling used here.

## One-time headset setup
1. Put the Quest 3 in **Developer Mode** (Meta Horizon phone app > Devices > Headset settings > Developer mode). A Meta developer account is required.
2. Connect the headset to a PC by USB-C and accept the "Allow USB debugging" prompt inside the headset.

## Install with adb
```
adb devices                          # headset should be listed as "device"
adb install -r BUILT-VR-m1a.apk
```
## Install with SideQuest
Open SideQuest, connect the headset, then drag the `.apk` onto the window (or use *Install APK from folder*).

## Launch
Apps > top-right dropdown > **Unknown Sources** > **BUILT VR**.

## Controls (this build)
| Input | Action |
|---|---|
| Grip (either hand) | Grab the nearest object within reach; release to let go / throw |
| Left stick | Move (head-relative); teleport instead if you switch Locomotion to Teleport in Settings |
| Right stick | Snap turn (30 degrees). While pointing at the tablet it scrolls the list instead |
| X (left controller) | Show / hide the spawner tablet on your left wrist (A on the right controller if left-handed) |
| Right trigger | Click on the tablet. Point the right controller at it (an orange line shows the aim) |
| Both stick clicks | Toggle performance stats |
| Two hands on one object | Carry heavy items more easily |
| Grip on a ladder / scaffold | Climb it (add the trigger to carry it instead) |
| Trigger + B / Y | Power tool reverse or depth (drill, impact driver, circular saw, router) |
| Desktop fallback | WASD move, mouse look, left mouse = grab, right mouse = trigger, F3 = stats, keys 1-7 spawn C16 4x2 / CLS 3x2 / 18 mm ply / saw / tape / pencil / level |

## The spawner tablet
The tablet floats above your left wrist (X shows or hides it). Point your right controller at it and pull the trigger to click; the right stick scrolls lists while you are pointing at it.
- **Rail on the left:** Timber, Sheets, Tools, Fasteners, Power, Bench, Access (ladders, scaffold), Saved (favourites), Recent, Search, Settings.
- **Timber and Sheets:** pick a material (CLS / C16 / C24, or Plywood / OSB / MDF) and then a size button. Changing material keeps your size.
- **Tools and the other pages** show cards with the name, size and weight. **Search** has an on-screen keyboard.
- **Detail pane:** a spinning 3D preview (drag it to turn it), name, material, density, size, mass, then length (-100 / +100 or 0.6 to 6.0 m), quantity (1 to 50) and a big **Spawn** button. Several pieces spawn as stacks four high; spawning stops at the object cap and says so.
- **Bottom bar:** Undo, Redo, **Delete: ON** (aim at an object and pull the trigger), **In hand** (spawn straight into your pointing hand), **Clear all** (asks first).
- **Settings:** locomotion, turning, seated, handedness, units, stress view, infinite batteries, move speed, **volume**, haptics, weight feel, cut speed, time of day, Low / Balanced / High graphics.

## The tools (Tools page) and equipment (Bench page)
Models are CC0 meshes; how they work is this project's own code.
- **Hand saw:** the blade rests on the wood and does not pass through it. Lay the teeth on the surface where you want the cut, blade upright, and push and pull (push cuts, pull barely does). That starts a **groove**; the saw sinks into it as the cut deepens, so keep pressing down gently ("Press the saw down into the cut" tells you when the teeth are above the bottom). Once a groove has started **the saw is locked into it**: it follows the groove even if your hand wobbles, and only comes out if you lift it straight up out of the cut, or **yank it sideways hard** (more than about 6 cm, or twisted more than about 28 degrees). The groove stays in the wood, and you can pick the same cut up again later by laying the saw back on it. The label by the handle shows progress ("Cutting 34%"). Cutting along the grain is slower. When it goes through you get two separate pieces that drop. **Cut speed** in Settings (default 2.5x; 1.0x is the slow "real" pace).
- **Tape measure (7.5 m / 25 ft):** hold the case, pull the hook with your other hand; a yellow blade with centimetre marks stretches between them. The reading shows at the hook and above the case, in metric or imperial. Trigger locks the blade; a released hook zips back.
- **Carpenter's pencil:** hold the trigger with the tip touching timber and move to draw. Marks stay on the wood and travel with each piece when you cut it.
- **Spirit level:** the bubble in the top slot moves to the high end; centred means level. Stand it upright and the end bubble shows plumb. The label shows the angle.
- **Workbench:** 1.8 m, 900 mm high, heavy (80 kg) with a lower shelf and a bench vice on the front left. Timber rests on it.
- **Sawhorse:** 750 mm trestle. Lay a bar across two of them and saw so the offcut can fall.

## Nails, screws and joints
- **Nails** (Fasteners page): stand a nail on the wood with its tip down, then hit the head **face-first** with the claw hammer. A good swing drives it about 10 mm, so a 75 mm nail goes in with 6 to 10 blows. A feather-light tap does nothing; a crooked blow (more than about 15 degrees off the nail) bends it, and a badly bent nail won't go further. Nails near an edge (under 6 mm) split the timber and hold half as well.
- **Pulling nails:** hold the hammer trigger with the claw on a nail head and lever the hammer away along the nail. The nail comes out as a loose nail you can use again.
- **Screws:** touch a screw head with the screwdriver tip and it jumps onto the magnetic bit. Press the screw square to the wood and **hold the trigger: it spins the screw in by itself** (half trigger = half speed) and stops with the head flush. Follow it down with your hand. Hold **B / Y** to reverse and back a screw out; it goes back on the bit. A screw started near an edge with no pilot hole splits the wood; a pilot hole (drill 45-90% of the screw's thickness) prevents that.
- **More screws and long lag screws (Fasteners page):** wood screws 3.0 x 25 mm, 4.0 x 40, chipboard 4.5 x 50, drywall 3.5 x 35, decking 5.0 x 60 and 5.0 x 80, framing 6.0 x 120, and hex-head **lag screws** 8 x 80, 10 x 120, 10 x 200, 12 x 200 and 12 x 300 mm (threaded, pointed, with a washer face under the head). Lags are for joining thick timber and need real torque: a **hand screwdriver won't pick them up**; use the **impact driver**, or a **drill fitted with the Hex socket driver bit** (Power page; the PH2 bit drives only ordinary screws). **Drill a pilot hole first** (about half the lag's thickness: a 6 mm bit for a 10 mm lag, 8 or 10 mm for a 12 mm lag): a lag forced in with no pilot hole holds about 40% less, and fat screws split wood within 1.5 x their thickness of an edge. A lag holds on the length that is actually inside the second piece (it can pass right through a stack of boards), and it joins the first piece it reaches.
- **Joints:** when a nail or screw goes through one piece and into another, the two are joined. **One fastener is a hinge** (the pieces can swing about it). **Two or more at least 30 mm apart make a rigid joint.** Strength depends on the fastener, how deep it is in the second piece (nails need about 8 x their thickness, screws 6 x), the wood (MDF is poor, plywood good), and damage. Embedded pieces can't be sawn: pull the fasteners first.
- **Failure:** a joint carries the weight of whatever would fall if it let go, including weights resting on it, and it breaks when overloaded: the physics then drops the shelf. Pieces you hold, or that sit on the ground, a bench or other supported pieces, count as supported. Moving fast adds load.
- **Test weights** (Bench page): 10, 25 and 50 kg steel blocks. **Settings > Stress view** puts a marker on every joint: green is fine, red is about to fail, with the load and capacity in newtons.
- Numbers are game approximations (see `RESEARCH.md`), not engineering data.

## Power tools (Power page)
Batteries: each tool carries an 18 V pack that drains while the trigger is pulled (a 2 Ah pack lasts about 12 minutes of full trigger). **Touch a held battery pack to the tool's battery** to swap them (the tool gets the pack's charge, the pack gets the tool's). Put a flat pack on the **charger** (1% a second). **Settings > Endless power** turns draining off.
- **Cordless drill/driver:** no bit to start with. Touch a bit's back end to the chuck, pointing the same way, and it loads; **grip the chuck with your free hand** to take it out. With a **twist bit** (3, 4, 6, 8, 10 mm) hold the trigger with the bit square to the wood to drill: a 6 mm bit drills about 14 mm a second in softwood, holes stay in the wood and can go right through, and you must follow the bit down with your hand. With the **PH2 driver bit** it drives screws like the screwdriver but at 8 turns a second; the **Hex socket driver bit** drives lag screws. A 10 mm twist bit is also available (pilot holes for 12 mm lags). B / Y reverses. The label above shows battery and bit.
- **Circular saw (190 mm):** rest the shoe on the wood, hold the trigger and wait for the blade to spin up (under half a second), then push forward along your line, starting at the board's edge. B / Y cycles the blade depth 20 / 40 / 65 mm; the depth must be at least the wood's thickness to part it. It follows its groove like the hand saw (yank hard sideways to tear it out). **It cannot be pushed through the wood faster than it cuts**: push too hard and the saw lags behind your hand and the label says "Too fast - ease off". If the blade comes out of the far side of a cut that is nearly done, that counts as finished. It will not cut backwards.

- **Jigsaw (curved cuts):** rest the shoe flat on the wood with the blade at your line (draw it with the pencil first), hold the trigger until the blade is up to speed, and push forward. **You steer by turning the saw**: it only cuts forwards and can't skate sideways, and **you cut as fast as you move it**. A dark line on the wood shows the cut so far. The cut parts the wood when you take it **from one edge to another**, or **all the way round a shape** back to where you started (that cuts the shape out, leaving a hole). Run out of the wood mid-board and nothing is cut ("did not part the wood"). A hard pull to the side tears the blade out and loses the cut. The blade is 120 mm long, so it handles wood up to about 118 mm (a 4x2 on its edge is fine). Pieces from a curved cut can be cut again with any saw.

- **Impact driver:** a compact driver with the bit already fitted; a magnetic tip picks screws up. Hold the trigger with the screw pressed square to the wood: it drives at 14 turns a second (the drill does 8). B / Y reverses. It also drives lag screws.
- **Nail gun (60-nail magazine, starts with 30 x 75 mm):** press the nose square against the wood (within about 35 degrees) and pull the trigger: one nail, driven flush, and it joins the pieces like a hammered one (strength rules are the same). It won't fire in the air, and kicks back when it does. **Touch loose nails to the magazine on its side to reload** (an empty magazine takes any nail; otherwise only the same kind).
- **Angle grinder:** spin it up and touch the disc to a **nail or screw sticking out of the wood**: sparks fly and it cuts the fastener off flush in about 0.6 s (screws take longer), which also removes the joint it made. It throws sparks off steel (scaffold, the straight ladder) too. It is not for timber.
- **Orbital sander:** rest the pad flat on timber and move it about with the trigger held (it needs a steady pace, not a hold-still): the wood gets smoother, paler and less rough, up to 100%. Sanding stays on a piece through cuts.
- **Router:** rest the base plate flat, spin the bit up (half a second) and move it about: it routs a 6 mm wide groove along your hand's path, 3, 6 or 9 mm deep (B / Y). The dark line on the wood shows the path; the groove is cut when the bit leaves the wood or you let go of the trigger. It moves slowly (about 0.1 m/s), so a harder push only makes it lag. The grooved board is a real shape: you can saw it afterwards, and you can route a groove all the way round (it leaves an island). It won't go deeper than the wood is thick minus 3 mm.


## Concrete (Masonry page)
Four ready-mixed buckets that **stay soft for different times**: **rapid-set 15 s, fast-set 20 s, standard 30 s, slow-set 40 s**. The mix **stays workable in the bucket for as long as you like**: the bucket's label shows its set time ("sets 30 s after pouring"). The clock starts when you pour it into a mould, and the mould's label then counts down.
- **Pouring:** pick up a **concrete mould** (800 x 500 x 120 mm timber formwork, holds 48 litres, about three buckets), carry a bucket to it and tip the bucket over the mould: the concrete runs in until the bucket is empty or the mould is full. The first pour starts the clock; if you pour a quicker mix on top, the slab sets when that batch would have set. Buckets are open on top (no invisible shell around them), so you can reach in and tip them freely.
- **Soft concrete** is dark and glossy and gets paler and duller as it cures. Things you put in it (a brick, a test weight, a post) are slowed right down and sink gently.
- **When it sets**, whatever is in the concrete is fixed there for good (it can't be picked out), and the mould keeps the slab. Something resting on the mould but not in the concrete is not fixed.

## Holding, planing, carting, plasterboard and roofing
- **G-clamp (Tools page):** let it go with its jaws round one or two pieces and it grips them (two pieces are held together exactly as they are; one piece or the bench is held to the clamp). Pick the clamp up to let go. The clamp stays on until you do.
- **Bench vice:** the vice on the workbench now works. Let a piece of wood go with part of it between the jaws (the dark block at the front left of the bench) and the vice grips it; pick the wood up to release it.
- **Hand plane (Tools page):** hold the trigger with the sole flat on timber and push it forward: every 7 cm it takes a shaving about 0.8 mm thick, so the wood gets thinner, smoother and paler (like the sander). Pencil lines stay on the wood.
- **Mitre saw (Power page):** put it on the bench, lay timber on the table against the fence, and with your hand on the handle (without gripping it) pull the trigger: the blade spins up, comes down and cuts at the angle it is set to. **B / Y steps the angle** through 0, 15, 22.5, 30 and 45 degrees, left and right. Cuts wood up to 24 cm wide and 11 cm deep; wider says so and is left alone. It is mains powered, so no battery. You can also pick the saw up and use the trigger of the hand holding it.
- **Tool cart and hand truck (Bench page):** load them up, grab and pull. They stay on the ground and roll after your hand however heavy the load is (the load does not count against your hand).
- **Rebar (Masonry page, 1.2 m and 2.4 m):** lay bars in a concrete mould while the concrete is soft. When the slab sets they are cast in, and a slab with two or more bars says "reinforced".
- **Plasterboard (12 mm, also 9 and 15), roof tiles and roofing felt (Sheets page):** plasterboard is 24 kg a sheet, sawable, holds screws poorly and cannot be stood on; use the new **3.5 x 35 mm drywall screw** (Fasteners page). **Roof tiles** (4.4 kg each) snap onto rafters like sheathing does, **felt** comes in a 5 m roll (soft, sawable). Roofing: build rafters, lay felt, set tiles on them.

## Access: ladders and scaffolding (Access page)
- **Climbing:** **grip a standing ladder or scaffold to climb it** and pull yourself up hand over hand (move a gripping hand down and you rise; both hands share the work). Let go and you drop straight down unless there is something to stand on. **Hold the trigger while you grip** to pick the thing up and carry it instead. A ladder or scaffold section that is left standing still freezes in place, so it never slides while you climb; picking it up frees it.
- **Standing on things:** a probe under your head finds the flat top of a deck, board, sheet or stepladder platform within 50 cm of your feet and lifts you onto it (so lay boards and sheets as a floor and walk on them). Step off the edge and you fall to whatever is below. Held or fast-moving pieces don't count.
- **Stepladders (1.3 m and 1.7 m)** and a **straight ladder (2.1 m)**: Poly Haven CC0 models. The straight ladder appears leaning back and standing still; pick it up, stand it where you want it and let go.
- **Scaffold section (1.2 x 0.7 x 2.0 m, 32 kg):** self-standing frame with ladder rungs on both ends and deck ledges every 0.5 m. **Let one go just above another and it snaps on and locks**; let a **scaffold deck** go over a ledge and it snaps into place and locks. Pick a locked piece up to pull it free (everything joined to it comes loose). Climb the rungs and step onto a deck at the top.
- **Tie-off strap:** touch its hook to the first thing (a ladder) and pull the trigger, touch the second thing (the scaffold) and pull again: an orange strap ties them together with a rigid joint, so they move as one and the ladder cannot slide off. To cut a strap, pull the trigger with the hook at one of its ends while the strap tool is idle.

## Safety kit, dust and noise (Safety page)
There is no injury or death: hazards are things you feel, and each has a piece of kit that cuts it down. **Putting kit on:** pick it up and bring it to your head (a hard hat, goggles, ear defenders or dust mask); **gloves** go on when you bring them to your other hand. **Taking off:** reach up to your head with an empty hand and grip (the last item comes off into that hand); to remove gloves, grip with an empty hand next to your other hand. The tablet's top line shows what you are wearing and gives short messages.
- **Dust mask (dust):** cutting, sanding and sweeping put dust in the air near your face and it hazes your view in tan; it clears slowly. A mask lets about 8% through. Sanding is the dustiest job.
- **Ear defenders (noise):** running saws, the grinder, router, nailer and drills near your head slowly muffle your hearing (a gentle low-pass filter, never below 2.2 kHz); it recovers in under a minute. Defenders cut it to a quarter.
- **Goggles (flash):** grinder sparks close to your face white you out for a moment; goggles reduce that to almost nothing.
- **Gloves (splinters and kickback):** gripping rough, unsanded timber bare-handed gives a splinter (a sting in the hand and a message; sand the wood or wear gloves). If you force the circular saw through wood (about 2.4 times faster than it can cut for a quarter of a second) the blade binds, **kicks back**, and throws the saw out of the cut with a jolt to your hand (gloves halve it).
- **Hard hat (knocks):** a timber falling or thrown onto your head gives a dark flash and a thump; the hat turns it into a clonk.
- **Sawdust:** every cut, shave or plane drops the wood that became dust on the floor under it, shown as cream piles (a whole workshop of piles is one draw call). The **yard broom** (Safety page) clears them: brush the head along the floor. Sweeping stirs dust into the air: wear the mask.

## Blade and bit wear (Power and Tools pages)
Saw blades and drill bits dull as they cut and then work slower (never below 30% of full speed): the **circular saw** needs a slower push, the **jigsaw** bogs down if pushed too fast ("Dull blade - ease off") and its cut does not move on, the **mitre saw** chops more slowly, the **hand saw** cuts slower per stroke, and a blunt **drill bit** drills slower (the drill's label says "blunt bit"). The label on each saw shows "Blade 85%". **Powered saws:** hold a **spare blade** (circular, jigsaw or mitre, Power page) to the saw's blade to swap, and the old blade becomes a spare that keeps its wear. **Hand saw and bits:** rub the **sharpening stone** (Tools page) along the hand saw's teeth, or against a drill bit (in the chuck or loose), about a quarter of the wear a second. A new circular blade lasts about 8 m of cut; a bit about 800 mm of drilling.

## Steel connectors (Fasteners page)
**Joist hanger, angle bracket, restraint strap and gusset plate**: 2 mm galvanised plates you nail through. The nails are pre-punched (no splitting) and join the plate to the timber behind it; a connector nailed to two pieces carries load between them through the normal joint system (more nails, more strength). Set a joist end in the hanger with the wings flat on the beam and nail the wings into the beam and the sides into the joist. Connectors are not sawable and can be painted.

## Bolts, nuts, washers and the ratchet (Fasteners and Tools pages)
**Hex bolts M6 x 80, M8 x 100, M10 x 120 and M10 x 180**, **M6 / M8 / M10 nuts and washers**, and the **ratchet and socket set** (3 turns a second) and **combination spanner** (1.2 turns a second).
1. **Drill a clearance hole** through every piece (the bolt's thickness, up to 2.5 mm wider: a 10 mm bit for an M10; there is now a 10 mm bit). Drill straight, from the same side.
2. **Push the bolt in** (hold it tip-first at the hole mouth, pointing along it): it slides along the hole at about 9 cm a second and stops at the first piece that has not been drilled (drill it and the bolt carries on). A bolt with no nut is only a pin.
3. **Put the washer on, then the nut**, by holding them at the free end of the bolt. The bolt has to show more than the nut's thickness, so use a longer bolt (an M8 x 100 through two 4x2s is too short for a nut and says so).
4. **Tighten** with the ratchet: put its head on the nut (square to the bolt) and hold the trigger. Six turns is tight and the label says "Tight"; **more than ten turns strips the thread**. A nut with no washer bites into the wood and holds 30% less. B / Y loosens; backing the nut right off drops it, then the washer comes off the same way, and with the socket over a bolt head and no nut B / Y draws the bolt out.
A tightened through-bolt holds against the pieces pulling apart as well as sideways; two bolts a hand apart make a rigid joint.

## Paint (Tools page)
**Paint tins** (white, red, blue, green, yellow, black; 5 litres, about 20 dips) and the **paint roller**. Dip the roller's sleeve into the tin to load it, then **hold the trigger and roll it over a piece**: every piece you roll over (timber, sheets, bricks, steel connectors) gets a coat in proportion to the area covered (a full load covers about a third of a square metre; one coat is a roller's width across the whole surface). A second colour over a first mixes with it. Paint stays on through cuts and sanding. **Overload it**: a freshly dipped roller (more than 80% load) on a vertical surface leaves **drip streaks** running down, up to 14 on a piece; roll it off on a flat surface first, or dip lightly, to avoid them.

## Physics feel
- **Stacks stand.** The solver now does 40 velocity iterations and 6 position iterations a step (it was 10 and 2): twelve sheets of plywood used to sink to 70% of their height and a brick wall slumped by several centimetres; now they stay put. Sleeping bodies cost nothing, so a settled workshop is cheap.
- **Materials grip and bounce differently.** One shared physics material per kind of stuff: brick, aircrete and insulation are rough and dead, steel and tile ring and bounce a little, insulation does not bounce at all.
- **Two hands carry a board properly.** A long piece held in two hands lines up with the line between your hands and swings round on them (raise one hand and that end goes up; twist both and it rolls) instead of averaging your two hand poses.
- **Joints flex, creak and creep.** A nailed joint racks about 1.6 degrees at full load (screws 0.7, lags 0.4, a tight bolt 0.25, a loose one 1.0), so frames sway and recover. Above 70% of a joint's strength it **creaks** and creeps; at 100% it holds a second or two before it lets go, a big overload fails at once, and below 70% it recovers. A shock or a yank loads a joint extra (from the measured acceleration of the pieces, up to 2.5 times), so a board that would hold still can fail when you jerk it.
- **Beams bend and snap.** A long board or sheet resting on two supports sags under its own weight and whatever sits on it (simple-beam formulas from the material's stiffness: a 100 kg weight in the middle of a 2.4 m 4x2 laid flat sags about 28 mm, on edge about 6 mm), the drawn mesh bends to match, and a piece whose bending stress passes its strength **snaps across the middle**. A board lying flat on the ground, a short piece or a piece on supports closer than 30 cm does not bend. Things resting on a beam are treated as if they sat at midspan (so off-centre loads are judged a little harshly). The collision shape stays straight, so the sag is a visual of a few centimetres. Mineral wool, PIR and felt **squash** under what is on them and spring back.
- **Rope (Tools page):** 3 m made of twelve segments joined by pin joints (one object slot, twelve physics bodies: use it sparingly). Grab any part; hold an end and pull the trigger while it touches something to **tie** it there (a knot shows); pull the trigger on a tied end to untie. Hang a weight from scaffold, sling a load, lash two things together. It stretches about 10% under a 20 kg weight.
- **Frame-rate budget.** If the smoothed frame rate stays under 85% of 72 for two seconds the game steps to level 1 (bodies that have been still for 1.5 s are put to sleep sooner), and under that again to level 2 (joint and beam checks run half as often); it steps back when the frame rate recovers.
- **Settings > Diagnostics:** **Physics stress test** builds a brick wall, a 12-sheet stack and a pile of 30 timber bars three metres in front of you, runs 12 s measuring frame rate and physics time, shows the numbers (frame rate average and minimum, physics milliseconds, bodies asleep, budget level) and tidies it away. **Save debug log** writes the last 200 events (cuts, joint failures, beam snaps, kickback, messages, stress results) and a snapshot of the world to `user://flight_log.txt`. Run the test in the headset and send me those numbers: it is the first real measurement of what all this costs on the Quest.
- **Clear all** now also removes pieces that came from cuts and beam snaps, and the sawdust.

## What the nail gun fires, and changing bits
- **Nail gun:** **B / Y** changes what it fires: 50 or 75 mm nails, or collated screws (3.5 x 35 drywall, 4.0 x 40 wood, 5.0 x 60 decking). Each type has its own magazine and keeps its rounds when you switch away; the label shows what it fires and what else it holds. Touch loose nails or screws of the type you are on to the magazine to load them (a different type says to press B / Y first); lags and bolts do not fit. A screw takes about twice as long as a nail between shots and goes in flush, turned.
- **Drill bit case (Power page):** seven slots (3, 4, 6, 8, 10 mm twist, PH2, hex socket). Hold the drill over it pointing down and touch the chuck to the top of a bit: it swaps into the chuck and the old bit goes back to its own slot with its wear. A loose bit touched to its own empty slot stows itself.

## Framing (Settings > Framing snap, on by default)
Let a piece of timber go near another and it lines up the way a carpenter would place it, and a **temporary tack** holds it there until you nail or screw it (the real joint replaces the tack) or pick it up. Turn it off in Settings if it gets in the way; **Stud spacing** (300 / 400 / 500 / 600 mm) sets the pitch.
- **Studs, joists, noggins:** a bar crossways to another with its end within 7 cm of the other's face snaps square against that face, centred, at the stud spacing along the plate (measured from its start; it goes flush with the far end if you are close to it).
- **Rafters:** a bar tilted 15 to 60 degrees with its lower end on a horizontal plate snaps to the nearest standard pitch (25, 30, 35, 40 or 45 degrees), square to the plate, its foot resting on the plate's top face.
- **Sheathing:** a sheet (plywood, OSB, MDF) let go within 5 cm of a stud's face, over it, lies flat against the face and squares up to it.
- The tack is rigid but not strong: it is there so a frame stands while you fasten it. Nails and screws make the real, load-rated joints.

## Sound
Real recorded sound effects (CC0, see `assets/audio/README.md`), with several variations of each impact so repeated knocks don't sound identical: knocks and thuds when things hit (louder and lower for heavy pieces, a ring for metal, a dull thud for insulation, a clink for bricks), hammer blows, a real hand-saw rasp that follows your stroke, drill, screwdriver and impact driver whine that follows the trigger, separate circular saw, jigsaw, angle grinder, sander and router motors, a crack when a cut parts, a thwack for the nail gun, a ratchet for the tie-off strap, squelches for mortar, a scratch from the trowel and pencil, a click on the tablet and tape lock, a clunk when a battery or scaffold piece locks, and a beep when a battery finishes charging. At most 12 sounds play at once. **Settings > Volume** sets the master level.

## Masonry and insulation (Masonry page, and mineral wool / PIR on the Sheets page)
- **Brick (215 x 102.5 x 65 mm, 2.6 kg)** and **aircrete block (440 x 215 x 100 mm, 6.6 kg)** spawn in stacks. Dry-stacked they just sit by friction. Bricks cannot be sawn or nailed; aircrete blocks can be sawn with the hand saw.
- **Laying:** fill a **mortar bucket** (it starts full: about 12 trowelfuls; tip a **mortar bag** over it to refill, four buckets to a bag), dip the **trowel** blade in the bucket and pull the trigger to load it (a grey blob of mortar shows on the blade while it is loaded), then pull the trigger with the blade just above **any face** of a brick or block (top, end or side) to lay a bed of mortar on that face. The mortar **starts drying the moment it is laid**: it is wet for about 30 s (it darkens, then pales as it dries). Let a brick go against a wet bed within that time: it **snaps on**, squared to the course (half-brick bond on top faces, in line on side faces), on a 10 mm joint, and is **rigidly bonded** to the unit it touches, so the wall holds together. A bed that has dried is no use; lay a fresh one. Pick the brick up to break the bond.
- **Easier bonding:** the snap reaches about 16 cm and is forgiving about how the brick is tilted. While you hold a brick near a wet bed, a **green ghost** shows exactly where it will go. **Dip the base of a brick into the mortar bucket** (face it downwards, lower it below the mortar) and it picks up its own bed, using about a trowelful; then set it on the wall within 30 s and it bonds to the brick it touches. A brick that is let go near others but does not bond tells you why above it ("No wet mortar here" or "That mortar has dried"). Each laid brick is held by **one** bond, so a wall is a tree of bonds and does not shake itself apart. Bricks also bond to a **set concrete slab** (trowel mortar on the slab first, or dip the brick).
- **Insulation (Sheets page):** **mineral wool batt** (1200 x 600, 50 / 100 / 150 mm) and **PIR board** (2400 x 1200, 25 / 50 / 75 / 100 mm). They are very light, soft (you cannot stand on them, they thud quietly), hold almost nothing nailed to them, and saw easily.

## Rebuilding from source
```
bash built-vr/tools/setup_toolchain.sh   # Godot 4.4.1, Android SDK, export templates, JDK 17, Meta OpenXR plugin
bash built-vr/tools/build_apk.sh dist/BUILT-VR.apk
bash built-vr/tests/run.sh               # headless unit tests
```
