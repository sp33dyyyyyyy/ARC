class_name Patient
extends RefCounted
## Layered, interconnected patient simulation (a fictional, simplified game model).
##
## Damage is routed through layers (skin -> soft tissue -> muscle/tendon/ligament -> bone ->
## vessels/nerves/organs). Those layers feed region function (motor, sensory, circulation,
## mobility) and body-wide state (blood volume -> heart rate, pressure, consciousness; lungs ->
## breathing and oxygen saturation; pain; fatigue). Treatment changes the underlying tissue state
## and recovery runs on a separate, adjustable healing clock.
##
## NOT a substitute for medical training or advice.

signal event_logged(text: String)

# ---- global simulation clocks (settings)
static var paused := false
static var acute_scale := 10.0       # physiology: 1 real second = 10 simulated seconds
static var heal_scale := 4000.0      # tissue healing: 1 real second = 4000 simulated seconds (~1.1 h)

const REGIONS := AnatomyDB.REGIONS
const LIMB_REGIONS := ["arm_l_u", "arm_l_f", "arm_r_u", "arm_r_f", "leg_l_u", "leg_l_l", "leg_r_u", "leg_r_l"]
const ARREST_WINDOW := 900.0         # simulated seconds in which the heart can still be restarted
const DRESSING_FACTOR := {"bandage": 0.45, "gauze": 0.25, "dressing": 0.15}

# ---- identity
var patient_name := "Patient"
var age := 34
var sex := "M"
var height_cm := 175
var weight_kg := 75.0
var invulnerable := false
var rng := RandomNumberGenerator.new()

# ---- clocks
var sim_t := 0.0
var heal_t := 0.0
var history: Array = []              # [{"t": float, "text": String}]

# ---- tissue state
var integ: Dictionary = {}           # structure id -> integrity 0..1
var frac: Dictionary = {}            # bone id -> fracture grade 0 none, 1 hairline, 2 displaced, 3 open/comminuted
var frac_progress: Dictionary = {}   # bone id -> healing 0..1
var displaced: Dictionary = {}       # bone id -> bool (needs reduction)
var fx: Dictionary = {}              # bone id -> fracture record (see BoneMech)
var cast: Dictionary = {}            # region -> true (plaster cast; stronger than a splint)
var bone_quality := 1.0              # 1 normal; below 1 = fragile bones (older patients, scenarios)
var disloc: Dictionary = {}          # joint id -> bool
var bruise: Dictionary = {}          # region -> 0..1
var swell: Dictionary = {}           # region -> 0..1
var wounds: Array = []               # [{region,depth,rate,kind,size,dressed,heal,id}]
var dressing: Dictionary = {}        # region -> {"type": String, "t": float}
var splint: Dictionary = {}          # region -> true
var collar := false
var backboard := false               # strapped to a spine board: whole spine held, cannot move
var aid := false                      # walking aid (crutches / frame) in use
var fragments: Array = []            # retained bullet fragments [{"region": String}]
var internal: Dictionary = {}        # region -> internal bleeding ml/min
var pneumo := {"l": 0.0, "r": 0.0}
var tamponade := 0.0
var _wound_id := 1

# ---- soft tissue function
var tone: Dictionary = {}            # muscle tension 0..1 per region
var fatigue: Dictionary = {}         # 0..1 per region
var strength_cap: Dictionary = {}    # 0..1 conditioning (reduced by disuse, raised by rehab)
var stiffness: Dictionary = {}       # joint id -> 0..1
var numb: Dictionary = {}            # region -> temporary numbness 0..1
var sci_level := ""                  # spinal cord injury level: "", "lumbar", "thoracic", "cervical"
var rehab_total := 0.0

# ---- vitals
var blood_ml0 := 5000.0
var blood_ml := 5000.0
var hr := 72.0
var sbp := 120.0
var dbp := 78.0
var rr := 14.0
var spo2 := 98.0
var temp := 36.8
var rhythm := "sinus"
var arrest := false
var arrest_t := 0.0
var brain_dead := false
var consciousness := 100.0
var concussion := 0.0
var sedation := 0.0
var analgesia := 0.0
var pain := 0.0
var pain_spike := 0.0
var _pain_base := 0.0
var stress := 0.0                    # sympathetic drive 0..1 (fear, panic)
var oxygen_flow := 0.0
var iv_active := false
var iv_ml := 0.0
var haemostatic_t := 0.0
var cpr_t := 0.0
var cpr_quality := 0.0               # 0..1, from the depth and rate of the last compressions
var comp_count := 0                  # compressions given since the arrest began
var breath_count := 0
var comp_since_breath := 0
var _comp_times: Array = []          # clock stamps of the recent compressions (seconds)
var _comp_depths: Array = []
var epi_t := 0.0                     # simulated seconds of epinephrine effect left
var rosc_progress := 0.0             # 0..1 towards a spontaneous restart (asystole, with CPR + epinephrine)
var tourniquet: Dictionary = {}      # limb region -> simulated seconds it has been on
var pads_on := false                # defibrillator pads stuck on the chest
var comp_log: Array = []            # [time, depth] of every compression this arrest (for scored runs)
var breath_log: Array = []          # times of rescue breaths
var transfusing := 0.0               # ml of donor blood still running in
var shocks := 0
var restored := false                # true when recently resuscitated (for NPC reactions)
var death_time := 0.0                # real clock stamp, kept for legacy revive timer
var _dirty_visual := true

func _init(seed_value: int = 0) -> void:
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	for r in REGIONS:
		bruise[r] = 0.0
		swell[r] = 0.0
		tone[r] = 0.25
		fatigue[r] = 0.0
		strength_cap[r] = 1.0
		numb[r] = 0.0
	for j in AnatomyDB.JOINTS:
		disloc[j] = false
		stiffness[j] = 0.0

func randomise_identity(app: Dictionary = {}) -> void:
	patient_name = str(app.get("name", "Patient"))
	age = 18 + rng.randi() % 55
	sex = "F" if app.get("female", false) else "M"
	var hs := float(app.get("height", 1.0))
	height_cm = int(175.0 * hs)
	weight_kg = snappedf(75.0 * float(app.get("build", 1.0)) * float(app.get("girth", 1.0)) * hs * (0.9 if sex == "F" else 1.0), 0.5)
	blood_ml0 = 70.0 * weight_kg
	blood_ml = blood_ml0

# =========================================================== access helpers

func i(id: String) -> float:
	return float(integ.get(id, 1.0))

func set_i(id: String, v: float) -> void:
	integ[id] = clampf(v, 0.0, 1.0)
	_dirty_visual = true

## True when a splint or cast holds this region still.
func immob(region: String) -> bool:
	return bool(splint.get(region, false)) or bool(cast.get(region, false))

func log_event(text: String) -> void:
	history.append({"t": sim_t, "text": text})
	if history.size() > 60:
		history.pop_front()
	event_logged.emit(text)

func volume_fraction() -> float:
	return blood_ml / maxf(blood_ml0, 1.0)

func is_alive() -> bool:
	return not arrest

func region_name(r: String) -> String:
	return AnatomyDB.REGION_NAMES.get(r, r)

## Structures of a given system in a region, as ids
func _ids(region: String, system: String) -> Array:
	var out: Array = []
	for d in AnatomyDB.in_region(region, system):
		out.append(d["id"])
	return out

func _pick(region: String, system: String) -> String:
	var ids := _ids(region, system)
	if ids.is_empty():
		return ""
	return ids[rng.randi() % ids.size()]

# =========================================================== damage

## Weapon / impact damage. bone is the rig bone struck; kind: bullet, slash, blunt, impact.
func hit(bone: String, dmg: float, kind: String, local_y: float = -999.0) -> Dictionary:
	return hit_region(AnatomyDB.region_of_bone(bone, local_y), dmg, kind)

func hit_region(region: String, dmg: float, kind: String) -> Dictionary:
	var res := {"fracture": false, "knockout": false, "bleed": 0.0, "region": region, "dislocation": false}
	if arrest or invulnerable or dmg <= 0.0:
		return res
	var limb := LIMB_REGIONS.has(region)
	var pen := kind == "bullet" or kind == "slash"
	pain_spike = minf(100.0, pain_spike + dmg * 0.9)
	stress = minf(1.0, stress + dmg * 0.01)
	# --- skin and soft tissue
	for sid in _ids(region, "skin"):
		set_i(sid, i(sid) - dmg * (0.012 if pen else 0.006))
	if pen:
		var depth := 3 if kind == "bullet" else (2 if dmg > 14.0 else 1)
		var rate := (45.0 + dmg * 1.6) if kind == "bullet" else (22.0 + dmg * 3.0)
		if region == "head" or region == "neck":
			rate *= 0.8
		_add_wound(region, depth, rate, kind, clampf(dmg / 40.0, 0.15, 1.0))
		res["bleed"] = rate / 60.0
		if kind == "bullet":
			if rng.randf() < 0.35:
				fragments.append({"region": region})
	else:
		var b := bruise[region] as float
		bruise[region] = minf(1.0, b + dmg * 0.022)
		swell[region] = minf(1.0, float(swell[region]) + dmg * 0.014)
		if dmg > 34.0 and rng.randf() < 0.5:
			_add_wound(region, 1, 12.0 + dmg * 0.4, "laceration", 0.3)
	# --- muscle layer
	var mus := _ids(region, "muscle")
	if not mus.is_empty():
		var m: String = mus[rng.randi() % mus.size()]
		set_i(m, i(m) - dmg * (0.014 if pen else 0.007) * rng.randf_range(0.6, 1.3))
	# --- tendon / ligament / joint structures
	if limb:
		_limb_injuries(region, dmg, kind, res)
	elif region == "thorax":
		_thorax_injuries(dmg, kind, res)
	elif region == "abdomen" or region == "pelvis":
		_abdomen_injuries(region, dmg, kind, res)
	elif region == "head":
		_head_injuries(dmg, kind, res)
	elif region == "neck":
		_neck_injuries(dmg, kind, res)
	_dirty_visual = true
	if res["fracture"]:
		pain_spike = minf(100.0, pain_spike + 30.0)
	return res

func _limb_injuries(region: String, dmg: float, kind: String, res: Dictionary) -> void:
	var pen := kind == "bullet" or kind == "slash"
	# bone: every bone in the region has its own breaking threshold (BoneMech)
	var bones := _ids(region, "skeleton")
	if not bones.is_empty():
		# the bone under the impact is chosen at random; long bones are far more likely than the hand or foot
		var bid: String = bones[rng.randi() % bones.size()]
		var ftype := BoneMech.roll(self, bid, dmg, kind)
		if ftype != "":
			var inten := dmg / float(BoneMech.props(bid)["strength"])
			_fracture(bid, BoneMech.GRADE[ftype], ftype, inten, kind)
			res["fracture"] = true
			res["ftype"] = ftype
	# vessels (arterial bleed)
	var vp := 0.30 if kind == "bullet" else (0.14 if kind == "slash" else (0.04 if dmg > 30.0 else 0.0))
	if rng.randf() < vp:
		var v := _pick(region, "vessel")
		if v != "":
			var dmg_v := rng.randf_range(0.35, 0.95)
			set_i(v, i(v) - dmg_v)
			var def := AnatomyDB.get_def(v)
			var r := 220.0 * dmg_v * (1.6 if def.get("major", false) else 1.0) if def.get("artery", false) else 60.0 * dmg_v
			_add_wound(region, 3, r, "vessel", 0.4)
			res["bleed"] = float(res["bleed"]) + r / 60.0
			log_event("Vessel injury: " + str(def["name"]))
	# nerve
	var np := 0.28 if kind == "bullet" else (0.1 if kind == "slash" else (0.05 if dmg > 28.0 else 0.0))
	if rng.randf() < np:
		var n := _pick(region, "nerve")
		if n != "":
			set_i(n, i(n) - rng.randf_range(0.3, 0.8))
	# tendon
	if pen and rng.randf() < 0.12:
		var t := _pick(region, "tendon")
		if t != "":
			set_i(t, i(t) - rng.randf_range(0.3, 0.8))
	# ligament sprain / dislocation (joints in or at the region)
	if kind == "blunt" or kind == "impact":
		var sp := clampf((dmg - 10.0) / 60.0, 0.0, 0.6)
		if rng.randf() < sp:
			var l := _pick(region, "ligament")
			if l != "":
				set_i(l, i(l) - rng.randf_range(0.15, 0.55))
		if dmg > 24.0 and rng.randf() < 0.14:
			for jid in AnatomyDB.JOINTS:
				var jd: Dictionary = AnatomyDB.JOINTS[jid]
				if jd["region"] == region and jd["can_dislocate"]:
					dislocate(jid)
					res["dislocation"] = true
					break

