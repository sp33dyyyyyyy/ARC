extends RefCounted

func run() -> void:
	T.truthy(HoldController.max_hold_speed(1.0, 1) > HoldController.max_hold_speed(40.0, 1), "heavier is slower")
	T.truthy(HoldController.max_hold_speed(40.0, 2) > HoldController.max_hold_speed(40.0, 1), "two hands carry faster")
	T.truthy(HoldController.max_hold_speed(500.0, 1) >= 0.3, "never below floor speed")
	var v := HoldController.hold_velocity(Vector3.ZERO, Vector3(10, 0, 0), 1.0, 1, 0.016)
	T.near(v.length(), HoldController.max_hold_speed(1.0, 1), 0.001, "far target is speed clamped")
	var near_v := HoldController.hold_velocity(Vector3.ZERO, Vector3(0.001, 0, 0), 1.0, 1, 0.016)
	T.near(near_v.x, 0.001 / 0.016, 0.001, "near target reached in one step")
	T.near(Grabbable.clamp_throw_velocity(Vector3(100, 0, 0)).length(), 12.0, 0.001, "throw speed clamped")
	T.eq(Grabbable.clamp_throw_velocity(Vector3(1, 0, 0)), Vector3(1, 0, 0), "slow throw untouched")

	# Drop test: a body released from 3 m lands on the ground and rests on it (no tunnelling).
	var tree := Engine.get_main_loop() as SceneTree
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(100, 1, 100)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	tree.root.add_child(ground)
	var g := Grabbable.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.1, 0.1, 0.1)
	cs.shape = bs
	g.add_child(cs)
	g.mass = 5.0
	g.position = Vector3(0, 3, 0)
	tree.root.add_child(g)
	for i in 240:
		await tree.physics_frame
	T.truthy(g.position.y < 0.2 and g.position.y > 0.03, "dropped body rests on the ground, y=%f" % g.position.y)
	T.truthy(g.continuous_cd, "continuous collision detection enabled")
	g.queue_free()
	ground.queue_free()
