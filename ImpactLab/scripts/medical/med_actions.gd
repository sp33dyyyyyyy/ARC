class_name MedActions
extends RefCounted
## Everything a clinician can do to a Patient: diagnostic readings and treatments.
## Every handheld piece of equipment maps to one action id here; readings come from the
## patient's simulated state, never from fixed text. This is a fictional game simulation,
## not medical training material.
##
## perform() returns {"ok": bool, "msg": String, "title": String, "lines": Array[String],
## "wave": String (optional waveform name), "region": String}

const DISCLAIMER := "Fictional game simulation. Not medical advice or training."

## Handheld / deployable equipment catalogue. Merged into ItemDB at startup.
## med: action id used by perform(); time: seconds the action takes.
const EQUIPMENT := {
	"stethoscope": {"name": "Stethoscope", "category": "diagnostics", "kind": "medical", "med": "stethoscope", "time": 2.2, "desc": "Listen to heart, lung and bowel sounds on the chest, neck or abdomen."},
	"bp_cuff": {"name": "Blood pressure monitor", "category": "diagnostics", "kind": "medical", "med": "bp", "time": 2.4, "desc": "Upper-arm cuff. Reads blood pressure and pulse."},
	"oximeter": {"name": "Pulse oximeter", "category": "diagnostics", "kind": "medical", "med": "oximeter", "time": 1.4, "desc": "Finger clip. Reads SpO2 and pulse; fails with poor circulation."},
	"thermometer": {"name": "Thermometer", "category": "diagnostics", "kind": "medical", "med": "thermometer", "time": 1.2, "desc": "Reads body temperature."},
	"ecg_kit": {"name": "Portable ECG", "category": "diagnostics", "kind": "medical", "med": "ecg", "time": 2.0, "desc": "Shows heart rhythm and rate on a live trace."},
	"ultrasound": {"name": "Portable ultrasound", "category": "diagnostics", "kind": "medical", "med": "ultrasound", "time": 2.6, "desc": "Scan a region for free fluid, collapsed lung and heart activity."},
	"torch": {"name": "Exam torch", "category": "diagnostics", "kind": "medical", "med": "torch", "time": 1.2, "desc": "Pupil response and a look at surface injuries."},
	"reflex_hammer": {"name": "Reflex hammer", "category": "diagnostics", "kind": "medical", "med": "neuro", "time": 2.4, "desc": "Neurological exam: responsiveness, motor, sensation and reflexes."},
	"xray_portable": {"name": "Portable X-ray unit", "category": "diagnostics", "kind": "medical", "med": "xray", "time": 2.8, "desc": "Radiograph a region: fractures, dislocations, fragments. Opens the imaging view."},
	"gauze": {"name": "Gauze", "category": "supplies", "kind": "medical", "med": "gauze", "time": 1.6, "desc": "Pack and cover a wound. Reduces bleeding."},
	"dressing": {"name": "Sterile dressing", "category": "supplies", "kind": "medical", "med": "dressing", "time": 1.8, "desc": "Pressure dressing. Best bleeding control for a wound."},
	"splint": {"name": "Splint", "category": "supplies", "kind": "medical", "med": "splint", "time": 2.4, "desc": "Immobilise a fractured or unstable limb."},
	"cast_kit": {"name": "Casting kit", "category": "supplies", "kind": "medical", "med": "cast", "time": 3.4, "desc": "Plaster cast for a fractured limb. Fit only after the fracture is aligned: it holds alignment and bears load."},
	"fracture_exam": {"name": "Fracture examination", "category": "diagnostics", "kind": "medical", "med": "examine", "time": 2.4, "desc": "Examine a region by hand: classifies each fracture, checks alignment, deformity and stability."},
	"collar": {"name": "Cervical collar", "category": "supplies", "kind": "medical", "med": "collar", "time": 2.0, "desc": "Supports the neck."},
	"spine_board": {"name": "Spine board", "category": "supplies", "kind": "medical", "med": "board", "time": 3.0, "desc": "Straps the patient flat with the whole spine held. Stops a broken back from being made worse by moving, but the patient cannot stand."},
	"oxygen_mask": {"name": "Oxygen mask", "category": "supplies", "kind": "medical", "med": "oxygen", "time": 1.6, "desc": "Tap to fit or remove. Raises oxygen saturation."},
	"iv_kit": {"name": "IV fluids", "category": "supplies", "kind": "medical", "med": "iv", "time": 2.4, "desc": "Starts an IV drip to restore blood volume."},
	"analgesic": {"name": "Analgesic injection", "category": "supplies", "kind": "medical", "med": "analgesic", "time": 1.2, "desc": "Fictional painkiller. Reduces pain and eases reductions."},
	"aed": {"name": "Defibrillator", "category": "supplies", "kind": "medical", "med": "aed", "time": 2.4, "desc": "Analyses the rhythm and shocks ventricular fibrillation."},
	"splint_kit": {"name": "Reduction & traction kit", "category": "supplies", "kind": "medical", "med": "reduce", "time": 2.6, "desc": "Aligns a displaced fracture or relocates a dislocated joint."},
	"cpr_hands": {"name": "Chest compressions", "category": "supplies", "kind": "medical", "med": "cprpump", "time": 0.25, "desc": "Hands on the chest. Each click is one compression: keep 100 to 120 a minute. In VR just pump with your hands above the chest."},
	"breath_mask": {"name": "Pocket mask", "category": "supplies", "kind": "medical", "med": "breath", "time": 1.6, "desc": "One rescue breath. Give 2 after every 30 compressions."},
	"epinephrine": {"name": "Epinephrine", "category": "supplies", "kind": "medical", "med": "epi", "time": 1.4, "desc": "Fictional adrenaline injection. Helps restart a stopped heart when given with good compressions."},
	"tourniquet": {"name": "Tourniquet", "category": "supplies", "kind": "medical", "med": "tourniquet", "time": 2.0, "desc": "Stops bleeding from an arm or leg. Tap again to take it off. Leave it on too long and the limb is damaged."},
	"needle_kit": {"name": "Needle decompression kit", "category": "supplies", "kind": "medical", "med": "needle", "time": 2.2, "desc": "Relieves a tension pneumothorax (collapsed lung under pressure). Hurts, and does harm if not needed."},
	"blood_bag": {"name": "Blood bag", "category": "supplies", "kind": "medical", "med": "blood", "time": 2.6, "desc": "Whole blood transfusion, 500 ml. Replaces lost volume better than fluids."},
	"bvm": {"name": "Bag-valve mask", "category": "supplies", "kind": "medical", "med": "bvm", "time": 1.2, "desc": "Squeeze to push air in: a stronger breath than the pocket mask, and it works for a patient who is breathing too slowly. Hold it over the face."},
	"defib_pads": {"name": "Defibrillator pads", "category": "supplies", "kind": "medical", "med": "pads", "time": 2.0, "desc": "Stick on the chest. The handheld defibrillator needs them in the world, and they improve a shock's odds."},
	"radio": {"name": "Radio", "category": "supplies", "kind": "medical", "med": "radio", "time": 1.0, "desc": "Call an ambulance. Two paramedics arrive after about a minute and treat whoever is worst: shocks, epinephrine, CPR, bleeding. Works anywhere."},
	"rehab_band": {"name": "Resistance band", "category": "rehab", "kind": "medical", "med": "rehab", "time": 3.0, "desc": "Guided rehab exercise for a limb. Needs a healed fracture."},
}

