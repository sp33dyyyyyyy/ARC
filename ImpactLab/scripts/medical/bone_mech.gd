class_name BoneMech
extends RefCounted
## Bone mechanics for the patient simulation: independent physical properties for each bone,
## fracture types (partial, complete, spiral, compression, comminuted), fragment displacement
## that evolves over time inside an anatomical envelope, classification text, and healing stages.
##
## A fracture record (Patient.fx[bone_id]) is a plain Dictionary so it saves and loads as-is:
##   type      one of TYPES
##   pos       0..1 along the bone from the proximal end (spine: vertebral level)
##   tilt      cut-plane angle in degrees (spiral fractures are long oblique cuts)
##   az        azimuth of the cut plane in degrees
##   frags     number of main fragments (2 for simple fractures)
##   shards    extra loose fragments of a comminuted fracture [{t, off:[x,z], s, rot}]
##   open      bone has broken the skin
##   nat_*     where the muscle pull would take the fragments if nothing held them
##   disp, ang, twist, collapse   current fragment displacement (metres, degrees, 0..1)
##   aligned   reduced by a clinician; held / fixed   splint, cast or surgical fixation
##   load      accumulated stress on an unprotected partial fracture
## Fragments are not rigid bodies: they are driven by a clamped, damped spring so they can
## never explode, clip through the body or fly away.

const TYPES := ["partial", "complete", "spiral", "compression", "comminuted"]
const TYPE_NAMES := {
	"partial": "Partial (incomplete)",
	"complete": "Complete",
	"spiral": "Spiral",
	"compression": "Compression",
	"comminuted": "Comminuted",
}
## Severity grade that the older single-number system used (kept for pain, mobility and saves).
const GRADE := {"partial": 1, "complete": 2, "spiral": 2, "compression": 2, "comminuted": 3}
const TYPE_COLOURS := {
	"partial": Color(1.0, 0.85, 0.2),
	"complete": Color(1.0, 0.5, 0.1),
	"spiral": Color(0.95, 0.3, 0.95),
	"compression": Color(0.2, 0.85, 1.0),
	"comminuted": Color(1.0, 0.15, 0.2),
}

## class, breaking threshold (in the game's impact-damage units), stiffness (GPa, cortical bone
## about 17), relative density, cortical thickness as a fraction of the radius.
const TABLE := {
	"femur": ["long", 36.0, 17.0, 1.9, 0.38], "tibia": ["long", 30.0, 18.0, 1.9, 0.34], "humerus": ["long", 27.0, 17.0, 1.85, 0.34],
	"radius": ["long", 20.0, 16.0, 1.85, 0.3], "ulna": ["long", 21.0, 16.0, 1.85, 0.3], "fibula": ["long", 17.0, 15.0, 1.8, 0.28],
	"clavicle": ["long", 18.0, 14.0, 1.8, 0.32], "ribs": ["rib", 15.0, 11.0, 1.7, 0.2], "skull": ["flat", 32.0, 9.0, 1.9, 0.5],
	"mandible": ["flat", 22.0, 12.0, 1.9, 0.45], "cervical": ["vertebral", 20.0, 6.0, 1.5, 0.15], "thoracic": ["vertebral", 28.0, 7.0, 1.55, 0.15],
	"lumbar": ["vertebral", 26.0, 7.0, 1.55, 0.15], "sternum": ["flat", 24.0, 8.0, 1.6, 0.2], "scapula": ["flat", 26.0, 10.0, 1.7, 0.25],
	"pelvic": ["flat", 40.0, 10.0, 1.8, 0.4], "sacrum": ["flat", 34.0, 7.0, 1.6, 0.25], "hand": ["short", 16.0, 12.0, 1.7, 0.25],
	"foot": ["short", 22.0, 12.0, 1.75, 0.3], "patella": ["short", 24.0, 10.0, 1.7, 0.3],
}

static var _cache: Dictionary = {}
## Active fragments on screen across every inspected patient (for the fragment budget).
static var active_fragments := 0