func _thorax_injuries(dmg: float, kind: String, res: Dictionary) -> void:
	var side := "l" if rng.randf() < 0.5 else "r"
	if kind == "bullet":
		if rng.randf() < 0.55:
			set_i("lung_" + side, i("lung_" + side) - rng.randf_range(0.25, 0.7))
			pneumo[side] = minf(1.0, float(pneumo[side]) + rng.randf_range(0.3, 0.8))
			_internal_bleed("thorax", 70.0)
			log_event("Chest penetrating injury")
		if rng.randf() < 0.12:
			set_i("heart", i("heart") - rng.randf_range(0.3, 0.8))
			_internal_bleed("thorax", 150.0)
			tamponade = minf(1.0, tamponade + 0.3)
		if rng.randf() < 0.06:
			set_i("aorta", i("aorta") - rng.randf_range(0.4, 1.0))
			_internal_bleed("thorax", 450.0)
		if rng.randf() < 0.4:
			_fracture("ribs_" + side, 2)
			res["fracture"] = true
		if rng.randf() < 0.08:
			spinal_injury("thoracic", rng.randf_range(0.4, 1.0))
			res["fracture"] = true
		consciousness = maxf(0.0, consciousness - 12.0)
	elif kind == "slash":
		if dmg > 14.0 and rng.randf() < 0.18:
			set_i("lung_" + side, i("lung_" + side) - 0.2)
			pneumo[side] = minf(1.0, float(pneumo[side]) + 0.3)
	else:
		var rc := clampf((dmg - 22.0) / 40.0, 0.0, 0.8)
		if rng.randf() < rc:
			_fracture("ribs_" + side, 1 if dmg < 34.0 else 2)
			res["fracture"] = true
			set_i("lung_" + side, i("lung_" + side) - rng.randf_range(0.05, 0.25))
			if dmg > 36.0 and rng.randf() < 0.35:
				pneumo[side] = minf(1.0, float(pneumo[side]) + 0.4)
				_internal_bleed("thorax", 40.0)
		if dmg > 45.0 and rng.randf() < 0.1:
			set_i("heart", i("heart") - 0.25)
		if dmg > 50.0 and rng.randf() < 0.07:
			spinal_injury("thoracic", rng.randf_range(0.2, 0.6))
			res["fracture"] = true

func _abdomen_injuries(region: String, dmg: float, kind: String, res: Dictionary) -> void:
	var organs := _ids(region, "organ")
	if kind == "bullet" or (kind == "slash" and dmg > 14.0):
		if rng.randf() < (0.6 if kind == "bullet" else 0.25) and not organs.is_empty():
			var o: String = organs[rng.randi() % organs.size()]
			var dmg_o := rng.randf_range(0.25, 0.85)
			set_i(o, i(o) - dmg_o)
			_internal_bleed(region, 180.0 * dmg_o)
			log_event("Abdominal organ injury")
	else:
		if dmg > 26.0 and rng.randf() < clampf((dmg - 20.0) / 50.0, 0.0, 0.6) and not organs.is_empty():
			var o2: String = organs[rng.randi() % organs.size()]
			var d2 := rng.randf_range(0.1, 0.4)
			set_i(o2, i(o2) - d2)
			_internal_bleed(region, 90.0 * d2)
	if region == "abdomen":
		if kind == "bullet" and rng.randf() < 0.1:
			spinal_injury("lumbar", rng.randf_range(0.4, 1.0))
			res["fracture"] = true
		elif (kind == "blunt" or kind == "impact") and dmg > 46.0 and rng.randf() < 0.06:
			spinal_injury("lumbar", rng.randf_range(0.2, 0.6))
			res["fracture"] = true
	if region == "pelvis" and (kind == "blunt" or kind == "impact") and dmg > 34.0 and rng.randf() < 0.35:
		_fracture("pelvic_bone", 2 if dmg < 48.0 else 3)
		res["fracture"] = true
		_internal_bleed("pelvis", 120.0)

func _head_injuries(dmg: float, kind: String, res: Dictionary) -> void:
	if kind == "bullet":
		set_i("brain", i("brain") - rng.randf_range(0.5, 1.0))
		_fracture("skull", 3)
		concussion = 1.0
		consciousness = 0.0
		res["knockout"] = true
		res["fracture"] = true
		_internal_bleed("head", 80.0)
	elif kind == "slash":
		concussion = clampf(concussion + dmg * 0.01, 0.0, 1.0)
	else:
		concussion = clampf(concussion + dmg * 0.026 * rng.randf_range(0.7, 1.2), 0.0, 1.0)
		if dmg > 38.0 and rng.randf() < clampf((dmg - 30.0) / 40.0, 0.0, 0.7):
			_fracture("skull", 2)
			set_i("brain", i("brain") - rng.randf_range(0.1, 0.4))
			res["fracture"] = true
			_internal_bleed("head", 40.0)
		if dmg > 28.0 and rng.randf() < 0.2:
			_fracture("mandible", 2)
	if concussion > 0.6:
		res["knockout"] = true

func _neck_injuries(dmg: float, kind: String, res: Dictionary) -> void:
	if kind == "bullet" or kind == "slash":
		if rng.randf() < 0.3:
			var side := "carotid_l" if rng.randf() < 0.5 else "carotid_r"
			set_i(side, i(side) - rng.randf_range(0.4, 1.0))
			_add_wound("neck", 3, 300.0, "vessel", 0.4)
		if rng.randf() < 0.2:
			set_i("trachea", i("trachea") - 0.4)
	elif dmg > 40.0 and rng.randf() < 0.2:
		spinal_injury("cervical", rng.randf_range(0.2, 0.6))
		res["fracture"] = true
	if (kind == "bullet" or (kind == "slash" and dmg > 20.0)) and rng.randf() < 0.1:
		spinal_injury("cervical", rng.randf_range(0.5, 1.0))
		res["fracture"] = true

func _add_wound(region: String, depth: int, rate: float, kind: String, size: float) -> void:
	wounds.append({"id": _wound_id, "region": region, "depth": depth, "rate": rate, "kind": kind, "size": size, "dressed": false, "heal": 0.0})
	_wound_id += 1
	_dirty_visual = true

func _internal_bleed(region: String, ml_per_min: float) -> void:
	internal[region] = float(internal.get(region, 0.0)) + ml_per_min

func _fracture(bone_id: String, grade: int, ftype: String = "", intensity: float = 1.0, kind: String = "blunt") -> void:
	if ftype == "":
		ftype = BoneMech.type_for_grade(bone_id, grade)
	grade = int(BoneMech.GRADE[ftype])
	if grade <= int(frac.get(bone_id, 0)) and fx.has(bone_id):
		return
	var rec := BoneMech.make(self, bone_id, ftype, intensity, kind)
	fx[bone_id] = rec
	frac[bone_id] = grade
	frac_progress[bone_id] = 0.0
	displaced[bone_id] = false
	set_i(bone_id, minf(i(bone_id), 1.0 - 0.25 * grade))
	var nm := str(AnatomyDB.get_def(bone_id).get("name", bone_id))
	log_event("Fracture: %s, %s%s" % [nm, BoneMech.TYPE_NAMES[ftype].to_lower(), " (open)" if bool(rec["open"]) else ""])
	if bool(rec["open"]):
		_add_wound(str(AnatomyDB.get_def(bone_id).get("region", "thorax")), 3, 40.0, "open_fracture", 0.5)
	# fragments start where the injury put them, scaled by how violent it was
	if ftype != "partial":
		rec["disp"] = (rec["nat_disp"] as Vector3) * 0.6
		rec["ang"] = (rec["nat_ang"] as Vector2) * 0.6
		rec["twist"] = float(rec["nat_twist"]) * 0.6
		rec["collapse"] = float(rec["nat_collapse"]) * 0.8
		displaced[bone_id] = BoneMech.is_displaced(bone_id, rec)
	_dirty_visual = true

## A partial fracture that was loaded too hard becomes a complete one.
func complete_fracture(bone_id: String) -> void:
	if not fx.has(bone_id) or str(fx[bone_id]["type"]) != "partial":
		return
	var inten := 1.0
	var rec := BoneMech.make(self, bone_id, "complete", inten, "blunt")
	fx[bone_id] = rec
	frac[bone_id] = 2
	set_i(bone_id, minf(i(bone_id), 0.5))
	rec["disp"] = (rec["nat_disp"] as Vector3) * 0.5
	rec["ang"] = (rec["nat_ang"] as Vector2) * 0.5
	displaced[bone_id] = BoneMech.is_displaced(bone_id, rec)
	log_event("The partial fracture of the %s has become complete" % str(AnatomyDB.get_def(bone_id).get("name", bone_id)).to_lower())
	pain_spike = minf(100.0, pain_spike + 30.0)
	_dirty_visual = true

# ---- direct injury API (scenarios, tests, editor)

func set_fracture(bone_id: String, grade: int) -> void:
	if grade <= 0:
		frac.erase(bone_id)
		fx.erase(bone_id)
		frac_progress.erase(bone_id)
		displaced.erase(bone_id)
		set_i(bone_id, 1.0)
		return
	frac[bone_id] = 0
	fx.erase(bone_id)
	_fracture(bone_id, grade)

## Direct API for scenarios, tests and the editor: a fracture of a given type.
func set_fracture_type(bone_id: String, ftype: String, intensity: float = 1.2) -> void:
	if not BoneMech.TYPES.has(ftype):
		return
	frac[bone_id] = 0
	fx.erase(bone_id)
	_fracture(bone_id, int(BoneMech.GRADE[ftype]), ftype, intensity)

func dislocate(joint_id: String) -> void:
	if not AnatomyDB.JOINTS.has(joint_id):
		return
	disloc[joint_id] = true
	for d in AnatomyDB.in_region(AnatomyDB.JOINTS[joint_id]["region"], "ligament"):
		if d.get("joint", "") == joint_id:
			set_i(d["id"], minf(i(d["id"]), 0.45))
	pain_spike = minf(100.0, pain_spike + 35.0)
	log_event("Dislocation: " + str(AnatomyDB.JOINTS[joint_id]["name"]))
	_dirty_visual = true

func sprain(joint_id: String, amount: float) -> void:
	for d in AnatomyDB.all():
		if d["system"] == "ligament" and d.get("joint", "") == joint_id:
			set_i(d["id"], i(d["id"]) - amount)
	_dirty_visual = true

func add_wound(region: String, depth: int, rate: float, kind: String = "cut") -> void:
	_add_wound(region, depth, rate, kind, clampf(rate / 100.0, 0.15, 1.0))

func add_internal_bleed(region: String, ml_per_min: float) -> void:
	_internal_bleed(region, ml_per_min)

