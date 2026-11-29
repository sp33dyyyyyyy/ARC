extends RefCounted
## What a person sawing expects: the blade rests on the wood until a cut is started, then stays in its groove
## until yanked sideways or lifted out, and the same cut can be picked up again.

const FAKE_HAND_SRC := "extends Node3D\nfunc trigger_value() -> float:\n\treturn 1.0\nfunc pulse(_a, _b) -> void:\n\tpass\n"
const TOP := 0.10   # top face of the bar (bar centre y = 0.05, 100 mm wide)

var _tree: SceneTree
var _ground: StaticBody3D
var _bar: Grabbable
var _saw: HandSaw
var _hand: Node3D
var _base_basis := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))
var _t := 0.0

func _setup() -> void:
	_ground = StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(50, 1, 50)
	gs.shape = gb
	gs.position.y = -0.5
	_ground.add_child(gs)
	_ground.collision_layer = 5
	_tree.root.add_child(_ground)
	_bar = TimberFactory.build("c16", "4x2", 2400.0)
	_bar.position = Vector3(0, 0.05, 0)
	_bar.freeze = true
	_tree.root.add_child(_bar)
	_saw = ToolFactory.build("hand_saw")
	_saw.gravity_scale = 0.0
	_tree.root.add_child(_saw)
	var s := GDScript.new()
	s.source_code = FAKE_HAND_SRC
	s.reload()
	_hand = s.new()
	_tree.root.add_child(_hand)
	var start := Transform3D(_base_basis, Vector3(-0.30, TOP + _saw.teeth_height() + 0.01, 0))
	_saw.global_transform = start
	_hand.global_transform = start
	_saw.grab(_hand)
	_t = 0.0

func _teardown() -> void:
	_saw.release(_hand)
	for c in _tree.root.get_children():
		if c is Grabbable and c.is_in_group("cuttable") and c != _bar:
			c.free()
	for n in [_hand, _saw, _bar, _ground]:
		if is_instance_valid(n):
			n.free()

# Moves the hand for `frames` physics frames. `pose` gets time and returns [x, y_above_resting, z_offset, yaw_deg].
func _drive(frames: int, pose: Callable) -> void:
	for i in frames:
		await _tree.physics_frame
		_t += 1.0 / 72.0
		var p: Array = pose.call(_t)
		var b := _base_basis * Basis.from_euler(Vector3(0, deg_to_rad(p[3]), 0))
		_hand.global_transform = Transform3D(b, Vector3(p[0], TOP + _saw.teeth_height() + p[1], p[2]))

func _stroke_x(t: float) -> float:
	return -0.30 + 0.15 * sin(TAU * 1.3 * t)

