extends RefCounted
## Cut guides: the line on the wood, snapping to a pencil line, and the saw rail.

class StubHand extends Node3D:
	func pulse(_a: float, _s: float) -> void:
		pass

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

func _flat_board(at: Vector3, len_mm := 1200.0) -> Grabbable:
	var b := TimberFactory.build("c16", "4x2", len_mm)
	_tree.root.add_child(b)
	b.freeze = true
	b.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), at)      # lying flat, long axis along world Z
	return b

func _angle(a: Basis, b: Basis) -> float:
	return rad_to_deg(a.get_rotation_quaternion().angle_to(b.get_rotation_quaternion()))

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Settings.set_value("cut_line", true)
	Settings.set_value("line_assist", true)
	var origin := Vector3(100, 0, 0)
	var ground := _ground(origin)
	var board := _flat_board(origin + Vector3(0, 0.0235, 0))
	await _wait(3)

	# ---------------- the line on the wood
	var tool := Node3D.new()
	_tree.root.add_child(tool)
	tool.global_position = origin + Vector3(0, 0.15, 0.1)
	var t := CutLine.trace(tool, tool.global_position, Vector3.RIGHT, Vector3(0, 0, -1))
	T.truthy(not t.is_empty() and t["piece"] == board, "a saw hovering over a board finds it")
	var a: Vector3 = t["from"]
	var b: Vector3 = t["to"]
	T.truthy(absf(a.x - b.x) < 0.001 and absf(a.y - 0.047) < 0.002, "the line is along the blade plane (x constant), on the top face (%.3f)" % a.y)
	T.truthy(b.z < a.z, "and runs the way the saw goes, forward")
	T.truthy(b.z < origin.z - 0.5 and a.z > origin.z + 0.1, "from just behind the blade to the end of the board (%.2f to %.2f)" % [a.z, b.z])
	T.eq(CutLine.trace(tool, origin + Vector3(2.0, 0.15, 0.0), Vector3.RIGHT, Vector3(0, 0, -1)), {}, "over bare ground there is no line")
	var rock := _ground(origin + Vector3(0, 0, 3.5))
	rock.global_position = origin + Vector3(1.5, 0.3, 0)
	T.eq(CutLine.trace(tool, origin + Vector3(1.5, 0.45, 0.0), Vector3.RIGHT, Vector3(0, 0, -1)), {}, "nor over something that is not timber")
	var tilted := CutLine.trace(tool, tool.global_position, Basis(Vector3(0, 0, -1), 0.2) * Vector3.RIGHT, Vector3(0, 0, -1))
	T.truthy(not tilted.is_empty(), "a tilted blade still finds the wood")
	var line := CutLine.new()
	_tree.root.add_child(line)
	line.show_trace(t)
	T.truthy(line.visible and absf(line.global_position.x - origin.x) < 0.01 and absf(line.global_position.y - 0.0482) < 0.003, "the line is drawn on the board")
	T.truthy(absf(line._mi.scale.z - a.distance_to(b)) < 0.01, "as long as the cut would be (%.2f m)" % line._mi.scale.z)
	line.show_trace({})
	T.eq(line.visible, false, "and goes away when the saw is lifted off")
	line.free()

	# ---------------- snapping to a pencil line
	var marked := _flat_board(origin + Vector3(0, 0.0235, 2.0))
	var stroke := PackedVector3Array()
	for i in 17:
		stroke.append(Vector3(0.0235, -0.04 + float(i) * 0.005, 0.2))        # a straight line across the top face, in the board's own space
	marked.set_meta("marks", [stroke])
	var down := Vector3(-1, 0, 0)
	var s1 := LineAssist.snap(marked, Vector3(0, 0, 1), 0.212, down)
	T.truthy(s1["snapped"] and absf(float(s1["d"]) - 0.2) < 0.001, "a cut 12 mm from the line moves onto it (d %.3f)" % float(s1["d"]))
	var s2 := LineAssist.snap(marked, Vector3(0, 0, 1), 0.26, down)
	T.eq(s2["snapped"], false, "6 cm away it leaves the saw alone")
	var skew := Vector3(0, sin(deg_to_rad(5.0)), cos(deg_to_rad(5.0)))
	var s3 := LineAssist.snap(marked, skew, 0.2, down)
	T.truthy(s3["snapped"] and absf((s3["n"] as Vector3).dot(Vector3(0, 0, 1)) - 1.0) < 0.001, "a blade 5 degrees off is straightened onto the line")
	var steep := Vector3(0, sin(deg_to_rad(15.0)), cos(deg_to_rad(15.0)))
	T.eq(LineAssist.snap(marked, steep, 0.2, down)["snapped"], false, "15 degrees off is a different cut")
	var wobbly := PackedVector3Array()
	for i in 17:
		wobbly.append(Vector3(0.0235, -0.04 + float(i) * 0.005, 0.2 + (0.012 if i % 2 == 0 else -0.012)))
	marked.set_meta("marks", [wobbly])
	T.eq(LineAssist.snap(marked, Vector3(0, 0, 1), 0.2, down)["snapped"], false, "a scribble is not a line")
	marked.set_meta("marks", [stroke])
	Settings.set_value("line_assist", false)
	T.eq(LineAssist.snap(marked, Vector3(0, 0, 1), 0.212, down)["snapped"], false, "with the setting off nothing snaps")
	Settings.set_value("line_assist", true)
	# end to end: a hand saw started 12 mm off the line cuts on it
	Settings.set_value("cut_speed", 1.0)
	var saw: HandSaw = ToolFactory.build("hand_saw")
	saw.freeze = true
	_tree.root.add_child(saw)
	var top := 0.047
	saw.global_transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), origin + Vector3(-0.1, top + saw.teeth_height(), 2.0 + 0.212))
	await _wait(2)
	saw.saw_step(0.02)
	T.eq(marked.kerfs.size(), 1, "the saw started a cut")
	T.truthy(marked.kerfs[0].on_line and absf(marked.kerfs[0].d - 0.2) < 0.002, "on the pencil line, not where the saw happened to be (d %.3f)" % marked.kerfs[0].d)
	T.truthy(saw.status_text().contains("your line") or saw.last_status.contains("your line") or saw.last_status.contains("Press"), "and the saw says it is on your line: %s" % saw.last_status)
	saw.free()

	# ---------------- the saw rail
	var rail := CutRail.new()
	_tree.root.add_child(rail)
	rail.freeze = true
	rail.global_transform = Transform3D(Basis.IDENTITY, origin + Vector3(5, 0.01, 0))
	T.truthy(rail.is_in_group("cut_rails") and not rail.is_in_group("cuttable"), "the rail is a guide and no saw can cut it")
	var base := origin + Vector3(5, 0.1, 0)
	var g1 := CutRail.guide(_tree, base + Vector3(-0.085, 0, 0), Basis.IDENTITY)
	T.truthy(not g1.is_empty() and absf(((g1["pos"] as Vector3) - base).x + 0.07) < 0.001, "a saw 1.5 cm off a rail on its blade side is drawn against it: blade 7 cm from the middle")
	var g2 := CutRail.guide(_tree, base + Vector3(0.155, 0, 0), Basis.IDENTITY)
	T.truthy(not g2.is_empty() and absf(((g2["pos"] as Vector3) - base).x - 0.14) < 0.001, "and with the rail on the other side, 14 cm")
	var crooked := Basis(Vector3.UP, deg_to_rad(9.0))
	var g3 := CutRail.guide(_tree, base + Vector3(-0.08, 0, 0), crooked)
	T.truthy(not g3.is_empty() and absf(((g3["basis"] as Basis) * Vector3(0, 0, -1)).x) < 0.01, "a saw 9 degrees crooked is turned along the rail")
	T.eq(CutRail.guide(_tree, base + Vector3(-0.2, 0, 0), Basis.IDENTITY), {}, "a saw further off is left alone")
	T.eq(CutRail.guide(_tree, base + Vector3(-0.085, 0, 0), Basis(Vector3.UP, deg_to_rad(30.0))), {}, "so is one crossing the rail at 30 degrees")
	T.eq(CutRail.guide(_tree, base + Vector3(-0.085, 0, 0.9), Basis.IDENTITY), {}, "and one past the end of it")
	T.eq(CutRail.guide(_tree, base + Vector3(-0.085, 0.4, 0), Basis.IDENTITY), {}, "or held high above it")
	var csaw: CircularSaw = ToolFactory.build("circular_saw")
	csaw.freeze = true
	_tree.root.add_child(csaw)
	var out: Array = []
	for i in 14:
		out = csaw._adjust_target(base + Vector3(-0.085, 0, 0), crooked, DT)
	T.truthy(absf((out[0] as Vector3).x - base.x + 0.07) < 0.002 and absf(((out[1] as Basis) * Vector3(0, 0, -1)).x) < 0.01, "the circular saw is held along the rail once it settles")
	var first: Array = csaw._adjust_target(base + Vector3(-0.2, 0, 0), crooked, DT)
	T.truthy(_angle(first[1], out[1]) < 12.0, "and it is eased off the rail, not snapped, when the hand moves away")
	csaw.free()
	# let go over a board: it stays
	var rail_board := _flat_board(origin + Vector3(8, 0.0235, 0))
	await _wait(3)
	rail.freeze = false
	rail.global_transform = Transform3D(Basis.IDENTITY, origin + Vector3(8, 0.047 + 0.004, 0))
	await _wait(3)
	rail._stick_to_wood()
	T.truthy(rail.freeze and rail.anchored, "a rail let go on a board stays where it is")
	var hand := StubHand.new()
	_tree.root.add_child(hand)
	hand.global_position = rail.global_position
	rail.grab(hand)
	T.truthy(not rail.freeze and not rail.anchored, "and comes free when you pick it up")
	rail.release(hand)
	rail.anchored = false
	rail.freeze = true
	rail.global_position = origin + Vector3(8, 3, 0)
	rail._stick_to_wood()
	T.truthy(not rail.anchored, "in mid air it does not stick")

	for n in [tool, rock, rail_board, marked, board, rail, ground, hand]:
		if is_instance_valid(n):
			n.free()
	ObjectBudget.reset()
