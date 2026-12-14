extends Node
## Hands-on CPR and the new treatments: compression rate/depth scoring, rescue breaths, epinephrine
## and return of circulation, tourniquet, needle decompression, transfusion, saving, and VR pumping
## with simulated hands (the hand motion is scripted, so this proves the detection logic, not how it
## feels with real controllers).
## Run: godot --headless --path . -- --test=cpr --vrsim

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

func _ready() -> void:
	_go.call_deferred()

## Gives n compressions at `bpm` and `depth` on a patient with a fake clock, ticking the sim between.
func pump(p: Patient, n: int, bpm: float, depth: float) -> Dictionary:
	var last := {}
	for i in n:
		clock += 60.0 / bpm
		last = p.compress(depth, clock)
		p.tick(60.0 / bpm)
	return last

func idle(p: Patient, secs: float) -> void:
	var t := 0.0
	while t < secs:
		p.tick(0.5)
		t += 0.5

func arrest_patient(seed_value: int = 1, preset: String = "arrest") -> Patient:
	var p := Patient.new(seed_value)
	MedScenario.apply_preset(p, preset)
	return p

func _logged(p: Patient, text: String) -> bool:
	for e in p.history:
		if str(e["text"]).contains(text):
			return true
	return false

func hand_to(h: String, pos: Vector3) -> void:
	(rig.hands[h] as Node3D).global_position = pos
	(rig.aims[h] as Node3D).global_position = pos
	(rig.hands[h] as Node3D).global_basis = Basis.IDENTITY
	(rig.aims[h] as Node3D).global_basis = Basis.IDENTITY

