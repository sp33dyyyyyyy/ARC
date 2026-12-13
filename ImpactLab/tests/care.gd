extends Node
## Medical depth: spinal cord presets and scenario, spine board, secondary cord injury from moving
## an unsupported broken back, and the timed triage drill.
## Run: godot --headless --path . -- --test=care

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
	Settings.data["max_ragdolls"] = 8
	Game.player.global_position = Vector3(0, 0.15, 30)

	# ---- presets
	for pr in ["paraplegia", "tetraplegia", "lumbar_cord"]:
		var p := Patient.new(1)
		MedScenario.apply_preset(p, pr)
		check("preset %s injures the cord" % pr, p.sci_level != "" and p.i("spinal_cord") < 0.2 and not p.disabilities().is_empty())
	var pa := Patient.new(2)
	MedScenario.apply_preset(pa, "tetraplegia")
	check("tetraplegia preset cannot stand", not pa.can_stand())

	# ---- spine board and secondary injury
	var u := Patient.new(3)
	u.set_fracture_type("thoracic_spine", "compression", 1.5)
	check("a broken, unheld spine is unstable", u.spinal_unstable())
	var hurt := false
	for k in 4000:
		if u.spine_stress(1.5, 0.1):
			hurt = true
			break
	check("moving an unheld broken spine can cut the cord", hurt and u.sci_level == "thoracic" and u.i("spinal_cord") < 0.75, "%.2f" % u.i("spinal_cord"))
	var b := Patient.new(4)
	b.set_fracture_type("thoracic_spine", "compression", 1.5)
	var r := b.apply_backboard()
	check("a spine board can be fitted", bool(r["ok"]) and b.backboard)
	check("a boarded spine is not unstable", not b.spinal_unstable())
	var hurt2 := false
	for k in 4000:
		if b.spine_stress(2.0, 0.1):
			hurt2 = true
	check("a boarded spine is never hurt by moving", not hurt2 and b.i("spinal_cord") >= 0.999)
	check("a boarded patient cannot stand", not b.can_stand())
	check("a second board is refused", not bool(b.apply_backboard()["ok"]))
	var c := Patient.new(5)
	c.set_fracture_type("cervical_spine", "compression", 1.5)
	c.set_fracture_type("lumbar_spine", "compression", 1.5)
	c.apply_collar()
	check("a collar holds the neck but not the lower back", c.spinal_unstable())
	var c2 := Patient.new(6)
	c2.set_fracture_type("cervical_spine", "compression", 1.5)
	c2.apply_collar()
	check("a collar alone is enough for a neck-only break", not c2.spinal_unstable())
	var sv := Patient.new(7)
	sv.apply_backboard()
	var sb := Patient.new(8)
	sb.deserialize(sv.serialize())
	check("the board survives save and load", sb.backboard)
	sb.remove_backboard()
	check("the board can be removed", not sb.backboard)
	var pb := Patient.new(9)
	var act := MedActions.perform("board", pb, "thorax")
	check("the spine board works through the medical actions", pb.backboard and bool(act.get("ok", false)), str(act))
	check("the spine board is a spawnable item", ItemDB.get_def("spine_board").get("med", "") == "board")

	# ---- in the world
	var n := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 18)), "stand", "compression_spine")
	await frames(60)
	check("a patient with a broken back can walk", n != null and n.health.can_stand())
	n.health.patient.apply_backboard()
	n.health.sync()
	await frames(30)
	check("on a board they do not stand any more", not n.health.can_stand())
	var vis := 0
	for m in n.get_tree().get_nodes_in_group(InjuryVisuals.GROUP):
		if is_instance_valid(m) and n.is_ancestor_of(m):
			vis += 1
	await frames(60)
	for m in n.get_tree().get_nodes_in_group(InjuryVisuals.GROUP):
		if is_instance_valid(m) and n.is_ancestor_of(m):
			vis += 1
	check("the board is drawn on the patient", vis >= 3, str(vis))
	var scn := Game.spawn("scn_spinal", Transform3D(Basis.IDENTITY, Vector3(8, 0.2, 18)), false)
	check("the spinal scenario spawns", scn != null)
	await frames(20)

	# ---- drill
	var d := Drill.start(Transform3D(Basis.IDENTITY, Vector3(-8, 0.2, 14)), 60.0)
	await frames(40)
	check("the drill spawns four casualties", d != null and d.patients.size() == 4, str(d.patients.size() if d else -1))
	check("the drill records starting triage ranks", d.initial.size() == 4)
	d.advance(20.0)
	check("the clock runs", absf(d.seconds_left - 40.0) < 2.0 and not d.finished)
	var worst := d.evaluate()
	check("untreated casualties are scored", int(worst["max"]) == 400 and int(worst["alive"]) == 4 and int(worst["score"]) > 0 and (worst["lines"] as Array).size() == 4)
	# treat the bleeding thigh and the head injury, then kill the chest case
	for k in d.patients.size():
		var pt: Patient = (d.patients[k] as Npc).health.patient
		if k == 0:
			pt.fully_heal()
	var better := d.evaluate()
	check("treating a casualty raises the score", int(better["score"]) > int(worst["score"]), "%d -> %d" % [int(worst["score"]), int(better["score"])])
	var dead_n: Npc = d.patients[1]
	dead_n.health.patient._start_arrest("cardiac")
	var after := d.evaluate()
	check("a casualty in arrest scores nothing and is not counted alive", int(after["alive"]) == 3 and int(after["score"]) < int(better["score"]))
	d.advance(60.0)
	check("the drill ends when the time is up", d.finished and not is_instance_valid(Drill.active))
	var again := d.stop()
	check("stopping twice returns the same result", int(again["score"]) == int(after["score"]))
	var d2 := Drill.start(Transform3D(Basis.IDENTITY, Vector3(-8, 0.2, 10)), 30.0)
	var d3 := Drill.start(Transform3D(Basis.IDENTITY, Vector3(-8, 0.2, 6)), 30.0)
	check("starting a second drill ends the first", d2.finished and Drill.active == d3)
	d3.stop()
	var via_item := Game.spawn("scn_drill", Transform3D(Basis.IDENTITY, Vector3(-8, 0.2, 2)), false)
	check("the drill can be spawned from the item menu (returns something with a position)", via_item != null and is_instance_valid(Drill.active))
	if is_instance_valid(Drill.active):
		Drill.active.stop()
	print("TEST SUMMARY care %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
