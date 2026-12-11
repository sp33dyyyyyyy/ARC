class_name NpcHealth
extends RefCounted
## NPC health facade. The anatomical `Patient` simulation owns all medical state; this class keeps
## the gameplay-level summary that movement, AI and weapons read (six damage regions, fractured
## flags, bleed rate, blood percentage, consciousness, pain) in sync with it, throttles the
## simulation by distance (level of detail), and keeps old saves loading.
## Fully fictional medical model for a sandbox game.

const REGIONS := ["head", "torso", "arm_l", "arm_r", "leg_l", "leg_r"]
const REGION_NAMES := {"head": "head", "torso": "torso", "arm_l": "left arm", "arm_r": "right arm", "leg_l": "left leg", "leg_r": "right leg"}

var patient: Patient = Patient.new()
var hp: Dictionary = {}
var fractured: Dictionary = {}
var wounds: Array = []              # [{"region": coarse region, "rate": float}] (summary for effects)
var stabilised := 0.0
var tick_interval := 0.1            # simulation LOD: seconds between patient ticks
var _acc := 0.0
var _sync_t := 0.0

var consciousness: float:
	get: return patient.consciousness
	set(v): patient.consciousness = v
var pain: float:
	get: return patient.pain
var blood: float:
	get: return patient.volume_fraction() * 100.0
var dead: bool:
	get: return patient.arrest
var death_time: float:
	get: return patient.death_time
var invulnerable: bool:
	get: return patient.invulnerable
	set(v): patient.invulnerable = v

func _init() -> void:
	for r in REGIONS:
		hp[r] = 100.0
		fractured[r] = false

func is_conscious() -> bool:
	return patient.is_conscious()

func severity() -> float:
	return patient.severity()

func can_stand() -> bool:
	return patient.can_stand()

func is_limping() -> bool:
	return patient.is_limping()

func bleed_rate() -> float:
	return patient.total_bleed_rate() / 50.0

## Weapon / fall damage on a rig bone. Returns {fracture, knockout, bleed}.
func apply_bone(bone: String, dmg: float, kind: String, local_y: float = 0.0) -> Dictionary:
	var res := patient.hit(bone, dmg, kind, local_y)
	sync()
	return res

## Legacy damage on one of the six gameplay regions.
func apply(region: String, dmg: float, kind: String) -> Dictionary:
	var meds: Array = AnatomyDB.COARSE_TO_MED.get(region, ["thorax"])
	var pick: String = meds[0]
	if meds.size() > 1:
		var w: float = 0.5
		if region.begins_with("leg") or region.begins_with("arm"):
			w = 0.55
		pick = meds[randi() % meds.size()] if randf() > w else meds[meds.size() - 1]
	var res := patient.hit_region(pick, dmg, kind)
	sync()
	return res

func update(delta: float) -> void:
	if Patient.paused:
		return
	_acc += delta
	if _acc < tick_interval:
		return
	var dt := _acc
	_acc = 0.0
	if stabilised > 0.0:
		stabilised = maxf(0.0, stabilised - dt)
	patient.tick(dt)
	sync()

## Refresh the gameplay summary from the patient.
func sync() -> void:
	for c in REGIONS:
		var worst := 1.0
		var fx := false
		for mr in AnatomyDB.COARSE_TO_MED[c]:
			worst = minf(worst, patient.region_condition(mr))
			if patient.fracture_grade(mr) > 0:
				fx = true
		hp[c] = worst * 100.0
		fractured[c] = fx
	if patient.arrest:
		hp["torso"] = minf(float(hp["torso"]), 0.0)
	wounds.clear()
	for w in patient.wounds:
		if float(w["rate"]) > 0.4:
			wounds.append({"region": AnatomyDB.COARSE.get(w["region"], "torso"), "rate": float(w["rate"]) / 50.0, "med": w["region"]})

func can_revive() -> bool:
	return patient.can_revive()

# ------------------------------------------------------------------ treatment (legacy item hooks)

## Dress the worst bleeding wound with a bandage.
func bandage() -> bool:
	var best: Dictionary = {}
	for w in patient.wounds:
		if not w["dressed"] and (best.is_empty() or float(w["rate"]) > float(best["rate"])):
			best = w
	if best.is_empty():
		return false
	patient.apply_dressing(best["region"], "bandage")
	sync()
	return true

func stabilise() -> void:
	patient.haemostasis(60.0)
	stabilised = 60.0
	patient.blood_ml = minf(patient.blood_ml0, patient.blood_ml + patient.blood_ml0 * 0.1)
	patient.consciousness = maxf(patient.consciousness, 30.0)
	patient.log_event("Stabilisation agent given (fictional)")
	sync()