func set_bruise(region: String, amount: float) -> void:
	bruise[region] = clampf(amount, 0.0, 1.0)
	swell[region] = clampf(float(swell[region]) + amount * 0.5, 0.0, 1.0)
	_dirty_visual = true

# =========================================================== tick

func tick(dt: float) -> void:
	if paused:
		return
	if brain_dead and arrest and arrest_t > ARREST_WINDOW * 4.0:
		return
	dt = minf(dt, 30.0)
	_real_dt = dt
	var s := dt * acute_scale
	var h := dt * heal_scale
	sim_t += s
	heal_t += h
	_bleeding(s)
	_circulation(s)
	_respiration(s)
	_neuro(s)
	_pain(s)
	_tissue(s)
	_fracture_mech(s)
	_healing(h, s)
	_arrest_check(s)

func _bleeding(s: float) -> void:
	var ext := 0.0
	var remove: Array = []
	if haemostatic_t > 0.0:
		haemostatic_t -= s
	for w in wounds:
		var rate := float(w["rate"])
		var depth := int(w["depth"])
		var k := 1.0 / (500.0 if depth <= 1 else (3500.0 if depth == 2 else 12000.0))
		if w["kind"] == "vessel":
			k = 1.0 / 60000.0
		if haemostatic_t > 0.0:
			k = 1.0 / 25.0
		w["rate"] = rate * exp(-s * k)
		var factor := 1.0
		if tourniquet.has(w["region"]):
			factor = 0.0
		elif w["dressed"]:
			var dr: Dictionary = dressing.get(w["region"], {})
			factor = float(DRESSING_FACTOR.get(dr.get("type", "bandage"), 0.5))
			if w["kind"] == "vessel":
				factor = maxf(factor, 0.35)
		ext += float(w["rate"]) * factor
		if float(w["rate"]) < 0.4 and w["dressed"]:
			w["rate"] = 0.0
	var inte := 0.0
	for r in internal.keys():
		var v := float(internal[r])
		internal[r] = v * exp(-s / 30000.0)
		inte += float(internal[r])
	if haemostatic_t > 0.0:
		inte *= 0.1
	blood_ml = maxf(0.0, blood_ml - (ext + inte) / 60.0 * s)
	if transfusing > 0.0:
		var tf := minf(transfusing, 250.0 / 60.0 * s)
		transfusing -= tf
		blood_ml = minf(blood_ml0, blood_ml + tf)
	_tourniquet_tick(s)
	if iv_active and iv_ml > 0.0:
		var inf := minf(iv_ml, 250.0 / 60.0 * s)
		iv_ml -= inf
		blood_ml = minf(blood_ml0 * 0.95, blood_ml + inf * 0.65)
		if iv_ml <= 0.0:
			iv_active = false
			log_event("IV bag empty")
	for w in wounds:
		if float(w["rate"]) <= 0.005 and w["dressed"] and float(w["heal"]) >= 1.0:
			remove.append(w)
	if not remove.is_empty():
		for w in remove:
			wounds.erase(w)
		_dirty_visual = true

func total_bleed_rate() -> float:
	var ext := 0.0
	for w in wounds:
		var factor := 1.0
		if w["dressed"]:
			factor = float(DRESSING_FACTOR.get((dressing.get(w["region"], {}) as Dictionary).get("type", "bandage"), 0.5))
		ext += float(w["rate"]) * factor
	var inte := 0.0
	for r in internal:
		inte += float(internal[r])
	return (ext + inte) * (0.1 if haemostatic_t > 0.0 else 1.0)

func _circulation(s: float) -> void:
	var vol := volume_fraction()
	var loss := 1.0 - vol
	var shock := clampf((loss - 0.12) / 0.45, 0.0, 1.0)
	var heart_i := i("heart")
	var hr_t := 72.0 + 68.0 * shock + pain * 0.22 + stress * 22.0 - sedation * 12.0 + (temp - 36.8) * 8.0
	if loss > 0.5:
		hr_t *= lerpf(1.0, 0.55, clampf((loss - 0.5) / 0.2, 0.0, 1.0))
	hr_t *= lerpf(0.6, 1.0, clampf(heart_i * 1.3, 0.0, 1.0))
	var sbp_t := 120.0 - 88.0 * pow(shock, 1.15) - sedation * 12.0
	sbp_t -= tamponade * 55.0
	sbp_t -= maxf(float(pneumo["l"]), float(pneumo["r"])) * (35.0 if maxf(float(pneumo["l"]), float(pneumo["r"])) > 0.7 else 8.0)
	sbp_t *= lerpf(0.55, 1.0, clampf(heart_i * 1.2, 0.0, 1.0))
	sbp_t += clampf(iv_ml / 400.0, 0.0, 1.0) * 6.0
	var dbp_t := 78.0 - 52.0 * shock - sedation * 8.0
	if arrest:
		hr_t = 0.0
		sbp_t = 0.0
		dbp_t = 0.0
		if cpr_t > 0.0:
			sbp_t = 18.0 + 50.0 * cpr_quality
			dbp_t = 8.0 + 16.0 * cpr_quality
			if epi_t > 0.0:
				sbp_t += 12.0 * cpr_quality
	var k := 1.0 - exp(-s / 22.0)
	hr = lerpf(hr, hr_t, k)
	sbp = lerpf(sbp, sbp_t, k)
	dbp = lerpf(dbp, dbp_t, k)
	var temp_t := 36.8 - 2.2 * shock
	temp = lerpf(temp, temp_t, 1.0 - exp(-s / 600.0))
	cpr_t = maxf(0.0, cpr_t - _real_dt)      # compressions are timed in real seconds
	if cpr_t <= 0.0:
		cpr_quality = 0.0
	epi_t = maxf(0.0, epi_t - s)
	if epi_t > 0.0 and not arrest:
		hr = minf(hr + 25.0 * (1.0 - exp(-s / 20.0)), 170.0)
		sbp = minf(sbp + 18.0 * (1.0 - exp(-s / 20.0)), 190.0)

func lung_function() -> float:
	var l := i("lung_l") * (1.0 - float(pneumo["l"]) * 0.9)
	var r := i("lung_r") * (1.0 - float(pneumo["r"]) * 0.9)
	var f := (l + r) * 0.5
	for rb in ["ribs_l", "ribs_r"]:
		f -= 0.07 * float(frac.get(rb, 0))
	f *= clampf(i("trachea") * 1.5, 0.2, 1.0)
	if i("diaphragm") < 0.5:
		f *= 0.7
	return clampf(f, 0.0, 1.0)

func _respiration(s: float) -> void:
	var lf := lung_function()
	var loss := 1.0 - volume_fraction()
	var shock := clampf((loss - 0.12) / 0.45, 0.0, 1.0)
	var spo2_t := 98.5 * pow(clampf(lf, 0.0, 1.0), 0.55)
	if oxygen_flow > 0.0:
		spo2_t = lerpf(spo2_t, 100.0, clampf(oxygen_flow / 12.0, 0.0, 1.0) * 0.85 * clampf(lf * 1.4, 0.0, 1.0))
	var rr_t := 14.0 + (98.0 - spo2) * 1.1 + shock * 12.0 + pain * 0.07 + stress * 3.0 - sedation * 5.0
	if concussion > 0.7 or consciousness < 20.0:
		rr_t *= 0.7
	rr_t = clampf(rr_t, 4.0, 40.0)
	if arrest:
		rr_t = 0.0
		spo2_t = maxf(0.0, spo2 - 0.0)
		spo2 = maxf(0.0, spo2 - s * lerpf(0.06, 0.02, cpr_quality if cpr_t > 0.0 else 0.0))
	else:
		spo2 = lerpf(spo2, spo2_t, 1.0 - exp(-s / 12.0))
	rr = lerpf(rr, rr_t, 1.0 - exp(-s / 15.0))

func _neuro(s: float) -> void:
	var perf := clampf((sbp - 45.0) / 55.0, 0.0, 1.0)
	var oxy := 1.0 if spo2 >= 82.0 else pow(clampf(spo2 / 82.0, 0.0, 1.0), 2.0)
	var cons_t := 100.0 * pow(perf, 0.7) * oxy * (1.0 - concussion) * clampf(i("brain") * 1.3, 0.0, 1.0) * (1.0 - 0.85 * sedation)
	if arrest:
		cons_t = 0.0
	if cons_t < consciousness:
		consciousness = maxf(cons_t, consciousness - 4.0 * s)
	else:
		consciousness = minf(cons_t, consciousness + 0.45 * s)
	consciousness = clampf(consciousness, 0.0, 100.0)
	concussion = maxf(0.0, concussion - 0.0028 * s)
	sedation = maxf(0.0, sedation - 0.0012 * s)
	stress = maxf(0.0, stress - 0.004 * s)
	if i("brain") <= 0.04 and not brain_dead:
		brain_dead = true
		log_event("Catastrophic brain injury")
	for r in REGIONS:
		numb[r] = maxf(0.0, float(numb[r]) - 0.0016 * s)

## Fragments of every fractured bone move inside their envelope (BoneMech.step). `activity` is how hard the
## character is using the limbs (set by the NPC from its speed).
var activity := 0.0
func _fracture_mech(s: float) -> void:
	if fx.is_empty():
		return
	for bid in fx.keys():
		var reg := str(AnatomyDB.get_def(bid).get("region", ""))
		var rec: Dictionary = fx[bid]
		var load_f := 0.1
		if reg.begins_with("leg"):
			load_f = clampf(activity, 0.0, 1.0)
		else:
			load_f = clampf(activity * 0.4 + 0.1, 0.0, 1.0)
		var protected: bool = immob(reg) or bool(rec.get("fixed", false)) or (bid.begins_with("cervical") and collar) or bid.begins_with("ribs") or bid == "skull"
		BoneMech.step(self, bid, rec, minf(s, 5.0), load_f, protected)
	activity = maxf(0.0, activity - 0.5 * s)

func _pain(s: float) -> void:
	var raw := 0.0
	for bid in frac:
		var g := int(frac[bid])
		if g > 0:
			var reg := str(AnatomyDB.get_def(bid).get("region", "thorax"))
			var f := 18.0 * g
			if immob(reg) and displaced.get(bid, false) == false:
				f *= 0.5
			if bool(fx.get(bid, {}).get("open", false)):
				f *= 1.25
			raw += f * (1.0 - float(numb.get(reg, 0.0)))
	for j in disloc:
		if disloc[j]:
			raw += 35.0
	for d in AnatomyDB.all():
		var sysid: String = d["system"]
		if sysid == "ligament" or sysid == "muscle":
			var iv := i(d["id"])
			if iv < 1.0:
				raw += (1.0 - iv) * (22.0 if sysid == "ligament" else 16.0)
	for r in REGIONS:
		raw += float(bruise[r]) * 8.0
	for w in wounds:
		raw += (2.0 + int(w["depth"]) * 2.0) * (0.5 if w["dressed"] else 1.0)
	raw = minf(raw, 100.0)
	var target := raw * (1.0 - analgesia * 0.8) * (1.0 - sedation * 0.5)
	pain_spike = maxf(0.0, pain_spike - 0.3 * s)
	_pain_base = lerpf(_pain_base, target, 1.0 - exp(-s / 40.0))
	pain = clampf(_pain_base + pain_spike * (1.0 - analgesia * 0.6), 0.0, 100.0)
	analgesia = maxf(0.0, analgesia - 0.0016 * s)

func _tissue(s: float) -> void:
	for r in REGIONS:
		var guard := 0.25 + clampf(pain / 100.0, 0.0, 1.0) * 0.45 + stress * 0.2
		tone[r] = lerpf(float(tone[r]), guard, 1.0 - exp(-s / 40.0))
		fatigue[r] = maxf(0.0, float(fatigue[r]) - 0.0035 * s)

