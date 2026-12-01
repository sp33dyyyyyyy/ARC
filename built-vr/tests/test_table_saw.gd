extends RefCounted
## The table saw: the switch, the fence, ripping a board by feeding it through, kickback when it is pushed crooked, and
## the cases it refuses (a board that is too thick or not flat on the table).

class StubHand extends Node3D:
	var trig := 0.0
	var rev := false
	func _ready() -> void:
		add_to_group("hands")
	func pulse(_a: float, _s: float) -> void:
		pass
	func trigger_value() -> float:
		return trig
	func reverse_pressed() -> bool:
		return rev

const DT := 1.0 / 72.0
const TOP := TableSaw.TABLE_TOP
var _tree: SceneTree

func _wait(n: int) -> void:
	for i in n:
		await _tree.physics_frame

func _board(len_mm: float, at: Vector3, on_edge := false) -> Grabbable:
	var b := TimberFactory.build("c16", "4x2", len_mm)
	_tree.root.add_child(b)
	b.freeze = true
	if on_edge:
		b.global_transform = Transform3D(Basis.IDENTITY, at)         # standing on its edge: 100 mm tall
	else:
		b.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), at)    # lying flat: 47 mm tall, long axis along Z
	return b

func _pieces_near(at: Vector3, radius: float) -> Array:
	var out: Array = []
	for n in _tree.get_nodes_in_group("cuttable"):
		if is_instance_valid(n) and (n as Node3D).global_position.distance_to(at) < radius:
			out.append(n)
	return out

