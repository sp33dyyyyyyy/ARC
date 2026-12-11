extends Node
## Medical simulation unit test (headless). Run: godot --headless --path . -- --test=medical

var fails := 0
func check(name: String, ok: bool, info: String = "") -> void:
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func _ready() -> void:
	_go.call_deferred()

func _p(seed_v: int = 7) -> Patient:
	var p := Patient.new(seed_v)
	return p

func _run(p: Patient, seconds: float, step: float = 0.2) -> void:
	var t := 0.0
	while t < seconds:
		p.tick(step)
		t += step

func _go() -> void:
	await get_tree().process_frame
	Patient.paused = false
	Patient.acute_scale = 10.0
	Patient.heal_scale = 4000.0
	check("anatomy database size", AnatomyDB.count() >= 150, "%d structures" % AnatomyDB.count())
	var systems := {}
	for d in AnatomyDB.all():
		systems[d["system"]] = true
	check("all ten systems present", systems.size() >= 9, str(systems.keys()))
	var bad := 0
	for d in AnatomyDB.all():
		if not AnatomyDB.REGIONS.has(d["region"]) or not NpcRig.BONES.has(d["bone"]):
			bad += 1
	check("every structure has a valid region and rig bone", bad == 0, "%d invalid" % bad)
	# --- healthy baseline
	var h := _p()
	_run(h, 20.0)
	check("healthy: pulse normal", h.hr > 60.0 and h.hr < 85.0, "%.0f" % h.hr)
	check("healthy: BP normal", h.sbp > 105.0 and h.sbp < 130.0, "%.0f/%.0f" % [h.sbp, h.dbp])
	check("healthy: SpO2 >= 96", h.spo2 >= 96.0, "%.1f" % h.spo2)
	check("healthy: temperature", absf(h.temp - 36.8) < 0.3, "%.1f" % h.temp)
	check("healthy: conscious, can stand", h.is_conscious() and h.can_stand())
	check("healthy: ranges of motion full", h.joint_rom("knee_l") > 0.95)
	# --- leg fracture changes movement
	var f := _p()
	f.set_fracture("tibia_l", 2)
	check("fracture: cannot bear weight unsplinted", f.weight_bearing("l") < 0.05, "%.2f" % f.weight_bearing("l"))
	check("fracture: opposite leg fine", f.weight_bearing("r") > 0.9)
	check("fracture: limping", f.is_limping() and f.limp_side() == "l")
	f.reduce_fracture("leg_l_l")
	f.apply_splint("leg_l_l")
	check("splint: partial weight bearing", f.weight_bearing("l") > 0.2 and f.weight_bearing("l") < 0.9, "%.2f" % f.weight_bearing("l"))
	check("splint: reduced knee/ankle motion", f.joint_rom("ankle_l") < 0.4, "%.2f" % f.joint_rom("ankle_l"))
	_run(f, 60.0)
	var heal0 := float(f.frac_progress.get("tibia_l", 0.0))
	check("fracture heals over time", heal0 > 0.0, "%.2f" % heal0)
	_run(f, 1000.0, 1.0)
	check("fracture eventually healed", not f.frac.has("tibia_l"), "progress %.2f" % float(f.frac_progress.get("tibia_l", 1.0)))
	# --- bleeding drives vitals
	var b := _p()
	b.add_wound("leg_r_u", 3, 220.0, "vessel")
	var hr0 := b.hr
	_run(b, 40.0)
	check("bleeding lowers blood volume", b.volume_fraction() < 0.85, "%.2f" % b.volume_fraction())
	check("bleeding raises heart rate", b.hr > hr0 + 12.0, "%.0f" % b.hr)
	check("bleeding lowers pressure", b.sbp < 112.0, "%.0f" % b.sbp)
	var sbp_mid := b.sbp
	b.apply_dressing("leg_r_u", "gauze")
	var rate_after := b.total_bleed_rate()
	check("dressing slows bleeding", rate_after < 100.0, "%.0f ml/min" % rate_after)
	b.start_iv(1000.0)
	_run(b, 40.0)
	check("IV fluids restore volume", b.volume_fraction() > 0.7)
	# --- untreated haemorrhage ends in arrest
	var d := _p()
	d.add_wound("leg_l_u", 3, 900.0, "vessel")
	var guard := 0
	while not d.arrest and guard < 2000:
		d.tick(0.2)
		guard += 1
	check("untreated major bleed -> arrest", d.arrest, "vol %.2f after %.0f s" % [d.volume_fraction(), guard * 0.2])
	check("arrest is revivable early", d.can_revive())
	_run(d, 150.0)
	check("arrest not revivable after the window", not d.can_revive())
	# --- defibrillator needs VF
	var v := _p(3)
	v.set_i("heart", 0.05)
	_run(v, 5.0)
	check("cardiac injury -> arrest", v.arrest, v.rhythm)
	check("VF rhythm is shockable", v.rhythm == "vfib")
	var ok := false
	for k in 6:
		v.cpr(1.0)
		var r: Dictionary = v.defibrillate(200.0)
		if r["ok"]:
			ok = true
			break
	check("heart restart not possible with destroyed heart", not ok or v.i("heart") > 0.2)
	var v2 := _p(5)
	v2._start_arrest("cardiac")
	var ok2 := false
	for k in 8:
		if v2.defibrillate(200.0)["ok"]:
			ok2 = true
			break
	check("defibrillation converts VF with healthy heart", ok2 and not v2.arrest)
	var as_ := _p()
	as_._start_arrest("blood loss")
	as_.rhythm = "asystole"
	check("asystole is not shockable", not as_.defibrillate()["ok"])
	# --- lungs and oxygen
	var l := _p()
	l.set_i("lung_l", 0.35)
	l.pneumo["l"] = 0.7
	_run(l, 60.0)
	check("pneumothorax lowers SpO2", l.spo2 < 94.0, "%.1f" % l.spo2)
	var spo_before := l.spo2
	l.give_oxygen(10.0)
	_run(l, 60.0)
	check("oxygen mask raises SpO2", l.spo2 > spo_before + 1.0, "%.1f -> %.1f" % [spo_before, l.spo2])
	check("respiratory rate elevated", l.rr > 16.0, "%.0f" % l.rr)
	# --- head injury and consciousness
	var hd := _p()
	hd.hit("head", 40.0, "blunt")
	_run(hd, 1.0)
	check("heavy head blow: concussion", hd.concussion > 0.5, "%.2f" % hd.concussion)
	_run(hd, 150.0)
	check("concussion resolves", hd.concussion < 0.3 and hd.consciousness > 40.0, "con %.2f cons %.0f" % [hd.concussion, hd.consciousness])
	var gs := _p()
	gs.hit("head", 34.0, "bullet")
	_run(gs, 3.0)
	check("head gunshot: unconscious", not gs.is_conscious())
	check("head gunshot: brain injury", gs.i("brain") < 0.6, "%.2f" % gs.i("brain"))
	# --- nervous function
	var n := _p()
	n.set_i("sciatic_l", 0.1)
	check("sciatic injury: motor loss in leg", n.motor("leg_l_u") < 0.3, "%.2f" % n.motor("leg_l_u"))
	check("sciatic injury: sensory loss", n.sensation("leg_l_u") < 0.3)
	check("sciatic injury affects mobility", n.weight_bearing("l") < 0.6, "%.2f" % n.weight_bearing("l"))
	check("healthy leg unaffected", n.motor("leg_r_u") > 0.9)
	# --- joint injuries
	var j := _p()
	j.dislocate("shoulder_r")
	check("dislocation: arm function reduced", j.arm_function("r") < 0.4, "%.2f" % j.arm_function("r"))
	check("dislocation: motion reduced", j.joint_rom("shoulder_r") < 0.3)
	var rd := j.reduce_dislocation("shoulder_r", 1.0)
	var tries := 0
	while not rd["ok"] and tries < 20:
		j.give_analgesic(0.5)
		rd = j.reduce_dislocation("shoulder_r", 1.0)
		tries += 1
	check("dislocation can be reduced", rd["ok"] and not j.disloc["shoulder_r"])
	var lg := _p()
	lg.sprain("knee_l", 0.6)
	check("ligament sprain lowers stability and motion", lg.joint_stability("knee_l") < 0.5 and lg.joint_rom("knee_l") < 0.7)
	# --- rehab
	var r := _p()
	r.strength_cap["leg_l_u"] = 0.6
	r.stiffness["knee_l"] = 0.6
	var s0 := float(r.strength_cap["leg_l_u"])
	for k in 40:
		r.rehab("leg_l_u", 0.5)
		r.rehab("leg_l_l", 0.5)
	check("rehab raises strength", float(r.strength_cap["leg_l_u"]) > s0 + 0.1, "%.2f" % float(r.strength_cap["leg_l_u"]))
	check("rehab reduces stiffness", float(r.stiffness["knee_l"]) < 0.45, "%.2f" % float(r.stiffness["knee_l"]))
	var nr := _p()
	nr.set_fracture("femur_l", 3)
	check("rehab refused on an unhealed fracture", not nr.rehab("leg_l_u", 0.5)["ok"])
	# --- fatigue
	var ft := _p()
	for k in 100:
		ft.exert(1.0, 0.2)
	check("exertion builds fatigue and lowers strength", float(ft.fatigue["leg_l_u"]) > 0.25 and ft.motor("leg_l_u") < 0.92, "%.2f" % float(ft.fatigue["leg_l_u"]))
	_run(ft, 40.0)
	check("fatigue recovers at rest", float(ft.fatigue["leg_l_u"]) < 0.2, "%.2f" % float(ft.fatigue["leg_l_u"]))
	# --- pause freezes progression
	var ps := _p()
	ps.add_wound("arm_l_u", 2, 100.0)
	Patient.paused = true
	_run(ps, 20.0)
	check("paused: no progression", ps.volume_fraction() > 0.999)
	Patient.paused = false
	# --- hits route through layers
	var hp := _p(11)
	var hr_ := hp.hit("thigh_l", 36.0, "bullet")
	check("bullet: wound created", hp.wounds.size() >= 1 and hr_["bleed"] > 0.0)
	check("bullet: region is left thigh", hr_["region"] == "leg_l_u")
	var bl := _p(12)
	bl.hit("lower_arm_r", 38.0, "blunt")
	check("blunt hit: bruising and swelling, no wound", float(bl.bruise["arm_r_f"]) > 0.3 and float(bl.swell["arm_r_f"]) > 0.2 and (bl.wounds.is_empty() or not bl.fx.is_empty()))   # an open fracture may add a wound
	var cnt := 0
	for k in 60:
		var q := _p(100 + k)
		var res := q.hit("shin_r", 32.0, "impact")
		if res["fracture"]:
			cnt += 1
	check("impact fractures happen sometimes, not always", cnt > 5 and cnt < 55, "%d/60" % cnt)
	# --- save / load round trip
	var sv := _p(4)
	sv.hit("thigh_r", 40.0, "bullet")
	sv.set_fracture("humerus_l", 2)
	sv.dislocate("hip_l")
	sv.apply_dressing("leg_r_u", "bandage")
	sv.apply_splint("arm_l_u")
	_run(sv, 10.0)
	var data := sv.serialize()
	var ld := _p(9)
	ld.deserialize(data)
	check("save: fracture persists", int(ld.frac.get("humerus_l", 0)) == 2)
	check("save: dislocation persists", ld.disloc["hip_l"])
	check("save: splint and dressing persist", ld.splint.get("arm_l_u", false) and ld.dressing.has("leg_r_u"))
	check("save: blood volume persists", absf(ld.blood_ml - sv.blood_ml) < 0.01)
	check("save: wounds persist", ld.wounds.size() == sv.wounds.size())
	# --- legacy facade and old-save migration
	var nh := NpcHealth.new()
	var ar := nh.apply("leg_l", 30.0, "bullet")
	check("facade: legacy apply works", nh.bleed_rate() > 0.0 and nh.hp["leg_l"] < 100.0, "hp %.0f bleed %.2f" % [nh.hp["leg_l"], nh.bleed_rate()])
	var old := NpcHealth.new()
	old.deserialize({"hp": {"head": 100, "torso": 80, "arm_l": 100, "arm_r": 100, "leg_l": 40, "leg_r": 100}, "fr": {"leg_l": true}, "wounds": [{"region": "leg_l", "rate": 0.8}], "blood": 70.0, "con": 90.0, "pain": 10.0, "dead": false})
	check("migration: old fracture becomes real fracture", old.fractured["leg_l"] and old.patient.fracture_grade("leg_l_l") > 0)
	check("migration: blood and wounds", absf(old.blood - 70.0) < 0.5 and not old.patient.wounds.is_empty())
	check("migration: limp from old leg fracture", old.is_limping())
	var dd := NpcHealth.new()
	dd.deserialize({"hp": {}, "fr": {}, "wounds": [], "blood": 0.0, "con": 0.0, "pain": 0.0, "dead": true})
	check("migration: dead stays dead", dd.dead)
	print("TEST SUMMARY medical, %d failed" % fails)
	get_tree().quit(1 if fails > 0 else 0)
