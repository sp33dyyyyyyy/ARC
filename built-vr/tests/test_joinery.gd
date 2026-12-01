extends RefCounted
## Partial-depth cuts and the chisel: the circular saw cuts a slot when its blade is set shallower than the wood, and the
## chisel pares the waste away, a few millimetres a stroke.

const DT := 1.0 / 72.0
var _tree: SceneTree

func _wait(n: int) -> void:
	for i in n:
		await _tree.physics_frame

func _ground(at: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(6, 1, 6)
	cs.shape = bs
	b.add_child(cs)
	b.collision_layer = 5
	_tree.root.add_child(b)
	b.global_position = at + Vector3(0, -0.5, 0)
	return b

func _flat_board(at: Vector3) -> Grabbable:
	var b := TimberFactory.build("c16", "4x2", 1200.0)
	_tree.root.add_child(b)
	b.freeze = true
	b.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), at)
	return b

## The board that replaced `old` (the cuttable piece nearest `at`).
func _find_piece(at: Vector3) -> Grabbable:
	var best: Grabbable = null
	var best_d := INF
	for n in _tree.get_nodes_in_group("cuttable"):
		var g := n as Grabbable
		if g != null and is_instance_valid(g) and g.global_position.distance_to(at) < best_d:
			best_d = g.global_position.distance_to(at)
			best = g
	return best

