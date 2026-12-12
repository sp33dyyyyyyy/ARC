extends Node
## Anatomy inspection, diagnostics UI and medical equipment test (headless).
## Run: godot --headless --path . -- --test=anatomy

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

func _spawn_npc(kind_id: String, pos: Vector3) -> Npc:
	var n := Game.spawn(kind_id, Transform3D(Basis.IDENTITY, pos), false) as Npc
	return n

func _go() -> void:
	await frames(40)
	Patient.paused = false
	var pos := Vector3(0, 0.2, 22)
	var n := _spawn_npc("npc_neutral", pos)
	if n == null:
		n = _spawn_npc("mannequin_standing", pos)
	check("npc spawned", n != null)
	await frames(20)
	var p := n.health.patient
	# ----- anatomy view
	var v := AnatomyView.new()
	v.attach(n)
	check("anatomy meshes built", v._instances.size() > 5, "%d batches" % v._instances.size())
	var inst_count := v._instances.size()
	v.set_view("skeletal")
	var vis_layers := {}
	for k in v._instances:
		vis_layers[(k as String).split("|")[1]] = (v._instances[k] as MeshInstance3D).visible
	check("skeletal view hides muscle", not vis_layers.get("muscle", false) and vis_layers.get("skeleton", false))
	v.set_view("combined")
	var all_on := true
	for k in v._instances:
		all_on = all_on and (v._instances[k] as MeshInstance3D).visible
	check("combined view shows all layers", all_on)
	v.set_layer("muscle", false)
	var muscle_off := true
	for k in v._instances:
		if (k as String).ends_with("|muscle"):
			muscle_off = muscle_off and not (v._instances[k] as MeshInstance3D).visible
	check("layer toggle hides one layer", muscle_off)
	v.set_layer("muscle", true)
	# picking: aim at the heart
	var hp := v.world_pos("heart")
	var origin := hp + Vector3(0, 0, -1.2)
	var pk := v.pick(origin, (hp - origin).normalized())
	check("ray picks a structure at the heart", pk != "", pk)
	var femur_pos := v.world_pos("femur_l")
	var o2 := femur_pos + Vector3(-1.0, 0, 0)
	check("ray picks thigh bone side-on", v.pick(o2, (femur_pos - o2).normalized()) != "", v.pick(o2, (femur_pos - o2).normalized()))
	# fracture shows as a changed mesh
	var stamp0 := v._stamp
	p.set_fracture("femur_l", 3)
	v.update(1.0)
	check("fracture changes the model", v._stamp != stamp0)
	v.set_mode("xray")
	check("xray mode builds bone-only batches", v._instances.size() > 0 and v._instances.size() <= inst_count)
	var only_dense := true
	for k in v._instances:
		var ly: String = (k as String).split("|")[1]
		only_dense = only_dense and (ly == "skeleton" or ly == "organ" or ly == "vessel" or ly == "hl")
	check("xray has no muscle or nerve batches", only_dense)
	v.select("femur_l")
	check("selection marker placed", v._marker != null and v._marker.visible)
	v.detach()
	check("detach frees meshes", v._instances.is_empty())
	# ----- panel
	var panel: MedPanel = Game.med_ui as MedPanel
	check("medical panel registered", panel != null)
	if panel:
		panel.open_patient(n)
		await frames(10)
		check("panel opens and blocks game input", panel.is_open() and Game.ui_blocking)
		panel._pick_region("arm_r_f")
		check("body diagram selects a region", panel.sel_region == "arm_r_f")
		panel._act("stethoscope")
		check("diagnostic action produces a reading", panel._last_result.get("ok", false), str(panel._last_result.get("title", "")))
		panel._act("xray")
		check("xray switches imaging view", panel.view != null and panel.view.mode == "xray")
		panel._select_struct("radius_r")
		check("structure selection stored", panel.sel_struct == "radius_r")
		var hist0 := p.history.size()
		p.set_fracture("radius_r", 2)
		panel._act("splint")
		check("treatment recorded in history", p.splint.get("arm_r_f", false) or p.history.size() > hist0)
		panel._act("oxygen")
		check("oxygen toggles", p.oxygen_flow > 0.0)
		await frames(30)
		panel.close()
		check("panel closes and releases input", not panel.is_open() and not Game.ui_blocking)
		check("npc released from exam hold", not n.exam_hold)
		panel.open_atlas("skeletal")
		await frames(5)
		check("atlas opens without a patient", panel.is_open() and panel.atlas_mode)
		panel._tap(Vector2(10, 10))
		panel._set_view("muscular")
		panel.close()
	# ----- equipment catalogue
	var eq_ok := true
	for id in MedActions.EQUIPMENT:
		var d := ItemDB.get_def(id)
		eq_ok = eq_ok and not d.is_empty() and d.has("med")
	check("all handheld equipment in ItemDB", eq_ok)
	var spawned := 0
	var dev_fail := ""
	for id in MedItems.ITEMS:
		var d: Dictionary = MedItems.ITEMS[id]
		if d["kind"] == "scenario" or d["kind"] == "npc":
			continue
		var node := Game.spawn(id, Transform3D(Basis.IDENTITY, Vector3(-20 + spawned * 0.0, 0.3, 26)), false)
		if node:
			spawned += 1
		else:
			dev_fail += id + " "
	check("all medical devices spawn", dev_fail == "", dev_fail)
	var scn_fail := ""
	for id in MedItems.ITEMS:
		if MedItems.ITEMS[id]["kind"] == "scenario":
			var node2 := Game.spawn(id, Transform3D(Basis.IDENTITY, Vector3(-10, 0.3, 24)), false)
			if node2 == null:
				scn_fail += id + " "
	await frames(20)
	check("all scenarios spawn", scn_fail == "", scn_fail)
	var mm := _spawn_npc("mannequin_lying", Vector3(5, 0.2, 24))
	check("mannequin spawns", mm != null)
	# ----- handheld equipment used on an aimed patient
	var pl: PlayerController = Game.player
	pl.global_position = Vector3(-12, 0.15, 22)
	pl.velocity = Vector3.ZERO
	pl.set_look(0, -0.14)     # slightly down: random characters are up to 12% shorter, and a level aim can pass over a short one's head
	var tgt := _spawn_npc("npc_neutral", Vector3(-12, 0.2, 19.6))
	tgt.exam_hold = true
	await frames(40)
	Game.hotbar = ["stethoscope", "oximeter", "gauze", "xray_portable"] as Array[String]
	Game.select_slot(0)
	await frames(60)
	var got: Array = []
	var cb := func(r): got.append(r)
	Game.reading.connect(cb)
	for _w in 90:
		if pl.aimed_npc(2.8) == tgt:
			break
		await get_tree().physics_frame
	check("equipment aimed at patient", pl.aimed_npc(2.8) == tgt, "%s aim_target=%s dist=%s tgt_pos=%s player=%s look=%s" % [str(pl.aimed_npc(2.8)), str(pl.aim_target), str(pl.aim_dist), str(tgt.global_position), str(pl.global_position), str(pl.cam_forward())])
	pl.press("attack", true)
	await frames(3)
	pl.press("attack", false)
	await frames(240)
	check("stethoscope produced a reading", got.size() == 1 and got[0].get("ok", false), str(got))
	for hand in ["oximeter", "gauze"]:
		got.clear()
		Game.select_slot(Game.hotbar.find(hand))
		await frames(90)
		pl.press("attack", true)
		await frames(3)
		pl.press("attack", false)
		await frames(240)
		check("%s used" % hand, got.size() == 1, str(got.size()))
	var all_models := true
	for id in MedActions.EQUIPMENT:
		all_models = all_models and Models.build(id) != null
	check("handheld models build for every equipment item", all_models)
	# ----- save / load round trip of patients, mannequins and devices
	Game.remove_all_npcs()
	Game.remove_all_props()
	await frames(5)
	var sp := _spawn_npc("npc_neutral", Vector3(0, 0.2, 22))
	await frames(30)
	sp.health.patient.set_fracture("radius_l", 2)
	sp.health.patient.apply_splint("arm_l_f")
	var mq := _spawn_npc("mannequin_seated", Vector3(4, 0.2, 22))
	mq.health.patient.set_fracture("femur_r", 2)
	Game.spawn("patient_monitor", Transform3D(Basis.IDENTITY, Vector3(-4, 0.5, 22)), false)
	Game.spawn("hospital_bed", Transform3D(Basis.IDENTITY, Vector3(-6, 0.5, 22)), false)
	await frames(30)
	check("save with medical content", SaveSystem.save_slot(6, "Med test"))
	Game.remove_all_props()
	Game.remove_all_npcs()
	await frames(5)
	await SaveSystem.load_slot(6)
	await frames(90)
	var fr_ok := false
	var mq_ok := false
	var dev_ok := 0
	for c in Game.npcs_root.get_children():
		if c is Npc:
			var pt = (c as Npc).health.patient
			if int(pt.frac.get("radius_l", 0)) == 2:
				fr_ok = true
			if (c as Npc).kind == "mannequin" and int(pt.frac.get("femur_r", 0)) == 2:
				mq_ok = true
	for c in Game.props_root.get_children():
		if c is Prop and str(c.item_id) in ["patient_monitor", "hospital_bed"]:
			dev_ok += 1
	check("load restores patient fracture", fr_ok)
	check("load restores mannequin and its injury", mq_ok)
	check("load restores medical devices and furniture", dev_ok == 2, str(dev_ok))
	SaveSystem.delete_slot(6)
	print("TEST SUMMARY anatomy %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