func _healing(h: float, s: float) -> void:
	if arrest:
		return
	var perfusion := clampf(volume_fraction() * 1.2, 0.2, 1.0)
	for r in REGIONS:
		bruise[r] = float(bruise[r]) * exp(-h / 374000.0)
		swell[r] = float(swell[r]) * exp(-h / (250000.0 if not immob(r) else 170000.0))
	for d in AnatomyDB.all():
		var id: String = d["id"]
		var v := i(id)
		if v >= 1.0:
			continue
		var sysid: String = d["system"]
		var rate := 0.0
		match sysid:
			"muscle", "tendon", "skin": rate = 1.0 / 1.8e6
			"ligament": rate = 1.0 / 3.0e6 if not _joint_dislocated(d.get("joint", "")) else 0.0
			"nerve": rate = 1.0 / 6.0e6 if v > 0.25 else 0.0
			"organ": rate = (1.0 / 2.0e6 if id == "liver" else 1.0 / 4.0e6) if v > 0.1 else 0.0
			"vessel": rate = 1.0 / 2.5e6
			"skeleton":
				continue
		if sysid == "skin" or sysid == "muscle":
			rate *= (1.0 + (1.0 if _region_has_dressing(d["region"]) else 0.0))
		integ[id] = minf(1.0, v + h * rate * perfusion)
	for bid in frac.keys():
		var g := int(frac[bid])
		var reg := str(AnatomyDB.get_def(bid).get("region", ""))
		var stable: bool = immob(reg) or bool(fx.get(bid, {}).get("fixed", false)) or bid.begins_with("ribs") or bid == "skull" or bid == "mandible" or (bid.begins_with("cervical") and collar)
		var sp := 3.6e6 * (1.0 if stable else 2.8) * (1.5 if g == 3 else 1.0) * (1.0 if not displaced.get(bid, false) else 2.0)
		frac_progress[bid] = float(frac_progress.get(bid, 0.0)) + h / sp * perfusion
		if float(frac_progress[bid]) >= 1.0:
			frac.erase(bid)
			frac_progress.erase(bid)
			displaced.erase(bid)
			fx.erase(bid)
			integ[bid] = 1.0
			log_event("Fracture healed: " + str(AnatomyDB.get_def(bid).get("name", bid)))
			_dirty_visual = true
	for w in wounds:
		var closing := 1.0 / 604800.0 * (1.0 if w["dressed"] else 0.45)
		w["heal"] = float(w["heal"]) + h * closing / (1.0 + int(w["depth"]) * 0.3)
		if not w["dressed"] and float(w["rate"]) < 0.3 and float(w["heal"]) >= 1.0:
			w["rate"] = 0.0
	# stiffness grows when immobilised and shrinks otherwise
	for j in AnatomyDB.JOINTS:
		var reg := str(AnatomyDB.JOINTS[j]["region"])
		if immob(reg) or collar and j == "neck":
			stiffness[j] = minf(0.8, float(stiffness[j]) + h / 6.0e6)
		else:
			stiffness[j] = maxf(0.0, float(stiffness[j]) - h / 4.0e6)
	for r in LIMB_REGIONS:
		if immob(r):
			strength_cap[r] = maxf(0.45, float(strength_cap[r]) - h / 16.0e6)
		else:
			strength_cap[r] = minf(1.0, float(strength_cap[r]) + h / 24.0e6)
	# unsplinted wounds that have fully healed
	var done: Array = []
	for w in wounds:
		if float(w["heal"]) >= 1.0 and float(w["rate"]) <= 0.01:
			done.append(w)
	for w in done:
		wounds.erase(w)
		_dirty_visual = true
	# pneumothorax and tamponade resolve slowly
	for sd in ["l", "r"]:
		pneumo[sd] = maxf(0.0, float(pneumo[sd]) - h / 5.0e6)
	tamponade = maxf(0.0, tamponade - h / 2.0e6)

func _joint_dislocated(joint: String) -> bool:
	return joint != "" and bool(disloc.get(joint, false))

func _region_has_dressing(region: String) -> bool:
	return dressing.has(region)

func _arrest_check(s: float) -> void:
	if arrest:
		arrest_t += s * lerpf(1.0, 0.3, cpr_quality if cpr_t > 0.0 else 0.0)
		_rosc_check(s)
		return
	var vol := volume_fraction()
	var cause := ""
	if brain_dead:
		cause = "brain"
	elif vol < 0.26:
		cause = "blood loss"
	elif i("heart") < 0.08 or i("aorta") < 0.02:
		cause = "cardiac"
	elif spo2 < 38.0:
		cause = "hypoxia"
	if cause != "":
		_start_arrest(cause)

func _start_arrest(cause: String) -> void:
	arrest = true
	arrest_t = 0.0
	comp_count = 0
	breath_count = 0
	comp_since_breath = 0
	comp_log.clear()
	breath_log.clear()
	rosc_progress = 0.0
	hr = 0.0
	death_time = Time.get_ticks_msec() / 1000.0
	rhythm = "vfib" if (cause == "cardiac" or cause == "hypoxia" or (cause == "blood loss" and rng.randf() < 0.3)) else "asystole"
	if cause == "brain":
		rhythm = "asystole"
	log_event("Cardiac arrest (%s)" % cause)

func can_revive() -> bool:
	return arrest and not brain_dead and arrest_t < ARREST_WINDOW

## Fictional instant restart used by the recovery injection and legacy code.
func restart_heart(min_volume: float = 0.5) -> bool:
	if not can_revive():
		return false
	arrest = false
	arrest_t = 0.0
	rhythm = "sinus"
	blood_ml = maxf(blood_ml, blood_ml0 * min_volume)
	hr = 55.0
	sbp = 70.0
	dbp = 40.0
	restored = true
	consciousness = 10.0
	log_event("Circulation restored")
	return true

## Legacy one-shot CPR (the chart button): 2-3 s of decent compressions.
func cpr(dt: float) -> void:
	if arrest:
		cpr_t = 3.0
		cpr_quality = maxf(cpr_quality, 0.85)
		if not brain_dead:
			spo2 = minf(60.0, spo2 + dt * 0.5)

const COMP_KEEP := 8
const GOOD_RATE := Vector2(100.0, 120.0)
const GOOD_DEPTH := Vector2(5.0, 6.0)

## One chest compression. depth_cm is how far the chest went down; `now` is a clock in seconds
## (real time in play, a fake clock in tests). Quality follows the rate (100-120 per minute is
## best) and the depth (5-6 cm is best) over the last eight compressions; it fades if you stop
## for more than about two seconds. Returns {depth, rate, quality, ok, msg}.
func compress(depth_cm: float, now: float) -> Dictionary:
	if depth_cm < 1.5:
		return {"ok": false, "msg": "Too shallow to count."}
	if not arrest and consciousness > 30.0:
		pain_spike = minf(100.0, pain_spike + 25.0)
		return {"ok": false, "msg": "The patient is responsive: compressions are not needed."}
	_comp_times.append(now)
	_comp_depths.append(depth_cm)
	while _comp_times.size() > COMP_KEEP:
		_comp_times.pop_front()
		_comp_depths.pop_front()
	comp_count += 1
	comp_since_breath += 1
	comp_log.append([now, depth_cm])
	if comp_log.size() > 600:
		comp_log.pop_front()
	var rate := 0.0
	if _comp_times.size() >= 3:
		rate = 60.0 * float(_comp_times.size() - 1) / maxf(0.2, float(_comp_times[_comp_times.size() - 1]) - float(_comp_times[0]))
	var avg_d := 0.0
	for d in _comp_depths:
		avg_d += float(d)
	avg_d /= float(_comp_depths.size())
	var rs := 0.55 if rate == 0.0 else 1.0
	if rate > 0.0:
		if rate < GOOD_RATE.x:
			rs = clampf((rate - 60.0) / (GOOD_RATE.x - 60.0), 0.0, 1.0)
		elif rate > GOOD_RATE.y:
			rs = clampf(1.0 - (rate - GOOD_RATE.y) / 45.0, 0.0, 1.0)
	var ds := 1.0
	if avg_d < GOOD_DEPTH.x:
		ds = clampf((avg_d - 1.5) / (GOOD_DEPTH.x - 1.5), 0.0, 1.0)
	elif avg_d > GOOD_DEPTH.y + 1.0:
		ds = 0.8
	cpr_quality = rs * ds
	cpr_t = 2.2
	if comp_since_breath > 60:
		cpr_quality *= 0.85          # no breaths for too long
	if not brain_dead and arrest:
		spo2 = minf(100.0, spo2 + 0.15)
	# hard compressions crack ribs
	if depth_cm > 6.0 and rng.randf() < 0.025 * (depth_cm - 5.5):
		var rb := "ribs_l" if rng.randf() < 0.5 else "ribs_r"
		if int(frac.get(rb, 0)) == 0:
			_fracture(rb, 1, "", 0.5, "blunt")
			log_event("Rib cracked during compressions")
	return {"ok": true, "depth": avg_d, "rate": rate, "quality": cpr_quality, "msg": "%d/min, %.1f cm" % [int(rate), avg_d]}

## A rescue breath (mouth to mouth or bag mask): raises oxygen a little if the heart is stopped
## or the patient is not breathing. 30 compressions to 2 breaths keeps the blood oxygenated.
func rescue_breath(boost: float = 1.0) -> Dictionary:
	if not arrest and rr > (10.0 if boost > 1.0 else 6.0):
		return {"ok": false, "msg": "The patient is breathing."}
	if i("trachea") < 0.3:
		return {"ok": false, "msg": "The airway is blocked: the breath does not go in."}
	breath_count += 1
	comp_since_breath = 0
	breath_log.append(sim_t)
	spo2 = minf((85.0 if cpr_t > 0.0 else 70.0) + (8.0 if boost > 1.0 else 0.0), spo2 + 9.0 * boost)
	_treat_log("Rescue breath given")
	return {"ok": true, "msg": "Chest rises. Breath given."}

## Fingers on an artery. The neck (carotid) is felt until the pressure is very low, the wrist
## (radial) only while it is reasonable, which is why you check the neck in a collapse.
func pulse_check(site: String) -> Dictionary:
	var need := 50.0 if site == "neck" else 80.0
	if arrest or sbp < need or hr < 20.0:
		return {"present": false, "rate": 0, "strength": "none", "msg": "No pulse felt at the %s." % ("neck" if site == "neck" else "wrist")}
	var strength := "strong" if sbp > 105.0 else ("weak" if sbp > 85.0 else "thready")
	var rhythm_txt := "regular" if rhythm == "sinus" else "irregular"
	return {"present": true, "rate": int(hr), "strength": strength, "msg": "%s pulse at the %s, about %d a minute, %s." % [strength.capitalize(), "neck" if site == "neck" else "wrist", int(hr), rhythm_txt]}

## Epinephrine (adrenaline): in arrest it makes CPR and shocks more likely to work for a few
## minutes; with a pulse it speeds the heart and raises the pressure.
func give_epinephrine() -> Dictionary:
	epi_t = 600.0
	stress = minf(1.0, stress + 0.3)
	_treat_log("Epinephrine given")
	return {"ok": true, "msg": "Epinephrine given." if not arrest else "Epinephrine given. Keep up the compressions."}

## Return of circulation from asystole: needs good CPR, epinephrine, and the cause treated
## (enough blood volume, a working heart). Progress builds with each good second.
func _rosc_check(s: float) -> void:
	if rhythm == "vfib" or brain_dead or not can_revive():
		return
	if cpr_t <= 0.0 or cpr_quality < 0.55 or epi_t <= 0.0:
		return
	if volume_fraction() < 0.45 or i("heart") < 0.2:
		return
	rosc_progress += s * cpr_quality * 0.004
	if rosc_progress >= 1.0:
		arrest = false
		arrest_t = 0.0
		rhythm = "sinus"
		hr = 70.0
		sbp = 70.0
		dbp = 40.0
		restored = true
		consciousness = 10.0
		rosc_progress = 0.0
		log_event("Circulation restored (spontaneous return of circulation)")

