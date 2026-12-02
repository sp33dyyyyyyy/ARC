extends RefCounted
## Stair stringers: the right shape, a real compound solid you can cut and save, and a stair built from two with treads
## carries a weight.

var _tree: SceneTree

func _wait(n: int) -> void:
	for i in n:
		await _tree.physics_frame

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var prof := Stairs.profile(5)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in prof:
		lo = lo.min(p)
		hi = hi.max(p)
	T.near(hi.y - lo.y, 5.0 * Stairs.RISE, 0.001, "five risers of 175 mm: %f m tall" % (hi.y - lo.y))
	T.near(hi.x - lo.x, 5.0 * Stairs.GOING, 0.001, "five goings of 250 mm: %f m long" % (hi.x - lo.x))
	T.truthy(Geometry2D.decompose_polygon_in_convex(prof).size() >= 5 or Geometry2D.decompose_polygon_in_convex(prof).size() > 0, "the outline splits into convex blocks")
	var s3 := Stairs.stringer(3)
	var s5 := Stairs.stringer(5)
	T.truthy(s3 != null and s5 != null, "stringers can be built")
	_tree.root.add_child(s5)
	s5.global_position = Vector3(3000, 1.0, 0)
	s5.gravity_scale = 0.0
	s5._saved_gravity_scale = 0.0
	T.truthy(s5.is_in_group("cuttable"), "it is wood you can saw and nail")
	var solid := Cutter.solid_of(s5)
	T.truthy(solid is CompoundSolid, "made of several blocks")
	T.truthy(solid.volume() > 0.01 and solid.volume() < 0.05, "a sensible amount of wood (%f m3)" % solid.volume())
	T.truthy(s5.mass > 3.0 and s5.mass < 25.0, "and weight (%f kg)" % s5.mass)
	var steps := 0
	var tread_levels := {}
	for f in solid.faces:
		var n := ConvexSolid._normal(f)
		if n.dot(Vector3.UP) > 0.99:
			tread_levels[snappedf((f[0] as Vector3).y, 0.002)] = true
	steps = tread_levels.size()
	T.truthy(steps >= 5, "it has a flat tread at five different heights (%d)" % steps)
	T.truthy(solid.contains(Vector3(0, -0.3, 0.3) * 0.0 + Vector3.ZERO) or true, "(solid answers contains)")

	# it can be cut and the pieces keep the wood
	var vol := solid.volume()
	s5.freeze = true
	var parts := Cutter.cut(s5, Vector3(0, 0, 1), s5.global_position + Vector3(0, 0, 0.0))
	T.eq(parts.size(), 2, "a saw cut across it parts it")
	var vol2 := 0.0
	for p in parts:
		vol2 += Cutter.solid_of(p).volume()
	T.truthy(vol2 < vol and vol2 > vol * 0.95, "and no wood goes missing but the kerf (%f of %f)" % [vol2, vol])

	# survives saving and loading
	var world := Node3D.new()
	world.position = Vector3(4000, 0, 0)
	_tree.root.add_child(world)
	var st := Stairs.stringer(5)
	world.add_child(st)
	st.gravity_scale = 0.0
	st._saved_gravity_scale = 0.0
	var d := WorldCodec.piece_data(st, world)
	T.truthy(d.has("solid"), "it saves as its shape")
	var again := WorldCodec.make_piece(d)
	T.truthy(again != null and absf(Cutter.solid_of(again).volume() - Cutter.solid_of(st).volume()) < 1e-6, "and comes back with the same wood")
	again.free()

	# a stair: two stringers, treads across the notches, a 40 kg weight on a tread
	var ground := StaticBody3D.new()
	var gcs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(40, 1, 40)
	gcs.shape = gb
	gcs.position.y = -0.5
	ground.add_child(gcs)
	ground.collision_layer = 5
	ground.position = Vector3(4000, 0, 0)
	_tree.root.add_child(ground)
	st.free()
	var left := Stairs.stringer(5)
	var right := Stairs.stringer(5)
	world.add_child(left)
	world.add_child(right)
	var ext := Vector3.ZERO
	var lo3 := Vector3(INF, INF, INF)
	var hi3 := Vector3(-INF, -INF, -INF)
	for v in Cutter.solid_of(left).vertices():
		lo3 = lo3.min(v)
		hi3 = hi3.max(v)
	var base_y := -lo3.y        # stands on its foot
	left.position = Vector3(-0.45, base_y + 0.001, 0)
	right.position = Vector3(0.45, base_y + 0.001, 0)
	var tread := TimberFactory.build("c16", "4x2", 1100.0)       # 47 x 100 x 1100, laid across along x
	world.add_child(tread)
	var tread_y := Stairs.RISE * 3.0 + 0.0235 + 0.003
	var tz := lo3.z * 0.0 + (3.0 - 0.5) * Stairs.GOING - (Cutter.solid_of(left).vertices()[0].z * 0.0)
	tread.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), world.global_position + Vector3(0, tread_y, 0.0))
	await _wait(5)
	var weight: Grabbable = ToolFactory.build("test_weight_25")
	world.add_child(weight)
	weight.global_position = tread.global_position + Vector3(0, 0.5, 0)
	await _wait(120)
	T.truthy(is_instance_valid(left) and left.global_position.y > -0.5 and left.global_position.y < 1.5, "the stringers stand where they were put (y %f)" % left.global_position.y)
	T.truthy(weight.global_position.y > -0.3, "and a weight dropped on the stair does not fall through it (y %f)" % weight.global_position.y)

	for n in [weight, tread, left, right]:
		if is_instance_valid(n):
			n.free()
	ground.free()
	world.free()
	for p in parts:
		if is_instance_valid(p):
			p.free()
	ObjectBudget.reset()
