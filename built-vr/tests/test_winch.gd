extends RefCounted
## The frame winch: clips to a board, raises everything nailed to it from flat to upright, refuses what is too heavy
## or not lying flat, lowers it again, and fixes it at the foot once it is up.

class StubHand extends Node3D:
	var trig := 0.0
	var rev := false
	var grip := false
	func is_gripping() -> bool:
		return grip
	func _ready() -> void:
		add_to_group("hands")
	func pulse(_a, _b) -> void:
		pass
	func trigger_value() -> float:
		return trig
	func reverse_pressed() -> bool:
		return rev

var _tree: SceneTree

func _wait(n: int) -> void:
	for i in n:
		await _tree.physics_frame

func _ground() -> StaticBody3D:
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(60, 1, 60)
	cs.shape = b
	cs.position.y = -0.5
	g.add_child(cs)
	g.collision_layer = 5
	_tree.root.add_child(g)
	return g

func _bar(at: Vector3, basis: Basis, len_mm: float) -> Grabbable:
	var b := TimberFactory.build("c16", "4x2", len_mm)
	b.global_transform = Transform3D(basis, at)
	_tree.root.add_child(b)
	b.global_transform = Transform3D(basis, at)
	return b

func _join(mgr: StructureManager, a: Grabbable, b: Grabbable) -> void:
	var c := StructureManager.Conn.new()
	c.id = 900 + mgr.conns.size()
	c.a = a
	c.b = b
	mgr.conns.append(c)

