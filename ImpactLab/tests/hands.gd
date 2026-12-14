extends Node
## Hands-on medical, round two: bag-valve mask, defibrillator pads, pulse checks, the radio and
## paramedics, the scored CPR run, and touch exams with simulated VR hands (scripted motion: this
## proves the logic, not how it feels with real controllers).
## Run: godot --headless --path . -- --test=hands --vrsim

var fails := 0
var total := 0
var rig: VrRig
var clock := 100.0

func check(name: String, ok: bool, info: String = "") -> void:
	total += 1
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func secs(t: float) -> void:
	await frames(int(t * 60.0))

func _ready() -> void:
	_go.call_deferred()

func arrest_patient(seed_value: int, preset: String = "arrest") -> Patient:
	var p := Patient.new(seed_value)
	MedScenario.apply_preset(p, preset)
	return p

func pump(p: Patient, n: int, bpm: float, depth: float) -> void:
	for i in n:
		clock += 60.0 / bpm
		p.compress(depth, clock)
		p.tick(60.0 / bpm)

func hand_to(h: String, pos: Vector3) -> void:
	(rig.hands[h] as Node3D).global_position = pos
	(rig.aims[h] as Node3D).global_position = pos

func _go() -> void:
	await frames(40)
	Settings.data["max_npcs"] = 40
	Settings.data["max_ragdolls"] = 8
	Game.player.global_position = Vector3(0, 0.15, 30)

	# ---- bag-valve mask
	var a := arrest_patient(1)
	a.spo2 = 40.0
	var pocket := arrest_patient(2)
	pocket.spo2 = 40.0
	pocket.rescue_breath()
	var rb := MedActions.perform("bvm", a, "head", {"need_pads": true})
	check("bag-valve mask gives a stronger breath than the pocket mask (%d vs %d)" % [int(a.spo2), int(pocket.spo2)], bool(rb["ok"]) and a.spo2 > pocket.spo2 + 2.0)
	check("in the world it must be held over the face", not bool(MedActions.perform("bvm", arrest_patient(3), "thorax", {"need_pads": true})["ok"]))
	var slow := Patient.new(4)
	slow.rr = 4.0
	slow.spo2 = 70.0
	check("it helps a patient who is breathing too slowly", bool(MedActions.perform("bvm", slow, "head")["ok"]) and slow.spo2 > 75.0)
	var fine := Patient.new(5)
	check("and is refused for one who breathes well", not bool(MedActions.perform("bvm", fine, "head")["ok"]))

	# ---- pads and the handheld defibrillator
	var v := arrest_patient(6)
	check("the handheld defibrillator needs the pads on first", not bool(MedActions.perform("aed", v, "thorax", {"need_pads": true})["ok"]) and v.shocks == 0)
	check("pads go on the chest", bool(MedActions.perform("pads", v, "thorax")["ok"]) and v.pads_on)
	check("pads on the leg are refused", not bool(MedActions.perform("pads", arrest_patient(7), "leg_l_u")["ok"]))
	check("a second set is refused", not bool(MedActions.perform("pads", v, "thorax")["ok"]))
	MedActions.perform("aed", v, "thorax", {"need_pads": true})
	check("with the pads on, the shock is delivered", v.shocks == 1)
	var w_pads := 0
	var w_none := 0
	for k in 100:
		var x := arrest_patient(500 + k)
		x.pads_on = true
		x.tick(30.0)
		if bool(x.defibrillate(200.0)["ok"]):
			w_pads += 1
		var y := arrest_patient(500 + k)
		y.tick(30.0)
		if bool(y.defibrillate(200.0)["ok"]):
			w_none += 1
	check("pads improve the odds (%d vs %d of 100)" % [w_pads, w_none], w_pads >= w_none)
	var sv := Patient.new(8)
	sv.deserialize(v.serialize())
	check("pads are saved", sv.pads_on)

	# ---- pulse
	var healthy := Patient.new(9)
	healthy.tick(10.0)
	var pn := MedActions.perform("pulse", healthy, "neck")
	check("a healthy patient has a neck pulse (%s)" % str(pn["msg"]), bool(pn["present"]) and int(pn["rate"]) > 40)
	check("and a wrist pulse", bool(MedActions.perform("pulse", healthy, "arm_l_f")["present"]))
	var shocky := Patient.new(10)
	shocky.sbp = 62.0
	check("at low pressure the neck still has a pulse and the wrist does not", bool(MedActions.perform("pulse", shocky, "neck")["present"]) and not bool(MedActions.perform("pulse", shocky, "arm_l_f")["present"]))
	check("in arrest there is no pulse anywhere", not bool(MedActions.perform("pulse", arrest_patient(11), "neck")["present"]))

	# ---- needle: thorax only
	var tp := Patient.new(12)
	MedScenario.apply_preset(tp, "tension_pneumo")
	check("the needle must be aimed at the chest", not bool(MedActions.perform("needle", tp, "leg_l_u")["ok"]) and float(tp.pneumo["l"]) > 0.8)
	check("and works there", bool(MedActions.perform("needle", tp, "thorax")["ok"]) and float(tp.pneumo["l"]) <= 0.25)

	# ---- items
	for id in ["bvm", "defib_pads", "radio"]:
		check("item %s is registered with a model" % id, ItemDB.is_equipment(id) and Models.build(id) != null)

	# ---- scored CPR run (scoring only)
	var good := arrest_patient(13)
	for i in 4:
		pump(good, 30, 110.0, 5.5)
		good.rescue_breath()
		good.rescue_breath()
	var gr := CprRun.evaluate(good)
	var slowp := arrest_patient(14)
	for i in 3:
		pump(slowp, 30, 75.0, 3.0)
	var sr := CprRun.evaluate(slowp)
	var pausey := arrest_patient(15)
	for i in 4:
		pump(pausey, 10, 110.0, 5.5)
		clock += 5.0
	var pr := CprRun.evaluate(pausey)
	check("a good run scores high (%d)" % int(gr["score"]), float(gr["score"]) >= 85.0 and str(gr["grade"]) == "excellent")
	check("slow and shallow scores low (%d)" % int(sr["score"]), float(sr["score"]) < 45.0)
	check("long pauses cost hands-on time (%d %%)" % int(float(pr["hands"]) * 100.0), float(pr["hands"]) < 0.7 and float(pr["score"]) < float(gr["score"]) - 10.0)
	var nobreath := arrest_patient(16)
	pump(nobreath, 60, 110.0, 5.5)
	check("skipping the breaths costs points", float(CprRun.evaluate(nobreath)["breaths"]) < 0.01 and float(CprRun.evaluate(nobreath)["score"]) < float(gr["score"]) - 8.0)
	check("under 5 compressions is not scored", float(CprRun.evaluate(arrest_patient(17))["score"]) == 0.0)

	# ---- scored CPR run (the scenario)
	var run := CprRun.start(Transform3D(Basis.IDENTITY, Vector3(-30.0, 0.15, 36.0)), 10.0)
	check("the CPR run spawns a mannequin in arrest", run != null and run.patient != null and run.patient.arrest)
	run.advance(5.0)
	check("the clock does not start until the first compression", not run.started and run.elapsed == 0.0)
	for i in 8:
		clock += 0.545
		run.patient.compress(5.5, clock)
	run.advance(4.0)
	check("it starts on the first compression and counts down", run.started and absf(run.elapsed - 4.0) < 0.01 and not run.finished)
	run.advance(7.0)
	check("it ends when the time is up and keeps a result", run.finished and run.result.has("score") and CprRun.active == null)

	# ---- paramedics
	Settings.data["ambulance_eta"] = 2.0
	var pl := Game.player
	var victim := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(6.0, 0.15, 8.0)), "lie", "asystole")
	var victim2 := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(9.0, 0.15, 8.0)), "lie", "arm_bleed")
	pl.global_position = Vector3(8.0, 0.15, 11.0)
	await frames(30)
	var eta := Ambulance.call_for_help(pl.global_position)
	check("the radio call returns the delay", absf(eta - 2.0) < 0.01 and Ambulance.pending == 1)
	check("a second call while one is coming is refused", Ambulance.call_for_help(pl.global_position) < 0.0)
	await secs(3.0)
	check("two paramedics arrive after the delay", Ambulance.pending == 0 and Ambulance.arrived.size() == 2 and Ambulance.arrived[0].medic)
	var cnt := 0
	var t := 0
	while t < 40 and victim.health.patient.comp_count < 10:
		await secs(1.0)
		t += 1
		var ds := ""
		for m in Ambulance.arrived:
			ds += " [%d %s hp %d]" % [m.state, str(m.global_position.snapped(Vector3(0.1, 0.1, 0.1))), int(m.health.blood)]
		print("DEBUG t=%d%s" % [t, ds])
	check("they go to the arrest first and give compressions (%d in %d s)" % [victim.health.patient.comp_count, t], victim.health.patient.comp_count >= 10)
	var vp := victim.health.patient
	check("they stick on pads and use the defibrillator or epinephrine", vp.pads_on and (vp.shocks > 0 or vp.epi_t > 0.0))
	var workers := 0
	for m in Ambulance.arrived:
		if m.state == Npc.S.HELP and m.help_target == victim and m._cpr_n > 0:
			workers += 1
	var dbg := ""
	for m in Ambulance.arrived:
		dbg += " [state %d target %s cpr %d]" % [m.state, str(m.help_target == victim), m._cpr_n]
	check("only one paramedic does the compressions", workers == 1, dbg)
	t = 0
	while t < 60 and victim2.health.patient.wounds.size() > 0 and not victim2.health.patient.wounds[0].get("dressed", false):
		await secs(1.0)
		t += 1
	var dressed := false
	for wd in victim2.health.patient.wounds:
		dressed = dressed or bool(wd.get("dressed", false))
	check("the second paramedic dresses the bleeding casualty (%d s)" % t, dressed or victim2.health.patient.wounds.is_empty())

	# ---- touch exams with VR hands
	for c in Game.npcs_root.get_children():
		c.queue_free()
	await frames(5)
	if Vr.rig != null:
		rig = Vr.rig
		pl.vr = true
		var pt := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 33.0)), "lie", "stable", "mannequin")
		pl.global_position = Vector3(0, 0.15, 31.0)
		await secs(1.0)
		var te: TouchExam = pl.combat.touch
		var hs := pt.rig.hs
		var chest: Vector3 = (pt.rig.bones["spine"] as Node3D).to_global(Vector3(0, 0.3, 0) * hs)
		var neck: Vector3 = (pt.rig.bones["head"] as Node3D).global_position
		var aim := rig.aim_hand()
		var other := rig.other_hand() if rig.has_method("other_hand") else ("left" if aim == "right" else "right")
		hand_to(aim, Vector3(0, 1.1, 30.0))
		hand_to(other, Vector3(0, 1.1, 30.0))
		# hand empty (holstered) at the neck: pulse
		if not Game.holstered:
			Game.holster()
		await frames(3)
		rig.item_hand = ""
		hand_to(other, neck)
		await secs(0.6)
		check("an empty hand held short at the neck has not read yet", te.count == 0)
		await secs(1.0)
		check("held for about a second it feels the pulse (%s)" % str(te.last_result.get("msg", "")), te.count == 1 and str(te.last_result.get("action", "")) == "pulse" and bool(te.last_result.get("present", false)))
		await secs(1.0)
		check("the 3 s cooldown stops it repeating at once", te.count == 1)
		# hand far away: nothing
		hand_to(other, Vector3(2.0, 1.1, 30.0))
		await secs(2.0)
		check("a hand away from the body does nothing", te.count == 1)
		# stethoscope at the chest
		await secs(3.0)
		Game.add_to_hotbar("stethoscope")
		await frames(3)
		rig.item_hand = aim
		hand_to(other, Vector3(2.0, 1.1, 30.0))
		hand_to(aim, chest)
		await secs(0.5)
		var np_dbg := te.nearest_part(chest)
		print("DEBUG item=%s holstered=%s item_hand=%s part=%s" % [pl.item, str(Game.holstered), rig.item_hand, str(np_dbg.get("region", "none")) + "/" + str(np_dbg.get("bone", ""))])
		check("a stethoscope against the chest has not read yet", te.count == 1)
		await secs(0.8)
		check("after about a second it reports heart and lung sounds (%s)" % str(te.last_result.get("title", "")), te.count == 2 and str(te.last_result.get("action", "")) == "stethoscope")
		var chest_pulse := te.count
		hand_to(aim, chest + Vector3(0.05, 0.0, 0.0))
		await secs(4.0)
		check("moving a hand slightly on the same spot reads again after the cooldown", te.count >= 3)
		# pumping hands on the chest must not trigger pulse checks
		Game.holster()
		await frames(3)
		rig.item_hand = ""
		var c0 := te.count
		hand_to(aim, chest + Vector3(0, 0.1, 0))
		hand_to(other, chest + Vector3(0.02, 0.1, 0))
		await secs(3.0)
		check("hands resting on the chest do not take a pulse", te.count == c0)
	print("SUMMARY %d/%d passed, %d failed" % [total - fails, total, fails])
	get_tree().quit(1 if fails > 0 else 0)
