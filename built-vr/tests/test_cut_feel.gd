extends RefCounted
## What cutting feels and sounds like: the circular saw's pitch drops and its grip buzzes harder under load, a blunt blade
## takes more effort, and the dust is thrown the way the blade moves.

const DT := 1.0 / 72.0
var _tree: SceneTree

func _wait(n: int) -> void:
	for i in n:
		await _tree.physics_frame

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Settings.set_value("battery_infinite", true)

	# ---------------- the numbers
	var idle := CircularSaw.engine_pitch(1.0, 0.0)
	var loaded := CircularSaw.engine_pitch(1.0, 1.0)
	T.truthy(loaded < idle * 0.8 and loaded > idle * 0.6, "a loaded motor sits about a quarter lower in pitch (%.2f against %.2f)" % [loaded, idle])
	T.truthy(CircularSaw.engine_pitch(0.5, 0.0) < idle, "and a spinning-up motor is lower than a full-speed one")
	T.near(CircularSaw.engine_pitch(1.0, 3.0), CircularSaw.engine_pitch(1.0, 1.5), 1e-6, "the drop stops at some point")
	T.truthy(CircularSaw.haptic_amount(1.0, 1.0) > CircularSaw.haptic_amount(0.1, 1.0), "a harder push buzzes the hand more")
	T.truthy(CircularSaw.haptic_amount(0.5, 0.3) > CircularSaw.haptic_amount(0.5, 1.0), "and so does a blunt blade")
	T.truthy(CircularSaw.haptic_amount(5.0, 0.0) <= 0.8, "but never past a firm buzz")
	T.near(HandSaw.new().effort(), 1.0, 1e-6, "a sharp hand saw takes the usual effort")
	var dull := HandSaw.new()
	dull.blade.wear = 0.9
	T.truthy(dull.effort() > 2.0, "a worn-out one takes more than twice as much (%.1f)" % dull.effort())
	dull.free()
	T.truthy(HandSaw.dust_direction(0.1).z < 0.0 and HandSaw.dust_direction(-0.1).z > 0.0, "the dust goes with the stroke, forward on a push and back on a pull")
	T.truthy(HandSaw.dust_direction(0.1).y > 0.0, "and up")

	# ---------------- the saw in the wood
	var origin := Vector3(300, 0, 0)
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(6, 1, 6)
	cs.shape = bs
	ground.add_child(cs)
	ground.collision_layer = 5
	_tree.root.add_child(ground)
	ground.global_position = origin + Vector3(0, -0.5, 0)
	var saw: CircularSaw = ToolFactory.build("circular_saw")
	saw.freeze = true
	_tree.root.add_child(saw)
	T.truthy(saw._dust.direction.z > 0.3 and saw._dust.direction.y > 0.2, "the saw's dust is thrown out of the back and up")
	saw.depth_index = 2                       # 65 mm: right through the board
	saw.spin = 1.0
	var easy_load := 0.0
	var hard_load := 0.0
	var board := TimberFactory.build("c16", "4x2", 1200.0)
	_tree.root.add_child(board)
	board.freeze = true
	board.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), origin + Vector3(0, 0.0235, 0))
	await _wait(3)
	for i in 30:
		saw.global_transform = Transform3D(Basis.IDENTITY, origin + Vector3(0, 0.047, 0.5 - float(i) * 0.002))
		saw.cut_step(0.002, DT)
	easy_load = saw.load_ratio
	var hard_board := TimberFactory.build("c16", "4x2", 1200.0)
	_tree.root.add_child(hard_board)
	hard_board.freeze = true
	hard_board.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), origin + Vector3(0, 0.0235, 2.0))
	await _wait(3)
	saw.load_ratio = 0.0
	saw.spin = 1.0                            # (it spins down while the test waits: nobody has the trigger)
	for i in 20:
		saw.global_transform = Transform3D(Basis.IDENTITY, origin + Vector3(0, 0.047, 2.5 - float(i) * 0.015))
		saw.cut_step(0.015, DT)
	hard_load = saw.load_ratio
	T.truthy(hard_load > easy_load + 0.3, "pushing hard loads the saw more than a gentle feed (%.2f against %.2f)" % [hard_load, easy_load])
	T.truthy(easy_load < 0.8, "a gentle feed is under the limit (%.2f)" % easy_load)
	saw.free()
	for n in [board, hard_board, ground]:
		if is_instance_valid(n):
			n.free()
	for n in _tree.get_nodes_in_group("cuttable"):
		if is_instance_valid(n):
			n.free()
	ObjectBudget.reset()