## --- tourniquet: stops all bleeding from wounds in that limb, but only a limb can be tied off and
## the limb is starved while it is on (painful, and damaged after about 2 simulated hours).
func apply_tourniquet(region: String) -> Dictionary:
	if not LIMB_REGIONS.has(region):
		return {"ok": false, "msg": "A tourniquet only goes on an arm or a leg."}
	if tourniquet.has(region):
		return {"ok": false, "msg": "A tourniquet is already on."}
	tourniquet[region] = 0.0
	pain_spike = minf(100.0, pain_spike + 18.0)
	_treat_log("Tourniquet applied: " + region_name(region))
	_dirty_visual = true
	return {"ok": true, "msg": "Tourniquet tightened on the %s. Note the time." % region_name(region).to_lower()}

func remove_tourniquet(region: String) -> Dictionary:
	if not tourniquet.has(region):
		return {"ok": false, "msg": "There is no tourniquet there."}
	tourniquet.erase(region)
	_treat_log("Tourniquet removed: " + region_name(region))
	_dirty_visual = true
	return {"ok": true, "msg": "Tourniquet released."}

func _tourniquet_tick(s: float) -> void:
	for r in tourniquet.keys():
		tourniquet[r] = float(tourniquet[r]) + s
		if float(tourniquet[r]) > 7200.0 and not bool(_ischemic.get(r, false)):
			_ischemic[r] = true
			for sys in ["muscle", "nerve"]:
				for id in _ids(r, sys):
					set_i(id, i(id) * 0.7)
			log_event("Limb damaged by a tourniquet left on too long (%s)" % region_name(r))
			_dirty_visual = true

var _ischemic: Dictionary = {}
var _real_dt := 0.0

## --- needle decompression: relieves a tension pneumothorax (a collapsed lung under pressure).
## `site` is where the needle went: "" (old callers: assumed right), "2ics" / "5ics" (a valid
## intercostal space) or "miss" (a rib or the wrong place). `side` is the patient's side it went in
## on ("" = the more affected side). A needle into a healthy chest can puncture the lung.
func needle_decompress(site: String = "", side: String = "") -> Dictionary:
	if site == "miss":
		pain_spike = minf(100.0, pain_spike + 14.0)
		return {"ok": false, "msg": "The needle hit a rib. Go in just above the third rib, below the collarbone in line with the nipple (or the side of the chest, level with the nipple)."}
	var sd := side
	if sd == "":
		sd = "l" if float(pneumo["l"]) >= float(pneumo["r"]) else "r"
	var v := float(pneumo[sd])
	var nm := "left" if sd == "l" else "right"
	if v < 0.5:
		pain_spike = minf(100.0, pain_spike + 8.0)
		if site != "" and rng.randf() < 0.35:
			pneumo[sd] = maxf(v, 0.35)
			_treat_log("Needle into a healthy %s chest: lung punctured" % nm)
			return {"ok": false, "msg": "No tension on the %s. The needle went in for nothing and nicked the lung." % nm}
		return {"ok": false, "msg": "No tension pneumothorax on the %s. The needle went in for nothing." % nm}
	pneumo[sd] = minf(v, 0.25)
	_treat_log("Needle decompression (%s chest)" % nm)
	return {"ok": true, "msg": "Air hisses out. The %s chest eases." % nm}

## --- donor blood: 500 ml over about two minutes, all of it kept (IV fluid keeps 65 %).
func transfuse(ml: float = 500.0) -> Dictionary:
	transfusing += ml
	_treat_log("Blood transfusion started (%d ml)" % int(ml))
	return {"ok": true, "msg": "Blood running in."}

func defibrillate(joules: float = 200.0) -> Dictionary:
	shocks += 1
	if not arrest:
		log_event("Shock delivered to a patient with a pulse")
		pain_spike = minf(100.0, pain_spike + 30.0)
		return {"ok": false, "msg": "Patient has a pulse. Shock not indicated."}
	if rhythm == "vfib":
		var p := 0.5 + 0.2 * (cpr_quality if cpr_t > 0.0 else 0.0) + (0.1 if epi_t > 0.0 else 0.0) + (0.1 if joules >= 200.0 else 0.0) + (0.06 if pads_on else 0.0) - arrest_t / ARREST_WINDOW * 0.5
		if rng.randf() < p and volume_fraction() > 0.35 and i("heart") > 0.2 and not brain_dead:
			arrest = false
			arrest_t = 0.0
			rhythm = "sinus"
			hr = 60.0
			sbp = 75.0
			dbp = 45.0
			restored = true
			consciousness = 10.0
			log_event("Defibrillation successful")
			return {"ok": true, "msg": "Sinus rhythm restored."}
		return {"ok": false, "msg": "Shock delivered. Rhythm still VF. Continue CPR."}
	return {"ok": false, "msg": "Asystole: not a shockable rhythm. Continue CPR."}

# =========================================================== function queries

func fracture_grade(region: String) -> int:
	var g := 0
	for bid in frac:
		if AnatomyDB.get_def(bid).get("region", "") == region:
			g = maxi(g, int(frac[bid]))
	return g

func joint_stability(joint: String) -> float:
	var v := 1.0
	for d in AnatomyDB.all():
		if d["system"] == "ligament" and d.get("joint", "") == joint:
			v = minf(v, i(d["id"]))
	if disloc.get(joint, false):
		v = minf(v, 0.2)
	return v

## Fraction of the normal range of motion available at a joint.
func joint_rom(joint: String) -> float:
	var reg := str(AnatomyDB.JOINTS[joint]["region"])
	var f := 1.0
	f *= lerpf(0.35, 1.0, joint_stability(joint))
	f *= 1.0 - float(stiffness.get(joint, 0.0)) * 0.6
	f *= 1.0 - float(swell.get(reg, 0.0)) * 0.35
	f *= 1.0 - clampf(pain / 100.0, 0.0, 1.0) * 0.25 * (1.0 - analgesia)
	if disloc.get(joint, false):
		f *= 0.25
	if immob(reg):
		f *= 0.2 if not cast.get(reg, false) else 0.12
	if joint == "neck" and collar:
		f *= 0.25
	var g := fracture_grade(reg)
	if g > 0:
		f *= 0.6 if g == 1 else 0.25
	return clampf(f, 0.05, 1.0)

## Muscle/nerve function for a region (0 = paralysed, 1 = normal).
func _nerve_min(region: String) -> float:
	var nmin := 1.0
	for n in _ids(region, "nerve"):
		nmin = minf(nmin, i(n))
	# a nerve injured higher up the limb affects everything below it
	var up := ""
	if region.ends_with("_f"):
		up = region.substr(0, region.length() - 2) + "_u"
	elif region.begins_with("leg") and region.ends_with("_l"):
		up = region.substr(0, region.length() - 2) + "_u"
	if up != "":
		for n in _ids(up, "nerve"):
			nmin = minf(nmin, i(n))
	return nmin

func motor(region: String) -> float:
	var f := 1.0
	var nmin := _nerve_min(region)
	f *= lerpf(0.0, 1.0, clampf(nmin * 1.25, 0.0, 1.0))
	var mus := _ids(region, "muscle")
	if not mus.is_empty():
		var tot := 0.0
		for m in mus:
			tot += i(m)
		f *= lerpf(0.25, 1.0, tot / mus.size())
	var ten := _ids(region, "tendon")
	for t in ten:
		f *= lerpf(0.5, 1.0, i(t))
	f *= lerpf(0.6, 1.0, float(strength_cap.get(region, 1.0)))
	f *= 1.0 - 0.45 * float(fatigue.get(region, 0.0))
	f *= 1.0 - 0.2 * clampf(pain / 100.0, 0.0, 1.0)
	f *= 1.0 - 0.7 * float(numb.get(region, 0.0))
	f *= cord_factor(region)
	return clampf(f, 0.0, 1.0)

## Which regions a cord injury at each level takes away: a cervical injury leaves nothing below
## the neck working (tetraplegia), a thoracic one the legs, pelvis and abdomen (paraplegia), a
## lumbar one the legs and pelvis.
static func cord_affects(level: String, region: String) -> bool:
	if level == "":
		return false
	if region.begins_with("leg") or region == "pelvis":
		return true
	if region == "abdomen":
		return level != "lumbar"
	if region.begins_with("arm") or region == "thorax":
		return level == "cervical"
	return false

## 1 = cord supplies the region normally, 0 = completely cut off.
func cord_factor(region: String) -> float:
	var sc := i("spinal_cord")
	if sc >= 0.999:
		return 1.0
	var lvl := sci_level if sci_level != "" else "thoracic"     # saves from before levels existed
	if not cord_affects(lvl, region):
		return 1.0
	return clampf((sc - 0.1) / 0.8, 0.0, 1.0)     # below 10 % of the cord left nothing gets through

## Injures the spinal cord at a level (the highest level seen wins) and breaks that part of the spine.
func spinal_injury(level: String, severity: float) -> void:
	var rank := {"": 0, "lumbar": 1, "thoracic": 2, "cervical": 3}
	if not rank.has(level):
		return
	if int(rank[level]) >= int(rank[sci_level]):
		sci_level = level
	set_i("spinal_cord", i("spinal_cord") - clampf(severity, 0.0, 1.0))
	var bone := str({"cervical": "cervical_spine", "thoracic": "thoracic_spine", "lumbar": "lumbar_spine"}[level])
	if int(frac.get(bone, 0)) == 0:
		_fracture(bone, 2)
	log_event("Spinal cord injury at the %s level" % level)
	pain_spike = minf(100.0, pain_spike + 25.0)
	_dirty_visual = true

func sensation(region: String) -> float:
	var nmin := _nerve_min(region)
	var f := clampf(nmin * 1.2, 0.0, 1.0) * (1.0 - float(numb.get(region, 0.0)))
	f *= cord_factor(region)
	return clampf(f, 0.0, 1.0)

func circulation(region: String) -> float:
	var f := 1.0
	for v in _ids(region, "vessel"):
		f = minf(f, lerpf(0.2, 1.0, i(v)))
	f *= clampf(volume_fraction() * 1.25, 0.0, 1.0)
	return clampf(f, 0.0, 1.0)

func _any_displaced(ra: String, rb: String) -> bool:
	for bid in displaced:
		if displaced[bid]:
			var r := str(AnatomyDB.get_def(bid).get("region", ""))
			if r == ra or r == rb:
				return true
	return false

## 0..1 ability to bear weight on a leg.
func weight_bearing(side: String) -> float:
	var ru := "leg_%s_u" % side
	var rl := "leg_%s_l" % side
	var f := 1.0
	var g := maxi(fracture_grade(ru), fracture_grade(rl))
	if g > 0:
		var healed := 0.0
		for bid in frac:
			var reg := str(AnatomyDB.get_def(bid).get("region", ""))
			if reg == ru or reg == rl:
				healed = maxf(healed, float(frac_progress.get(bid, 0.0)))
		if g >= 2 and not immob(ru) and not immob(rl):
			f = 0.0 if healed < 0.5 else 0.4
		elif g >= 2:
			f = (0.35 if healed < 0.6 else 0.7) * (1.15 if cast.get(ru, false) or cast.get(rl, false) else 1.0)
			f = minf(f, 0.5 if _any_displaced(ru, rl) else 1.0)
		else:
			f = 0.55
	for jn in ["hip_" + side, "knee_" + side, "ankle_" + side]:
		f *= lerpf(0.35, 1.0, joint_stability(jn))
		if disloc.get(jn, false):
			f = minf(f, 0.12)
	var leg_motor := (motor(ru) + motor(rl)) * 0.5
	if leg_motor < 0.12:
		return 0.0         # a paralysed leg cannot hold the body up at all
	f *= lerpf(0.3, 1.0, leg_motor)
	f *= lerpf(0.55, 1.0, 1.0 - clampf(pain / 100.0, 0.0, 1.0) * (1.0 - analgesia))
	return clampf(f, 0.0, 1.0)

