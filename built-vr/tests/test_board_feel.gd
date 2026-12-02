extends RefCounted
## How boards feel and look in the hand: bending while carried and springing back, the wrist drooping under a long
## board in one hand, and the controller thumping when a carried piece hits something.

class StubHand extends Node3D:
	var pulses: Array = []
	func _ready() -> void:
		add_to_group("hands")
	func pulse(a: float, s: float) -> void:
		pulses.append([a, s])
	func trigger_value() -> float:
		return 0.0
	func reverse_pressed() -> bool:
		return false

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

func _board(len_mm: float) -> Grabbable:
	var b := TimberFactory.build("c16", "4x2", len_mm)
	_tree.root.add_child(b)
	return b

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Settings.set_value("weight_feel", 1.0)

	# ---------------- the beam solve matches the textbook
	var l := 2.4
	var pinned := BoardFlex.solve_shapes(l, [{"s": 0.0, "clamped": false}, {"s": l, "clamped": false}])
	var mid: float = pinned[0][BoardFlex.N / 2]
	T.near(mid, 5.0 * pow(l, 4.0) / 384.0, 5.0 * pow(l, 4.0) / 384.0 * 0.04, "a beam resting on two supports sags 5wL^4/384EI at the middle (%f)" % mid)
	T.truthy(absf(pinned[0][0]) < 1e-3 * mid and absf(pinned[0][BoardFlex.N]) < 1e-3 * mid, "and is level at its supports")
	var cant := BoardFlex.solve_shapes(l, [{"s": 0.0, "clamped": true}])
	var tip: float = cant[0][BoardFlex.N]
	T.near(tip, pow(l, 4.0) / 8.0, pow(l, 4.0) / 8.0 * 0.05, "held at one end its tip droops wL^4/8EI (%f)" % tip)
	T.truthy(absf(cant[0][0]) < 1e-2 * tip, "and the gripped end stays put")
	var over := BoardFlex.solve_shapes(l, [{"s": 0.3 * l, "clamped": false}, {"s": 0.7 * l, "clamped": false}])
	T.truthy(absf(over[0][0] - over[0][BoardFlex.N]) < 0.02 * absf(over[0][0]) and over[0][0] > 0.0, "two hands inset from the ends: both ends droop alike")
	T.truthy(absf(over[1][2] + over[1][BoardFlex.N - 2]) < 0.03 * absf(over[1][2]), "and a load that grows along the board bends the two ends opposite ways")

	# ---------------- which pieces flex
	var long_b := _board(2400.0)
	T.truthy(BoardFlex.eligible(long_b), "a 2.4 m board flexes")
	var short_b := _board(400.0)
	T.eq(BoardFlex.eligible(short_b), false, "a short offcut does not")
	var wool := TimberFactory.sheet("wool", 100.0)
	_tree.root.add_child(wool)
	T.eq(BoardFlex.eligible(wool), false, "insulation squashes instead")
	var ply := TimberFactory.sheet("plywood", 18.0)
	_tree.root.add_child(ply)
	T.truthy(BoardFlex.eligible(ply), "a plywood sheet flexes")
	short_b.free()
	wool.free()

	# ---------------- the wrist
	var d := HoldController.wrist_droop(Vector3(0, 1.2, 0), Vector3(0, 1.2, 0.05), Basis.IDENTITY, 0.3, 1.0)
	T.truthy((d[1] as Basis).is_equal_approx(Basis.IDENTITY), "a small light piece close to the hand does not droop")
	var dl := HoldController.wrist_droop(Vector3(0, 1.2, 0), Vector3(0, 1.2, -1.2), Basis.IDENTITY, 3.0, 1.0)
	var tilt := rad_to_deg(acos(clampf(((dl[1] as Basis) * Vector3(0, 0, -1)).dot(Vector3(0, 0, -1)), -1.0, 1.0)))
	T.truthy(tilt > 4.0 and tilt < 15.0, "a 3 kg board held by its end drops about %.0f degrees" % tilt)
	T.truthy((dl[0] as Vector3).y < 1.2 - 0.1, "and its middle goes down")
	var heavy := HoldController.wrist_droop(Vector3(0, 1.2, 0), Vector3(0, 1.2, -0.6), Basis.IDENTITY, 30.0, 1.0)
	var heavy_tilt := rad_to_deg(acos(clampf(((heavy[1] as Basis) * Vector3(0, 0, -1)).dot(Vector3(0, 0, -1)), -1.0, 1.0)))
	T.truthy(heavy_tilt > tilt and heavy_tilt <= 20.5, "a 30 kg sheet sags more, and the wrist gives up at 20 degrees (%.0f)" % heavy_tilt)
	var hang := HoldController.wrist_droop(Vector3(0, 1.2, 0), Vector3(0, 0.0, 0), Basis.IDENTITY, 3.0, 1.0)
	T.truthy((hang[1] as Basis).is_equal_approx(Basis.IDENTITY), "a board hanging straight down from the hand does not droop")
	var easy := HoldController.wrist_droop(Vector3(0, 1.2, 0), Vector3(0, 1.2, -1.2), Basis.IDENTITY, 3.0, 0.5)
	var easy_tilt := rad_to_deg(acos(clampf(((easy[1] as Basis) * Vector3(0, 0, -1)).dot(Vector3(0, 0, -1)), -1.0, 1.0)))
	T.truthy(easy_tilt < tilt * 0.6, "the weight-feel setting scales it")

	# ---------------- held by one end in the world: it droops and bends
	var ground := _ground()
	var hand := StubHand.new()
	_tree.root.add_child(hand)
	hand.global_position = Vector3(0, 1.5, 0)
	long_b.freeze = false
	long_b.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.5, -1.2))      # lying level, one end at the hand
	long_b.linear_velocity = Vector3.ZERO
	long_b.grab(hand)
	var flex := BoardFlex.of(long_b)
	T.truthy(flex != null, "grabbing a long board gives it a flexer")
	await _wait(120)
	var axis_y := absf(long_b.global_basis.z.y)
	T.truthy(axis_y > 0.07 and axis_y < 0.6, "held by its end the board droops under its own weight (sin of angle %.2f)" % axis_y)
	T.truthy(flex.is_bent() and flex.deflection_m() > 0.0015, "and bends (a true-scale bend, a couple of millimetres): %.1f mm out of line" % (flex.deflection_m() * 1000.0))
	T.truthy(bool(long_b.get_meta("flex_active", false)), "the bend is drawn (the resting-sag code stands back)")
	var mi := Beams._mesh_of(long_b)
	T.truthy(mi.mesh is ArrayMesh, "by bending the mesh")
	var free_end := Vector2(flex.bend_at(0, 0), flex.bend_at(1, 0)).length()
	var grip_end := Vector2(flex.bend_at(0, BoardFlex.N), flex.bend_at(1, BoardFlex.N)).length()
	T.truthy(free_end > grip_end + 0.002, "the free end moves most, the gripped end hardly at all (%.1f mm vs %.1f mm)" % [free_end * 1000.0, grip_end * 1000.0])
	var static_def := flex.deflection_m()
	# swing the hand up and down: the bend follows the acceleration and goes past the resting value
	var peak := 0.0
	for i in 90:
		hand.global_position = Vector3(0, 1.5 + 0.35 * sin(float(i) * 0.25), 0)
		await _wait(1)
		peak = maxf(peak, flex.deflection_m())
	T.truthy(peak > static_def * 1.15, "swinging it makes it whip further than it hangs (%.1f mm vs %.1f mm)" % [peak * 1000.0, static_def * 1000.0])
	T.truthy(flex.strain <= 1.0, "but never past what the wood can take")
	long_b.release(hand)
	hand.free()
	long_b.freeze = true
	await _wait(220)
	T.truthy(flex.deflection_m() < 0.002 and not flex.is_bent(), "let go, it springs back straight")
	T.truthy(mi.mesh is BoxMesh and not bool(long_b.get_meta("flex_active", false)), "and the plain mesh is back")
	T.eq(flex.is_processing() or flex.is_physics_processing(), false, "the flexer goes quiet")

	# ---------------- springback rings
	long_b.freeze = true
	flex.ring(Vector3(0, 3.0, 0))
	var flips := 0
	var last_sign := 0.0
	var top := 0.0
	for i in 150:
		await _wait(1)
		var v: float = flex.bend_at(0, BoardFlex.N / 2) + flex.bend_at(1, BoardFlex.N / 2)
		top = maxf(top, absf(v))
		var sg := signf(v) if absf(v) > 0.0004 else 0.0
		if sg != 0.0 and last_sign != 0.0 and sg != last_sign:
			flips += 1
		if sg != 0.0:
			last_sign = sg
	T.truthy(top > 0.002, "a knock sets it ringing, up to %.1f mm" % (top * 1000.0))
	T.truthy(flips >= 2, "it overshoots and swings back and forth (%d crossings)" % flips)
	await _wait(300)
	T.truthy(not flex.is_bent() and mi.mesh is BoxMesh, "and settles straight again")
	flex.ring(Vector3(0, 80.0, 0))
	var worst := 0.0
	var worst_strain := 0.0
	for i in 8:
		await _wait(1)
		worst = maxf(worst, flex.deflection_m())
		worst_strain = maxf(worst_strain, flex.strain)
	T.truthy(worst <= 2.4 / BoardFlex.MAX_SLOPE + 0.002, "a huge blow cannot bend it past a fourteenth of its length (%.0f mm)" % (worst * 1000.0))
	T.truthy(worst_strain >= 0.99, "and reports it is at its limit")
	await _wait(400)

	# ---------------- a sheet bends more than a board
	var hand2 := StubHand.new()
	_tree.root.add_child(hand2)
	hand2.global_position = Vector3(5, 1.5, 0)
	ply.freeze = false
	ply.global_transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(5, 1.5, -1.2))      # lying flat, long edge away from the hand
	ply.grab(hand2)
	var pflex := BoardFlex.of(ply)
	await _wait(120)
	T.truthy(pflex.deflection_m() > static_def * 1.2, "a plywood sheet held at its edge flops more than a board (%.0f mm vs %.0f mm)" % [pflex.deflection_m() * 1000.0, static_def * 1000.0])
	ply.release(hand2)
	hand2.free()
	ply.freeze = true

	# ---------------- two hands hold it level
	var h_a := StubHand.new()
	var h_b := StubHand.new()
	_tree.root.add_child(h_a)
	_tree.root.add_child(h_b)
	var two := _board(2400.0)
	h_a.global_position = Vector3(10, 1.5, -0.4)
	h_b.global_position = Vector3(10, 1.5, 0.4)
	two.global_transform = Transform3D(Basis.IDENTITY, Vector3(10, 1.5, 0))
	two.grab(h_a)
	two.grab(h_b)
	await _wait(150)
	T.truthy(absf(two.global_basis.z.y) < 0.03, "two hands keep a long board level (sin of angle %.3f)" % absf(two.global_basis.z.y))
	var tflex := BoardFlex.of(two)
	T.truthy(tflex.deflection_m() < static_def, "and carry its weight with less bend (%.1f mm)" % (tflex.deflection_m() * 1000.0))
	two.release(h_a)
	two.release(h_b)

	# ---------------- haptics: a thump on a knock, a rumble when pushed against something
	var wall := StaticBody3D.new()
	var wcs := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(0.2, 3.0, 4.0)
	wcs.shape = wb
	wall.add_child(wcs)
	wall.collision_layer = 5
	_tree.root.add_child(wall)
	wall.global_position = Vector3(20.0, 1.5, 0.0)
	var hh := StubHand.new()
	_tree.root.add_child(hh)
	var carried := _board(1200.0)
	carried.freeze = false
	hh.global_position = Vector3(18.0, 1.5, 0)
	carried.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(18.0, 1.5, 0))     # long axis along X, its end towards the wall
	carried.linear_velocity = Vector3.ZERO
	carried.grab(hh)
	hh.pulses.clear()
	for i in 80:
		hh.global_position += Vector3(0.05, 0, 0)       # walk it into the wall at 3 m/s
		await _wait(1)
	T.truthy(hh.pulses.size() > 0, "walking a board into a wall thumps the controller (%d pulses)" % hh.pulses.size())
	var biggest := 0.0
	for p in hh.pulses:
		biggest = maxf(biggest, p[0])
	T.truthy(biggest > 0.3, "the first knock is a firm one (%.2f)" % biggest)
	hh.pulses.clear()
	for i in 60:
		hh.global_position += Vector3(0.01, 0, 0)       # the hand keeps pushing
		await _wait(1)
	T.truthy(hh.pulses.size() >= 3, "pushing on against it is a rumble, not silence (%d pulses)" % hh.pulses.size())
	var rumble := 0.0
	for p in hh.pulses:
		rumble = maxf(rumble, p[0])
	T.truthy(rumble < 0.4, "a light one (%.2f)" % rumble)
	hh.pulses.clear()
	hh.global_position = Vector3(17.0, 1.5, 0)
	await _wait(100)
	hh.pulses.clear()
	for i in 40:
		hh.global_position += Vector3(0.0, 0.001, 0)       # carried in free air
		await _wait(1)
	T.eq(hh.pulses.size(), 0, "carrying it through open air is silent")
	carried.release(hh)

	# ---------------- dropped on the floor: it rings
	var dropped := _board(2400.0)
	dropped.global_transform = Transform3D(Basis.IDENTITY, Vector3(30, 0.9, 0))
	await _wait(90)
	T.truthy(BoardFlex.of(dropped) != null, "a board that hits the floor gets set ringing")
	for n in [long_b, ply, two, carried, dropped, hh, h_a, h_b, wall, ground]:
		if is_instance_valid(n):
			n.free()
	ObjectBudget.reset()
