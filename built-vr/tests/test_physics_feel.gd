extends RefCounted
## Physics feel: shared materials (friction, bounce), stacks that stay put, thin fast objects that do not tunnel.

var _tree: SceneTree

func _ground() -> StaticBody3D:
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(80, 1, 80)
	cs.shape = b
	cs.position.y = -0.5
	g.add_child(cs)
	g.collision_layer = 5
	_tree.root.add_child(g)
	return g

func _wait(frames: int) -> void:
	for i in frames:
		await _tree.physics_frame

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 400

	# ---------------- materials
	var a := PhysicsMats.for_material("c16", 0.85)
	var b := PhysicsMats.for_material("c16", 0.85)
	T.truthy(a == b, "the same stuff shares one physics material")
	T.near(a.friction, float(MaterialDB.get_material("c16")["friction_static"]) * 0.85, 1e-6, "timber friction comes from the material data")
	T.near(PhysicsMats.for_material("wool").bounce, 0.0, 1e-9, "insulation does not bounce")
	T.truthy(PhysicsMats.for_material("wool").absorbent and PhysicsMats.for_material("wool").rough, "and is rough and absorbent")
	T.truthy(PhysicsMats.for_material("steel").bounce > PhysicsMats.for_material("c16").bounce, "steel bounces a little more than wood")
	T.truthy(PhysicsMats.for_material("brick").rough, "brick grips")
	var plank := TimberFactory.build("c16", "4x2", 600.0)
	T.truthy(plank.physics_material_override == PhysicsMats.for_material("c16", 0.85), "timber pieces use the shared material")
	plank.free()
	var brick := MasonryUnit.new()
	brick.setup("brick")
	T.truthy(brick.physics_material_override == PhysicsMats.for_material("brick"), "bricks do too")
	brick.free()
	var strap := Connector.build("strap_300")
	T.truthy(strap.physics_material_override == PhysicsMats.for_material("galv_steel"), "and steel connectors")
	strap.free()

	# ---------------- Jolt is tuned for stacking
	T.truthy(int(ProjectSettings.get_setting("physics/jolt_physics_3d/simulation/position_steps")) >= 6, "more position steps than the default (2): a rope with a heavy weight on it stretches less")
	T.truthy(int(ProjectSettings.get_setting("physics/jolt_physics_3d/simulation/velocity_steps")) >= 40, "and many velocity steps: a tall stack of heavy plates needs them (12 sheets sink to 70% with the default 10)")

	# ---------------- a tall stack of sheets stays where it was put
	var ground := _ground()
	var sheets: Array = []
	for i in 12:
		var s := TimberFactory.sheet("plywood", 18.0, Vector2(1200, 600))
		_tree.root.add_child(s)
		s.global_position = Vector3(0, 0.009 + i * 0.0182, 0)      # a hair of air between sheets
		sheets.append(s)
	await _wait(216)       # three seconds
	var top: Grabbable = sheets[11]
	T.truthy(absf(top.global_position.x) < 0.005 and absf(top.global_position.z) < 0.005, "twelve sheets stay stacked: top drifted %.1f mm" % (Vector2(top.global_position.x, top.global_position.z).length() * 1000.0))
	T.truthy(absf(top.global_position.y - (0.009 + 11 * 0.018)) < 0.006, "and has not sunk or popped: top at %.1f mm (stack of 12 x 18 mm)" % (top.global_position.y * 1000.0))
	for s in sheets:
		s.free()
	# a wall of bricks: ten courses, running bond
	var wall: Array = []
	for course in 10:
		for k in 4:
			var br := MasonryUnit.new()
			br.setup("brick")
			_tree.root.add_child(br)
			var off := 0.0 if course % 2 == 0 else 0.1075
			br.global_position = Vector3(k * 0.2155 + off, 0.0325 + course * 0.0655, 0)
			wall.append(br)
	await _wait(216)
	var worst := 0.0
	for k in wall.size():
		var br: Grabbable = wall[k]
		var course := k / 4
		var col := k % 4
		var off := 0.0 if course % 2 == 0 else 0.1075
		var want := Vector3(col * 0.2155 + off, 0.0325 + course * 0.0655, 0)
		worst = maxf(worst, br.global_position.distance_to(want))
	T.truthy(worst < 0.012, "a dry-stacked ten course brick wall stands (worst brick moved %.1f mm)" % (worst * 1000.0))
	for br in wall:
		br.free()

	# ---------------- thin and fast things do not tunnel
	var bar := TimberFactory.build("c16", "4x2", 1200.0)
	bar.freeze = true
	_tree.root.add_child(bar)
	bar.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.0235, 0))
	var plate := Connector.build("gusset_plate")        # a 2 mm plate fired at 25 m/s onto the ground
	_tree.root.add_child(plate)
	plate.global_position = Vector3(5, 3.0, 0)
	plate.linear_velocity = Vector3(0, -25, 0)
	var bit := BitItem.build("bit_twist_4")              # a 4 mm bit
	_tree.root.add_child(bit)
	bit.global_position = Vector3(6, 3.0, 0)
	bit.linear_velocity = Vector3(0, -25, 0)
	var nail := FastenerItem.build("nail_50")
	_tree.root.add_child(nail)
	nail.global_position = Vector3(7, 3.0, 0)
	nail.linear_velocity = Vector3(0, -25, 0)
	var on_bar := Connector.build("strap_300")
	_tree.root.add_child(on_bar)
	on_bar.global_position = Vector3(0, 2.0, 0)
	on_bar.linear_velocity = Vector3(0, -20, 0)
	await _wait(144)
	for body in [plate, bit, nail]:
		T.truthy(body.global_position.y > -0.05, "a fast thin %s lands on the ground and does not pass through (y %.1f mm)" % [body.get_class(), body.global_position.y * 1000.0])
	T.truthy(on_bar.global_position.y > 0.04, "a strap fired onto a board stays on top of it (y %.1f mm)" % (on_bar.global_position.y * 1000.0))
	for body in [plate, bit, nail, on_bar, bar]:
		body.free()
	ground.free()
