extends RefCounted
## Through-bolts: clearance holes, sliding in, washer and nut, tightening with the ratchet and spanner, stripping,
## removal, and the effect on joint strength.

class StubHand extends Node3D:
	var trig := 1.0
	var rev := false
	func _ready() -> void:
		add_to_group("hands")
	func pulse(_a: float, _s: float) -> void:
		pass
	func trigger_value() -> float:
		return trig
	func reverse_pressed() -> bool:
		return rev

var _tree: SceneTree

func _flat(at: Vector3, len_mm: float) -> Grabbable:       # a 4x2 flat: 47 mm thick, 100 wide (x), long along z
	var b := TimberFactory.build("c16", "4x2", len_mm)
	b.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), at)
	b.freeze = true
	_tree.root.add_child(b)
	return b

## Drill a hole straight down through whatever is at (x, z): hand-made hole records like the drill makes.
func _hole(piece: Grabbable, x: float, z: float, dia: float, depth_mm: float) -> void:
	var top := piece.to_local(Vector3(x, piece.global_position.y + 0.0235, z))
	var down := (piece.global_basis.transposed() * Vector3.DOWN).normalized()
	var h := Holes.create(piece, top, down, dia)
	h["depth_mm"] = depth_mm
	h["through"] = depth_mm >= 47.0 - 0.01

func _bolt_above(id: String, x: float, z: float, y_tip: float) -> FastenerItem:
	var it := FastenerItem.build(id)
	_tree.root.add_child(it)
	it.freeze = true
	it.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), Vector3(x, y_tip + it.length_m() * 0.5, z))
	return it