## Region names a player can target.
static func region_label(r: String) -> String:
	return str(AnatomyDB.REGION_NAMES.get(r, r))

## Convenience: is this item id a medical equipment item?
static func is_equipment(id: String) -> bool:
	return EQUIPMENT.has(id)

static func time_for(id: String) -> float:
	return float(EQUIPMENT.get(id, {}).get("time", 1.2))

# ----------------------------------------------------------------- entry point

static func perform(action: String, p: Patient, region: String, opts: Dictionary = {}) -> Dictionary:
	if p == null:
		return _fail("No patient.")
	if region == "":
		region = "thorax"
	var res: Dictionary
	match action:
		"stethoscope": res = stethoscope(p, region)
		"bp": res = blood_pressure(p, region)
		"oximeter": res = oximeter(p, region)
		"thermometer": res = thermometer(p)
		"ecg": res = ecg(p)
		"ultrasound": res = ultrasound(p, region)
		"torch": res = torch(p, region)
		"neuro": res = neuro(p)
		"xray": res = xray(p, region)
		"gauze", "dressing": res = _dress(p, region, action)
		"bandage": res = _dress(p, region, "bandage")
		"splint": res = _wrap(p.apply_splint(region), "Splint")
		"cast": res = _wrap(p.apply_cast(region), "Cast")
		"examine": res = examine(p, region)
		"collar": res = _wrap(p.apply_collar(), "Cervical collar")
		"board": res = _wrap(p.apply_backboard(), "Spine board")
		"oxygen": res = oxygen_toggle(p)
		"iv": res = _wrap(p.start_iv(500.0), "IV fluids")
		"analgesic": res = _wrap(p.give_analgesic(0.6), "Analgesic")
		"sedation": res = _wrap(p.give_sedation(0.7), "Sedation")
		"aed": res = aed(p, bool(opts.get("need_pads", false)))
		"bvm": res = bvm(p, region, bool(opts.get("need_pads", false)))
		"pads": res = pads(p, region)
		"pulse": res = pulse(p, region)
		"cprpump": res = cprpump(p, float(opts.get("depth", 5.3)), float(opts.get("now", Time.get_ticks_msec() / 1000.0)))
		"breath": res = breath(p)
		"epi": res = epinephrine(p)
		"tourniquet": res = tourniquet_toggle(p, region)
		"needle": res = needle(p, region, str(opts.get("site", "")), str(opts.get("side", "")))
		"blood": res = blood(p)
		"cpr": res = cpr(p, float(opts.get("dt", 2.0)))
		"reduce": res = reduce(p, region)
		"surgery": res = _wrap(p.surgery(region), "Surgery")
		"rehab": res = _wrap(p.rehab(region, float(opts.get("dt", 3.0)), float(opts.get("intensity", 1.0))), "Rehabilitation")
		_: res = _fail("Unknown action.")
	res["region"] = region
	res["action"] = action
	if not res.has("title"):
		res["title"] = action.capitalize()
	if not res.has("lines"):
		res["lines"] = [str(res.get("msg", ""))]
	if bool(res.get("ok", false)) and bool(res.get("log", true)) and Array(res.get("lines", [])).size() > 0:
		p.log_event("%s: %s" % [res["title"], str(res["lines"][0])])
	return res