## Why a region has lost movement, in words ("" when it has not).
func motor_cause(regions: Array) -> String:
	for r in regions:
		if cord_factor(str(r)) < 0.6:
			var lvl := sci_level if sci_level != "" else "thoracic"
			return "Spinal cord injury (%s level)" % lvl
	for r in regions:
		for n in _ids(str(r), "nerve"):
			if i(n) < 0.65:
				return str(AnatomyDB.get_def(n).get("name", "Nerve injury"))
		var up := str(r)
		if up.ends_with("_f") or (up.begins_with("leg") and up.ends_with("_l")):
			for n2 in _ids(up.substr(0, up.length() - 2) + "_u", "nerve"):
				if i(n2) < 0.65:
					return str(AnatomyDB.get_def(n2).get("name", "Nerve injury"))
	for r in regions:
		for t in _ids(str(r), "tendon"):
			if i(t) < 0.5:
				return "Cut tendon: " + str(AnatomyDB.get_def(t).get("name", ""))
	for r in regions:
		if fracture_grade(str(r)) >= 2:
			return "Fracture"
	for jn in AnatomyDB.JOINTS:
		if disloc.get(jn, false) and regions.has(str(AnatomyDB.JOINTS[jn]["region"])):
			return "Dislocated " + str(AnatomyDB.JOINTS[jn]["name"]).to_lower()
	return "Muscle injury, pain or fatigue"

## Everything that is currently disabled and why: paralysed or weak limbs, legs that cannot bear
## weight, and dislocated joints. Each entry {limb, state, function 0..1, cause}.
func disabilities() -> Array:
	var out: Array = []
	var cf := cord_factor("leg_l_u")
	if i("spinal_cord") < 0.999:
		var lvl := sci_level if sci_level != "" else "thoracic"
		var arms_gone := cord_factor("arm_l_u") < 0.2
		var legs_gone := cf < 0.15
		var nm := "tetraplegia" if lvl == "cervical" else "paraplegia"
		out.append({"limb": "Spinal cord (%s)" % lvl, "state": ("Complete " if legs_gone else "Incomplete ") + nm,
			"function": cf, "cause": "Spinal cord injury" + (", arms affected" if arms_gone else "")})
	for side in ["l", "r"]:
		var sname := "Left" if side == "l" else "Right"
		var arm_regions := ["arm_%s_u" % side, "arm_%s_f" % side]
		var am := (motor(arm_regions[0]) + motor(arm_regions[1])) * 0.5
		var af := arm_function(side)
		var amin := minf(am, af)
		if amin < 0.5:
			out.append({"limb": sname + " arm", "state": "Paralysed" if amin < 0.15 else "Weak", "function": amin, "cause": motor_cause(arm_regions)})
		var leg_regions := ["leg_%s_u" % side, "leg_%s_l" % side]
		var wb := weight_bearing(side)
		var lmo := (motor(leg_regions[0]) + motor(leg_regions[1])) * 0.5
		if lmo < 0.15:
			out.append({"limb": sname + " leg", "state": "Paralysed", "function": lmo, "cause": motor_cause(leg_regions)})
		elif wb < 0.5:
			out.append({"limb": sname + " leg", "state": "Cannot bear weight" if wb < 0.05 else "Weak", "function": wb, "cause": motor_cause(leg_regions)})
	for jn in AnatomyDB.JOINTS:
		if disloc.get(jn, false):
			out.append({"limb": str(AnatomyDB.JOINTS[jn]["name"]), "state": "Dislocated", "function": 0.2, "cause": "Joint out of place"})
	return out

func arm_function(side: String) -> float:
	var f := (motor("arm_%s_u" % side) + motor("arm_%s_f" % side)) * 0.5
	var g := maxi(fracture_grade("arm_%s_u" % side), fracture_grade("arm_%s_f" % side))
	if g >= 2:
		f *= 0.2
	elif g == 1:
		f *= 0.6
	for jn in ["shoulder_" + side, "elbow_" + side]:
		if disloc.get(jn, false):
			f *= 0.2
	return clampf(f, 0.0, 1.0)

## Balance 0..1: vestibular state, sensation, leg support, fatigue, oxygen.
func balance() -> float:
	var b := 1.0 - concussion * 0.8
	b *= lerpf(0.4, 1.0, (sensation("leg_l_l") + sensation("leg_r_l")) * 0.5)
	b *= lerpf(0.5, 1.0, 1.0 - absf(weight_bearing("l") - weight_bearing("r")) * 0.8)
	b *= lerpf(0.7, 1.0, 1.0 - (float(fatigue["leg_l_u"]) + float(fatigue["leg_r_u"])) * 0.5)
	b *= lerpf(0.6, 1.0, clampf((spo2 - 70.0) / 25.0, 0.0, 1.0))
	b *= lerpf(0.7, 1.0, 1.0 - sedation)
	return clampf(b, 0.0, 1.0)

## 0..1 overall mobility used by NPC movement speed.
func mobility() -> float:
	var m := (weight_bearing("l") + weight_bearing("r")) * 0.5
	if weight_bearing("l") < 0.05 and weight_bearing("r") < 0.05:
		return 0.0
	m = minf(1.0, m + 0.15) * lerpf(0.5, 1.0, balance())
	if aid:
		m = minf(1.0, m + 0.22)
	return clampf(m, 0.0, 1.0)

func can_stand() -> bool:
	if backboard:
		return false
	if arrest or consciousness < 35.0:
		return false
	if weight_bearing("l") < 0.05 and weight_bearing("r") < 0.05:
		return false
	if volume_fraction() < 0.45 or sbp < 55.0:
		return false
	return balance() > 0.25

func is_limping() -> bool:
	return weight_bearing("l") < 0.8 or weight_bearing("r") < 0.8

func limp_side() -> String:
	return "l" if weight_bearing("l") < weight_bearing("r") else "r"

func needs_support() -> bool:
	return can_stand() and mobility() < 0.55

func is_conscious() -> bool:
	return not arrest and consciousness > 25.0

## Overall injury severity 0..1 (for triage colour).
func severity() -> float:
	var s := 0.0
	s = maxf(s, clampf(1.0 - volume_fraction() / 0.85, 0.0, 1.0) * 1.2)
	s = maxf(s, 1.0 - lung_function())
	s = maxf(s, float(maxi(fracture_grade("head"), 0)) * 0.3)
	s = maxf(s, concussion)
	s = maxf(s, pain / 130.0)
	for r in REGIONS:
		s = maxf(s, (1.0 - region_condition(r)) * 0.9)
	if arrest:
		s = 1.0
	return clampf(s, 0.0, 1.0)

func triage() -> String:
	var s := severity()
	if arrest:
		return "Expectant"
	if s > 0.65:
		return "Immediate"
	if s > 0.35:
		return "Delayed"
	if s > 0.08:
		return "Minor"
	return "Uninjured"

## 0..1 combined condition of a body region.
func region_condition(region: String) -> float:
	var worst := 1.0
	var sum := 0.0
	var n := 0
	for d in AnatomyDB.in_region(region):
		var v := i(d["id"])
		if d["system"] == "joint":
			v = joint_stability(str(d.get("joint", ""))) if d.get("joint", "") != "" else 1.0
		sum += v
		n += 1
		worst = minf(worst, v)
	var c := lerpf(sum / maxf(n, 1.0), worst, 0.55)
	c = minf(c, 1.0 - float(bruise[region]) * 0.15)
	var g := fracture_grade(region)
	if g > 0:
		c = minf(c, 0.7 - 0.12 * g)
	for j in disloc:
		if disloc[j] and AnatomyDB.JOINTS[j]["region"] == region:
			c = minf(c, 0.4)
	for w in wounds:
		if w["region"] == region:
			c = minf(c, 0.85 - 0.08 * int(w["depth"]))
	return clampf(c, 0.0, 1.0)

## Detailed state of one structure for the inspection view and exam text.
## severity: 0 normal, 1 minor, 2 moderate, 3 severe
func structure_state(id: String) -> Dictionary:
	var d := AnatomyDB.get_def(id)
	if d.is_empty():
		return {}
	var st := ""
	var sev := 0
	var kind := "normal"
	var v := i(id)
	var sysid: String = d["system"]
	if sysid == "skeleton" and int(frac.get(id, 0)) > 0:
		var g := int(frac[id])
		sev = g
		kind = "fracture"
		if fx.has(id):
			var cl := BoneMech.classify(self, id)
			st = "%s fracture (%s)" % [BoneMech.TYPE_NAMES[str(fx[id]["type"])], ("open, " if bool(fx[id]["open"]) else "") + ("displaced" if displaced.get(id, false) else "aligned")]
		else:
			st = ["", "Hairline fracture", "Displaced fracture" if displaced.get(id, false) else "Closed fracture, aligned", "Open comminuted fracture"][g]
		var prog := float(frac_progress.get(id, 0.0))
		if prog > 0.02:
			st += " (healing %d%%)" % int(prog * 100.0)
	elif sysid == "joint":
		var jn := str(d.get("joint", ""))
		if jn != "" and disloc.get(jn, false):
			sev = 3
			kind = "dislocation"
			st = "Dislocated"
		elif jn != "" and float(stiffness.get(jn, 0.0)) > 0.25:
			sev = 1
			kind = "stiff"
			st = "Stiff (reduced range of motion %d%%)" % int(joint_rom(jn) * 100.0)
	if st == "" and v < 0.97:
		sev = 1 if v > 0.75 else (2 if v > 0.4 else 3)
		match sysid:
			"ligament": kind = "sprain"; st = ["", "Grade 1 sprain", "Grade 2 partial tear", "Grade 3 rupture"][sev]
			"muscle": kind = "tear"; st = ["", "Strain", "Partial tear", "Severe tear"][sev]
			"tendon": kind = "tear"; st = ["", "Tendinopathy", "Partial tear", "Rupture"][sev]
			"nerve": kind = "nerve"; st = ["", "Mild neuropraxia", "Moderate conduction loss", "Severe nerve injury"][sev]
			"vessel": kind = "vessel"; st = ["", "Minor vessel injury", "Vessel laceration", "Major vessel injury"][sev]
			"organ": kind = "organ"; st = ["", "Contusion", "Laceration", "Severe organ injury"][sev]
			"skin": kind = "wound"; st = ["", "Abrasion", "Laceration", "Deep wound"][sev]
			_: kind = "injury"; st = "Injured"
	if id.begins_with("lung_") and float(pneumo[id.substr(5, 1)]) > 0.05:
		kind = "organ"
		sev = maxi(sev, 3 if float(pneumo[id.substr(5, 1)]) > 0.6 else 2)
		st = (st + "; " if st != "" else "") + "Pneumothorax"
	if st == "":
		st = "Normal"
	return {"id": id, "name": d["name"], "system": sysid, "region": d["region"], "integrity": v, "severity": sev, "kind": kind, "status": st}

