extends RefCounted

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var packed = load("res://scenes/main.tscn")
	T.truthy(packed != null, "main scene loads")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	T.truthy(main != null, "main scene instantiates")
	if main == null:
		return
	tree.root.add_child(main)
	for i in 5:
		await tree.process_frame
	T.truthy(main.world != null, "world created")
	T.truthy(main.overlay != null, "stats overlay created")
	T.truthy(main.net != null and main.net.state == NetSession.State.OFFLINE, "the online session exists and is offline until you start or join a world")
	T.truthy(main.net.display_name.begins_with("Builder"), "with a made-up player name: %s" % main.net.display_name)
	T.truthy(main._local_pose().has("head") and main._local_pose().has("left") and main._local_pose().has("right"), "and reports where the player's head and hands are")
	var before := ObjectBudget.active()
	var made: Array = main.spawner.spawn(ItemDB.catalogue_entry("timber:c16:4x2"), 2400.0, 1, main, Vector3(0, 0.5, -2))
	T.eq(made.size(), 1, "spawner works inside the main scene")
	main.spawner.clear_all()
	T.truthy(ObjectBudget.active() <= before, "clear returns the budget (and anything left over from earlier tests)")
	main.queue_free()
	await tree.process_frame
	ObjectBudget.reset()