static func _fail(msg: String, title: String = "") -> Dictionary:
	return {"ok": false, "msg": msg, "title": title, "lines": [msg], "log": false}

static func _wrap(r: Dictionary, title: String) -> Dictionary:
	r["title"] = title
	r["log"] = false
	r["lines"] = [str(r.get("msg", ""))]
	return r

static func _ok(title: String, lines: Array, extra: Dictionary = {}) -> Dictionary:
	var d := {"ok": true, "title": title, "lines": lines, "msg": str(lines[0]) if lines.size() > 0 else ""}
	d.merge(extra, true)
	return d

# ----------------------------------------------------------------- diagnostics

static func stethoscope(p: Patient, region: String) -> Dictionary:
	var lines: Array = []
	if region in ["thorax", "neck"]:
		if p.arrest:
			lines.append("Heart: no heart sounds.")
		else:
			var hr := int(p.hr)
			var rhythm_txt := "regular" if p.rhythm == "sinus" else "irregular"
			var tone := "" if p.tamponade < 0.25 else " Muffled heart sounds."
			lines.append("Heart: %s rhythm, about %d/min.%s" % [rhythm_txt, hr, tone])
		for s: String in ["l", "r"]:
			var side := "Left" if s == "l" else "Right"
			var pn := float(p.pneumo[s])
			var lung := p.i("lung_" + s)
			var txt := "clear, normal breath sounds"
			if p.arrest or p.rr < 1.0:
				txt = "no air movement"
			elif pn > 0.5:
				txt = "absent breath sounds"
			elif pn > 0.1 or lung < 0.6:
				txt = "reduced breath sounds"
			elif lung < 0.85:
				txt = "mildly reduced, crackles"
			lines.append("%s lung: %s." % [side, txt])
		if not p.arrest:
			lines.append("Breathing %d/min%s." % [int(p.rr), ", laboured" if p.spo2 < 92.0 or p.lung_function() < 0.7 else ""])
	elif region in ["abdomen", "pelvis"]:
		var bleed := float(p.internal.get("abdomen", 0.0))
		var guarded := p.i("liver") < 0.7 or p.i("spleen") < 0.7 or p.i("bowel") < 0.7 or bleed > 0.0
		lines.append("Abdomen: bowel sounds %s." % ("reduced" if guarded else "present"))
		if guarded:
			lines.append("Tender and guarded on palpation.")
	else:
		var cs := p.circulation(region)
		lines.append("%s: %s pulse." % [region_label(region), "no distal" if cs < 0.15 else ("weak" if cs < 0.6 else "good")])
	return _ok("Stethoscope", lines)