## Bone pieces of a patient: [total, moving]. Moving = pieces of a displaced fracture that nothing holds.
static func fragment_count(p: Patient) -> Vector2i:
	var total := 0
	var moving := 0
	for b in p.fx:
		var fx: Dictionary = p.fx[b]
		var n := 1 if str(fx["type"]) == "partial" else int(fx["frags"])
		total += n
		if bool(p.displaced.get(b, false)) and not bool(fx.get("fixed", false)):
			moving += n
	return Vector2i(total, moving)

# ------------------------------------------------------------------ properties

static func props(bone_id: String) -> Dictionary:
	if _cache.has(bone_id):
		return _cache[bone_id]
	var key := bone_id
	for k in TABLE:
		if bone_id.begins_with(k):
			key = k
			break
	var row: Array = TABLE.get(key, ["short", 20.0, 10.0, 1.7, 0.25])
	var d := AnatomyDB.get_def(bone_id)
	var sz: Vector3 = d.get("size", Vector3(0.02, 0.1, 0.02))
	var shape := str(d.get("shape", "cap"))
	var length: float = sz.y if shape == "cap" else maxf(sz.x, maxf(sz.y, sz.z))
	var radius: float = sz.x if shape == "cap" else minf(sz.x, sz.z) * 0.5
	var out := {
		"id": bone_id, "name": d.get("name", bone_id), "class": row[0], "strength": row[1], "stiffness": row[2], "density": row[3],
		"cortex": row[4], "length": length, "radius": maxf(radius, 0.004), "shape": shape,
		"mass": PI * radius * radius * length * 1000.0 * float(row[3]) * 0.55 if shape == "cap" else length * radius * radius * 800.0,
	}
	_cache[bone_id] = out
	return out

static func is_long(bone_id: String) -> bool:
	return str(props(bone_id)["class"]) == "long"

# ------------------------------------------------------------------ creating fractures

## Rolls whether a hit breaks this bone and what kind of break it is. Returns "" for no fracture.
static func roll(p: Patient, bone_id: String, dmg: float, kind: String) -> String:
	if not bool(Settings.g("fx_enabled", true)):
		return ""
	var pr := props(bone_id)
	var sens := float(Settings.g("fx_sensitivity", 1.0))
	var ratio := dmg * sens / (float(pr["strength"]) * p.bone_quality)
	var chance := clampf((ratio - 0.55) / 1.2, 0.0, 1.0)
	if kind == "bullet":
		chance = maxf(chance, 0.18 if dmg > 25.0 else 0.0)
	if p.rng.randf() >= chance:
		return ""
	return pick_type(p, bone_id, ratio, kind)

static func pick_type(p: Patient, bone_id: String, ratio: float, kind: String) -> String:
	var cls := str(props(bone_id)["class"])
	var r := p.rng.randf()
	if kind == "bullet":
		if ratio >= 1.0 and cls != "rib":
			return "comminuted"
		return "partial" if r < 0.6 else "complete"
	if kind == "slash":
		return "partial"
	if cls == "vertebral":
		return "compression" if kind == "impact" or r < 0.6 else "partial"
	if cls == "rib":
		return "partial" if ratio < 1.0 else ("complete" if r < 0.7 else "comminuted")
	if cls == "flat":
		return "partial" if ratio < 1.0 else ("complete" if ratio < 1.8 else "comminuted")
	if cls == "short":
		return "compression" if kind == "impact" and r < 0.5 else ("partial" if ratio < 0.9 else "complete")
	# long bones
	if ratio < 0.85:
		return "partial"
	if kind == "impact" and r < 0.45:
		return "spiral"          # twisting falls
	if ratio > 1.8 or (ratio > 1.3 and r < 0.3):
		return "comminuted"
	return "complete"