func _go() -> void:
	await frames(40)
	Settings.data["max_npcs"] = 40
	Settings.data["max_ragdolls"] = 8
	Game.player.global_position = Vector3(0, 0.15, 30)

	# ---- scoring
	var p := arrest_patient()
	check("arrest preset is in arrest", p.arrest and p.rhythm == "vfib")
	var r := p.compress(1.0, clock)
	check("a 1 cm press does not count", not bool(r["ok"]) and p.comp_count == 0)
	var good := pump(p, 12, 110.0, 5.5)
	check("110/min at 5.5 cm scores well (%.2f)" % float(good["quality"]), float(good["quality"]) > 0.9 and absf(float(good["rate"]) - 110.0) < 3.0)
	check("compressions are counted", p.comp_count == 12)
	var slow := arrest_patient(2)
	var sl := pump(slow, 10, 70.0, 5.5)
	check("70/min is too slow (%.2f)" % float(sl["quality"]), float(sl["quality"]) < 0.6)
	var fast := arrest_patient(3)
	var fs := pump(fast, 10, 170.0, 5.5)
	check("170/min is too fast (%.2f)" % float(fs["quality"]), float(fs["quality"]) < 0.35)
	var shallow := arrest_patient(4)
	var sh := pump(shallow, 10, 110.0, 2.5)
	check("2.5 cm is too shallow (%.2f)" % float(sh["quality"]), float(sh["quality"]) < 0.5)
	var awake := Patient.new(5)
	check("compressions on a conscious patient are refused", not bool(awake.compress(5.5, clock)["ok"]))
	var ma := MedActions.cprpump(arrest_patient(6), 5.5, clock)
	check("MedActions.cprpump reports rate, depth and quality", bool(ma["ok"]) and ma.has("quality") and ma["lines"].size() >= 1)

	# ---- circulation and time to damage
	var with_cpr := arrest_patient(7)
	var without := arrest_patient(8)
	pump(with_cpr, 90, 110.0, 5.5)
	idle(without, 49.0)
	check("good CPR keeps some blood pressure (%d/%d)" % [int(with_cpr.sbp), int(with_cpr.dbp)], with_cpr.sbp > 35.0 and without.sbp < 15.0)
	check("good CPR slows the clock on brain damage", with_cpr.arrest_t < without.arrest_t * 0.75, "%.0f vs %.0f" % [with_cpr.arrest_t, without.arrest_t])
	check("good CPR keeps oxygen up (%d vs %d)" % [int(with_cpr.spo2), int(without.spo2)], with_cpr.spo2 > without.spo2 + 3.0)
	var bad := arrest_patient(9)
	pump(bad, 90, 60.0, 2.5)
	check("poor CPR gives less pressure than good CPR", bad.sbp < with_cpr.sbp - 8.0, "%d vs %d" % [int(bad.sbp), int(with_cpr.sbp)])

	# ---- ribs
	var hard := arrest_patient(10)
	pump(hard, 200, 110.0, 8.0)
	check("200 hard compressions crack a rib", int(hard.frac.get("ribs_l", 0)) > 0 or int(hard.frac.get("ribs_r", 0)) > 0)
	var soft := arrest_patient(11)
	pump(soft, 200, 110.0, 5.5)
	check("compressions at 5.5 cm leave the ribs alone", int(soft.frac.get("ribs_l", 0)) == 0 and int(soft.frac.get("ribs_r", 0)) == 0)

	# ---- rescue breaths
	var br := arrest_patient(12)
	br.spo2 = 50.0
	var rb := br.rescue_breath()
	check("a rescue breath raises oxygen", bool(rb["ok"]) and br.spo2 > 55.0 and br.breath_count == 1)
	var blocked := arrest_patient(13)
	blocked.set_i("trachea", 0.05)
	check("a destroyed airway blocks breaths", not bool(blocked.rescue_breath()["ok"]))
	var breathing := Patient.new(14)
	check("breaths are refused when the patient is breathing", not bool(breathing.rescue_breath()["ok"]))
	pump(br, 30, 110.0, 5.5)
	check("after 30 compressions a breath is due", br.comp_since_breath >= 30)
	br.rescue_breath()
	check("a breath resets the cycle", br.comp_since_breath == 0)

	# ---- epinephrine and return of circulation (flat line)
	var asy := arrest_patient(15, "asystole")
	check("asystole preset is a flat line", asy.arrest and asy.rhythm == "asystole")
	var sh2 := asy.defibrillate(200.0)
	check("a shock does nothing for a flat line", asy.arrest and not bool(sh2["ok"]))
	var cpr_only := arrest_patient(16, "asystole")
	pump(cpr_only, 300, 110.0, 5.5)
	check("CPR alone does not restart a flat line", cpr_only.arrest)
	var epi_only := arrest_patient(17, "asystole")
	epi_only.give_epinephrine()
	idle(epi_only, 120.0)
	check("epinephrine alone does not either", epi_only.arrest)
	var both := arrest_patient(18, "asystole")
	both.give_epinephrine()
	for k in 3:
		pump(both, 40, 110.0, 5.5)
		both.rescue_breath()
	check("CPR with epinephrine restarts a flat line (rosc %.2f)" % both.rosc_progress, not both.arrest and both.hr > 30.0, "after %d compressions" % both.comp_count)
	var bled := arrest_patient(19, "asystole")
	bled.blood_ml = 1200.0
	bled.give_epinephrine()
	for k in 4:
		pump(bled, 40, 110.0, 5.5)
	check("not with too little blood (volume %d%%)" % int(bled.volume_fraction() * 100.0), bled.arrest)

	# ---- defibrillation chance
	var wins_cpr := 0
	var wins_none := 0
	for k in 60:
		var a := arrest_patient(100 + k)
		pump(a, 12, 110.0, 5.5)
		if bool(a.defibrillate(200.0)["ok"]):
			wins_cpr += 1
		var b := arrest_patient(300 + k)
		idle(b, 40.0)
		if bool(b.defibrillate(200.0)["ok"]):
			wins_none += 1
	check("a shock works more often after good CPR (%d vs %d of 60)" % [wins_cpr, wins_none], wins_cpr > wins_none)

	# ---- tourniquet
	var tq := Patient.new(20)
	MedScenario.apply_preset(tq, "arm_bleed")
	var tq2 := Patient.new(20)
	MedScenario.apply_preset(tq2, "arm_bleed")
	var v0 := tq.volume_fraction()
	check("tourniquet is refused on the torso", not bool(tq.apply_tourniquet("thorax")["ok"]))
	check("tourniquet goes on the arm", bool(tq.apply_tourniquet("arm_r_u")["ok"]) and tq.tourniquet.has("arm_r_u"))
	idle(tq, 30.0)
	idle(tq2, 30.0)
	var loss_on := v0 - tq.volume_fraction()
	var loss_off := v0 - tq2.volume_fraction()
	check("a tourniquet stops the bleeding (lost %.3f vs %.3f)" % [loss_on, loss_off], loss_off > 0.02 and loss_on < loss_off * 0.2)
	check("it hurts", tq.pain_spike > 5.0 or tq.pain > tq2.pain - 1.0)
	tq.remove_tourniquet("arm_r_u")
	var v1 := tq.volume_fraction()
	idle(tq, 30.0)
	check("taking it off lets it bleed again", v1 - tq.volume_fraction() > loss_off * 0.5)
	var isch := Patient.new(21)
	isch.apply_tourniquet("leg_l_l")
	idle(isch, 800.0)
	var dmg := false
	for idn in isch._ids("leg_l_l", "muscle"):
		if isch.i(idn) < 0.95:
			dmg = true
	check("two hours on damages the limb", dmg and _logged(isch, "Limb damaged"))
	var ma2 := MedActions.perform("tourniquet", Patient.new(22), "thorax")
	check("MedActions tourniquet explains a bad site", not bool(ma2["ok"]))
	var tg := Patient.new(23)
	check("tourniquet action toggles on then off", bool(MedActions.perform("tourniquet", tg, "leg_r_u")["ok"]) and tg.tourniquet.has("leg_r_u") and bool(MedActions.perform("tourniquet", tg, "leg_r_u")["ok"]) and not tg.tourniquet.has("leg_r_u"))

	# ---- needle decompression
	var tp := Patient.new(24)
	MedScenario.apply_preset(tp, "tension_pneumo")
	check("tension preset has a collapsed lung", float(tp.pneumo["l"]) > 0.8)
	var nd := tp.needle_decompress()
	check("needle decompression relieves it", bool(nd["ok"]) and float(tp.pneumo["l"]) <= 0.25)
	var hp := Patient.new(25)
	check("needle on a healthy chest is refused and hurts", not bool(hp.needle_decompress()["ok"]) and hp.pain_spike > 0.0)

	# ---- transfusion
	var tf := Patient.new(26)
	MedScenario.apply_preset(tf, "blood_loss")
	tf.wounds.clear()
	tf.blood_ml -= 1000.0
	var vb := tf.volume_fraction()
	tf.transfuse(500.0)
	idle(tf, 120.0)
	check("a transfusion restores volume (%.2f -> %.2f)" % [vb, tf.volume_fraction()], tf.volume_fraction() > vb + 0.05 and tf.transfusing < 1.0)

	# ---- saving
	var sv := arrest_patient(27, "asystole")
	sv.give_epinephrine()
	pump(sv, 8, 110.0, 5.5)
	sv.apply_tourniquet("leg_l_u")
	var back := Patient.new(28)
	back.deserialize(sv.serialize())
	check("save keeps epinephrine, tourniquet and arrest", back.epi_t > 400.0 and back.tourniquet.has("leg_l_u") and back.arrest and back.rhythm == "asystole", "epi %.0f tq %s arrest %s rhythm %s" % [back.epi_t, str(back.tourniquet), str(back.arrest), back.rhythm])
	back.fully_heal()
	check("full heal clears them", back.epi_t == 0.0 and back.tourniquet.is_empty() and not back.arrest)

	# ---- items and scenarios exist
	for id in ["cpr_hands", "breath_mask", "epinephrine", "tourniquet", "needle_kit", "blood_bag"]:
		check("item %s is registered, medical, with a model" % id, ItemDB.is_equipment(id) and ItemDB.get_def(id).get("kind", "") == "medical" and Models.build(id) != null)
	for id in ["scn_asystole", "scn_tension", "scn_arm_bleed"]:
		var n := MedScenario.spawn(id, Transform3D(Basis.IDENTITY, Vector3(-4 - randf() * 2.0, 0.2, 33)))
		check("scenario %s spawns" % id, n != null)
	await frames(10)
	# bystanders would join in (they do CPR now): clear the scenario people away first
	for c in Game.npcs_root.get_children():
		c.queue_free()
	await frames(5)

	# ---- in the world: flat compressions and VR pumping
	var pl := Game.player
	pl.global_position = Vector3(0, 0.15, 30)
	var npc := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 31.0)), "lie", "asystole")
	check("an arrested NPC patient is on the floor", npc != null and npc.health.patient.arrest)
	await frames(60)
	var cc := pl.combat.cpr
	cc.clock_override = 500.0
	check("the controller finds the patient in arrest", cc.find_patient() == npc)
	var np := npc.health.patient
	for i in 8:
		cc.clock_override += 0.545
		cc.click(npc)
	check("flat clicks at 110/min count (%d, quality %.2f)" % [np.comp_count, np.cpr_quality], np.comp_count == 8 and np.cpr_quality > 0.8)
	var q_before := np.cpr_quality
	for i in 8:
		cc.clock_override += 0.2
		cc.click(npc)
	check("mashing the button is shallower and worse", np.cpr_quality < q_before - 0.2, "%.2f -> %.2f" % [q_before, np.cpr_quality])
	var cnt := np.comp_count
	var held := ItemDB.get_def("cpr_hands")
	check("the CPR item routes clicks to compressions", str(held.get("med", "")) == "cprpump")
	check("cprpump through MedActions.perform", bool(MedActions.perform("cprpump", np, "thorax", {"depth": 5.5, "now": 900.0})["ok"]) and np.comp_count == cnt + 1)

	if Vr.rig != null:
		rig = Vr.rig
		pl.vr = true
		var np2 := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 31.0)), "lie", "asystole")
		npc.queue_free()
		await frames(60)
		check("VR: the arrested patient is found", cc.find_patient() == np2 or cc.find_patient() == npc)
		var tgt := cc.find_patient()
		var pat := tgt.health.patient
		var chest := cc.chest_of(tgt)
		cc.clock_override = 1000.0
		var base := chest + Vector3(0, 0.22, 0)
		# hands far away do nothing
		hand_to("right", chest + Vector3(0.0, 0.2, 1.6))
		hand_to("left", chest + Vector3(0.3, 0.2, 1.6))
		await frames(5)
		for i in 30:
			await get_tree().process_frame
			hand_to("right", chest + Vector3(0, 0.2 + 0.05 * sin(float(i)), 1.6))
		check("VR: hands away from the chest give no compressions", pat.comp_count == 0)
		# pump: 110/min, 5 cm. Hand starts up, goes down 5 cm and back, one stroke per 0.545 s.
		var period := 0.545
		var done_strokes := 0
		for s in 14:
			var t := 0.0
			while t < period:
				await get_tree().process_frame
				var dt := get_process_delta_time()
				t += dt
				cc.clock_override += dt
				var ph := clampf(t / period, 0.0, 1.0)
				var y := 0.05 * 0.5 * (1.0 + cos(TAU * ph))   # 0.05 at top, 0 at the bottom
				hand_to("right", base - Vector3(0, 0.05, 0) + Vector3(0, y, 0))
				hand_to("left", base - Vector3(0, 0.05, 0) + Vector3(0.02, y, 0))
			done_strokes += 1
		check("VR: pumping counts compressions (%d of %d)" % [pat.comp_count, done_strokes], pat.comp_count >= done_strokes - 3 and pat.comp_count <= done_strokes + 1)
		var avgd := 0.0
		for d in pat._comp_depths:
			avgd += float(d)
		avgd /= maxf(1.0, float(pat._comp_depths.size()))
		check("VR: depth follows hand travel (%.1f cm for a 5 cm stroke)" % avgd, absf(avgd - 5.0) < 1.5)
		check("VR: two hands on one chest count once per stroke", pat.comp_count <= done_strokes + 1)
		check("VR: quality is good at 110/min (%.2f, rate %d)" % [pat.cpr_quality, int(pat.compress(5.0, cc.clock_override + 0.5).get("rate", 0))], pat.cpr_quality > 0.7)
		# a 1 cm wiggle does not count
		var c0 := pat.comp_count
		for i in 40:
			await get_tree().process_frame
			hand_to("right", base + Vector3(0, 0.004 * sin(float(i) * 1.2), 0))
		check("VR: a tiny wiggle does not count", pat.comp_count == c0)
		# a hand swept far (waving) does not count
		for i in 20:
			await get_tree().process_frame
			hand_to("right", base + Vector3(0, 0.3 * absf(sin(float(i) * 0.3)), 0))
		check("VR: waving a hand about does not count", pat.comp_count == c0)
		# tracking noise: +-3 mm of random jitter on a resting hand never counts as a press
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 200:
			await get_tree().process_frame
			hand_to("right", base + Vector3(rng.randf_range(-0.003, 0.003), rng.randf_range(-0.003, 0.003), rng.randf_range(-0.003, 0.003)))
			hand_to("left", base + Vector3(0.02, rng.randf_range(-0.003, 0.003), 0))
		check("VR: +-3 mm hand-tracking noise on a resting hand is not a compression", pat.comp_count == c0, "n=%d" % (pat.comp_count - c0))
		# real strokes with the same noise on top still count, and depth stays close
		c0 = pat.comp_count
		pat._comp_depths.clear()
		pat._comp_times.clear()
		var noisy := 10
		for s2 in noisy:
			var t2 := 0.0
			while t2 < period:
				await get_tree().process_frame
				var dt2 := get_process_delta_time()
				t2 += dt2
				cc.clock_override += dt2
				var ph2 := clampf(t2 / period, 0.0, 1.0)
				var y2 := 0.05 * 0.5 * (1.0 + cos(TAU * ph2)) + rng.randf_range(-0.003, 0.003)
				hand_to("right", base - Vector3(0, 0.05, 0) + Vector3(0, y2, 0))
				hand_to("left", base - Vector3(0, 0.05, 0) + Vector3(0.02, y2, 0))
		var got := pat.comp_count - c0
		var avg2 := 0.0
		for d2 in pat._comp_depths:
			avg2 += float(d2)
		avg2 /= maxf(1.0, float(pat._comp_depths.size()))
		check("VR: noisy 5 cm strokes still count (%d of %d)" % [got, noisy], got >= noisy - 3 and got <= noisy + 1)
		check("VR: noisy strokes read %.1f cm for a 5 cm travel" % avg2, absf(avg2 - 5.0) < 2.0)
	print("SUMMARY %d/%d passed, %d failed" % [total - fails, total, fails])
	get_tree().quit(1 if fails > 0 else 0)