static func blood_pressure(p: Patient, region: String) -> Dictionary:
	if p.arrest or p.sbp < 55.0:
		return _ok("Blood pressure", ["Blood pressure unobtainable.", "No palpable pulse."], {"ok": true})
	var arm := region if region.begins_with("arm_") else "arm_l_u"
	if p.circulation(arm) < 0.2:
		return _ok("Blood pressure", ["No reading from this arm: circulation is compromised.", "Try the other arm."])
	var map := (p.sbp + 2.0 * p.dbp) / 3.0
	var cat := "normal"
	if p.sbp < 90.0:
		cat = "LOW (hypotension)"
	elif p.sbp > 140.0:
		cat = "raised"
	return _ok("Blood pressure", ["%d/%d mmHg  (MAP %d)" % [int(p.sbp), int(p.dbp), int(map)], "Pulse %d/min." % int(p.hr), "Assessment: %s." % cat])

static func oximeter(p: Patient, region: String) -> Dictionary:
	var limb := region if Patient.LIMB_REGIONS.has(region) else "arm_l_f"
	if p.arrest or p.circulation(limb) < 0.2 or p.sbp < 55.0:
		return _ok("Pulse oximeter", ["No signal: poor perfusion.", "SpO2 --   Pulse --"])
	var s := int(round(p.spo2))
	var cat := "normal" if s >= 95 else ("low" if s >= 90 else "CRITICALLY LOW")
	return _ok("Pulse oximeter", ["SpO2 %d%%   Pulse %d/min" % [s, int(p.hr)], "Oxygenation: %s." % cat])

static func thermometer(p: Patient) -> Dictionary:
	var cat := "normal"
	if p.temp < 35.0:
		cat = "hypothermic"
	elif p.temp < 36.0:
		cat = "slightly low"
	elif p.temp > 38.0:
		cat = "febrile"
	return _ok("Thermometer", ["%.1f °C  (%s)" % [p.temp, cat]])

static func ecg(p: Patient) -> Dictionary:
	var lines: Array = []
	var wave := "sinus"
	if p.rhythm == "vfib":
		lines = ["Ventricular fibrillation.", "Shockable rhythm: use the defibrillator."]
		wave = "vfib"
	elif p.arrest or p.rhythm == "asystole":
		lines = ["Asystole: flat line.", "Not shockable. Start CPR."]
		wave = "flat"
	else:
		var hr := int(p.hr)
		var rate := "normal rate"
		if hr > 100:
			rate = "tachycardia"
		elif hr < 55:
			rate = "bradycardia"
		lines = ["Sinus rhythm, %d/min (%s)." % [hr, rate]]
		if p.i("heart") < 0.6:
			lines.append("ST changes: possible myocardial injury.")
	return _ok("ECG", lines, {"wave": wave, "hr": p.hr})