## A small frame lying on the ground: two rails along z, joined by a cross piece.
func _frame(mgr: StructureManager) -> Array:
	var h := 0.0485
	var rail_a := _bar(Vector3(0, h, 0), Basis.IDENTITY, 1200.0)
	var rail_b := _bar(Vector3(0.6, h, 0), Basis.IDENTITY, 1200.0)
	var cross := _bar(Vector3(0.3, h, 0), Basis(Vector3.UP, PI * 0.5), 553.0)
	_join(mgr, rail_a, cross)
	_join(mgr, rail_b, cross)
	return [rail_a, rail_b, cross]

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Embedded.registry.clear()
	var mgr := StructureManager.new()
	_tree.root.add_child(mgr)
	var ground := _ground()

	# ---------------- it exists and has a hook
	var winch: Winch = ToolFactory.build("winch")
	winch.freeze = true
	_tree.root.add_child(winch)
	winch.global_position = Vector3(2.5, 0.0, 0.0)
	await _wait(3)
	T.truthy(winch.hook != null and is_instance_valid(winch.hook), "the winch comes with a hook on its cable")
	T.truthy(not ItemDB.catalogue_entry("tool:winch").is_empty(), "and is in the catalogue")
	var hook := winch.hook
	T.eq(hook.is_clipped(), false, "the hook starts free")

	# ---------------- nothing to raise without a clip
	winch.run(1, 0.05)
	T.eq(winch.is_engaged(), false, "reeling in with nothing clipped does nothing")
	T.truthy(winch.last_status.contains("Clip"), "and says to clip the hook (%s)" % winch.last_status)

	# ---------------- the assembly is whatever is nailed together
	var parts := _frame(mgr)
	var stray := _bar(Vector3(-3, 0.0485, 0), Basis.IDENTITY, 800.0)
	await _wait(3)
	var asm := Winch.assembly_of(parts[0])
	T.eq(asm.size(), 3, "the assembly is the whole nailed frame")
	T.truthy(not (stray in asm), "and not a loose board nearby")
	T.truthy(Winch.mass_of(asm) > 3.0, "it has a mass (%f kg)" % Winch.mass_of(asm))

	# ---------------- the hook clips onto timber it is let go against
	hook.global_position = parts[1].global_position + Vector3(0, 0.0, 0.2)
	hook.linear_velocity = Vector3.ZERO
	hook._try_clip()
	T.eq(hook.is_clipped(), true, "let go against a board, the hook clips on")
	T.truthy(FlightLog.recent(30).contains("winch hook clipped"), "and the flight log says so")
	var logged := FlightLog.entries.size()
	FlightLog.note("test_key", "test note", 60.0)
	FlightLog.note("test_key", "test note", 60.0)
	T.eq(FlightLog.entries.size(), logged + 1, "a repeating event is logged once inside its gap")
	T.eq(hook.clipped, parts[1], "to that board")
	var before := hook.global_position
	parts[1].global_position += Vector3(0, 0.2, 0)
	await _wait(2)
	T.truthy(hook.global_position.distance_to(before + Vector3(0, 0.2, 0)) < 0.03, "and follows it")
	parts[1].global_position -= Vector3(0, 0.2, 0)
	await _wait(2)

	# ---------------- a frame that is not lying flat is refused
	var stand := _bar(Vector3(8, 1.0, 0), Basis(Vector3.RIGHT, PI * 0.5), 2000.0)
	var s2 := _bar(Vector3(8.6, 1.0, 0), Basis(Vector3.RIGHT, PI * 0.5), 2000.0)
	_join(mgr, stand, s2)
	var h2: WinchHook = hook
	h2.unclip()
	h2.global_position = s2.global_position
	h2._try_clip()
	var pl := winch.plan()
	T.eq(pl["ok"], false, "a frame standing on end is not raised")
	T.truthy(String(pl["why"]).contains("flat"), "and it says to lay it flat (%s)" % pl["why"])
	for p in [stand, s2]:
		p.free()
	mgr.conns.resize(2)

	# ---------------- too heavy
	hook.unclip()
	hook.global_position = parts[1].global_position + Vector3(0, 0, 0.2)
	hook._try_clip()
	var saved_mass: float = parts[0].mass
	parts[0].mass = 400.0
	var heavy := winch.plan()
	T.eq(heavy["ok"], false, "more than the capacity is refused")
	T.truthy(String(heavy["why"]).contains("heavy"), "with a reason (%s)" % heavy["why"])
	parts[0].mass = saved_mass

	# ---------------- the plan is the far edge and lifts the hook side
	var good := winch.plan()
	T.eq(good["ok"], true, "a light frame lying flat can be raised (%s)" % good["why"])
	T.truthy(absf((good["axis"] as Vector3).dot(Vector3.UP)) < 0.01, "it swings about a horizontal line")
	T.truthy((good["pivot"] as Vector3).x < 0.0, "the pivot is the far long edge, away from the hook (x %f)" % (good["pivot"] as Vector3).x)

	# ---------------- reeling in raises it
	var hand := StubHand.new()
	_tree.root.add_child(hand)
	hand.global_position = winch.cable_origin()
	hand.trig = 1.0
	var top_before := Winch.bounds_of(Winch.assembly_of(parts[0])).end.y
	for i in 90:
		await _wait(1)
	T.truthy(winch.is_engaged(), "holding the trigger starts raising it")
	T.truthy(winch.angle_deg > 3.0, "it climbs (%f deg)" % winch.angle_deg)
	var top_mid := Winch.bounds_of(Winch.assembly_of(parts[0])).end.y
	T.truthy(top_mid > top_before + 0.02, "the frame really rises (%f -> %f)" % [top_before, top_mid])
	var rate := winch.angle_deg / (90.0 / 60.0)
	T.truthy(rate < 12.0 and rate > 3.0, "slowly: some degrees a second (%f)" % rate)
	hand.trig = 0.0
	var held_angle := winch.angle_deg
	await _wait(30)
	T.near(winch.angle_deg, held_angle, 0.01, "let go of the trigger and it stops where it is")
	for p in parts:
		T.truthy((p as Grabbable).linear_velocity.length() < 0.2, "and the frame is not drifting (%f m/s)" % (p as Grabbable).linear_velocity.length())

	# ---------------- the cross piece stays joined as it rises
	var rel0: float = (parts[0].global_position - parts[2].global_position).length()
	T.near(rel0, 0.3, 0.05, "the frame holds its shape while it rises (%f)" % rel0)

	# ---------------- lowering
	hand.rev = true
	await _wait(60)
	T.truthy(winch.angle_deg < held_angle, "B / Y lowers it (%f -> %f)" % [held_angle, winch.angle_deg])
	hand.rev = false

	# ---------------- a hand on the frame pauses the winch
	var shim := StubHand.new()
	_tree.root.add_child(shim)
	parts[2].grab(shim)
	hand.trig = 1.0
	var a_pause := winch.angle_deg
	await _wait(20)
	T.near(winch.angle_deg, a_pause, 0.001, "while somebody holds the frame the winch waits")
	T.truthy(winch.last_status.contains("Let go"), "and says so (%s)" % winch.last_status)
	parts[2].release(shim)
	shim.free()

	# ---------------- to the top: the feet are fixed, the rest is let go
	winch.angle_deg = 89.0
	winch._angle0 = 0.0
	var guard := 0
	while not winch.holding and guard < 120:
		await _wait(1)
		guard += 1
	T.truthy(winch.holding, "reeled all the way it stands up and the cable holds it there")
	T.near(winch.angle_deg, 90.0, 0.001, "at ninety degrees")
	T.eq(winch.is_engaged(), true, "still held by the winch while the hook is on")
	T.truthy(winch.last_status.contains("Brace"), "and says to brace it (%s)" % winch.last_status)
	await _wait(30)
	T.eq(winch.holding, true, "it keeps holding")
	hook.unclip()
	await _wait(3)
	T.truthy(winch.raised and not winch.is_engaged(), "unclipping the hook leaves it standing on its own")
	var feet := 0
	for p in parts:
		if (p as Grabbable).anchored:
			feet += 1
	T.truthy(feet >= 1 and feet < parts.size(), "the pieces on the ground are fixed, the rest are free (%d of %d fixed)" % [feet, parts.size()])
	var bb := Winch.bounds_of(parts)
	T.truthy(bb.size.y > 0.6 and bb.size.z > 1.1, "standing as tall as the frame is wide, still as long (%f x %f m)" % [bb.size.y, bb.size.z])
	T.truthy(bb.size.x < 0.25, "and thin (%f m)" % bb.size.x)
	T.truthy(bb.position.y > -0.03 and bb.position.y < 0.05, "with its foot on the ground (y %f)" % bb.position.y)
	var fixed_piece: Grabbable = null
	for p in parts:
		if (p as Grabbable).anchored:
			fixed_piece = p
	var pos_up := fixed_piece.global_position
	await _wait(30)
	T.truthy(fixed_piece.global_position.distance_to(pos_up) < 0.001, "and the fixed foot does not move")

	# ---------------- once it is up, grabbing a board frees that one
	T.eq(hook.is_clipped(), false, "the hook is off")
	parts[2].unanchor()
	T.eq(parts[2].anchored, false, "taking hold of a piece frees it")
	parts[2].anchor_here()
	hook.global_position = parts[1].global_position
	hook._try_clip()
	T.eq(hook.is_clipped(), true, "the hook can clip onto the standing frame again")

	# ---------------- lowering it from upright
	hand.trig = 0.0
	hand.rev = true
	await _wait(5)
	T.eq(winch.is_engaged(), true, "B / Y by the winch picks the standing frame up to lower it")
	T.truthy(winch.angle_deg < 90.0, "and begins lowering (%f)" % winch.angle_deg)
	T.eq(winch.raised, false, "no longer fixed")
	for p in parts:
		T.eq((p as Grabbable).anchored, false, "pieces are free to move again")
	hand.rev = false

	# ---------------- a frame held together by real nails (and the joints they make) rises intact
	winch._release_all()
	hook.unclip()
	for p in parts:
		(p as Grabbable).free()
	mgr.conns.clear()
	var rails := _frame(mgr)
	for q in rails:
		(q as Grabbable).global_position += Vector3(0, 0, -6)
	mgr.conns.clear()
	var joints: Array = []
	for r in [0, 1]:
		var rail: Grabbable = rails[r]
		var cx: Grabbable = rails[2]
		var side := 1.0 if r == 0 else -1.0
		var nails: Array = []
		for k in 2:
			var n := Embedded.create(FastenerSpec.get_spec("nail_75"), cx, Vector3(0.0, 0.0235 * (1.0 if k == 0 else -1.0), side * 0.27), Vector3(0, 0, -side))
			n.depth_mm = 75.0
			n.other = rail
			nails.append(n)
		var c := StructureManager.Conn.new()
		c.id = 700 + r
		c.a = cx
		c.b = rail
		c.fasteners = nails
		mgr.conns.append(c)
		mgr._rebuild_joint(c)
		joints.append(c)
	await _wait(10)
	hook.unclip()
	hook.global_position = (rails[1] as Grabbable).global_position + Vector3(0, 0, 0.1)
	hook._try_clip()
	hand.trig = 1.0
	await _wait(120)
	T.truthy(winch.angle_deg > 5.0, "a frame with real nail joints rises too (%f deg)" % winch.angle_deg)
	var ok_joints := true
	for c in joints:
		ok_joints = ok_joints and mgr.conns.has(c) and is_instance_valid(c.joint)
	T.truthy(ok_joints, "and none of its joints let go")

	# ---------------- the crank: grip the handle and turn it round the drum
	hand.trig = 0.0
	await _wait(5)
	var angle_before := winch.angle_deg
	var axis := winch.global_basis.x.normalized()
	var drum_centre := winch._drum.global_position
	hand.global_position = winch.crank_world()
	hand.grip = true
	T.eq(winch.can_grab(hand), false, "reaching for the crank handle does not pick the winch up")
	await _wait(2)
	var radius := hand.global_position - drum_centre
	for i in 36:
		radius = Basis(axis, deg_to_rad(-10.0)) * radius        # clockwise as seen from the crank side
		hand.global_position = drum_centre + radius
		await _wait(1)
	hand.grip = false
	T.truthy(winch.angle_deg - angle_before > 10.0 and winch.angle_deg - angle_before < 20.0, "one full turn of the crank lifts the frame about 15 degrees (%f)" % (winch.angle_deg - angle_before))
	var after_up := winch.angle_deg
	hand.global_position = winch.crank_world()
	hand.grip = true
	await _wait(2)
	radius = hand.global_position - drum_centre
	for i in 18:
		radius = Basis(axis, deg_to_rad(10.0)) * radius          # the other way lets it down
		hand.global_position = drum_centre + radius
		await _wait(1)
	hand.grip = false
	T.truthy(winch.angle_deg < after_up - 3.0, "turning it back lets the frame down (%f -> %f)" % [after_up, winch.angle_deg])
	hand.global_position = winch.crank_world() + Vector3(0, 0, 0.5)
	hand.trig = 1.0
	await _wait(30)
	T.truthy(winch.angle_deg > 0.0 and winch.is_engaged(), "and the trigger works from half a metre away from the drum")
	hand.trig = 0.0
	hand.trig = 0.0
	var span := ((rails[0] as Grabbable).global_position - (rails[1] as Grabbable).global_position).length()
	T.near(span, 0.6, 0.04, "with the rails still the right distance apart (%f)" % span)
	hook.unclip()
	winch._release_all()
	for r in Embedded.registry.duplicate():
		r.destroy()
	mgr.conns.clear()
	for q in rails:
		(q as Grabbable).free()

	# ---------------- clean up
	hand.free()
	stray.free()
	if is_instance_valid(winch.hook):
		winch.hook.free()
	winch.free()
	ground.free()
	mgr.free()
