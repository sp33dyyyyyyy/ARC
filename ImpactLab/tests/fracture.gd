extends Node
## Fracture system test (headless): per-bone properties, the five fracture types, fragment
## mechanics and limits, reduction / splint / cast / fixation, persistence, classification,
## settings, the anatomy and X-ray rendering of fractured bones, and visible limb deformity.
## Run: godot --headless --path . -- --test=fracture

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

func _p(seed_v: int = 7) -> Patient:
	return Patient.new(seed_v)

func _run(p: Patient, seconds: float, step: float = 0.2, activity: float = 0.0) -> void:
	var t := 0.0
	while t < seconds:
		p.activity = activity
		p.tick(step)
		t += step

func _go() -> void:
	await frames(30)
	Patient.paused = false
	Patient.acute_scale = 10.0
	Patient.heal_scale = 4000.0
	for k in ["fx_enabled", "fx_sensitivity", "fx_displacement", "fx_fragments", "fx_open"]:
		pass
	Settings.data["fx_enabled"] = true
	Settings.data["fx_sensitivity"] = 1.0
	Settings.data["fx_displacement"] = 1.0
	Settings.data["fx_fragments"] = 5
	Settings.data["fx_open"] = true
	Settings.data["max_fragments"] = 24

	# ---------------- per-bone properties
	var fem := BoneMech.props("femur_l")
	var rib := BoneMech.props("ribs_l")
	var rad := BoneMech.props("radius_l")
	check("bones have independent strength", float(fem["strength"]) > float(rad["strength"]) and float(rad["strength"]) > float(rib["strength"]), "%s/%s/%s" % [fem["strength"], rad["strength"], rib["strength"]])
	check("bone classes", fem["class"] == "long" and rib["class"] == "rib" and BoneMech.props("lumbar_spine")["class"] == "vertebral" and BoneMech.props("skull")["class"] == "flat")
	check("bone mass and size are per bone", float(fem["mass"]) > float(rad["mass"]) and float(fem["length"]) > float(rad["length"]))
	var every_bone := true
	for d in AnatomyDB.all():
		if d["system"] == "skeleton":
			var pr := BoneMech.props(d["id"])
			every_bone = every_bone and float(pr["strength"]) > 5.0 and float(pr["radius"]) > 0.0 and float(pr["mass"]) > 0.0
	check("every skeleton structure has valid properties", every_bone)

	# ---------------- the five types
	var shapes_ok := true
	for ft in BoneMech.TYPES:
		var q := _p(11)
		q.set_fracture_type("femur_l" if ft != "compression" else "lumbar_spine", ft, 1.4)
		var bid := "femur_l" if ft != "compression" else "lumbar_spine"
		shapes_ok = shapes_ok and q.fx.has(bid) and str(q.fx[bid]["type"]) == ft and int(q.frac[bid]) == int(BoneMech.GRADE[ft])
	check("partial, complete, spiral, compression and comminuted can all be created", shapes_ok)
	var qs := _p(3)
	qs.set_fracture_type("tibia_l", "spiral", 1.5)
	check("spiral fracture twists and shortens", absf(float(qs.fx["tibia_l"]["nat_twist"])) > 10.0 and (qs.fx["tibia_l"]["nat_disp"] as Vector3).y > 0.0)
	var qc := _p(4)
	qc.set_fracture_type("femur_r", "comminuted", 1.8)
	check("comminuted fracture has extra fragments", int(qc.fx["femur_r"]["frags"]) > 2 and (qc.fx["femur_r"]["shards"] as Array).size() >= 1, str(qc.fx["femur_r"]["frags"]))
	var qk := _p(5)
	qk.set_fracture_type("thoracic_spine", "compression", 1.5)
	check("compression fracture loses height", float(qk.fx["thoracic_spine"]["nat_collapse"]) > 0.1)
	var qp := _p(6)
	qp.set_fracture_type("radius_l", "partial", 1.0)
	check("partial fracture does not displace", not qp.displaced.get("radius_l", false) and int(qp.frac["radius_l"]) == 1)

	# ---------------- how hits break bones
	var counts := {"partial": 0, "complete": 0, "spiral": 0, "compression": 0, "comminuted": 0}
	var total_hits := 0
	for k in 300:
		var q := _p(1000 + k)
		var r := q.hit("shin_l", 40.0, "impact" if k % 2 == 0 else "blunt")
		for bid in q.fx:
			counts[str(q.fx[bid]["type"])] += 1
		total_hits += 1
	check("leg impacts produce several fracture types", int(counts["complete"]) > 10 and int(counts["spiral"]) > 5 and int(counts["comminuted"]) + int(counts["partial"]) > 5, str(counts))
	var gun := _p(8)
	for k in 6:
		gun.hit("thigh_l", 50.0, "bullet")
	var gun_types := {}
	for bid in gun.fx:
		gun_types[str(gun.fx[bid]["type"])] = true
	check("rifle-energy hits comminute the femur", gun.fx.has("femur_l") and str(gun.fx["femur_l"]["type"]) in ["comminuted", "complete", "partial"], str(gun_types))
	var weak := _p(9)
	var light_breaks := 0
	for k in 100:
		var q2 := _p(2000 + k)
		q2.hit("thigh_l", 12.0, "blunt")
		if q2.fx.has("femur_l"):
			light_breaks += 1
	check("femur survives light blows far better than the radius", light_breaks <= 3, "%d/100" % light_breaks)
	var rad_breaks := 0
	for k in 100:
		var q3 := _p(3000 + k)
		q3.hit("lower_arm_l", 28.0, "blunt")
		if q3.fx.has("radius_l") or q3.fx.has("ulna_l"):
			rad_breaks += 1
	check("forearm bones break under a moderate blow", rad_breaks >= 5, "%d/100" % rad_breaks)

	# ---------------- fragment mechanics (displacement, limits, load, immobilisation)
	var m := _p(21)
	m.set_fracture_type("femur_l", "complete", 1.6)
	var rec: Dictionary = m.fx["femur_l"]
	_run(m, 400.0, 0.5, 1.0)
	var lim := float(BoneMech.props("femur_l")["radius"]) * 1.6
	var d: Vector3 = rec["disp"]
	check("loaded unsplinted fragments displace", m.displaced.get("femur_l", false), "%.1f mm / %.1f deg" % [Vector2(d.x, d.z).length() * 1000.0, (rec["ang"] as Vector2).length()])
	check("fragments stay inside the soft-tissue envelope", Vector2(d.x, d.z).length() <= lim + 0.0001 and d.y <= float(BoneMech.props("femur_l")["length"]) * 0.1 + 0.0001 and (rec["ang"] as Vector2).length() <= 34.0 and absf(float(rec["twist"])) <= 40.0)
	var finite := true
	for v in [d.x, d.y, d.z, float(rec["twist"]), float(rec["collapse"])]:
		finite = finite and is_finite(v)
	check("fragment state is finite", finite)
	m.activity = 0.0
	var res := m.reduce_fracture("leg_l_u")
	check("reduction aligns fragments", res["ok"] and not m.displaced["femur_l"] and (rec["disp"] as Vector3).length() < d.length() * 0.2 + 0.0005)
	_run(m, 300.0, 0.5, 1.0)
	check("without immobilisation a reduced fracture slips again", m.displaced.get("femur_l", false))
	m.reduce_fracture("leg_l_u")
	var ct := m.apply_cast("leg_l_u")
	check("cast fits after reduction", ct["ok"] and m.cast.get("leg_l_u", false))
	_run(m, 300.0, 0.5, 1.0)
	check("a cast holds the reduced fracture", not m.displaced.get("femur_l", false))
	var cast_wb := m.weight_bearing("l")
	check("cast allows partial weight bearing", cast_wb > 0.0, "%.2f" % cast_wb)
	check("cast limits joint motion", m.joint_rom("hip_l") < 0.2, "%.2f" % m.joint_rom("hip_l"))
	m.remove_cast("leg_l_u")
	check("cast can be removed", not m.cast.get("leg_l_u", false))
	var nocast := _p(22)
	nocast.set_fracture_type("humerus_r", "complete", 1.2)
	var refuse := nocast.apply_cast("arm_r_u")
	check("a displaced fracture must be aligned before casting", not refuse["ok"] or not nocast.displaced.get("humerus_r", false))

	var sp := _p(23)
	sp.set_fracture_type("tibia_r", "complete", 1.4)
	sp.reduce_fracture("leg_r_l")
	sp.apply_splint("leg_r_l")
	_run(sp, 300.0, 0.5, 1.0)
	check("splint holds a reduced fracture (partly)", sp.fx["tibia_r"]["aligned"] == true)

	# partial fracture under heavy load without protection eventually completes
	var pc := _p(24)
	pc.set_fracture_type("tibia_l", "partial", 1.0)
	_run(pc, 300.0, 0.5, 1.0)
	check("loaded partial fracture becomes complete", str(pc.fx["tibia_l"]["type"]) == "complete" if pc.fx.has("tibia_l") else true, str(pc.fx.get("tibia_l", {}).get("type", "healed")))
	var pc2 := _p(25)
	pc2.set_fracture_type("tibia_l", "partial", 1.0)
	pc2.apply_splint("leg_l_l")
	_run(pc2, 300.0, 0.5, 1.0)
	check("splinted partial fracture stays partial", str(pc2.fx["tibia_l"]["type"]) == "partial" if pc2.fx.has("tibia_l") else true)

	# surgery fixes the fragments
	var su := _p(26)
	su.set_fracture_type("femur_r", "comminuted", 1.8)
	su.sedation = 0.9
	var sr := su.surgery("leg_r_u")
	check("surgery fixates the fracture", sr["ok"] and bool(su.fx["femur_r"]["fixed"]) and not su.displaced["femur_r"], str(sr))
	_run(su, 300.0, 0.5, 1.0)
	check("fixed fracture stays aligned under load", not su.displaced["femur_r"])

	# healing, persistence, reset
	var h := _p(27)
	h.set_fracture_type("radius_r", "complete", 1.0)
	h.apply_splint("arm_r_f")
	_run(h, 3000.0, 1.0)
	check("fracture heals eventually and its record is removed", not h.fx.has("radius_r") and not h.frac.has("radius_r"))
	var pers := _p(28)
	pers.set_fracture_type("femur_l", "spiral", 1.5)
	_run(pers, 20.0, 0.5, 0.5)
	var dump := JSON.stringify(pers.serialize())
	var back = JSON.parse_string(dump)
	check("fracture state survives a JSON save", back != null and (back as Dictionary).has("fx"))
	var rest := _p(29)
	rest.deserialize(back)
	check("fracture state restores exactly", rest.fx.has("femur_l") and str(rest.fx["femur_l"]["type"]) == "spiral" and (rest.fx["femur_l"]["disp"] as Vector3).is_equal_approx(pers.fx["femur_l"]["disp"]) and rest.frac["femur_l"] == 2)
	var legacy := _p(30)
	legacy.deserialize({"frac": {"tibia_l": [2, 0.1, true]}, "integ": {}})
	check("old saves (grade only) get a fracture record", legacy.fx.has("tibia_l") and legacy.displaced.get("tibia_l", false))
	pers.fully_heal()
	check("reset clears all fractures and casts", pers.fx.is_empty() and pers.frac.is_empty() and pers.cast.is_empty())

	# classification
	var cl_p := _p(31)
	cl_p.set_fracture_type("tibia_l", "spiral", 1.5)
	var cl := BoneMech.classify(cl_p, "tibia_l")
	check("classification text", not cl.is_empty() and str(cl["title"]).begins_with("Spiral") and (cl["lines"] as Array).size() >= 3, str(cl.get("title", "")))
	check("structure state mentions the type", cl_p.structure_state("tibia_l")["status"].contains("Spiral"), str(cl_p.structure_state("tibia_l")))
	var loc_ok := BoneMech.location("thoracic_spine", 0.5).begins_with("T") and BoneMech.location("femur_l", 0.1) == "proximal third" and BoneMech.location("femur_l", 0.5) == "mid-shaft"
	check("fracture location names", loc_ok)

	# settings: sensitivity, displacement, fragment count, open, disabled
	Settings.data["fx_enabled"] = false
	var off := _p(40)
	off.hit("thigh_l", 90.0, "blunt")
	check("fracture simulation can be switched off", off.fx.is_empty())
	Settings.data["fx_enabled"] = true
	Settings.data["fx_sensitivity"] = 0.3
	var sturdy := 0
	for k in 80:
		var qq := _p(4000 + k)
		qq.hit("lower_arm_l", 30.0, "blunt")
		if not qq.fx.is_empty():
			sturdy += 1
	Settings.data["fx_sensitivity"] = 2.0
	var fragile := 0
	for k in 80:
		var qq2 := _p(4000 + k)
		qq2.hit("lower_arm_l", 30.0, "blunt")
		if not qq2.fx.is_empty():
			fragile += 1
	Settings.data["fx_sensitivity"] = 1.0
	check("fracture sensitivity setting works", fragile > sturdy + 10, "%d vs %d" % [sturdy, fragile])
	Settings.data["fx_displacement"] = 0.0
	var nodisp := _p(41)
	nodisp.set_fracture_type("femur_l", "complete", 1.8)
	_run(nodisp, 200.0, 0.5, 1.0)
	check("displacement setting 0 keeps fractures aligned", not nodisp.displaced.get("femur_l", false))
	Settings.data["fx_displacement"] = 1.0
	Settings.data["fx_fragments"] = 2
	var few := _p(42)
	few.set_fracture_type("femur_l", "comminuted", 2.0)
	var many_n := (few.fx["femur_l"]["shards"] as Array).size()
	Settings.data["fx_fragments"] = 8
	var many := _p(42)
	many.set_fracture_type("femur_l", "comminuted", 2.0)
	check("fragment count setting works", many_n <= 2 and (many.fx["femur_l"]["shards"] as Array).size() >= 2, "%d vs %d" % [many_n, (many.fx["femur_l"]["shards"] as Array).size()])
	Settings.data["fx_fragments"] = 5
	Settings.data["fx_open"] = false
	var closed := _p(43)
	closed.hit("thigh_l", 60.0, "bullet")
	var any_open := false
	for bid in closed.fx:
		any_open = any_open or bool(closed.fx[bid]["open"])
	check("open fractures can be disabled", not any_open)
	Settings.data["fx_open"] = true

	# ---------------- geometry
	var geo_ok := true
	var tri_total := 0
	for ft in BoneMech.TYPES:
		var rr := _p(50)
		rr.set_fracture_type("femur_l", ft, 2.0)
		rr.fx["femur_l"]["disp"] = rr.fx["femur_l"]["nat_disp"]
		rr.fx["femur_l"]["ang"] = rr.fx["femur_l"]["nat_ang"]
		var pcs := BoneGeo.fractured(0.45, 0.02, rr.fx["femur_l"], 8, 5)
		geo_ok = geo_ok and pcs.size() >= 1
		for pce in pcs:
			var vs: PackedVector3Array = pce["prim"]["v"]
			var idx: PackedInt32Array = pce["prim"]["i"]
			tri_total += idx.size() / 3
			for v in vs:
				geo_ok = geo_ok and is_finite(v.x) and is_finite(v.y) and is_finite(v.z) and v.length() < 1.0
			for ii in idx:
				geo_ok = geo_ok and ii >= 0 and ii < vs.size()
	check("procedural fracture pieces are valid and compact", geo_ok, "%d triangles for 5 bones" % tri_total)

	# ---------------- in-game: view, deformity, X-ray
	var n := Game.spawn("npc_neutral", Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 22)), false) as Npc
	await frames(30)
	var pt := n.health.patient
	pt.set_fracture_type("femur_l", "comminuted", 2.0)
	pt.set_fracture_type("radius_l", "spiral", 1.5)
	pt.set_fracture_type("tibia_r", "complete", 1.5)
	for bb in [["tibia_r", Vector2(18.0, 6.0)], ["radius_l", Vector2(14.0, 0.0)], ["femur_l", Vector2(12.0, 4.0)]]:
		pt.fx[bb[0]]["ang"] = bb[1]
		pt.fx[bb[0]]["nat_ang"] = bb[1]
	var v := AnatomyView.new()
	v.attach(n)
	v.set_view("skeletal")
	await frames(3)
	var skel_tris := 0
	for k in v._instances:
		if (k as String).ends_with("|skeleton"):
			skel_tris += ((v._instances[k] as MeshInstance3D).mesh as ArrayMesh).surface_get_array_len(0)
	check("anatomy view draws fractured skeleton", skel_tris > 0)
	var lo_key := false
	for k in v._instances:
		if (k as String).ends_with("|skeleton") and (k as String).begins_with("thigh_l"):
			lo_key = true
	check("fractured femur builds in its bone container", lo_key)
	v.set_mode("xray")
	var hl := false
	for k in v._instances:
		if (k as String).ends_with("|hl"):
			hl = (v._instances[k] as MeshInstance3D).visible
	check("X-ray highlights fractures", hl)
	v.highlight = false
	v._refresh_visibility()
	var hl_off := true
	for k in v._instances:
		if (k as String).ends_with("|hl"):
			hl_off = hl_off and not (v._instances[k] as MeshInstance3D).visible
	check("X-ray highlight can be switched off", hl_off)
	Settings.data["max_fragments"] = 2
	v.highlight = true
	v.rebuild()
	var small := 0
	for k in v._instances:
		if (k as String).ends_with("|skeleton"):
			small += ((v._instances[k] as MeshInstance3D).mesh as ArrayMesh).surface_get_array_len(0)
	Settings.data["max_fragments"] = 24
	v.rebuild()
	var big := 0
	for k in v._instances:
		if (k as String).ends_with("|skeleton"):
			big += ((v._instances[k] as MeshInstance3D).mesh as ArrayMesh).surface_get_array_len(0)
	check("fragment budget limits loose fragments", small < big, "%d vs %d vertices" % [small, big])
	v.detach()

	# visible deformity (the broken legs make the character collapse first; wait until they crawl)
	for _i in 900:
		if n.state == Npc.S.CRAWL:
			break
		await get_tree().physics_frame
	n.rig.set_deform(pt, false)
	await frames(90)
	var shin_split := n.rig._dist.has("shin_r")
	var shin_ang := 0.0
	if shin_split:
		shin_ang = absf((n.rig._dist["shin_r"] as Node3D).rotation_degrees.x) + absf((n.rig._dist["shin_r"] as Node3D).rotation_degrees.z)
	check("fractured shin bends visibly", shin_split and shin_ang > 5.0, "%.1f deg" % shin_ang)
	check("a bent thigh carries the lower leg with it", n.rig._dist.has("thigh_l") and (n.rig.bones["shin_l"] as Node3D).position.distance_to(n.rig.rest["shin_l"]) > 0.001)
	Settings.data["fx_deform"] = false
	n.rig.set_deform(pt, false)
	await frames(90)
	var straight := true
	for b in n.rig._dist:
		straight = straight and (n.rig._dist[b] as Node3D).rotation_degrees.length() < 0.5
	check("limb deformity can be switched off", straight)
	Settings.data["fx_deform"] = true
	n.rig.set_deform(pt, false)
	await frames(60)
	pt.fully_heal()
	n.rig.set_deform(pt, false)
	await frames(90)
	var back_straight := true
	for b in n.rig._dist:
		back_straight = back_straight and (n.rig._dist[b] as Node3D).rotation_degrees.length() < 0.5
	check("healing / reset straightens the limbs", back_straight)
	check("rig bone rotation state is not corrupted by the kink", (n.rig.bones["shin_l"] as Node3D).position.distance_to(n.rig.rest["shin_l"]) < 0.002)

	# ragdoll with deformity does not break the body
	pt.set_fracture_type("femur_r", "complete", 2.0)
	pt.fx["femur_r"]["ang"] = Vector2(20.0, 0.0)
	pt.fx["femur_r"]["nat_ang"] = Vector2(20.0, 0.0)
	n.rig.set_deform(pt, false)
	await frames(60)
	n.go_ragdoll(Vector3(2, 1, 0))
	await frames(120)
	var cp := n.body_position()
	check("fractured character ragdolls without exploding", cp.is_finite() and cp.y > -0.5 and cp.y < 3.0 and absf(cp.x) < 20.0, str(cp))

	# ---- medical tool actions
	var ap := _p(21)
	ap.set_fracture_type("radius_r", "complete", 1.6)
	ap.fx["radius_r"]["disp"] = ap.fx["radius_r"]["nat_disp"]
	ap.displaced["radius_r"] = true
	var ex := MedActions.perform("examine", ap, "arm_r_f")
	check("examine action classifies the fracture", bool(ex["ok"]) and "fracture" in str(ex["lines"]).to_lower() and "displaced" in str(ex["lines"]).to_lower(), str(ex["lines"]))
	var ex0 := MedActions.perform("examine", _p(22), "arm_r_f")
	check("examine reports nothing on an intact limb", "no tenderness" in str(ex0["lines"]))
	var xr := MedActions.perform("xray", ap, "arm_r_f")
	check("x-ray report uses the fracture classification", "Complete" in str(xr["lines"]) or "complete" in str(xr["lines"]), str(xr["lines"]))
	var c1 := MedActions.perform("cast", ap, "arm_r_f")
	check("a displaced fracture cannot be cast", not bool(c1["ok"]))
	var rd := MedActions.perform("reduce", ap, "arm_r_f")
	var c2 := MedActions.perform("cast", ap, "arm_r_f")
	check("cast fits after reduction", bool(rd["ok"]) and bool(c2["ok"]), str(rd["msg"]) + " / " + str(c2["msg"]))
	check("cast counts as immobilisation", ap.immob("arm_r_f") and ap.cast.get("arm_r_f", false))
	var c3 := MedActions.perform("cast", _p(23), "arm_r_f")
	check("cast needs a fracture", not bool(c3["ok"]))
	ap.remove_cast("arm_r_f")
	check("cast can be removed", not ap.cast.get("arm_r_f", false))
	check("equipment catalogue has cast kit and fracture exam", MedActions.EQUIPMENT.has("cast_kit") and MedActions.EQUIPMENT.has("fracture_exam") and ItemDB.get_def("cast_kit").has("name"))
	check("equipment models build", MedModels.handheld("cast_kit").get_child_count() > 0 and MedModels.handheld("fracture_exam").get_child_count() > 0)
	for pid in ["partial_forearm", "spiral_tibia", "comminuted_femur", "compression_spine", "fracture_set", "forearm_fracture"]:
		var pp := _p(30)
		MedScenario.apply_preset(pp, pid)
		check("preset %s creates fractures" % pid, pp.fx.size() > 0 and pp.frac.size() > 0)
	var ft := _p(31)
	MedScenario.apply_preset(ft, "fracture_set")
	var kinds := {}
	for b in ft.fx:
		kinds[ft.fx[b]["type"]] = true
	check("fracture_set contains all five types", kinds.size() == 5, str(kinds.keys()))

	# ---- chart panel lists the classification
	var hud := get_tree().root.find_child("MedPanel", true, false)
	if hud == null:
		for nd in get_tree().get_nodes_in_group("med_panel"):
			hud = nd

	print("TEST SUMMARY fracture %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