static func ultrasound(p: Patient, region: String) -> Dictionary:
	var lines: Array = []
	match region:
		"thorax", "neck":
			lines.append("Cardiac: %s." % ("no cardiac activity" if p.arrest else ("contractility reduced" if p.i("heart") < 0.6 else "normal contractility")))
			if p.tamponade > 0.15:
				lines.append("Fluid around the heart (pericardial effusion).")
			for s: String in ["l", "r"]:
				if float(p.pneumo[s]) > 0.15:
					lines.append("%s lung: sliding absent (pneumothorax)." % ("Left" if s == "l" else "Right"))
			if float(p.internal.get("thorax", 0.0)) > 0.0:
				lines.append("Free fluid in the chest (haemothorax).")
		"abdomen", "pelvis":
			var free := float(p.internal.get("abdomen", 0.0)) + float(p.internal.get("pelvis", 0.0))
			lines.append("Free abdominal fluid: %s." % ("present" if free > 0.0 else "none seen"))
			for o in ["liver", "spleen", "kidney_l", "kidney_r"]:
				if p.i(o) < 0.8:
					lines.append("%s: laceration/contusion." % AnatomyDB.get_def(o).get("name", o))
		_:
			var f := p.region_findings(region)
			var any := false
			for e in f:
				if str(e["system"]) in ["muscle", "tendon", "vessel"]:
					lines.append("%s: %s." % [e["name"], str(e["status"]).to_lower()])
					any = true
			if not any:
				lines.append("No soft-tissue abnormality seen.")
	if lines.is_empty():
		lines.append("Nothing abnormal seen.")
	return _ok("Ultrasound: " + region_label(region), lines)

static func torch(p: Patient, region: String) -> Dictionary:
	var lines: Array = []
	if p.arrest or p.consciousness < 10.0:
		lines.append("Pupils fixed and dilated, no light response.")
	elif p.concussion > 0.55 or p.i("brain_stem") < 0.6:
		lines.append("Pupils unequal and sluggish.")
	elif p.consciousness < 45.0:
		lines.append("Pupils slow to react.")
	else:
		lines.append("Pupils equal and reactive to light.")
	var f := p.region_findings(region)
	var surface := 0
	for e in f:
		if str(e["system"]) == "skin" or str(e["kind"]) in ["bruise", "swelling", "wound"]:
			lines.append("%s: %s." % [e["name"], str(e["status"]).to_lower()])
			surface += 1
	if surface == 0:
		lines.append("%s: no visible surface injury." % region_label(region))
	return _ok("Exam torch", lines)

static func gcs(p: Patient) -> Dictionary:
	var c := p.consciousness
	var eye := 4 if c > 75.0 else (3 if c > 55.0 else (2 if c > 35.0 else 1))
	var verbal := 5 if c > 85.0 else (4 if c > 70.0 else (3 if c > 55.0 else (2 if c > 35.0 else 1)))
	var motor := 6 if c > 70.0 else (5 if c > 55.0 else (4 if c > 45.0 else (3 if c > 35.0 else (2 if c > 20.0 else 1))))
	if p.arrest:
		eye = 1
		verbal = 1
		motor = 1
	return {"e": eye, "v": verbal, "m": motor, "total": eye + verbal + motor}