## Builds the fracture record. `intensity` is the damage ratio (about 1 at the breaking threshold).
static func make(p: Patient, bone_id: String, type: String, intensity: float = 1.0, kind: String = "blunt") -> Dictionary:
	var pr := props(bone_id)
	var rng := p.rng
	var rad: float = pr["radius"]
	var len: float = pr["length"]
	var cls := str(pr["class"])
	var ds := float(Settings.g("fx_displacement", 1.0))
	var inten := clampf(intensity, 0.5, 3.0)
	var fx := {
		"type": type, "pos": rng.randf_range(0.3, 0.7), "tilt": rng.randf_range(8.0, 28.0), "az": rng.randf_range(0.0, 360.0),
		"frags": 2, "shards": [], "open": false, "aligned": false, "fixed": false, "load": 0.0, "t": 0.0,
		"disp": Vector3.ZERO, "ang": Vector2.ZERO, "twist": 0.0, "collapse": 0.0,
		"nat_disp": Vector3.ZERO, "nat_ang": Vector2.ZERO, "nat_twist": 0.0, "nat_collapse": 0.0, "held_disp": Vector3.ZERO,
	}
	if cls == "vertebral":
		fx["pos"] = rng.randf_range(0.1, 0.9)
	elif cls == "rib":
		fx["pos"] = rng.randf_range(0.3, 0.8)
	var shorten := 0.0
	match type:
		"partial":
			fx["tilt"] = rng.randf_range(0.0, 10.0)
			fx["nat_ang"] = Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5)) * ds
		"complete":
			fx["tilt"] = rng.randf_range(0.0, 35.0)
			fx["nat_disp"] = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized() * rad * (0.5 + 0.5 * inten) * ds
			shorten = rng.randf_range(0.004, 0.016) * len * 6.0 * (0.5 + 0.5 * inten)
			fx["nat_ang"] = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * (4.0 + 4.0 * inten) * ds
		"spiral":
			fx["tilt"] = rng.randf_range(58.0, 72.0)
			fx["nat_disp"] = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized() * rad * (0.3 + 0.3 * inten) * ds
			shorten = rng.randf_range(0.01, 0.035) * len * (0.5 + 0.5 * inten)
			fx["nat_twist"] = rng.randf_range(12.0, 30.0) * rng.randf_range(0.6, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0) * ds
			fx["nat_ang"] = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * 3.0 * ds
		"compression":
			fx["tilt"] = rng.randf_range(4.0, 14.0)
			fx["nat_collapse"] = clampf(rng.randf_range(0.14, 0.32) * inten, 0.1, 0.55) * ds
			fx["nat_ang"] = Vector2(rng.randf_range(4.0, 14.0) * (1.0 if rng.randf() < 0.8 else -1.0), rng.randf_range(-2.0, 2.0)) * ds
		"comminuted":
			fx["tilt"] = rng.randf_range(10.0, 40.0)
			var max_sh := clampi(int(Settings.g("fx_fragments", 5)), 1, 8)
			var n_shards := clampi(int(round(lerpf(1.0, float(max_sh), clampf(inten / 2.0, 0.2, 1.0) * rng.randf_range(0.7, 1.0)))), 1, max_sh)
			fx["frags"] = 2 + n_shards
			var sh: Array = []
			for k in n_shards:
				sh.append({"t": rng.randf_range(-0.04, 0.04) , "off": [rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)],
					"s": rng.randf_range(0.5, 1.0), "rot": rng.randf_range(0.0, 180.0)})
			fx["shards"] = sh
			fx["nat_disp"] = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized() * rad * (0.8 + 0.5 * inten) * ds
			shorten = rng.randf_range(0.012, 0.03) * len * (0.6 + 0.4 * inten) * 3.0
			fx["nat_ang"] = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * (7.0 + 5.0 * inten) * ds
	if cls == "flat" or cls == "short" or cls == "rib":
		# bones that are held by their neighbours barely displace
		fx["nat_disp"] = (fx["nat_disp"] as Vector3) * 0.35
		fx["nat_ang"] = (fx["nat_ang"] as Vector2) * 0.3
		shorten *= 0.1
	fx["nat_disp"] = Vector3((fx["nat_disp"] as Vector3).x, shorten * ds, (fx["nat_disp"] as Vector3).z)
	fx["open"] = bool(Settings.g("fx_open", true)) and (kind == "bullet" and type != "partial" or (type == "comminuted" and rng.randf() < 0.4))
	return fx

## Default fracture for the older "grade" API (scenarios, saves, tests).
static func type_for_grade(bone_id: String, grade: int) -> String:
	match clampi(grade, 1, 3):
		1: return "partial"
		3: return "comminuted"
	return "compression" if str(props(bone_id)["class"]) == "vertebral" else "complete"

# ------------------------------------------------------------------ mechanics

