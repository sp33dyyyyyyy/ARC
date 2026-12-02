extends RefCounted
## Things spawn into clear space, not inside what is already there (pieces spawned inside each other used to be thrown
## apart at tens of metres a second), and nothing can be thrown faster than the physics limit.

var _tree: SceneTree

func _wait(n: int) -> void:
	for i in n:
		await _tree.physics_frame

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var ground := StaticBody3D.new()
	var gcs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(80, 1, 80)
	gcs.shape = gb
	gcs.position.y = -0.5
	ground.add_child(gcs)
	ground.collision_layer = 5
	ground.position = Vector3(5000, 0, 0)
	_tree.root.add_child(ground)
	var world := Node3D.new()
	world.position = Vector3(5000, 0, 0)
	_tree.root.add_child(world)
	var spawner := Spawner.new()
	var entry := ItemDB.catalogue_entry("timber:c16:4x4")
	var first := spawner.spawn(entry, 2400.0, 1, world, Vector3(0, 0.6, 0))[0]
	first.gravity_scale = 0.0
	first._saved_gravity_scale = 0.0
	await _wait(3)
	# a second one spawned in the very same place is lifted clear
	var second := spawner.spawn(entry, 2400.0, 1, world, Vector3(0, 0.6, 0))[0]
	T.truthy(second.position.y > first.position.y + 0.09, "spawned on top of another it is lifted clear (%f above)" % (second.position.y - first.position.y))
	await _wait(60)
	var worst := 0.0
	for i in 60:
		await _wait(1)
		worst = maxf(worst, second.linear_velocity.length())
	T.truthy(worst < 5.0, "and is not flung (top speed %f m/s)" % worst)
	# into a hand: exactly where it was asked for, however crowded
	var in_hand := spawner.spawn(entry, 2400.0, 1, world, Vector3(0, 0.6, 0), true, false)[0]
	T.near(in_hand.position.y, 0.6, 0.001, "spawned into a hand it is not moved")
	# a free spot is left alone
	var free_one := spawner.spawn(ItemDB.catalogue_entry("timber:c16:2x1"), 900.0, 1, world, Vector3(10, 1.0, 10))[0]
	T.near(free_one.position.y, 1.0, 0.001, "an empty spot is used as asked")
	# the physics speed limits are on
	var lin := float(ProjectSettings.get_setting("physics/jolt_physics_3d/limits/max_linear_velocity", 500.0))
	var ang := float(ProjectSettings.get_setting("physics/jolt_physics_3d/limits/max_angular_velocity", 47.0))
	T.truthy(lin <= 30.0 and ang <= 40.0, "bodies are limited to %.0f m/s and %.0f rad/s" % [lin, ang])
	spawner.clear_all()
	ground.free()
	world.free()
	ObjectBudget.reset()