func _kerf_depth() -> float:
	return _bar.kerfs[0].depth if is_instance_valid(_bar) and _bar.kerfs.size() > 0 else 0.0

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Settings.set_value("cut_speed", 2.5)

	# ---- 1. the blade cannot pass through the wood
	_setup()
	await _drive(72, func(t): return [-0.30, 0.01 - minf(t, 1.0) * 0.09, 0.0, 0.0])   # hand pushes 8 cm "into" the bar, no strokes
	var worst_in := 0.0
	for tooth in HandSaw.TEETH:
		var w: Vector3 = _saw.global_transform * tooth
		if absf(w.x) < 0.0235 and absf(w.z) < 1.2:   # tooth is over the bar
			worst_in = maxf(worst_in, TOP - w.y)
	T.truthy(worst_in < 0.008, "the blade rests on the wood and does not pass through it (8 cm of hand push, under 8 mm in): teeth %f mm into the bar" % (worst_in * 1000.0))
	T.eq(_bar.kerfs.size(), 0, "pressing without sawing does not start a cut")
	T.eq(_saw.is_guided(), false, "and the saw is not in a groove")
	_teardown()

	# ---- 2. start a cut, stay on its line against hand wobble
	_setup()
	var worst_offset := 0.0
	var worst_tilt := 0.0
	var frames := 0
	var pose2 := func(t: float) -> Array:
		var depth := _kerf_depth()
		var press := 0.0 if depth <= 0.0 else -(depth + 0.012)
		return [_stroke_x(t), -0.001 + press, 0.03 * sin(t * 3.0), 12.0 * sin(t * 2.3)]   # 3 cm of drift and 12 degrees of twist
	for chunk in 14:
		await _drive(36, pose2)
		if _kerf_depth() > 0.012 and is_instance_valid(_bar):
			var k: CutProgress = _bar.kerfs[0]
			var local := _bar.global_transform.affine_inverse() * _saw.global_transform
			worst_offset = maxf(worst_offset, absf(k.n.dot(local.origin) - k.d))
			worst_tilt = maxf(worst_tilt, rad_to_deg(acos(clampf(absf(local.basis.x.normalized().dot(k.n)), 0.0, 1.0))))
			frames += 1
		if not is_instance_valid(_bar):
			break
	T.truthy(frames > 3, "a cut got going and was sampled, depth %f" % _kerf_depth())
	T.truthy(worst_offset < 0.006, "the saw stays on the cut line despite 3 cm of hand drift, worst %f mm" % (worst_offset * 1000.0))
	T.truthy(worst_tilt < 6.0, "and the blade stays in the plane despite a 12 degree twist, worst %f degrees" % worst_tilt)
	_teardown()

	# ---- 3. yank it out sideways, then pick the same cut up again
	_setup()
	await _drive(72 * 3, func(t):
		var depth := _kerf_depth()
		return [_stroke_x(t), -0.001 - (depth + 0.012 if depth > 0.0 else 0.0), 0.0, 0.0])
	var first_kerf: CutProgress = _bar.kerfs[0]
	var depth_before := first_kerf.depth
	T.truthy(depth_before > 0.02, "a cut is under way, %f mm deep" % (depth_before * 1000.0))
	T.eq(_saw.is_guided(), true, "the saw is guided in its groove")
	await _drive(20, func(t): return [_stroke_x(t), -(depth_before + 0.012), 0.14, 0.0])   # a hard yank 14 cm sideways
	T.eq(_saw.is_guided(), false, "pulling hard sideways tears it out of the groove")
	await _drive(40, func(t): return [-0.30, 0.15, 0.3, 0.0])                             # lift it well clear
	T.eq(_saw.get_collision_exceptions().size(), 0, "once clear, the saw collides with the wood again")
	T.eq(_bar.kerfs.size(), 1, "the groove stays in the wood")
	T.near(_bar.kerfs[0].depth, depth_before, 0.003, "and keeps its depth")
	T.truthy(is_instance_valid(_bar.get_node_or_null("Kerf0")), "the groove is still visible")
	await _drive(50, func(t): return [-0.30, 0.005, 0.0, 0.0])                            # back over the groove, teeth just on the surface
	await _drive(72 * 3, func(t):
		var depth := _kerf_depth()
		return [_stroke_x(t), -0.001 - (depth + 0.012 if depth > 0.0 else 0.0), 0.0, 0.0])
	T.eq(_bar.kerfs.size() if is_instance_valid(_bar) else -1, 1, "carrying on uses the same cut, no second groove")
	T.truthy(not is_instance_valid(_bar) or _bar.kerfs[0] == first_kerf, "it is the very same kerf")
	T.truthy(not is_instance_valid(_bar) or _bar.kerfs[0].depth > depth_before + 0.005, "and it carried on from where it left off")
	_teardown()

	# ---- 4. lifting it out frees it without any force
	_setup()
	await _drive(72 * 2, func(t):
		var depth := _kerf_depth()
		return [_stroke_x(t), -0.001 - (depth + 0.012 if depth > 0.0 else 0.0), 0.0, 0.0])
	T.eq(_saw.is_guided(), true, "guided again")
	await _drive(40, func(t): return [_stroke_x(t), 0.12, 0.0, 0.0])
	T.eq(_saw.is_guided(), false, "lifting the saw straight out of the cut frees it")
	_teardown()
	Settings.load_from("user://__none__.cfg")
	ObjectBudget.reset()
