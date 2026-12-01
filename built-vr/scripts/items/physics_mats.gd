class_name PhysicsMats
extends RefCounted
## One shared physics material per kind of stuff: how grippy it is, how much it bounces, whether it soaks up an
## impact. Friction comes from data/materials.json; bounce and "absorbent" are here. Soft insulation does not bounce
## at all, steel rings and bounces a little.

const BOUNCE := {"c16": 0.0, "c24": 0.0, "cls": 0.0, "plywood": 0.0, "osb": 0.0, "mdf": 0.0, "steel": 0.02, "galv_steel": 0.02,
	"plasterboard": 0.0, "tile": 0.0, "felt": 0.0, "wool": 0.0, "pir": 0.0}      # (nothing bounces: a dropped board lands and stays)
const ROUGH := ["wool", "pir", "felt", "osb"]       # grips like sandpaper against anything
const ABSORBENT := ["wool", "pir", "felt", "plasterboard"]    # deadens an impact

static var _cache := {}

## `friction_scale` lets a caller make a piece slide a little easier (timber on grass).
static func for_material(material_id: String, friction_scale := 1.0) -> PhysicsMaterial:
	var key := "%s|%.2f" % [material_id, friction_scale]
	if _cache.has(key):
		return _cache[key]
	var m := MaterialDB.get_material(material_id)
	var pm := PhysicsMaterial.new()
	# one coefficient has to do for both gripping and sliding: weight it towards static so things stay put, but let the
	# dynamic figure pull it down a little (timber slides a bit more freely than it grips)
	var stat := float(m.get("friction_static", 0.5))
	pm.friction = lerpf(stat, float(m.get("friction_dynamic", stat)), 0.35) * friction_scale
	pm.bounce = float(BOUNCE.get(material_id, 0.0))
	pm.rough = material_id in ROUGH
	pm.absorbent = material_id in ABSORBENT
	_cache[key] = pm
	return pm