## Short list of clinical findings for a region.
func region_findings(region: String) -> Array:
	var out: Array = []
	for d in AnatomyDB.in_region(region):
		var s := structure_state(d["id"])
		if int(s["severity"]) > 0 or s["status"] != "Normal":
			out.append(s)
	for w in wounds:
		if w["region"] == region:
			out.append({"id": "wound_%d" % w["id"], "name": ["Abrasion", "Cut", "Deep laceration", "Penetrating wound"][clampi(int(w["depth"]), 0, 3)], "system": "skin",
				"region": region, "integrity": 1.0 - float(w["size"]), "severity": clampi(int(w["depth"]), 1, 3), "kind": "wound",
				"status": "%s%s" % ["Bleeding" if float(w["rate"]) > 2.0 else "Controlled", ", dressed" if w["dressed"] else ""]})
	if float(bruise[region]) > 0.08:
		out.append({"id": "bruise_" + region, "name": "Bruising", "system": "skin", "region": region, "integrity": 1.0 - float(bruise[region]),
			"severity": 1 if float(bruise[region]) < 0.5 else 2, "kind": "bruise", "status": "Bruising %d%%" % int(float(bruise[region]) * 100.0)})
	if float(swell[region]) > 0.1:
		out.append({"id": "swell_" + region, "name": "Swelling", "system": "skin", "region": region, "integrity": 1.0 - float(swell[region]),
			"severity": 1 if float(swell[region]) < 0.5 else 2, "kind": "swelling", "status": "Swelling %d%%" % int(float(swell[region]) * 100.0)})
	return out

# =========================================================== treatment

func _treat_log(text: String) -> void:
	log_event(text)

func apply_dressing(region: String, type: String) -> Dictionary:
	var n := 0
	for w in wounds:
		if w["region"] == region and not w["dressed"]:
			w["dressed"] = true
			n += 1
	var had := dressing.has(region)
	if n > 0 or (float(bruise[region]) > 0.3 and not had):
		var prev := str((dressing.get(region, {}) as Dictionary).get("type", ""))
		if prev == "" or float(DRESSING_FACTOR[type]) < float(DRESSING_FACTOR.get(prev, 1.0)):
			dressing[region] = {"type": type, "t": sim_t}
		pain_spike = maxf(0.0, pain_spike - 5.0)
		_treat_log("%s applied: %s" % [type.capitalize(), region_name(region)])
		_dirty_visual = true
		return {"ok": true, "msg": "%s applied to %s." % [type.capitalize(), region_name(region).to_lower()], "count": n}
	return {"ok": false, "msg": "Nothing to dress on the %s." % region_name(region).to_lower()}

func apply_splint(region: String) -> Dictionary:
	if not LIMB_REGIONS.has(region):
		return {"ok": false, "msg": "A splint cannot be fitted there."}
	var need := fracture_grade(region) > 0
	for jn in AnatomyDB.JOINTS:
		if AnatomyDB.JOINTS[jn]["region"] == region and (joint_stability(jn) < 0.7 or disloc[jn]):
			need = true
	if not need:
		return {"ok": false, "msg": "No fracture or unstable joint found there."}
	for d in displaced:
		if displaced[d] and AnatomyDB.get_def(d).get("region", "") == region:
			pain_spike = minf(100.0, pain_spike + 10.0)
	splint[region] = true
	_treat_log("Splint fitted: " + region_name(region))
	_dirty_visual = true
	return {"ok": true, "msg": "Splint fitted to the %s." % region_name(region).to_lower()}

## Plaster cast: heavier than a splint, holds a reduced fracture much better, stiffens the limb.
func apply_cast(region: String) -> Dictionary:
	if not LIMB_REGIONS.has(region):
		return {"ok": false, "msg": "A cast cannot be fitted there."}
	if fracture_grade(region) <= 0:
		return {"ok": false, "msg": "No fracture found there."}
	if cast.get(region, false):
		return {"ok": false, "msg": "A cast is already fitted."}
	for bid in displaced:
		if displaced[bid] and AnatomyDB.get_def(bid).get("region", "") == region:
			return {"ok": false, "msg": "Align the displaced fracture first, then cast it."}
	cast[region] = true
	splint.erase(region)
	_treat_log("Cast fitted: " + region_name(region))
	_dirty_visual = true
	return {"ok": true, "msg": "Cast fitted to the %s." % region_name(region).to_lower()}

func remove_cast(region: String) -> void:
	if cast.erase(region):
		_dirty_visual = true
		_treat_log("Cast removed: " + region_name(region))

func remove_splint(region: String) -> void:
	if splint.erase(region):
		_dirty_visual = true
		_treat_log("Splint removed: " + region_name(region))

func apply_collar() -> Dictionary:
	if collar:
		return {"ok": false, "msg": "A collar is already fitted."}
	collar = true
	_treat_log("Cervical collar fitted")
	_dirty_visual = true
	return {"ok": true, "msg": "Cervical collar fitted."}

func apply_backboard() -> Dictionary:
	if backboard:
		return {"ok": false, "msg": "Already on a spine board."}
	backboard = true
	_treat_log("Strapped to a spine board")
	_dirty_visual = true
	return {"ok": true, "msg": "Spine board fitted: the whole spine is held. The patient cannot stand or move."}

func remove_backboard() -> void:
	if backboard:
		backboard = false
		_dirty_visual = true

## True when the spine is broken somewhere that no collar or board is holding. Moving such a
## patient can turn a broken back into a cut cord.
func spinal_unstable() -> bool:
	for b in ["cervical_spine", "thoracic_spine", "lumbar_spine"]:
		if int(frac.get(b, 0)) > 0 and not _spine_held(b):
			return true
	return false

func _spine_held(bone: String) -> bool:
	return backboard or (bone == "cervical_spine" and collar)

## Called while the patient moves (walks, crawls, is dragged). `level` ~ speed in m/s. A broken,
## unheld vertebra whose cord is still mostly intact may injure the cord. Returns true if it did.
func spine_stress(level: float, dt: float) -> bool:
	if level <= 0.05 or arrest:
		return false
	for b in ["cervical_spine", "thoracic_spine", "lumbar_spine"]:
		if int(frac.get(b, 0)) <= 0 or _spine_held(b) or i("spinal_cord") < 0.6:
			continue
		var lvl: String = b.split("_")[0]
		if rng.randf() < clampf(level * dt * 0.012 * float(int(frac[b])), 0.0, 0.5):
			spinal_injury(lvl, rng.randf_range(0.3, 0.7))
			log_event("Moving the patient worsened the spinal cord injury")
			return true
	return false

func remove_collar() -> void:
	if collar:
		collar = false
		_dirty_visual = true

func give_oxygen(flow: float) -> Dictionary:
	oxygen_flow = clampf(flow, 0.0, 15.0)
	_treat_log("Oxygen mask at %d L/min" % int(oxygen_flow) if oxygen_flow > 0.0 else "Oxygen removed")
	_dirty_visual = true
	return {"ok": true, "msg": "Oxygen at %d L/min." % int(oxygen_flow)}

func start_iv(volume_ml: float = 500.0) -> Dictionary:
	iv_active = true
	iv_ml += volume_ml
	_treat_log("IV fluids started (%d ml)" % int(iv_ml))
	_dirty_visual = true
	return {"ok": true, "msg": "IV fluids running."}

func give_analgesic(dose: float = 0.6) -> Dictionary:
	analgesia = minf(1.0, analgesia + dose)
	for r in REGIONS:
		numb[r] = minf(0.6, float(numb[r]) + dose * 0.25)
	_treat_log("Analgesia given")
	return {"ok": true, "msg": "Pain relief given."}

func give_sedation(dose: float = 0.7) -> Dictionary:
	sedation = minf(1.0, sedation + dose)
	_treat_log("Sedation given")
	return {"ok": true, "msg": "Patient sedated."}

func reduce_dislocation(joint: String, skill: float = 0.6) -> Dictionary:
	if not disloc.get(joint, false):
		return {"ok": false, "msg": "That joint is not dislocated."}
	var comfort := maxf(analgesia, sedation)
	var chance := clampf(0.25 + comfort * 0.5 + skill * 0.25, 0.1, 0.95)
	if consciousness > 25.0 and comfort < 0.3:
		pain_spike = minf(100.0, pain_spike + 40.0)
	if rng.randf() < chance:
		disloc[joint] = false
		_treat_log("Dislocation reduced: " + str(AnatomyDB.JOINTS[joint]["name"]))
		_dirty_visual = true
		return {"ok": true, "msg": "%s relocated." % AnatomyDB.JOINTS[joint]["name"]}
	return {"ok": false, "msg": "Reduction failed. Try again (analgesia helps)."}

func reduce_fracture(region: String) -> Dictionary:
	var any := false
	for bid in frac.keys():
		if AnatomyDB.get_def(bid).get("region", "") == region and displaced.get(bid, false):
			if fx.has(bid):
				BoneMech.reduce(fx[bid])
			displaced[bid] = false
			frac[bid] = mini(int(frac[bid]), 2) if int(frac[bid]) < 3 else 3
			any = true
	if any:
		if consciousness > 25.0 and maxf(analgesia, sedation) < 0.3:
			pain_spike = minf(100.0, pain_spike + 35.0)
		_treat_log("Fracture aligned: " + region_name(region))
		return {"ok": true, "msg": "Fracture aligned. Splint it to hold position."}
	return {"ok": false, "msg": "No displaced fracture there."}

func surgery(region: String) -> Dictionary:
	if maxf(sedation, 0.0) < 0.5 and consciousness > 25.0:
		return {"ok": false, "msg": "The patient must be sedated or unconscious for surgery."}
	var fixed: Array = []
	for v in _ids(region, "vessel"):
		if i(v) < 0.9:
			set_i(v, 0.9)
			fixed.append("vessel repaired")
	for w in wounds.duplicate():
		if w["region"] == region and w["kind"] == "vessel":
			w["rate"] = 0.0
			w["dressed"] = true
	if float(internal.get(region, 0.0)) > 0.0:
		internal[region] = 0.0
		fixed.append("internal bleeding controlled")
	var fr: Array = []
	for f in fragments:
		if f["region"] == region:
			fr.append(f)
	for f in fr:
		fragments.erase(f)
		fixed.append("fragment removed")
	for o in _ids(region, "organ"):
		if i(o) < 0.9 and not o.begins_with("brain"):
			set_i(o, minf(1.0, i(o) + 0.35))
			fixed.append("organ repaired")
	if region == "thorax":
		pneumo["l"] = 0.0
		pneumo["r"] = 0.0
		tamponade = 0.0
	for bid in frac.keys():
		if AnatomyDB.get_def(bid).get("region", "") == region and int(frac[bid]) >= 2:
			displaced[bid] = false
			if fx.has(bid):
				BoneMech.reduce(fx[bid])
				fx[bid]["fixed"] = true
			frac[bid] = 2
			frac_progress[bid] = maxf(float(frac_progress.get(bid, 0.0)), 0.25)
			fixed.append("fracture fixated")
	if fixed.is_empty():
		return {"ok": false, "msg": "No surgical problem found in the %s." % region_name(region).to_lower()}
	_treat_log("Surgery: %s (%s)" % [region_name(region), ", ".join(fixed)])
	_dirty_visual = true
	return {"ok": true, "msg": "Surgery done: " + ", ".join(fixed) + "."}

func haemostasis(duration: float = 60.0) -> void:
	haemostatic_t = duration * acute_scale