func _has_wood(g: Grabbable, world_p: Vector3) -> bool:
	return Cutter.solid_of(g).contains(g.to_local(world_p))

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Settings.set_value("battery_infinite", true)
	var origin := Vector3(200, 0, 0)
	var ground := _ground(origin)
	var board := _flat_board(origin + Vector3(0, 0.0235, 0))
	await _wait(3)
	var mass0 := board.mass

	# ---------------- a shallow cut makes a slot instead of "blade too shallow"
	var saw: CircularSaw = ToolFactory.build("circular_saw")
	saw.freeze = true
	_tree.root.add_child(saw)
	saw.depth_index = 0                                     # 20 mm into 47 mm wood
	saw.spin = 1.0
	T.near(saw.depth_m(), 0.02, 1e-6, "the blade is set 20 mm")
	var top := 0.047
	var start_z := 0.4
	var r: Dictionary = {}
	for i in 41:
		saw.global_transform = Transform3D(Basis.IDENTITY, origin + Vector3(0, top, start_z - float(i) * 0.01))
		r = saw.cut_step(0.01, DT)
	T.truthy(r["engaged"] and not r["completed"], "the saw is cutting, and nothing has parted")
	T.truthy(saw.last_status.contains("slot"), "and says it is a slot: %s" % saw.last_status)
	T.eq(saw.slots_cut, 0, "the slot is cut when the blade comes out")
	saw.global_transform = Transform3D(Basis.IDENTITY, origin + Vector3(0, 0.4, 0.0))      # lift the saw out
	saw.cut_step(0.0, DT)
	T.eq(saw.slots_cut, 1, "lifted out, the slot is made")
	T.eq(is_instance_valid(board), false, "the board was rebuilt with the slot in it")
	var slotted := _find_piece(origin + Vector3(0, 0.0235, 0))
	T.truthy(slotted != null and slotted.mass < mass0 and slotted.mass > mass0 - 0.03, "one board, a few grams lighter (%.3f kg of %.3f)" % [mass0 - slotted.mass, mass0])
	var mid := origin + Vector3(0, top, 0.2)
	T.truthy(not _has_wood(slotted, mid + Vector3(0, -0.01, 0)) and _has_wood(slotted, mid + Vector3(0, -0.03, 0)), "the slot is 20 mm deep: empty at 10 mm, wood at 30 mm")
	T.truthy(_has_wood(slotted, mid + Vector3(0.012, -0.01, 0)), "and narrow: wood 12 mm to the side")
	T.truthy(_has_wood(slotted, origin + Vector3(0, top - 0.01, 0.5)), "and it stops where the saw came out: wood beyond the end")
	var count_pieces := 0
	for n in _tree.get_nodes_in_group("cuttable"):
		if is_instance_valid(n) and (n as Node3D).global_position.distance_to(origin + Vector3(0, 0.0235, 0)) < 1.5:
			count_pieces += 1
	T.eq(count_pieces, 1, "still one piece of wood")
	# deeper than the wood: the full cut parts it, as before
	saw.depth_index = 2
	T.truthy(saw.depth_m() >= 0.047 - 0.002 or saw.depth_m() == 0.065, "a 65 mm setting is deeper than the board, so that is a through cut again")
	saw.free()

	# ---------------- the chisel
	var chisel: Chisel = ToolFactory.build("chisel")
	chisel.freeze = true
	_tree.root.add_child(chisel)
	T.eq(chisel.width_m(), 0.019, "it starts at 19 mm")
	chisel.cycle_width()
	T.eq(chisel.width_m(), 0.025, "B / Y goes up through the widths")
	chisel.cycle_width()
	chisel.cycle_width()
	chisel.cycle_width()
	T.eq(chisel.width_m(), 0.019, "and round again")
	var fresh := _flat_board(origin + Vector3(0, 0.0235, 2.0))
	await _wait(3)
	var fmass := fresh.mass
	var edge_dx := Chisel.TIP
	# the flat face 4 mm into the wood, edge at the start of the stroke, pushing along -Z
	var pose := func(z: float, depth: float) -> Transform3D:
		return Transform3D(Basis.IDENTITY, origin + Vector3(0, top - depth, z) - edge_dx)
	T.eq(chisel.pare_step(false), false, "without the trigger nothing happens")
	for i in 32:
		chisel.global_transform = pose.call(2.3 - float(i) * 0.008, 0.004)
		chisel.pare_step(true)
	T.truthy(chisel.is_paring(), "with the trigger down and the edge in the wood it is paring")
	T.truthy(chisel.last_status.contains("Paring"), "and says so: %s" % chisel.last_status)
	chisel.pare_step(false)
	T.eq(chisel.strokes, 1, "letting go of the trigger takes the wood off")
	var pared := _find_piece(origin + Vector3(0, 0.0235, 2.0))
	T.truthy(pared != null and fmass - pared.mass > 0.004 and fmass - pared.mass < 0.02, "a few grams of wood came off (%.3f kg)" % (fmass - pared.mass))
	var p0 := origin + Vector3(0, top, 2.15)
	T.truthy(not _has_wood(pared, p0 + Vector3(0, -0.002, 0)) and _has_wood(pared, p0 + Vector3(0, -0.006, 0)), "4 mm off the top: empty at 2 mm, wood at 6 mm")
	T.truthy(not _has_wood(pared, p0 + Vector3(0.008, -0.002, 0)) and _has_wood(pared, p0 + Vector3(0.016, -0.002, 0)), "over the 19 mm width of the chisel")
	# a second stroke goes deeper than the first, at most 6 mm more
	var depth_before := Chisel.surface_depth(pared, Vector3.DOWN, PackedVector3Array([p0]))
	T.near(depth_before["surface"], 0.004, 0.001, "the surface under the path is now 4 mm down")
	for i in 32:
		chisel.global_transform = pose.call(2.3 - float(i) * 0.008, 0.012)      # pressed 12 mm: only 6 mm more can come off
		chisel.pare_step(true)
	chisel.pare_step(false)
	T.eq(chisel.strokes, 2, "a second stroke")
	var pared2 := _find_piece(origin + Vector3(0, 0.0235, 2.0))
	T.truthy(not _has_wood(pared2, p0 + Vector3(0, -0.008, 0)) and _has_wood(pared2, p0 + Vector3(0, -0.0115, 0)), "it went 6 mm deeper, not the 8 mm it was pressed (wood back at 11.5 mm)")
	# a stroke with the edge not down in the cut does nothing
	var strokes_before := chisel.strokes
	for i in 20:
		chisel.global_transform = pose.call(2.3 - float(i) * 0.008, 0.002)
		chisel.pare_step(true)
	var hint := chisel.last_status
	chisel.pare_step(false)
	T.eq(chisel.strokes, strokes_before, "held above the floor of the cut, it cuts nothing")
	T.truthy(hint != "", "and says what to do: %s" % hint)
	# keep going until the bottom: it will not cut through
	var guard := 0
	while chisel.strokes < 12 and guard < 12:
		guard += 1
		var surf := Chisel.surface_depth(_find_piece(origin + Vector3(0, 0.0235, 2.0)), Vector3.DOWN, PackedVector3Array([p0]))
		for i in 32:
			chisel.global_transform = pose.call(2.3 - float(i) * 0.008, float(surf["surface"]) + 0.01)
			chisel.pare_step(true)
		chisel.pare_step(false)
	var last := _find_piece(origin + Vector3(0, 0.0235, 2.0))
	T.truthy(_has_wood(last, p0 + Vector3(0, -0.0455, 0)) or float(Chisel.surface_depth(last, Vector3.DOWN, PackedVector3Array([p0]))["surface"]) < 0.0475, "pared right down it still leaves a 2 mm skin: it never cuts through")
	chisel.free()
	for n in [fresh, last, slotted, ground]:
		if is_instance_valid(n):
			n.free()
	ObjectBudget.reset()
