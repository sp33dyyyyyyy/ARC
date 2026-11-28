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

	# ---- the blade is 120 mm long: a 4x2 on its edge (97 mm) is fine, a 150 mm block is too thick
	var tall := TimberFactory.build("c16", "4x2", 600.0)
	tall.position = Vector3(11.0, 0.05, 0.0)
	tall.freeze = true
	_tree.root.add_child(tall)
	var tw := ItemDB.timber_actual_mm("c16", "4x2") / 1000.0
	_place(jig, Vector3(11.0, tw.y - 0.005 + 0.005, 0.0), Vector3.RIGHT)
	jig.global_position.y = tw.y
	T.eq(jig.cut_step(0.003, dt)["engaged"], true, "a 4x2 on edge is within reach of the blade")
	jig._abort("")
	tall.free()
	var block := TimberFactory.sheet("mdf", 50.0, Vector2(600, 400))      # 50 mm thick, two stacked would be too thick:
	block.scale = Vector3.ONE
	block.free()
	var thick := Grabbable.new()
	var solid_thick := ConvexSolid.from_box(Vector3(0.4, 0.15, 0.4))
	thick.set_meta("solid", solid_thick)
	thick.set_meta("material_id", "c16")
	var cs := CollisionShape3D.new()
	cs.shape = solid_thick.to_shape()
	thick.add_child(cs)
	thick.add_to_group("cuttable")
	thick.position = Vector3(11.5, 0.075, 0.0)
	thick.freeze = true
	_tree.root.add_child(thick)
	_place(jig, Vector3(11.5, 0.15 - 0.005 + 0.005, 0.0), Vector3.RIGHT)
	jig.global_position.y = 0.15
	T.eq(jig.cut_step(0.003, dt)["engaged"], false, "wood thicker than the blade does not engage")
	T.truthy(jig.last_status.contains("too short"), "and says so, got %s" % jig.last_status)
	thick.free()

	# ---- steering: forward only, no skating sideways
	var sheet4 := _sheet(Vector3(13.0, 0.009, 0.0))
	_place(jig, Vector3(13.0 - 0.1, 0.013, 0.0), Vector3.RIGHT)
	jig.cut_step(0.003, dt)
	T.eq(jig.is_cutting(), true, "a cut is under way")
	var here := jig.global_position
	var fwd := jig._adjust_target(here + Vector3(0.05, 0, 0), jig.global_basis, dt)
	T.near((fwd[0] - here).x, 0.05, 0.001, "pushing forward moves the saw as far as the hand went")
	var side := jig._adjust_target(here + Vector3(0, 0, 0.05), jig.global_basis, dt)
	T.truthy(absf((side[0] - here).z) < 0.004, "pushing it sideways does almost nothing, %f" % (side[0] - here).z)
	var yank := jig._adjust_target(here + Vector3(0, 0, 0.4), jig.global_basis, dt)
	T.eq(jig.is_cutting(), false, "a hard yank tears it out of the cut")
	T.truthy(jig.status_text().contains("Torn out"), "and says so")
	sheet4.free()
	jig.free()

	# ---- held in a hand, on a loose board: the saw keeps up with the hand and cuts the board in two
	var s := GDScript.new()
	s.source_code = FAKE_HAND_SRC
	s.reload()
	var hand: Node3D = s.new()
	_tree.root.add_child(hand)
	var board := TimberFactory.sheet("plywood", 18.0, Vector2(600, 400))      # loose on the ground, not frozen
	board.position = Vector3(15.0, 0.009, 0.0)
	_tree.root.add_child(board)
	var held := Jigsaw.new()
	_tree.root.add_child(held)
	held.gravity_scale = 0.0
	_place(held, Vector3(15.0 - 0.5, 0.0185, 0.0), Vector3.RIGHT)
	hand.global_transform = held.global_transform
	held.grab(hand)
	for i in 60:
		await _tree.physics_frame
	var done_cut := false
	var worst_lag := 0.0
	var held_steps := 0
	for i in 300:
		hand.global_position.x += 0.25 / 72.0       # the hand moves at 0.25 m/s
		await _tree.physics_frame
		held_steps += 1
		if held.is_cutting():
			worst_lag = maxf(worst_lag, hand.global_position.x - held.global_position.x)
		if not is_instance_valid(board) or not board.is_inside_tree():
			done_cut = true
			break
	T.eq(done_cut, true, "pushed across a loose board at 0.25 m/s the jigsaw cuts it in two")
	T.truthy(worst_lag < 0.05, "and the saw stays with the hand (no lag), worst %f m" % worst_lag)
	T.truthy(held.status_text().contains("Cut through"), "saying so")
	var loose_pieces := 0
	for node in _tree.get_nodes_in_group("cuttable"):
		if node is Grabbable and node.global_position.distance_to(Vector3(15, 0.01, 0)) < 0.5:
			loose_pieces += 1
			node.free()
	T.eq(loose_pieces, 2, "two pieces")
	board = null
	hand.global_position.z += 0.0
	held.release(hand)
	hand.free()
	held.free()
	ground.free()
	ObjectBudget.reset()
