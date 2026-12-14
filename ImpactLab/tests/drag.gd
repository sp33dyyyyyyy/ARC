extends Node
## NPCs pulling a casualty out of the line of fire: a medic sees an unconscious person lying where
## the shooter can see them, walks to them, drags them behind cover and starts treating them.
## Run: godot --headless --path . -- --test=drag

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

func _wall() -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD
	var wcs := CollisionShape3D.new()
	var wbs := BoxShape3D.new()
	wbs.size = Vector3(8.0, 2.5, 0.4)
	wcs.shape = wbs
	wall.add_child(wcs)
	get_tree().current_scene.add_child(wall)
	wall.global_position = Vector3(0, 1.25, -176.0)
	return wall

func _go() -> void:
	await frames(40)
	Settings.data["max_npcs"] = 40
	for c in Game.npcs_root.get_children():
		c.queue_free()
	await frames(5)
	var wall := _wall()
	Game.player.global_position = Vector3(0, 0.15, -164.0)
	await frames(10)

	var patient := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(-4.5, 0.15, -173.0)), "lie", "blood_loss", "neutral")
	patient.health.patient.consciousness = 0.0
	patient.health.sync()
	var medic := Npc.create("neutral", {"medic": true})
	get_tree().current_scene.add_child(medic)
	medic.global_position = Vector3(-8.0, 0.1, -171.0)
	medic.has_threat = true
	medic.threat_pos = Game.player.global_position
	medic.fear = 5.0
	var start := patient.global_position
	check("the casualty cannot get up and lies exposed to the shooter", not patient.health.is_conscious() and patient._exposed_to_threat_from(Game.player.global_position, patient.global_position))
	# shots have been heard: the medic knows where the shooter is (and sees the casualty by itself)
	var chose := false
	for i in 200:
		medic.has_threat = true
		medic.threat_pos = Game.player.global_position
		medic.fear = 5.0
		await get_tree().physics_frame
		if medic.state == Npc.S.DRAG:
			chose = true
			break
	check("the medic decides on its own to drag them", chose and medic.drag_target == patient, "state=%d" % medic.state)
	check("with a hiding place chosen behind the wall", medic.drag_goal != Vector3.INF and medic.drag_goal.z < -176.5, str(medic.drag_goal))
	var saw_pull := false
	var max_gap := 0.0
	for i in 1500:
		await get_tree().physics_frame
		if medic._drag_phase == 1 and medic.state == Npc.S.DRAG:
			saw_pull = true
			max_gap = maxf(max_gap, medic.global_position.distance_to(patient.global_position))
		if medic.state != Npc.S.DRAG and saw_pull:
			break
	check("they pulled: the casualty followed within 1.6 m of the medic", saw_pull and max_gap < 1.6, "gap=%.2f" % max_gap)
	check("the casualty moved well away from where they fell", patient.global_position.distance_to(start) > 2.5, "moved=%.1f" % patient.global_position.distance_to(start))
	check("and is now out of the shooter's sight", not patient._exposed_to_threat_from(Game.player.global_position, patient.global_position), "pos=%s" % str(patient.global_position))
	check("still lying down, on the ground, not pulled through the floor", patient.posture == "lie" and absf(patient.global_position.y - 0.0) < 0.6, "y=%.2f posture=%s" % [patient.global_position.y, patient.posture])
	check("nobody is holding them any more", patient.drag_by == null)
	await frames(240)
	check("the medic then treats them where they lie", medic.state == Npc.S.HELP or medic._helped.has(patient.get_instance_id()), "state=%d" % medic.state)

	# an unconscious person who fell in a heap (ragdoll) is dragged too
	medic.queue_free()
	await frames(5)
	var limp := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(4.6, 0.15, -173.0)), "stand", "blood_loss", "neutral")
	await frames(30)
	limp.health.patient.consciousness = 0.0
	limp.health.sync()
	limp.go_ragdoll(Vector3.ZERO)
	await frames(10)
	var m3 := Npc.create("neutral", {"medic": true})
	get_tree().current_scene.add_child(m3)
	m3.global_position = Vector3(8.0, 0.1, -171.0)
	var got := false
	for i in 300:
		limp.health.patient.consciousness = 0.0
		m3.has_threat = true
		m3.threat_pos = Game.player.global_position
		m3.fear = 5.0
		await get_tree().physics_frame
		if m3.state == Npc.S.DRAG:
			got = true
			break
	check("a ragdolled unconscious person is also picked up for dragging", got and m3.drag_target == limp, "state=%d" % m3.state)
	for i in 1500:
		limp.health.patient.consciousness = 0.0
		await get_tree().physics_frame
		if m3.state != Npc.S.DRAG:
			break
	await frames(30)
	check("and ends up out of the shooter's sight, lying down, a few metres from where they fell", limp.posture == "lie" and not limp._exposed_to_threat_from(Game.player.global_position, limp.global_position) and limp.global_position.distance_to(Vector3(4.6, 0.0, -173.0)) > 2.0, "pos=%s posture=%s state=%d" % [str(limp.global_position), limp.posture, limp.state])

	# a conscious person who can walk is never dragged
	var walker := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(-4.5, 0.15, -173.0)), "stand", "stable", "neutral")
	await frames(30)
	var m2 := Npc.create("neutral", {"medic": true})
	get_tree().current_scene.add_child(m2)
	m2.global_position = Vector3(-8.0, 0.1, -171.0)
	m2.has_threat = true
	m2.threat_pos = Game.player.global_position
	await frames(30)
	check("a person who can walk and talk is not dragged", not m2._consider_drag(walker, 4.0))
	# nobody to hide behind: no drag
	patient.global_position = Vector3(-40.0, 0.15, -150.0)
	patient.drag_by = null
	m2.threat_pos = Vector3(-40.0, 0.0, -140.0)
	await frames(10)
	check("with nowhere to hide nearby they are treated where they are", not m2._consider_drag(patient, 3.0) or m2.drag_goal != Vector3.INF)
	# a person in cardiac arrest is not dragged (CPR first)
	var arrest := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(-4.5, 0.15, -173.0)), "lie", "arrest", "neutral")
	await frames(30)
	m2.threat_pos = Game.player.global_position
	check("someone in cardiac arrest is not dragged", not m2._consider_drag(arrest, 4.0))
	wall.queue_free()
	print("SUMMARY %d/%d passed, %d failed" % [total - fails, total, fails])
	get_tree().quit(1 if fails > 0 else 0)