## Advances the fragment positions. `load` is 0..1 mechanical loading of the limb (weight bearing,
## use), `protected` is true when a splint, cast, collar or fixation holds the bone.
static func step(p: Patient, bone_id: String, fx: Dictionary, dt: float, load: float, protected: bool) -> void:
	var pr := props(bone_id)
	var rad: float = pr["radius"]
	var len: float = pr["length"]
	var heal := float(p.frac_progress.get(bone_id, 0.0))
	var callus := clampf(1.0 - heal * 1.6, 0.0, 1.0)          # callus holds the pieces after ~60 percent
	var nat_d: Vector3 = fx["nat_disp"]
	var nat_a: Vector2 = fx["nat_ang"]
	var tgt_d := nat_d * (0.3 + 0.7 * load) * callus
	var tgt_a := nat_a * (0.3 + 0.7 * load) * callus
	var tgt_t := float(fx["nat_twist"]) * (0.3 + 0.7 * load) * callus
	var tgt_c := float(fx["nat_collapse"]) * (0.5 + 0.5 * load) * callus
	var rate := 0.35
	if bool(fx.get("fixed", false)):
		tgt_d = Vector3.ZERO
		tgt_a = Vector2.ZERO
		tgt_t = 0.0
		tgt_c = minf(tgt_c, float(fx["collapse"]))
		rate = 2.0
	elif protected:
		# a splint or cast resists muscle pull: the fragments stay where the clinician left them
		if bool(fx.get("aligned", false)):
			tgt_d = fx["held_disp"]
			tgt_a = Vector2.ZERO
			tgt_t = 0.0
			tgt_c = minf(tgt_c, float(fx["collapse"]))
		else:
			tgt_d = tgt_d * 0.45
			tgt_a = tgt_a * 0.45
			tgt_t *= 0.45
		rate = 0.6
	var k := 1.0 - exp(-rate * minf(dt, 1.0))
	var d: Vector3 = (fx["disp"] as Vector3).lerp(tgt_d, k)
	var a: Vector2 = (fx["ang"] as Vector2).lerp(tgt_a, k)
	var tw := lerpf(float(fx["twist"]), tgt_t, k)
	var c := lerpf(float(fx["collapse"]), tgt_c, k)
	# soft-tissue envelope: the fragments can only go so far (no explosions, no clipping)
	var lat := Vector2(d.x, d.z)
	var lim := rad * 1.6
	if lat.length() > lim:
		lat = lat.normalized() * lim
	d = Vector3(lat.x, clampf(d.y, 0.0, len * 0.1), lat.y)
	a = Vector2(clampf(a.x, -24.0, 24.0), clampf(a.y, -24.0, 24.0))
	fx["disp"] = d
	fx["ang"] = a
	fx["twist"] = clampf(tw, -40.0, 40.0)
	fx["collapse"] = clampf(c, 0.0, 0.6)
	# an unprotected partial fracture that is loaded hard eventually completes
	if str(fx["type"]) == "partial" and not protected and load > 0.7 and heal < 0.4:
		fx["load"] = float(fx["load"]) + dt * load
		if float(fx["load"]) > 45.0 and p.frac_progress.get(bone_id, 0.0) < 0.4:
			p.complete_fracture(bone_id)
	p.displaced[bone_id] = is_displaced(bone_id, fx)

static func is_displaced(bone_id: String, fx: Dictionary) -> bool:
	var pr := props(bone_id)
	var d: Vector3 = fx["disp"]
	var a: Vector2 = fx["ang"]
	var lat := Vector2(d.x, d.z).length()
	return lat > float(pr["radius"]) * 0.45 or a.length() > 6.0 or absf(float(fx["twist"])) > 9.0 or d.y > float(pr["length"]) * 0.025 or float(fx["collapse"]) > 0.2

## Immediately aligns the fragments as far as a manual reduction can.
static func reduce(fx: Dictionary) -> void:
	fx["disp"] = (fx["disp"] as Vector3) * 0.08
	fx["ang"] = (fx["ang"] as Vector2) * 0.1
	fx["twist"] = float(fx["twist"]) * 0.1
	if str(fx["type"]) == "compression":
		fx["collapse"] = float(fx["collapse"]) * 0.7
	fx["held_disp"] = fx["disp"]
	fx["aligned"] = true

