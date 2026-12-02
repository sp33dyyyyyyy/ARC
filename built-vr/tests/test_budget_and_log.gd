extends RefCounted
## The physics budget (frame-rate levels), the flight log, and the on-device stress test.

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300

	# ---------------- flight log
	FlightLog.clear()
	FlightLog.log("first")
	FlightLog.log("second")
	T.eq(FlightLog.entries.size(), 2, "entries are kept")
	var text := FlightLog.dump("note")
	T.truthy(text.contains("first") and text.contains("second") and text.contains("note"), "the dump lists them with the note")
	T.truthy(text.find("first") < text.find("second"), "oldest first")
	for i in 300:
		FlightLog.log("e%d" % i)
	T.eq(FlightLog.entries.size(), FlightLog.MAX_ENTRIES, "it keeps only the last %d" % FlightLog.MAX_ENTRIES)
	T.truthy(FlightLog.entries[-1][1] == "e299" and FlightLog.entries[0][1] == "e100", "newest kept, oldest dropped")
	T.truthy(FlightLog.snapshot().contains("fps") and FlightLog.snapshot().contains("objects"), "a snapshot describes the world")
	var path := "user://__flight_test.txt"
	T.eq(FlightLog.save(path), true, "it saves to a file")
	var f := FileAccess.open(path, FileAccess.READ)
	var saved := f.get_as_text()
	f.close()
	T.truthy(saved.contains("e299") and saved.contains("snapshot"), "the file holds the log and the snapshot")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# events from the game land in it
	FlightLog.clear()
	var sf := Safety.new()
	tree.root.add_child(sf)
	sf.say("hello log")
	T.truthy(FlightLog.dump().contains("hello log"), "safety messages are logged")
	sf.free()
	var board := TimberFactory.build("c16", "4x2", 600.0)
	board.freeze = true
	tree.root.add_child(board)
	board.global_position = Vector3(0, 0.5, 0)
	Cutter.cut(board, board.global_basis.z, board.global_position)
	T.truthy(FlightLog.dump().contains("cut c16"), "cuts are logged")
	for n in tree.get_nodes_in_group("cuttable"):
		n.free()

	# ---------------- physics budget levels
	var budget := PhysicsBudget.new()
	tree.root.add_child(budget)
	var mgr := StructureManager.new()
	tree.root.add_child(mgr)
	var mon := BeamMonitor.new()
	tree.root.add_child(mon)
	T.eq(budget.level, 0, "level 0 at the start")
	for i in 120:
		budget.tick(72.0, 1.0 / 72.0)
	T.eq(budget.level, 0, "full frame rate stays at level 0")
	for i in 300:
		budget.tick(40.0, 1.0 / 72.0)
		if budget.level >= 1:
			break
	T.eq(budget.level, 1, "a sustained drop to 40 fps goes to level 1")
	T.near(mgr.step_scale, 1.0, 1e-9, "level 1 leaves the structure checks alone")
	for i in 600:
		budget.tick(40.0, 1.0 / 72.0)
		if budget.level >= 2:
			break
	T.eq(budget.level, 2, "staying low goes to level 2")
	T.near(mgr.step_scale, 2.0, 1e-9, "level 2 halves how often joints are checked")
	T.eq(mon.per_step, 5, "and how many beams are looked at")
	for i in 3000:
		budget.tick(40.0, 1.0 / 72.0)
	T.eq(budget.level, 2, "it never goes past level 2")
	for i in 500:
		budget.tick(72.0, 1.0 / 72.0)
		if budget.level <= 1:
			break
	T.eq(budget.level, 1, "recovering the frame rate steps back a level")
	T.near(mgr.step_scale, 1.0, 1e-9, "and the joint checks return to normal")
	for i in 600:
		budget.tick(72.0, 1.0 / 72.0)
	T.eq(budget.level, 0, "and then back to level 0")
	T.eq(mon.per_step, 10, "with the beam checks back to normal")
	# a brief dip does nothing
	for i in 60:
		budget.tick(30.0, 1.0 / 72.0)
	for i in 400:
		budget.tick(72.0, 1.0 / 72.0)
	T.eq(budget.level, 0, "a half-second dip does not change the level")
	T.truthy(FlightLog.dump().contains("physics budget level"), "level changes are logged")

	# settled bodies go to sleep at level 1, moving ones do not
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(40, 1, 40)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	ground.collision_layer = 5
	tree.root.add_child(ground)
	var calm := TimberFactory.build("c16", "4x2", 600.0)
	tree.root.add_child(calm)
	calm.global_position = Vector3(0, 0.1, 0)
	var moving := TimberFactory.build("c16", "4x2", 600.0)
	tree.root.add_child(moving)
	moving.global_position = Vector3(3, 0.1, 0)
	moving.can_sleep = false
	for i in 60:
		await tree.physics_frame
	budget.level = 1
	moving.linear_velocity = Vector3(1.5, 0, 0)
	moving.linear_damp = 0.0
	moving.gravity_scale = 0.0
	calm.can_sleep = false           # so only the budget can put it to sleep
	calm.linear_velocity = Vector3.ZERO
	calm.angular_velocity = Vector3.ZERO
	calm.sleeping = false
	for i in 4:
		budget._settle_idle(0.5)
		moving.linear_velocity = Vector3(1.5, 0, 0)
	T.eq(calm.sleeping, true, "a body that has been still for 1.5 s is put to sleep at level 1")
	T.eq(moving.sleeping, false, "one that is moving is left alone")
	T.truthy(budget.slept >= 1, "and the budget counted it")
	var held := TimberFactory.build("c16", "4x2", 600.0)
	tree.root.add_child(held)
	held.global_position = Vector3(6, 0.1, 0)
	var fake := Node3D.new()
	tree.root.add_child(fake)
	held.holders.append(fake)
	held.can_sleep = false
	held.linear_velocity = Vector3.ZERO
	for i in 4:
		budget._settle_idle(0.5)
	T.eq(held.sleeping, false, "a held piece never sleeps")
	held.holders.clear()
	fake.free()
	held.free()
	calm.free()
	moving.free()
	ground.free()

	# ---------------- the stress test
	var test := StressTest.new()
	test.duration = 0.6
	test.scale = 0.2
	tree.root.add_child(test)
	var bodies := test.start(tree.root, Vector3(0, 0, -20))
	T.truthy(bodies >= 12, "the stress scene builds bodies (%d at 20%% scale)" % bodies)
	T.eq(test.running, true, "and is running")
	T.eq(StressTest.running_now, true, "the class knows a test is running")
	T.eq(test.start(tree.root, Vector3.ZERO), 0, "a second start while running does nothing")
	for i in 60:
		await tree.physics_frame
	T.truthy(test.elapsed >= 0.5, "time passes in the test")
	for i in 20:
		await tree.physics_frame
	T.eq(test.running, false, "it ends by itself after its duration")
	T.truthy(test.result.has("fps_avg") and test.result.has("physics_ms_max") and test.result.has("budget_level"), "with a result: %s" % StressTest.last_summary)
	T.truthy(StressTest.last_summary.contains("bodies") and StressTest.last_summary.contains("physics"), "and a readable summary")
	T.eq(StressTest.running_now, false, "no longer running")
	T.truthy(FlightLog.dump().contains("stress test finished"), "the result is in the flight log")
	T.eq(ObjectBudget.active(), 0, "every piece is removed afterwards and the budget is back to 0")
	T.truthy(int(test.result["frames"]) >= 30, "it sampled the frames (%d)" % int(test.result["frames"]))
	test.free()
	mgr.free()
	mon.free()
	budget.free()