## Feeds a board (by hand, frame by frame) from z_from to z_to at `step` metres a frame. Returns true if the saw cut it.
func _feed(saw: TableSaw, b: Grabbable, x: float, yaw_deg: float, z_from: float, z_to: float, step: float, y := TOP + 0.0235) -> void:
	var z := z_from
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Basis(Vector3.BACK, PI * 0.5)
	while z > z_to and is_instance_valid(b) and saw.kickbacks == 0:
		b.global_transform = Transform3D(basis, Vector3(x, y, z))
		saw.feed_step(DT)
		z -= step

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Settings.set_value("cut_speed", 1.0)
	var origin := Vector3(400, 0, 0)

	var saw: TableSaw = ToolFactory.build("table_saw")
	_tree.root.add_child(saw)
	saw.freeze = true
	saw.global_transform = Transform3D(Basis.IDENTITY, origin)
	saw.set_fence(2)                                  # 75 mm
	T.eq(saw.fence_x(), 0.075, "the fence is 75 mm from the blade")
	T.near(saw.fence_world().x - origin.x, 0.1, 0.001, "and its collider's middle is a half-fence further out")
	saw.cycle_fence()
	T.eq(saw.fence_x(), 0.1, "B / Y moves it on")
	saw.set_fence(2)
	T.eq(saw.is_on, false, "it starts off")

	# ---------------- ripping a 100 mm board against the fence at 75 mm: a 75 mm strip and a 25 mm waste
	saw.spin = 1.0
	var board := _board(1200.0, origin + Vector3(0.025, TOP + 0.0235, 0.75))
	var mass0 := board.mass
	saw.feed_step(DT)
	T.eq(board.has_meta("ts_cover"), false, "a board not yet at the blade has not started a cut")
	await _wait(2)
	_feed(saw, board, origin.x + 0.025, 0.0, origin.z + 0.75, origin.z - 0.8, 0.0035)
	T.eq(saw.cuts, 1, "pushed right through at 25 cm/s, it is ripped")
	T.eq(is_instance_valid(board), false, "the board was replaced by its pieces")
	var parts := _pieces_near(origin + Vector3(0, TOP, -0.0), 1.5)
	T.eq(parts.size(), 2, "two pieces")
	var big: Grabbable = parts[0] if parts[0].mass > parts[1].mass else parts[1]
	var small: Grabbable = parts[1] if big == parts[0] else parts[0]
	T.truthy(absf(big.mass / mass0 - 0.75) < 0.04 and absf(small.mass / mass0 - 0.25) < 0.04, "75 mm and 25 mm, less the kerf (%.2f and %.2f of the board)" % [big.mass / mass0, small.mass / mass0])
	T.truthy(float(big.get_meta("ragged", 0.0)) < 0.1, "at a steady feed the edge is clean")
	T.truthy(saw.last_status.begins_with("Ripped"), "and the saw says so: %s" % saw.last_status)
	for p in parts:
		p.free()

	# ---------------- pushed far too fast: a ragged edge
	var rushed := _board(1200.0, origin + Vector3(0.025, TOP + 0.0235, 0.75))
	await _wait(2)
	_feed(saw, rushed, origin.x + 0.025, 0.0, origin.z + 0.75, origin.z - 0.8, 0.02)
	T.eq(saw.cuts, 2, "shoved through at 1.4 m/s it is cut as well")
	var rp := _pieces_near(origin + Vector3(0, TOP, 0.0), 1.5)
	var worst := 0.0
	for p in rp:
		worst = maxf(worst, float(p.get_meta("ragged", 0.0)))
		p.free()
	T.truthy(worst > 0.2, "but the edge is rough (ragged %.2f)" % worst)

	# ---------------- pushed crooked: kickback
	var skew := _board(1200.0, origin + Vector3(0.025, TOP + 0.0235, 0.75))
	await _wait(2)
	var kb_before := saw.kickbacks
	_feed(saw, skew, origin.x + 0.025, 9.0, origin.z + 0.75, origin.z - 0.8, 0.0035)
	T.eq(saw.kickbacks, kb_before + 1, "a board pushed 9 degrees off the fence is grabbed by the blade")
	T.truthy(is_instance_valid(skew) and skew.linear_velocity.z > 4.0, "and thrown back at the operator at %.1f m/s" % skew.linear_velocity.z)
	T.truthy(saw.last_status.contains("KICKBACK"), "with a warning: %s" % saw.last_status)
	T.truthy(saw.cuts == 2, "and nothing was cut")
	skew.free()

	# ---------------- the refusals
	var tall := _board(1200.0, origin + Vector3(0.01, TOP + 0.05, 0.0), true)
	await _wait(2)
	saw.feed_step(DT)
	T.truthy(saw.last_status.contains("thick"), "a 100 mm board stood on its edge is too thick: %s" % saw.last_status)
	T.eq(tall.has_meta("ts_cover"), false, "and is not cut")
	tall.free()
	var lifted := _board(1200.0, origin + Vector3(0.025, TOP + 0.09, 0.0))
	await _wait(2)
	saw.feed_step(DT)
	T.truthy(saw.last_status.contains("flat"), "a board held up off the table: %s" % saw.last_status)
	lifted.free()
	var away := _board(1200.0, origin + Vector3(1.4, TOP + 0.0235, 0.0))
	saw.feed_step(DT)
	T.eq(away.has_meta("ts_cover"), false, "a board lying beside the saw is left alone")
	away.free()
	saw.spin = 0.0
	var idle := _board(1200.0, origin + Vector3(0.025, TOP + 0.0235, 0.0))
	saw.spin = 0.3
	await _wait(2)
	T.eq(idle.has_meta("ts_cover"), false, "an off saw cuts nothing")
	idle.free()

	# ---------------- the switch and the fence adjuster
	var hand := StubHand.new()
	_tree.root.add_child(hand)
	hand.global_position = saw.switch_world()
	hand.trig = 1.0
	await _wait(3)
	T.eq(saw.is_on, true, "a hand on the red switch with the trigger turns the saw on")
	hand.trig = 0.0
	await _wait(2)
	T.eq(saw.is_on, true, "letting go leaves it on")
	hand.trig = 1.0
	await _wait(2)
	T.eq(saw.is_on, false, "and again turns it off")
	hand.trig = 0.0
	await _wait(60)
	T.truthy(saw.spin < 0.5, "it spins down")
	hand.global_position = saw.fence_world()
	hand.rev = true
	var before := saw.fence_index
	await _wait(3)
	hand.rev = false
	T.eq(saw.fence_index, (before + 1) % TableSaw.FENCES.size(), "B / Y by the fence moves it")
	hand.free()

	# ---------------- it stays where it is put
	var floor_box := StaticBody3D.new()
	var fcs := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(6, 1, 6)
	fcs.shape = fb
	floor_box.add_child(fcs)
	floor_box.collision_layer = 5
	_tree.root.add_child(floor_box)
	floor_box.global_position = origin + Vector3(10, -0.5, 0)
	var drop: TableSaw = ToolFactory.build("table_saw")
	_tree.root.add_child(drop)
	drop.global_position = origin + Vector3(10, 0.05, 0)
	await _wait(120)
	T.truthy(drop.anchored, "set down upright, the table saw stays put")
	drop.free()
	floor_box.free()
	saw.free()
	ObjectBudget.reset()