## Visual / functional deformity of a limb segment from a displaced long-bone fracture:
## returns the bend (degrees about X and Z) and the pivot position along the bone (0..1).
static func deformity(fx: Dictionary) -> Dictionary:
	var a: Vector2 = fx["ang"]
	var d: Vector3 = fx["disp"]
	var pr_scale := 1.6   # exaggerated slightly so a real displacement reads on a character at normal distance
	var bend := a * pr_scale
	# lateral displacement adds a small visible offset angle
	bend += Vector2(d.z, -d.x) * 30.0
	if str(fx["type"]) == "comminuted":
		bend *= 1.2
	return {"bend": bend, "twist": float(fx["twist"]), "short": d.y, "pos": float(fx["pos"])}

# ------------------------------------------------------------------ classification

static func stage(progress: float) -> String:
	if progress < 0.12:
		return "Inflammatory (haematoma)"
	if progress < 0.5:
		return "Soft callus"
	if progress < 0.85:
		return "Hard callus"
	return "Remodelling"

static func location(bone_id: String, pos: float) -> String:
	var cls := str(props(bone_id)["class"])
	if cls == "vertebral":
		if bone_id.begins_with("cervical"):
			return "C%d" % (1 + clampi(int(pos * 7.0), 0, 6))
		if bone_id.begins_with("thoracic"):
			return "T%d" % (1 + clampi(int(pos * 12.0), 0, 11))
		return "L%d" % (1 + clampi(int(pos * 5.0), 0, 4))
	if cls == "long":
		if pos < 0.25:
			return "proximal third"
		if pos > 0.75:
			return "distal third"
		return "mid-shaft"
	if bone_id.begins_with("ribs"):
		return "ribs %d-%d" % [2 + int(pos * 5.0), 4 + int(pos * 5.0)]
	return "central"

## Full text description for the chart and the X-ray tool.
static func classify(p: Patient, bone_id: String) -> Dictionary:
	if not p.fx.has(bone_id):
		return {}
	var fx: Dictionary = p.fx[bone_id]
	var pr := props(bone_id)
	var type := str(fx["type"])
	var d: Vector3 = fx["disp"]
	var lat_mm := Vector2(d.x, d.z).length() * 1000.0
	var short_mm := d.y * 1000.0
	var ang := (fx["ang"] as Vector2).length()
	var prog := float(p.frac_progress.get(bone_id, 0.0))
	var disp := bool(p.displaced.get(bone_id, false))
	var fixation := "fixed with plate and screws" if bool(fx.get("fixed", false)) else ("held in a cast" if p.cast.get(AnatomyDB.get_def(bone_id).get("region", ""), false) else ("splinted" if p.splint.get(AnatomyDB.get_def(bone_id).get("region", ""), false) else "unprotected"))
	var title := "%s fracture, %s (%s)" % [str(TYPE_NAMES[type]).split(" ")[0], str(pr["name"]).to_lower(), location(bone_id, float(fx["pos"]))]
	var lines: Array = []
	lines.append("%s%s" % ["Open " if bool(fx["open"]) else "Closed ", "displaced" if disp else "aligned"])
	if lat_mm > 0.5 or short_mm > 0.5 or ang > 1.0:
		lines.append("Offset %.0f mm, shortening %.0f mm, angulation %.0f deg%s" % [lat_mm, short_mm, ang, (", rotation %.0f deg" % absf(float(fx["twist"]))) if absf(float(fx["twist"])) > 2.0 else ""])
	if type == "compression":
		lines.append("Height loss %d percent" % int(round(float(fx["collapse"]) * 100.0)))
	if type == "comminuted":
		lines.append("%d fragments" % int(fx["frags"]))
	lines.append("Stability: %s" % fixation)
	lines.append("Healing: %s (%d%%)" % [stage(prog), int(round(prog * 100.0))])
	return {"title": title, "type": type, "bone": bone_id, "displaced": disp, "open": bool(fx["open"]), "lines": lines,
		"lateral_mm": lat_mm, "shortening_mm": short_mm, "angulation": ang, "progress": prog, "colour": TYPE_COLOURS[type]}