## Fictional regenerative agent: speeds repair of every damaged structure and relieves pain, but
## does not instantly cure (fractures and dislocations still need setting).
func heal(amount: float) -> void:
	var f := clampf(amount / 100.0, 0.0, 1.0)
	for d in AnatomyDB.all():
		var id: String = d["id"]
		if patient.i(id) < 1.0:
			patient.integ[id] = minf(1.0, patient.i(id) + f * 0.45)
	for r in Patient.REGIONS:
		patient.bruise[r] = float(patient.bruise[r]) * (1.0 - f)
		patient.swell[r] = float(patient.swell[r]) * (1.0 - f)
	for bid in patient.frac.keys():
		patient.frac_progress[bid] = minf(1.0, float(patient.frac_progress.get(bid, 0.0)) + f * 0.35)
	patient.give_analgesic(0.5)
	patient.blood_ml = minf(patient.blood_ml0, patient.blood_ml + patient.blood_ml0 * 0.06)
	patient.log_event("Regenerative agent given (fictional)")
	sync()

func wake() -> void:
	if patient.arrest:
		return
	patient.concussion = 0.0
	patient.sedation = 0.0
	patient.consciousness = maxf(patient.consciousness, 55.0)
	patient.log_event("Stimulant given")
	sync()

func revive() -> bool:
	if not patient.restart_heart(0.5):
		return false
	patient.pain_spike = 40.0
	sync()
	return true

## First-aid kit: dresses wounds, aligns and splints fractures, relocates joints, gives pain relief and fluids.
## Recovery then continues over (simulated) time; it does not restore health instantly.
func full_treat() -> void:
	if patient.arrest:
		return
	for r in Patient.REGIONS:
		var has_wound := false
		for w in patient.wounds:
			if w["region"] == r:
				has_wound = true
		if has_wound:
			patient.apply_dressing(r, "gauze")
		if Patient.LIMB_REGIONS.has(r) and patient.fracture_grade(r) > 0:
			patient.reduce_fracture(r)
			patient.apply_splint(r)
	patient.give_analgesic(0.7)
	for j in AnatomyDB.JOINTS:
		if patient.disloc[j]:
			patient.disloc[j] = false
	patient.start_iv(500.0)
	patient.log_event("First-aid kit treatment")
	sync()

# ------------------------------------------------------------------ info / save

func condition_lines() -> Array:
	var out: Array = []
	if dead:
		out.append("Not responding")
		return out
	if not is_conscious():
		out.append("Unconscious")
	if bleed_rate() > 0.0:
		out.append("Bleeding (%s)" % ("heavy" if bleed_rate() > 1.2 else "light"))
	if stabilised > 0.0:
		out.append("Stabilised")
	for r in REGIONS:
		if fractured[r]:
			out.append("Fractured " + REGION_NAMES[r])
	for j in AnatomyDB.JOINTS:
		if patient.disloc[j]:
			out.append("Dislocated " + str(AnatomyDB.JOINTS[j]["name"]).to_lower())
	if blood < 60.0:
		out.append("Blood loss %d%%" % int(100.0 - blood))
	if pain > 50.0:
		out.append("In pain")
	if patient.spo2 < 90.0:
		out.append("Low oxygen")
	if out.is_empty():
		out.append("Stable")
	return out

func serialize() -> Dictionary:
	return {"v": 2, "patient": patient.serialize(), "hp": hp.duplicate(), "fr": fractured.duplicate(), "blood": blood,
		"con": consciousness, "pain": pain, "dead": dead}

func deserialize(d: Dictionary) -> void:
	if d.has("patient"):
		patient.deserialize(d["patient"])
		sync()
		return
	_migrate_v1(d)

## Old (pre-anatomy) saves stored six region health values, fracture flags, wound rates and blood %.
func _migrate_v1(d: Dictionary) -> void:
	var h: Dictionary = d.get("hp", {})
	var f: Dictionary = d.get("fr", {})
	for c in REGIONS:
		var meds: Array = AnatomyDB.COARSE_TO_MED[c]
		var hv := float(h.get(c, 100.0))
		if hv < 99.0:
			var loss := 1.0 - hv / 100.0
			for mr in meds:
				for dm in AnatomyDB.in_region(mr, "muscle"):
					patient.set_i(dm["id"], 1.0 - loss * 0.6)
				for dm in AnatomyDB.in_region(mr, "skin"):
					patient.set_i(dm["id"], 1.0 - loss * 0.5)
		if bool(f.get(c, false)):
			if c.begins_with("leg"):
				patient.set_fracture("tibia_" + c.substr(4, 1), 2)
			elif c.begins_with("arm"):
				patient.set_fracture("humerus_" + c.substr(4, 1), 2)
	for w in d.get("wounds", []):
		var region_c := str((w as Dictionary).get("region", "torso"))
		var meds2: Array = AnatomyDB.COARSE_TO_MED.get(region_c, ["thorax"])
		patient.add_wound(meds2[0], 2, float((w as Dictionary).get("rate", 0.5)) * 50.0, "cut")
	var bl := float(d.get("blood", 100.0))
	patient.blood_ml = patient.blood_ml0 * clampf(bl / 100.0, 0.0, 1.0)
	patient.consciousness = float(d.get("con", 100.0))
	patient._pain_base = float(d.get("pain", 0.0))
	patient.pain = patient._pain_base
	if bool(d.get("dead", false)):
		patient.arrest = true
		patient.arrest_t = Patient.ARREST_WINDOW * 2.0
		patient.rhythm = "asystole"
		patient.hr = 0.0
		patient.sbp = 0.0
		patient.dbp = 0.0
	sync()
