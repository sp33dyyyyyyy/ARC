extends RefCounted
## The jigsaw: follows a drawn path through the wood and parts it edge to edge or all the way round.

const FAKE_HAND_SRC := "extends Node3D\nvar trig := 1.0\nfunc trigger_value() -> float:\n\treturn trig\nfunc pulse(_a, _b) -> void:\n\tpass\nfunc reverse_pressed() -> bool:\n\treturn false\n"

var _tree: SceneTree

func _ground() -> StaticBody3D:
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(50, 1, 50)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	ground.collision_layer = 5
	_tree.root.add_child(ground)
	return ground

# Puts the blade entry point at `entry`, with the saw heading along `dir` (horizontal).
func _place(jig: Jigsaw, entry: Vector3, dir: Vector3) -> void:
	var b := Basis.looking_at(dir, Vector3.UP)
	jig.global_transform = Transform3D(b, entry - b * jig._entry_local())

func _sheet(at: Vector3) -> Grabbable:
	var s := TimberFactory.sheet("plywood", 18.0, Vector2(600, 400))   # 0.6 (x) x 18 mm x 0.4 (z)
	s.position = at
	s.freeze = true
	_tree.root.add_child(s)
	return s

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Settings.set_value("battery_infinite", false)
	var ground := _ground()

	var factory_jig: Grabbable = ToolFactory.build("jigsaw")
	T.truthy(factory_jig is Jigsaw, "the factory builds a jigsaw")
	T.truthy(ItemDB.catalogue_entry("tool:jigsaw").size() > 0, "and it is in the catalogue")
	factory_jig.free()
	ObjectBudget.reset()

	var jig := Jigsaw.new()
	jig.freeze = true
	_tree.root.add_child(jig)
	var sheet := _sheet(Vector3(5.0, 0.009, 0.0))
	var mass0 := sheet.mass
	var dt := 1.0 / 72.0

	# ---- an unpowered blade does nothing
	jig.spin = 0.0
	_place(jig, Vector3(5.0, 0.013, 0.0), Vector3.RIGHT)
	T.eq(jig.cut_step(0.003, dt)["engaged"], false, "a blade that is not up to speed cuts nothing")
	jig.spin = 1.0
	_place(jig, Vector3(4.6, 0.013, 0.0), Vector3.RIGHT)
	T.eq(jig.cut_step(0.003, dt)["engaged"], false, "blade clear of the wood: nothing to cut")

	# ---- an S curve from edge to edge
	var done := {}
	var x := 4.69
	var steps := 0
	while x < 5.32 and steps < 400:
		x += 0.003
		var u := (x - 4.7) / 0.6
		var z := 0.05 * sin(u * TAU)
		var dz := 0.05 * TAU / 0.6 * cos(u * TAU)
		_place(jig, Vector3(x, 0.013, z), Vector3(1, 0, dz).normalized())
		done = jig.cut_step(0.003, dt)
		steps += 1
		if done["completed"]:
			break
	T.eq(done.get("completed", false), true, "steering the spinning jigsaw through the sheet edge to edge cuts it")
	T.eq(done["pieces"].size(), 2, "two pieces")
	var total := 0.0
	for p in done["pieces"]:
		total += p.mass
		T.truthy(p.get_meta("solid") is CompoundSolid, "each has a curved edge")
	T.truthy(total < mass0 and total > mass0 * 0.96, "only the kerf is lost")
	T.truthy(jig.status_text().contains("Cut through"), "the saw says so, got %s" % jig.status_text())
	T.eq(jig.is_cutting(), false, "and is ready for the next cut")
	for p in done["pieces"]:
		p.free()

	# ---- all the way round a circle
	var sheet2 := _sheet(Vector3(7.0, 0.009, 0.0))
	var result := {}
	var n := 130
	for i in n + 1:
		var a := float(i) / float(n) * TAU
		var pos := Vector3(7.0 + 0.06 * cos(a), 0.013, 0.06 * sin(a))
		var tangent := Vector3(-sin(a), 0, cos(a))
		_place(jig, pos, tangent)
		result = jig.cut_step(0.003, dt)
		if result["completed"]:
			break
	T.eq(result.get("completed", false), true, "going all the way round a shape cuts it out")
	if result.get("completed", false):
		T.eq(result["pieces"].size(), 2, "the disc and the sheet with a hole")
		var biggest: Grabbable = result["pieces"][0] if result["pieces"][0].mass > result["pieces"][1].mass else result["pieces"][1]
		T.eq((biggest.get_meta("solid") as ConvexSolid).contains(Vector3.ZERO), false, "the big piece has a hole where the disc was")
		for p in result["pieces"]:
			p.free()

	# ---- a cut that never reaches an edge does not part the wood
	var sheet3 := _sheet(Vector3(9.0, 0.009, 0.0))
	var fail := {}
	for i in 60:
		_place(jig, Vector3(9.0 + i * 0.003, 0.013, 0.0), Vector3.RIGHT)
		jig.cut_step(0.003, dt)
	T.eq(jig.is_cutting(), true, "a cut in progress is tracked")
	T.truthy(jig.path_length() > 0.15, "its length is measured, %f" % jig.path_length())
	_place(jig, Vector3(9.0 + 0.2, 0.2, 0.0), Vector3.RIGHT)   # lift the saw out of the wood
	fail = jig.cut_step(0.003, dt)
	T.eq(fail["completed"], false, "lifting out mid-board parts nothing")
	T.truthy(jig.status_text().contains("did not part"), "and says why, got %s" % jig.status_text())
	T.eq(is_instance_valid(sheet3) and sheet3.is_inside_tree(), true, "the sheet is still in one piece")
	T.eq(jig.is_cutting(), false, "the cut is cleared")
	sheet3.free()

	# ---- the blade is only 78 mm long
	var tall := TimberFactory.build("c16", "4x2", 600.0)   # 47 x 97 mm standing on its narrow side: 97 mm through
	tall.position = Vector3(11.0, 0.0485, 0.0)
	tall.freeze = true
	_tree.root.add_child(tall)
	_place(jig, Vector3(11.0, 0.097 - 0.005 + 0.005, 0.0), Vector3.RIGHT)
	jig.global_position.y = 0.097
	var tall_r := jig.cut_step(0.003, dt)
	T.eq(tall_r["engaged"], false, "a blade too short for the wood does not engage")
	T.truthy(jig.last_status.contains("too short"), "and says so, got %s" % jig.last_status)
	tall.free()

	# ---- steering: forward only, no skating sideways, slows in thick wood
	var sheet4 := _sheet(Vector3(13.0, 0.009, 0.0))
	_place(jig, Vector3(13.0 - 0.1, 0.013, 0.0), Vector3.RIGHT)
	jig.cut_step(0.003, dt)
	jig._dt_cache = dt
	T.eq(jig.is_cutting(), true, "a cut is under way")
	var here := jig.global_position
	var fwd := jig._adjust_target(here + Vector3(0.05, 0, 0), jig.global_basis, dt)
	var moved: float = (fwd[0] - here).x
	T.truthy(moved > 0.0 and moved < 0.004, "a big push forward only moves it a little, %f" % moved)
	var side := jig._adjust_target(here + Vector3(0, 0, 0.05), jig.global_basis, dt)
	T.truthy(absf((side[0] - here).z) < 0.002, "pushing it sideways does almost nothing, %f" % (side[0] - here).z)
	var yank := jig._adjust_target(here + Vector3(0, 0, 0.4), jig.global_basis, dt)
	T.eq(jig.is_cutting(), false, "a hard yank tears it out of the cut")
	T.truthy(jig.status_text().contains("Torn out"), "and says so")
	sheet4.free()
	jig.free()

	# ---- held in a hand: the cut keeps pace with the feed limit
	var s := GDScript.new()
	s.source_code = FAKE_HAND_SRC
	s.reload()
	var hand: Node3D = s.new()
	_tree.root.add_child(hand)
	var board := _sheet(Vector3(15.0, 0.009, 0.0))
	board.freeze = true
	var held := Jigsaw.new()
	_tree.root.add_child(held)
	held.gravity_scale = 0.0
	_place(held, Vector3(15.0 - 0.4, 0.013, 0.0), Vector3.RIGHT)
	hand.global_transform = held.global_transform
	held.grab(hand)
	for i in 100:
		await _tree.physics_frame
	hand.global_position.x = 14.64               # slide the saw onto the wood
	for i in 20:
		await _tree.physics_frame
	T.truthy(held.is_cutting(), "the held saw is cutting once its blade is in the wood")
	var start_x := held.global_position.x
	var t := 0.0
	for i in 86:
		hand.global_position.x += 0.3 / 72.0     # the hand pushes at 0.3 m/s, faster than the saw can cut
		await _tree.physics_frame
		t += 1.0 / 72.0
	var pushed := held.global_position.x - start_x
	T.truthy(pushed > 0.1 and pushed < 0.27, "the saw advances at its feed limit, about 0.17 m/s, not at the hand's speed: %f m in %f s" % [pushed, t])
	T.truthy(hand.global_position.x - held.global_position.x > 0.1, "the hand gets ahead of the saw")
	T.truthy(held.is_cutting(), "and the cut carries on (a forward push does not tear it out)")
	hand.global_position.z += 0.3
	await _tree.physics_frame
	await _tree.physics_frame
	T.eq(held.is_cutting(), false, "a hard sideways pull tears the blade out")
	held.release(hand)
	hand.free()
	held.free()
	board.free()
	ground.free()
	ObjectBudget.reset()
