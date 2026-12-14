extends Node
## NPCs walking to a casualty must get round low walls and crates instead of grinding on them.
## The test arena has a 0.9 m concrete block at about (6, 9..11); paramedics that enter from the
## south used to stop in front of it for the rest of the run.
## Run: godot --headless --path . -- --test=detour

var fails := 0
var total := 0

func check(name: String, ok: bool, info: String = "") -> void:
	total += 1
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	_go.call_deferred()

func _go() -> void:
	await frames(40)
	Settings.data["max_npcs"] = 40
	for c in Game.npcs_root.get_children():
		c.queue_free()
	await frames(5)
	Game.player.global_position = Vector3(8.0, 0.15, 11.0)
	var victim := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(6.0, 0.15, 8.0)), "lie", "asystole")
	await frames(30)
	# the block really is in the way: a ray from the south at hip height hits it
	var sp := get_tree().root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(6.0, 0.6, 14.0), Vector3(6.0, 0.6, 8.5), Layers.WORLD_ALL | Layers.PROP)
	check("a block stands between the south and the casualty", not sp.intersect_ray(q).is_empty())
	for start_x in [6.0, 5.0, 7.0]:
		var medic := Npc.create("neutral", {"medic": true})
		Game.npcs_root.add_child(medic)
		medic.global_position = Vector3(start_x, 0.1, 19.0)
		medic.medic = true
		var t := 0.0
		var reached := false
		while t < 35.0:
			await frames(30)
			t += 0.5
			if medic.global_position.distance_to(victim.global_position) < 1.6:
				reached = true
				break
		check("a paramedic starting at x=%.0f south of the block reaches the casualty (%.1f s)" % [start_x, t], reached, str(medic.global_position))
		medic.queue_free()
		await frames(5)
	print("SUMMARY %d/%d passed, %d failed" % [total - fails, total, fails])
	get_tree().quit(1 if fails > 0 else 0)