static func neuro(p: Patient) -> Dictionary:
	var g := gcs(p)
	var lines: Array = ["Glasgow Coma Scale %d  (E%d V%d M%d)." % [g["total"], g["e"], g["v"], g["m"]]]
	if p.arrest:
		return _ok("Neurological exam", lines + ["No reflexes."])
	var weak: Array = []
	var numb: Array = []
	for r in ["arm_l_u", "arm_l_f", "arm_r_u", "arm_r_f", "leg_l_u", "leg_l_l", "leg_r_u", "leg_r_l"]:
		var m := p.motor(r)
		if m < 0.9:
			weak.append("%s %d/5" % [region_label(r), clampi(int(round(m * 5.0)), 0, 5)])
		if p.sensation(r) < 0.8:
			numb.append("%s %d%%" % [region_label(r), int(p.sensation(r) * 100.0)])
	lines.append("Motor power: %s." % ("5/5 all limbs" if weak.is_empty() else ", ".join(weak)))
	lines.append("Sensation: %s." % ("intact" if numb.is_empty() else "reduced: " + ", ".join(numb)))
	var refl := "normal"
	if p.i("spinal_cord") < 0.5:
		refl = "absent below the injury"
	elif p.concussion > 0.5:
		refl = "brisk, coordination impaired"
	lines.append("Reflexes: %s." % refl)
	lines.append("Coordination: %s." % ("normal" if p.balance() > 0.85 else ("impaired" if p.balance() > 0.5 else "severely impaired")))
	return _ok("Neurological exam", lines, {"gcs": g["total"]})

## Radiograph. Shows bone and dense structures only: soft tissue injury is NOT visible,
## which is what separates this from the enhanced anatomical view.
## Hands-on examination of the fractures in a region.
static func examine(p: Patient, region: String) -> Dictionary:
	var lines: Array = []
	for d in AnatomyDB.in_region(region, "skeleton"):
		var c := BoneMech.classify(p, str(d["id"]))
		if c.is_empty():
			continue
		lines.append(str(c["title"]))
		for l in c["lines"]:
			lines.append("   " + str(l))
		var fx: Dictionary = p.fx[d["id"]]
		var def := BoneMech.deformity(fx)
		if (def["bend"] as Vector2).length() > 4.0 or float(def["short"]) > 0.004:
			lines.append("   Visible deformity: the limb is bent and shortened.")
		if bool(p.displaced.get(d["id"], false)):
			lines.append("   Crepitus and abnormal movement at the fracture site.")
	if lines.is_empty():
		lines.append("%s: no tenderness or deformity suggesting a fracture." % region_label(region))
	return _ok("Fracture exam: " + region_label(region), lines)

static func xray(p: Patient, region: String) -> Dictionary:
	var lines: Array = []
	var any := false
	for d in AnatomyDB.in_region(region, "skeleton"):
		var c := BoneMech.classify(p, str(d["id"]))
		if not c.is_empty():
			any = true
			lines.append(str(c["title"]))
			for l in c["lines"]:
				lines.append("   " + str(l))
		elif int(p.frac.get(d["id"], 0)) > 0:
			any = true
			lines.append("%s: %s%s." % [d["name"], ["", "hairline fracture", "fracture", "comminuted fracture"][int(p.frac.get(d["id"], 0))], " (displaced)" if p.displaced.get(d["id"], false) else ""])
	for jn in AnatomyDB.JOINTS:
		if AnatomyDB.JOINTS[jn]["region"] == region and p.disloc.get(jn, false):
			any = true
			lines.append("%s: dislocation." % AnatomyDB.JOINTS[jn]["name"])
	for f in p.fragments:
		if f["region"] == region:
			any = true
			lines.append("Radio-opaque fragment retained.")
	if region == "thorax":
		for s: String in ["l", "r"]:
			if float(p.pneumo[s]) > 0.2:
				any = true
				lines.append("%s lung: collapsed edge visible (pneumothorax)." % ("Left" if s == "l" else "Right"))
	if not any:
		lines.append("%s: no bony abnormality." % region_label(region))
	lines.append("Radiograph shows bone only: soft tissue injury not visible.")
	return _ok("X-ray: " + region_label(region), lines, {"open_xray": true})

# ----------------------------------------------------------------- treatments