## Rehabilitation session on a limb region (call repeatedly while the exercise runs).
func rehab(region: String, dt: float, intensity: float = 1.0) -> Dictionary:
	if not LIMB_REGIONS.has(region):
		return {"ok": false, "msg": "Nothing to exercise there."}
	if fracture_grade(region) > 0 and float(frac_progress.get(_first_frac(region), 0.0)) < 0.6:
		return {"ok": false, "msg": "The fracture has not healed enough for exercise."}
	for jn in AnatomyDB.JOINTS:
		if AnatomyDB.JOINTS[jn]["region"] == region and disloc[jn]:
			return {"ok": false, "msg": "Relocate the dislocated joint first."}
	if float(fatigue[region]) > 0.85:
		return {"ok": false, "msg": "Muscles are fatigued. Rest first."}
	if arrest or consciousness < 40.0:
		return {"ok": false, "msg": "The patient must be awake."}
	fatigue[region] = minf(1.0, float(fatigue[region]) + 0.035 * dt * intensity)
	strength_cap[region] = minf(1.0, float(strength_cap[region]) + 0.012 * dt * intensity)
	for jn in AnatomyDB.JOINTS:
		if AnatomyDB.JOINTS[jn]["region"] == region:
			stiffness[jn] = maxf(0.0, float(stiffness[jn]) - 0.02 * dt * intensity)
			for d in AnatomyDB.all():
				if d.get("joint", "") == jn and (d["system"] == "ligament" or d["system"] == "tendon") and i(d["id"]) < 1.0:
					integ[d["id"]] = minf(1.0, i(d["id"]) + 0.004 * dt * intensity)
	for m in _ids(region, "muscle"):
		if i(m) < 1.0:
			integ[m] = minf(1.0, i(m) + 0.006 * dt * intensity)
	rehab_total += dt * intensity
	return {"ok": true, "msg": "Rehabilitation exercise in progress."}

func _first_frac(region: String) -> String:
	for bid in frac:
		if AnatomyDB.get_def(bid).get("region", "") == region:
			return bid
	return ""

## Exertion from movement (called by the NPC with the speed fraction).
func exert(level: float, dt: float) -> void:
	if level <= 0.0:
		return
	for r in ["leg_l_u", "leg_l_l", "leg_r_u", "leg_r_l"]:
		fatigue[r] = minf(1.0, float(fatigue[r]) + level * dt * 0.015 * (1.5 - motor(r) * 0.5))
	tone["leg_l_u"] = minf(1.0, float(tone["leg_l_u"]) + level * 0.01)
	tone["leg_r_u"] = minf(1.0, float(tone["leg_r_u"]) + level * 0.01)
	if level > 0.6:
		stress = minf(1.0, stress + dt * 0.004)

func fully_heal() -> void:
	integ.clear()
	frac.clear()
	fx.clear()
	cast.clear()
	frac_progress.clear()
	displaced.clear()
	wounds.clear()
	fragments.clear()
	internal.clear()
	splint.clear()
	dressing.clear()
	collar = false
	aid = false
	oxygen_flow = 0.0
	iv_active = false
	iv_ml = 0.0
	epi_t = 0.0
	pads_on = false
	rosc_progress = 0.0
	tourniquet.clear()
	_ischemic.clear()
	transfusing = 0.0
	cpr_quality = 0.0
	comp_count = 0
	breath_count = 0
	comp_since_breath = 0
	_comp_times.clear()
	_comp_depths.clear()
	sci_level = ""
	backboard = false
	for j in disloc:
		disloc[j] = false
		stiffness[j] = 0.0
	for r in REGIONS:
		bruise[r] = 0.0
		swell[r] = 0.0
		fatigue[r] = 0.0
		strength_cap[r] = 1.0
		numb[r] = 0.0
		tone[r] = 0.25
	pneumo = {"l": 0.0, "r": 0.0}
	tamponade = 0.0
	blood_ml = blood_ml0
	hr = 72.0
	sbp = 120.0
	dbp = 78.0
	rr = 14.0
	spo2 = 98.0
	temp = 36.8
	concussion = 0.0
	sedation = 0.0
	analgesia = 0.0
	pain = 0.0
	pain_spike = 0.0
	_pain_base = 0.0
	stress = 0.0
	arrest = false
	arrest_t = 0.0
	brain_dead = false
	rhythm = "sinus"
	consciousness = maxf(consciousness, 60.0)
	history.append({"t": sim_t, "text": "Reset to healthy"})
	_dirty_visual = true

# =========================================================== persistence

func serialize() -> Dictionary:
	var fr := {}
	for k in frac:
		fr[k] = [int(frac[k]), float(frac_progress.get(k, 0.0)), bool(displaced.get(k, false))]
	var w2: Array = []
	for w in wounds:
		w2.append(w.duplicate())
	return {"v": 1, "name": patient_name, "age": age, "sex": sex, "h": height_cm, "w": weight_kg,
		"integ": integ.duplicate(), "frac": fr, "disloc": disloc.duplicate(), "bruise": bruise.duplicate(), "swell": swell.duplicate(),
		"wounds": w2, "dressing": dressing.duplicate(true), "splint": splint.duplicate(), "collar": collar, "board": backboard, "aid": aid, "frag": fragments.duplicate(true),
		"internal": internal.duplicate(), "pneumo": pneumo.duplicate(), "tamp": tamponade, "wid": _wound_id,
		"tone": tone.duplicate(), "fatigue": fatigue.duplicate(), "str": strength_cap.duplicate(), "stiff": stiffness.duplicate(), "numb": numb.duplicate(), "sci": sci_level,
		"blood": blood_ml, "blood0": blood_ml0, "hr": hr, "sbp": sbp, "dbp": dbp, "rr": rr, "spo2": spo2, "temp": temp, "rhythm": rhythm,
		"arrest": arrest, "arrest_t": arrest_t, "bd": brain_dead, "cons": consciousness, "conc": concussion, "sed": sedation, "ana": analgesia,
		"pain": pain, "stress": stress, "o2": oxygen_flow, "iv": iv_active, "iv_ml": iv_ml, "sim_t": sim_t, "heal_t": heal_t,
		"hist": history.slice(maxi(0, history.size() - 30)), "rehab": rehab_total,
		"fx": _fx_to_json(), "cast": cast.duplicate(), "bq": bone_quality, "epi": epi_t, "rosc": rosc_progress, "tq": tourniquet.duplicate(), "isch": _ischemic.duplicate(), "tfu": transfusing, "pads": pads_on}

func _fx_to_json() -> Dictionary:
	var out := {}
	for bid in fx:
		var r: Dictionary = (fx[bid] as Dictionary).duplicate(true)
		for k in ["disp", "nat_disp", "held_disp"]:
			var v: Vector3 = r[k]
			r[k] = [v.x, v.y, v.z]
		for k in ["ang", "nat_ang"]:
			var v2: Vector2 = r[k]
			r[k] = [v2.x, v2.y]
		out[bid] = r
	return out

func _fx_from_json(d: Dictionary) -> void:
	fx.clear()
	for bid in d:
		var r: Dictionary = (d[bid] as Dictionary).duplicate(true)
		for k in ["disp", "nat_disp", "held_disp"]:
			var a = r.get(k, [0, 0, 0])
			r[k] = Vector3(float(a[0]), float(a[1]), float(a[2]))
		for k in ["ang", "nat_ang"]:
			var a2 = r.get(k, [0, 0])
			r[k] = Vector2(float(a2[0]), float(a2[1]))
		fx[bid] = r

func deserialize(d: Dictionary) -> void:
	patient_name = str(d.get("name", patient_name))
	age = int(d.get("age", age))
	sex = str(d.get("sex", sex))
	height_cm = int(d.get("h", height_cm))
	weight_kg = float(d.get("w", weight_kg))
	integ = (d.get("integ", {}) as Dictionary).duplicate()
	frac.clear()
	frac_progress.clear()
	displaced.clear()
	var fr: Dictionary = d.get("frac", {})
	for k in fr:
		var a: Array = fr[k]
		frac[k] = int(a[0])
		frac_progress[k] = float(a[1])
		displaced[k] = bool(a[2])
	cast = (d.get("cast", {}) as Dictionary).duplicate()
	bone_quality = float(d.get("bq", 1.0))
	if d.has("fx"):
		_fx_from_json(d["fx"])
	else:
		# saves from before the fracture update only know a grade per bone: give them a typical record
		fx.clear()
		for bid in frac:
			var rec := BoneMech.make(self, bid, BoneMech.type_for_grade(bid, int(frac[bid])), 1.0, "blunt")
			var k2 := 1.0 if displaced.get(bid, false) else 0.1
			rec["disp"] = (rec["nat_disp"] as Vector3) * k2
			rec["ang"] = (rec["nat_ang"] as Vector2) * k2
			rec["twist"] = float(rec["nat_twist"]) * k2
			rec["collapse"] = float(rec["nat_collapse"]) * k2
			fx[bid] = rec
	for k in (d.get("disloc", {}) as Dictionary):
		disloc[k] = bool(d["disloc"][k])
	for k in (d.get("bruise", {}) as Dictionary):
		bruise[k] = float(d["bruise"][k])
	for k in (d.get("swell", {}) as Dictionary):
		swell[k] = float(d["swell"][k])
	wounds = []
	for w in d.get("wounds", []):
		wounds.append((w as Dictionary).duplicate())
	dressing = (d.get("dressing", {}) as Dictionary).duplicate(true)
	splint = (d.get("splint", {}) as Dictionary).duplicate()
	collar = bool(d.get("collar", false))
	backboard = bool(d.get("board", false))
	aid = bool(d.get("aid", false))
	fragments = (d.get("frag", []) as Array).duplicate(true)
	internal = (d.get("internal", {}) as Dictionary).duplicate()
	pneumo = (d.get("pneumo", {"l": 0.0, "r": 0.0}) as Dictionary).duplicate()
	tamponade = float(d.get("tamp", 0.0))
	_wound_id = int(d.get("wid", 1))
	for k in (d.get("tone", {}) as Dictionary):
		tone[k] = float(d["tone"][k])
	for k in (d.get("fatigue", {}) as Dictionary):
		fatigue[k] = float(d["fatigue"][k])
	for k in (d.get("str", {}) as Dictionary):
		strength_cap[k] = float(d["str"][k])
	for k in (d.get("stiff", {}) as Dictionary):
		stiffness[k] = float(d["stiff"][k])
	for k in (d.get("numb", {}) as Dictionary):
		numb[k] = float(d["numb"][k])
	sci_level = str(d.get("sci", ""))
	blood_ml0 = float(d.get("blood0", blood_ml0))
	blood_ml = float(d.get("blood", blood_ml0))
	hr = float(d.get("hr", 72.0))
	sbp = float(d.get("sbp", 120.0))
	dbp = float(d.get("dbp", 78.0))
	rr = float(d.get("rr", 14.0))
	spo2 = float(d.get("spo2", 98.0))
	temp = float(d.get("temp", 36.8))
	rhythm = str(d.get("rhythm", "sinus"))
	arrest = bool(d.get("arrest", false))
	arrest_t = float(d.get("arrest_t", 0.0))
	brain_dead = bool(d.get("bd", false))
	consciousness = float(d.get("cons", 100.0))
	concussion = float(d.get("conc", 0.0))
	sedation = float(d.get("sed", 0.0))
	analgesia = float(d.get("ana", 0.0))
	pain = float(d.get("pain", 0.0))
	stress = float(d.get("stress", 0.0))
	oxygen_flow = float(d.get("o2", 0.0))
	iv_active = bool(d.get("iv", false))
	iv_ml = float(d.get("iv_ml", 0.0))
	epi_t = float(d.get("epi", 0.0))
	rosc_progress = float(d.get("rosc", 0.0))
	tourniquet = (d.get("tq", {}) as Dictionary).duplicate()
	_ischemic = (d.get("isch", {}) as Dictionary).duplicate()
	transfusing = float(d.get("tfu", 0.0))
	pads_on = bool(d.get("pads", false))
	sim_t = float(d.get("sim_t", 0.0))
	heal_t = float(d.get("heal_t", 0.0))
	history = (d.get("hist", []) as Array).duplicate(true)
	rehab_total = float(d.get("rehab", 0.0))
	if arrest:
		death_time = Time.get_ticks_msec() / 1000.0 - (1000.0 if arrest_t > ARREST_WINDOW else 0.0)
	_dirty_visual = true