func _settle(mgr: StructureManager, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		mgr._physics_process(0.05)
		t += 0.05

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Embedded.registry.clear()
	Settings.set_value("battery_infinite", true)
	var mgr := StructureManager.new()
	_tree.root.add_child(mgr)

	# ---------------- catalogue and models
	for id in ["bolt_m6x80", "bolt_m8x100", "bolt_m10x120", "bolt_m10x180"]:
		var spec := FastenerSpec.get_spec(id)
		T.eq(spec["kind"], "bolt", "%s is a bolt" % id)
		var m := FastenerModel.build(spec)
		T.truthy(m.get_child_count() >= 3, "%s builds a hex-head model" % id)
		m.free()
		T.truthy(ItemDB.catalogue_entry("fastener:" + id).size() > 0, "%s is on the Fasteners page" % id)
	for sz in [6, 8, 10]:
		T.truthy(ItemDB.catalogue_entry("tool:nut_m%d" % sz).size() > 0 and ItemDB.catalogue_entry("tool:washer_m%d" % sz).size() > 0, "M%d nut and washer are catalogued" % sz)
		var hw_nut := ToolFactory.build("nut_m%d" % sz)
		var hw_wash := ToolFactory.build("washer_m%d" % sz)
		T.truthy(hw_nut is Hardware and hw_wash is Hardware, "M%d nut and washer build" % sz)
		hw_nut.free()
		hw_wash.free()
	var tr := ToolFactory.build("ratchet")
	var ts := ToolFactory.build("spanner")
	T.truthy(tr is Wrench and ts is Wrench, "the ratchet and spanner build")
	T.near(tr.rps, 3.0, 1e-9, "the ratchet turns 3 times a second")
	T.near(ts.rps, 1.2, 1e-9, "the spanner is slower")
	tr.free()
	ts.free()
	T.truthy(FastenerSpec.embed_fraction(FastenerSpec.get_spec("bolt_m8x100"), 20.0) >= 1.0, "a bolt counts as fully held with a grip in the second piece")

	# ---------------- holes: clearance only
	var a := _flat(Vector3(0, 0.0235, 0), 600.0)
	var b := _flat(Vector3(0, 0.0235 + 0.047, 0), 600.0)      # on top of a: a 94 mm stack, b on top
	var top_y := 0.094
	# an undrilled stack: there is no drill, so the bolt bores its own clearance hole through both boards
	var spec8 := FastenerSpec.get_spec("bolt_m10x120")
	var c0 := _flat(Vector3(10, 0.0235, 0), 600.0)
	var d0 := _flat(Vector3(10, 0.0235 + 0.047, 0), 600.0)
	var loose := _bolt_above("bolt_m10x120", 10.0, 0.0, top_y + 0.001)
	loose.freeze = false
	var bored: Embedded = Bolts.try_insert(loose)
	T.truthy(bored != null, "a bolt pressed against undrilled wood bores its own hole")
	T.eq(Holes.list(d0).size(), 1, "a hole is made in the top board")
	T.eq(Holes.list(c0).size(), 1, "and in the one under it")
	T.near(float(Holes.list(d0)[0]["diameter_mm"]), 10.5, 0.01, "half a millimetre wider than the bolt")
	T.truthy(bored.limit_mm >= 119.0, "so it can go all the way through (%f)" % bored.limit_mm)
	_settle(mgr, 2.0)
	T.truthy(mgr.conn_between(d0, c0) != null, "and it joins the two boards")
	bored.destroy()
	for n in [c0, d0]:
		n.free()
	# holes: too small, right, too big
	_hole(b, 0.0, -0.2, 8.0, 47.0)      # too small for an M10
	_hole(b, 0.0, 0.0, 10.0, 47.0)      # exact is fine
	_hole(b, 0.0, 0.2, 14.0, 47.0)      # too loose
	var up_local := b.to_local(Vector3(0.0, top_y, 0.0))
	var down_local := (b.global_basis.transposed() * Vector3.DOWN).normalized()
	T.truthy(Bolts.hole_for(b, b.to_local(Vector3(0, top_y, -0.2)), down_local, 10.0).is_empty(), "an 8 mm hole is too small for an M10 bolt")
	T.truthy(not Bolts.hole_for(b, up_local, down_local, 10.0).is_empty(), "a 10 mm hole takes an M10 bolt")
	T.truthy(Bolts.hole_for(b, b.to_local(Vector3(0, top_y, 0.2)), down_local, 10.0).is_empty(), "a 14 mm hole is too sloppy")
	T.truthy(not Bolts.hole_for(b, b.to_local(Vector3(0.003, top_y, 0.0)), down_local, 10.0).is_empty(), "a bolt within 4 mm of the hole mouth still finds it")
	T.truthy(Bolts.hole_for(b, b.to_local(Vector3(0.02, top_y, 0.0)), down_local, 10.0).is_empty(), "but 2 cm away it does not")
	T.truthy(Bolts.hole_for(b, up_local, (b.global_basis.transposed() * Vector3(0.5, -1, 0)).normalized(), 10.0).is_empty(), "or at a steep angle")

	# only the top board is drilled by hand: the bolt bores the board under it
	var bolt1 := _bolt_above("bolt_m10x120", 0.0, 0.0, top_y + 0.001)
	bolt1.freeze = false
	var rec: Embedded = Bolts.try_insert(bolt1)
	T.truthy(rec != null, "a bolt aimed into the hole slides in")
	T.eq(bolt1.is_inside_tree(), false, "the loose bolt leaves the world")
	T.truthy(rec.limit_mm >= 119.0, "it carries on through the board under it (%f)" % rec.limit_mm)
	_settle(mgr, 2.0)
	T.truthy(rec.depth_mm >= 119.0, "and slides on through (%f mm)" % rec.depth_mm)
	T.near(rec.stack_mm, 94.0, 2.5, "the stack it passes through is 94 mm (%f)" % rec.stack_mm)
	T.truthy(mgr.conn_between(b, a) != null, "it now joins the two boards")
	var pin: float = mgr.conn_between(b, a).capacity_n
	T.near(pin, 0.0, 1e-9, "with no nut a vertical bolt holds nothing against the boards pulling apart along it (%f)" % pin)
	T.near(rec.spec["withdrawal_n"], 0.0, 1e-6, "but it holds nothing against pulling apart")
	T.near(Bolts.exposed_mm(rec), 26.0, 2.5, "26 mm of bolt shows below")
	T.truthy(Bolts.status(rec).contains("nut"), "and it says put a nut on: %s" % Bolts.status(rec))

	# ---------------- washers and nuts
	var end_pt := Bolts.point_at_mm(rec, rec.stack_mm + 12.0)
	T.truthy(Bolts.nearest_end(end_pt, Bolts.FIT_REACH) == rec, "the free end is found")
	T.truthy(Bolts.nearest_end(end_pt + Vector3(0, 0, 0.3), Bolts.FIT_REACH) == null, "and not from across the room")
	var wrong := Hardware.build("nut", 8)
	_tree.root.add_child(wrong)
	wrong.freeze = true
	wrong.global_position = end_pt
	T.truthy(Bolts.fit(rec, "nut", 8.0).contains("wrong size"), "an M8 nut does not go on an M10 bolt")
	wrong.free()
	T.truthy(Bolts.fit(rec, "nut", 10.0) == "", "an M10 nut goes on (hand tight)")
	T.eq(rec.has_nut, true, "the record has a nut")
	T.near(rec.nut_turns, 0.3, 1e-9, "run on by hand")
	T.truthy(Bolts.fit(rec, "nut", 10.0).contains("Already"), "only one nut")
	T.truthy(Bolts.fit(rec, "washer", 10.0).contains("before the nut"), "a washer cannot go on after the nut")
	T.eq(Bolts.turn_nut(rec, -1.0, _tree.root), "Nut off", "backing the nut off drops it")
	T.eq(rec.has_nut, false, "no nut again")
	var dropped := _tree.get_nodes_in_group("hardware")
	T.eq(dropped.size(), 1, "the nut is an item again")
	for n in dropped:
		n.free()
	T.truthy(Bolts.fit(rec, "washer", 10.0) == "", "the washer goes on first")
	T.near(Bolts.exposed_mm(rec), 26.0 - Bolts.WASHER_T, 2.5, "the washer takes 1.6 mm of the bolt")
	T.truthy(Bolts.fit(rec, "nut", 10.0) == "", "then the nut")
	# a bolt too short for a nut
	var short_stack := _flat(Vector3(4, 0.0235, 0), 400.0)
	var short_top := _flat(Vector3(4, 0.0235 + 0.047, 0), 400.0)
	_hole(short_top, 4.0, 0.0, 10.0, 47.0)
	_hole(short_stack, 4.0, 0.0, 10.0, 47.0)
	var sb := _bolt_above("bolt_m8x100", 4.0, 0.0, 0.094 + 0.001)    # an M8 x 100 through 94 mm leaves 6 mm
	sb.freeze = false
	_hole(short_top, 4.0, 0.0, 8.0, 47.0)
	_hole(short_stack, 4.0, 0.0, 8.0, 47.0)
	var sbrec: Embedded = Bolts.try_insert(sb)
	T.truthy(sbrec != null, "the short bolt goes in")
	_settle(mgr, 3.0)
	var short_msg := Bolts.fit(sbrec, "nut", 8.0)
	T.truthy(short_msg.contains("too short"), "a 6 mm stub cannot take a nut: %s" % short_msg)
	sbrec.destroy()
	short_stack.free()
	short_top.free()

	# ---------------- tightening
	var ratchet: Wrench = ToolFactory.build("ratchet")
	ratchet.freeze = true
	_tree.root.add_child(ratchet)
	var hand := StubHand.new()
	_tree.root.add_child(hand)
	ratchet.grab(hand)
	ratchet.freeze = true
	var nut_world := Bolts.point_at_mm(rec, Bolts.nut_at_mm(rec))
	# the ratchet points straight up the bolt from below with its head on the nut
	ratchet.global_transform = Transform3D(Basis.looking_at(Vector3.UP, Vector3.RIGHT), nut_world + Vector3(0, -0.2, 0) * 0.0)
	ratchet.global_position = nut_world - ratchet.global_basis * Vector3(0, 0, -0.2)
	T.truthy(ratchet.head_world().distance_to(nut_world) < 0.005, "the ratchet head sits on the nut")
	var t0 := rec.nut_turns
	var msg := ratchet.turn_step(1.0, false, _tree.root)
	T.near(rec.nut_turns, t0 + 1.0, 1e-9, "one turn tightens the nut one turn")
	T.truthy(msg.contains("Nut"), "and says how far: %s" % msg)
	var cap_loose: float = mgr.conn_between(b, a).capacity_n
	T.truthy(cap_loose > 0.0, "once a nut is on, even hand tight, the bolt holds something (%f N)" % cap_loose)
	var pull_loose: float = rec.spec["withdrawal_n"]
	ratchet.turn_step(3.0, false, _tree.root)
	T.truthy(rec.spec["withdrawal_n"] > pull_loose, "tighter holds harder against pulling apart")
	ratchet.turn_step(2.0, false, _tree.root)
	T.eq(Bolts.status(rec), "Tight", "six turns is tight")
	T.near(rec.quality, 0.7 * 0.0 + 1.0, 1e-9, "with a washer there is no penalty")
	var cap_tight: float = mgr.conn_between(b, a).capacity_n
	T.truthy(cap_tight > cap_loose, "the joint is stronger when tight (%f vs %f N)" % [cap_tight, cap_loose])
	# a ratchet away from the nut does nothing
	var away := ratchet.global_position
	ratchet.global_position += Vector3(0.3, 0, 0)
	T.eq(ratchet.turn_step(1.0, false, _tree.root), "", "a ratchet that is not on the nut does nothing")
	ratchet.global_position = away
	# crooked
	var good := ratchet.global_transform
	ratchet.global_transform = Transform3D(good.basis.rotated(Vector3.RIGHT, deg_to_rad(60.0)), good.origin)
	T.truthy(ratchet.head_world().distance_to(nut_world) > 0.04 or ratchet.turn_step(1.0, false, _tree.root) == "", "and neither does a crooked one")
	ratchet.global_transform = good
	# over-tightening strips the thread
	var before_strip := rec.nut_turns
	ratchet.turn_step(5.0, false, _tree.root)
	T.eq(rec.stripped, true, "too many turns strips the thread")
	T.truthy(Bolts.status(rec).contains("stripped"), "and it says so: %s" % Bolts.status(rec))
	T.truthy(rec.quality < 1.0, "a stripped nut holds worse (%f)" % rec.quality)
	T.truthy(before_strip < Bolts.STRIP_TURNS, "(it was tight before)")
	# via the trigger on the real physics path
	ratchet.release(hand)
	rec.stripped = false
	rec.nut_turns = 0.5
	Bolts.refresh(rec)
	ratchet.grab(hand)
	ratchet.freeze = true
	ratchet.global_transform = good
	hand.trig = 1.0
	hand.rev = false
	ratchet._physics_process(0.1)
	T.near(rec.nut_turns, 0.5 + 0.1 * 3.0, 1e-6, "holding the trigger for 0.1 s turns the nut 0.3 turns")
	hand.rev = true
	ratchet._physics_process(0.1)
	T.near(rec.nut_turns, 0.5, 1e-6, "B / Y turns it back")
	hand.trig = 0.0
	ratchet._physics_process(0.5)
	T.near(rec.nut_turns, 0.5, 1e-6, "without the trigger nothing turns")
	# the spanner is slower
	var spanner: Wrench = ToolFactory.build("spanner")
	spanner.freeze = true
	_tree.root.add_child(spanner)
	spanner.global_transform = Transform3D(Basis.looking_at(Vector3.UP, Vector3.RIGHT), Vector3.ZERO)
	spanner.global_position = nut_world - spanner.global_basis * Vector3(0, 0, -0.17)
	var turns0 := rec.nut_turns
	spanner.turn_step(spanner.rps * 1.0, false, _tree.root)
	T.near(rec.nut_turns - turns0, 1.2, 1e-6, "the spanner turns 1.2 times a second")
	spanner.free()

	# ---------------- without a washer the nut bites
	rec.nut_turns = Bolts.TURNS_TO_TIGHT
	rec.has_washer = false
	Bolts._refresh_hardware(rec)
	Bolts.refresh(rec)
	T.near(rec.quality, 0.7, 1e-9, "no washer: the nut bites into the wood and holds 30% less")
	rec.has_washer = true
	Bolts.refresh(rec)

	# ---------------- loosening off the nut and removing the bolt
	ratchet.release(hand)
	hand.rev = true
	hand.trig = 1.0
	ratchet.grab(hand)
	ratchet.freeze = true
	ratchet.global_transform = good
	rec.nut_turns = 0.4
	Bolts.refresh(rec)
	ratchet._physics_process(0.2)
	T.eq(rec.has_nut, false, "backed right off, the nut comes off")
	T.eq(_tree.get_nodes_in_group("hardware").size(), 1, "it drops as a nut item")
	for n in _tree.get_nodes_in_group("hardware"):
		n.free()
	# washer off, then the bolt out with the socket on its head
	ratchet.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), rec.head_world() + Vector3(0, 0.2, 0) + Vector3(0, 0, 0))
	ratchet.global_position = rec.head_world() - ratchet.global_basis * Vector3(0, 0, -0.2)
	hand.rev = true
	var off := ratchet.turn_step(1.0, true, _tree.root)
	T.eq(off, "Washer off", "with the washer still on the far end it is the head that is found first... (head side: the washer is removed first)")
	for n in _tree.get_nodes_in_group("hardware"):
		n.free()
	var out := ratchet.turn_step(1.0, true, _tree.root)
	T.eq(out, "Bolt out", "then the bolt comes out")
	T.eq(Embedded.registry.has(rec), false, "the record is gone")
	T.truthy(_tree.get_nodes_in_group("fasteners_loose").size() == 1, "and the bolt is a loose item again")
	for n in _tree.get_nodes_in_group("fasteners_loose"):
		n.free()
	T.truthy(mgr.conn_between(b, a) == null, "the boards are no longer joined")

	# ---------------- two bolts make a rigid joint, nut or no nut it is the nuts that carry pull
	var c := _flat(Vector3(8, 0.0235, 0), 600.0)
	var d := _flat(Vector3(8, 0.0235 + 0.047, 0), 600.0)
	var recs := []
	for z in [-0.1, 0.1]:
		_hole(d, 8.0, z, 10.0, 47.0)
		_hole(c, 8.0, z, 10.0, 47.0)
		var bi := _bolt_above("bolt_m10x120", 8.0, z, 0.094 + 0.001)
		bi.freeze = false
		var r2: Embedded = Bolts.try_insert(bi)
		recs.append(r2)
	_settle(mgr, 3.0)
	for r3 in recs:
		T.truthy(r3.depth_mm >= 119.0, "both bolts are through")
		Bolts.fit(r3, "washer", 10.0)
		Bolts.fit(r3, "nut", 10.0)
	var pins: float = mgr.conn_between(d, c).capacity_n
	for r3 in recs:
		Bolts.turn_nut(r3, Bolts.TURNS_TO_TIGHT, _tree.root)
	var clamped: float = mgr.conn_between(d, c).capacity_n
	T.truthy(clamped > pins, "tightening both nuts strengthens the joint (%f > %f N)" % [clamped, pins])
	T.eq(mgr.joint_kind(mgr.conn_between(d, c)), "rigid", "two bolts a hand apart make a rigid joint")
	for r3 in recs:
		r3.destroy()
	for n in _tree.get_nodes_in_group("hardware"):
		n.free()

	# ---------------- the bolt model carries its nut and washer
	Embedded.registry.clear()
	for node in [a, b, c, d, ratchet, hand]:
		if is_instance_valid(node):
			node.free()
	for n in _tree.get_nodes_in_group("fasteners_loose"):
		n.free()
	mgr.free()
	T.truthy(spec8.size() > 0, "specs stay intact after all that (the records had their own copies)")
	T.near(float(spec8["withdrawal_n"]), 12000.0, 1e-9, "the shared bolt spec was never modified")