static func _dress(p: Patient, region: String, type: String) -> Dictionary:
	var r := p.apply_dressing(region, type)
	r["title"] = type.capitalize()
	r["log"] = false
	r["lines"] = [str(r.get("msg", ""))]
	return r

static func oxygen_toggle(p: Patient) -> Dictionary:
	if p.oxygen_flow > 0.0:
		var r := p.give_oxygen(0.0)
		r["msg"] = "Oxygen mask removed."
		return _wrap(r, "Oxygen")
	return _wrap(p.give_oxygen(10.0), "Oxygen")

static func aed(p: Patient, need_pads: bool = false) -> Dictionary:
	if need_pads and not p.pads_on:
		return _fail("Stick the defibrillator pads on the chest first.", "Defibrillator")
	if p.rhythm == "vfib":
		var r := p.defibrillate(200.0)
		return {"ok": bool(r["ok"]), "title": "Defibrillator", "msg": str(r["msg"]), "lines": ["Shockable rhythm detected.", "Shock delivered (200 J). " + str(r["msg"])], "log": false, "wave": "vfib"}
	if p.arrest:
		return {"ok": false, "title": "Defibrillator", "msg": "No shockable rhythm. Continue CPR.", "lines": ["Analysing... no shock advised.", "Continue CPR."], "log": false, "wave": "flat"}
	return {"ok": false, "title": "Defibrillator", "msg": "Pulse present. No shock advised.", "lines": ["Analysing... pulse present, no shock advised."], "log": false}

static func cpr(p: Patient, dt: float) -> Dictionary:
	if not p.arrest:
		return _fail("The patient has a pulse. CPR is not needed.", "CPR")
	p.cpr(dt)
	return {"ok": true, "title": "CPR", "msg": "Chest compressions given.", "lines": ["Chest compressions given. Keep going and prepare the defibrillator."], "log": false}

## One chest compression. Quality comes from the rate and depth of the last few, so
## this returns the running figures and a verdict the player can act on.
static func cprpump(p: Patient, depth_cm: float, now: float) -> Dictionary:
	if not p.arrest and p.consciousness > 30.0:
		return _fail("The patient is responsive: compressions are not needed.", "CPR")
	var r := p.compress(depth_cm, now)
	if not bool(r.get("ok", false)):
		return _fail(str(r.get("msg", "Too shallow.")), "CPR")
	var rate := float(r["rate"])
	var d := float(r["depth"])
	var tips: Array = []
	if rate > 0.0 and rate < Patient.GOOD_RATE.x:
		tips.append("faster")
	elif rate > Patient.GOOD_RATE.y:
		tips.append("slower")
	if d < Patient.GOOD_DEPTH.x:
		tips.append("push harder")
	elif d > Patient.GOOD_DEPTH.y + 1.0:
		tips.append("less force")
	var lines: Array = ["%d/min, %.1f cm deep, quality %d%%" % [int(rate), d, int(float(r["quality"]) * 100.0)]]
	if tips.size() > 0:
		lines.append("Try: " + ", ".join(tips))
	var out := _ok("CPR", lines, {"log": false, "rate": rate, "depth": d, "quality": float(r["quality"]), "count": p.comp_count})
	if p.comp_since_breath >= 30:
		out["lines"].append("30 compressions: give 2 rescue breaths.")
	return out

static func breath(p: Patient) -> Dictionary:
	var r := p.rescue_breath()
	if not bool(r.get("ok", false)):
		return _fail(str(r.get("msg", "")), "Rescue breath")
	return _ok("Rescue breath", ["Breath given. Oxygen saturation rising."], {"log": false})

static func bvm(p: Patient, region: String, world: bool = false) -> Dictionary:
	if world and not (region in ["head", "neck"]):
		return _fail("Hold the mask over the face: aim at the head.", "Bag-valve mask")
	var r := p.rescue_breath(1.5)
	if not bool(r.get("ok", false)):
		return _fail(str(r.get("msg", "")), "Bag-valve mask")
	return _ok("Bag-valve mask", ["Squeeze: the chest rises. Oxygen saturation climbing."], {"log": false})

