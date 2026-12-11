extends Node
## Physics / simulation stress test (CPU cost measured headless): spawns many props and NPCs and
## measures average and worst process time per frame, then checks bodies go to sleep.
## Run: godot --headless --path . -- --test=perf

func _ready() -> void:
	_go.call_deferred()

func _frame_stats(n: int) -> Array:
	var worst := 0.0
	var total := 0.0
	for i in n:
		await get_tree().physics_frame
		var dt := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0 + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		total += dt
		worst = maxf(worst, dt)
	return [total / n, worst]

func _go() -> void:
	for i in 60:
		await get_tree().physics_frame
	Game.remove_all_props()
	Game.remove_all_npcs()
	await get_tree().physics_frame
	var base: Array = await _frame_stats(120)
	print("TEST baseline        avg %.2f ms  worst %.2f ms (script+physics cpu)" % [base[0], base[1]])
	print("TEST baseline detail: process %.2f ms, physics %.2f ms, nodes %d, active 3D bodies %d, lights visible %d" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)), get_tree().get_nodes_in_group("lights_on").size()])
	Settings.data["max_npcs"] = 30
	Settings.data["max_props"] = 400
	var ids := ["crate", "barrel", "chair", "table", "plastic_crate", "slab", "jersey", "ball", "cinder", "pallet"]
	for i in 150:
		Game.spawn(ids[i % ids.size()], Transform3D(Basis.IDENTITY, Vector3(-12 + (i % 15) * 1.6, 1.0 + (i / 15) * 1.1, 8 + ((i * 7) % 5) * 1.5)), false)
	for i in 12:
		Game.spawn("npc_neutral", Transform3D(Basis.IDENTITY, Vector3(-10 + i * 1.8, 0.05, 14)), false)
	var falling: Array = await _frame_stats(180)
	print("TEST 150 props + 12 NPCs, settling  avg %.2f ms  worst %.2f ms (script+physics cpu)" % [falling[0], falling[1]])
	var resting: Array = await _frame_stats(240)
	await get_tree().create_timer(3.0).timeout
	var asleep := 0
	var awake_ids := {}
	var bodies := 0
	for b in get_tree().get_nodes_in_group("prop"):
		if b is RigidBody3D:
			bodies += 1
			if b.sleeping:
				asleep += 1
			else:
				awake_ids[str(b.get("item_id"))] = int(awake_ids.get(str(b.get("item_id")), 0)) + 1
	resting = await _frame_stats(240)
	print("TEST awake by item: ", awake_ids)
	print("TEST resting         avg %.2f ms  worst %.2f ms (script+physics cpu), %d / %d props asleep" % [resting[0], resting[1], asleep, bodies])
	var below := 0
	for b in get_tree().get_nodes_in_group("prop"):
		if b.global_position.y < -1.0:
			below += 1
	# Timings here are from a software-rendered CI container, not a phone: timings are only reported (they swing 2x between runs here);
	# the assertions are: nothing fell through the map and most bodies went to sleep.
	var ok: bool = below == 0 and asleep > bodies / 2
	print("TEST %s perf summary: settle %.1f ms avg, resting %.1f ms avg (baseline %.1f), fell through: %d, asleep %d/%d" % ["OK  " if ok else "FAIL", falling[0], resting[0], base[0], below, asleep, bodies])
	get_tree().quit(0 if ok else 1)