static func pads(p: Patient, region: String) -> Dictionary:
	if region not in ["thorax", "abdomen", ""]:
		return _fail("The pads go on the bare chest: aim at the thorax.", "Defibrillator pads")
	if p.pads_on:
		return _fail("The pads are already on.", "Defibrillator pads")
	p.pads_on = true
	p._treat_log("Defibrillator pads applied")
	return _ok("Defibrillator pads", ["Pads stuck to the chest. The defibrillator can now analyse."], {"log": false})

## Two fingers on the neck or the wrist.
static func pulse(p: Patient, region: String) -> Dictionary:
	var site := "neck" if region in ["neck", "head", "thorax"] else "wrist"
	var r := p.pulse_check(site)
	return _ok("Pulse (%s)" % site, [str(r["msg"])], {"log": false, "present": bool(r["present"]), "rate": int(r["rate"])})

static func epinephrine(p: Patient) -> Dictionary:
	var r := p.give_epinephrine()
	return _wrap(r, "Epinephrine")

static func tourniquet_toggle(p: Patient, region: String) -> Dictionary:
	if not (region in Patient.LIMB_REGIONS):
		return _fail("A tourniquet only goes on an arm or a leg: aim at the limb.", "Tourniquet")
	if p.tourniquet.has(region):
		return _wrap(p.remove_tourniquet(region), "Tourniquet")
	return _wrap(p.apply_tourniquet(region), "Tourniquet")

static func needle(p: Patient, region: String = "thorax", site: String = "", side: String = "") -> Dictionary:
	if region != "thorax":
		return _fail("The needle goes in the chest, between the ribs: aim at the thorax.", "Needle decompression")
	return _wrap(p.needle_decompress(site, side), "Needle decompression")

static func blood(p: Patient) -> Dictionary:
	return _wrap(p.transfuse(500.0), "Blood transfusion")

static func reduce(p: Patient, region: String) -> Dictionary:
	for jn in AnatomyDB.JOINTS:
		if AnatomyDB.JOINTS[jn]["region"] == region and p.disloc.get(jn, false):
			return _wrap(p.reduce_dislocation(jn, 0.6), "Reduction")
	return _wrap(p.reduce_fracture(region), "Reduction")

# ----------------------------------------------------------------- region helpers

## One 20 s block of guided exercise on the limb that needs it most.
static func rehab_session(p: Patient) -> Dictionary:
	var best := ""
	var worst := 1.1
	for r in Patient.LIMB_REGIONS:
		var score := float(p.strength_cap[r]) - float(p.fatigue[r]) * 0.3
		for jn in AnatomyDB.JOINTS:
			if AnatomyDB.JOINTS[jn]["region"] == r:
				score -= float(p.stiffness.get(jn, 0.0)) * 0.5
		if score < worst:
			worst = score
			best = r
	var r := p.rehab(best, 20.0, 1.0)
	r["title"] = "Rehabilitation: " + region_label(best)
	r["lines"] = [str(r.get("msg", "")), "Strength %d%%" % int(float(p.strength_cap[best]) * 100.0)]
	r["log"] = bool(r.get("ok", false))
	return r

## Region (13-part) for a collider hit on an NPC at a world point.
static func region_at(npc: Node, collider: Node, point: Vector3) -> String:
	var bone := ""
	if collider is Hitbox:
		bone = (collider as Hitbox).bone
	elif collider is RagdollPart:
		bone = (collider as RagdollPart).bone
	if bone == "" or npc == null or not npc.get("rig"):
		return ""
	var rig = npc.rig
	var ly := -999.0
	if rig.bones.has(bone):
		ly = (rig.bones[bone] as Node3D).to_local(point).y / maxf(rig.hs, 0.1)
	return AnatomyDB.region_of_bone(bone, ly)

## Merge equipment into ItemDB's catalogue (called once at startup; ItemDB.ITEMS is const).
static func extra_items() -> Dictionary:
	return EQUIPMENT
