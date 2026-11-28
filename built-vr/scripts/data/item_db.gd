class_name ItemDB
extends RefCounted
## Catalogue lookups (timber grades, sheets) from res://data/items.json.

const PATH := "res://data/items.json"
static var _cache: Dictionary = {}
static var _loaded := false

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("ItemDB: cannot open " + PATH)
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_cache = parsed

## Actual finished size (thickness_mm, width_mm) for a nominal size such as "4x2"; ZERO if unknown.
static func timber_actual_mm(grade: String, nominal: String) -> Vector2:
	_load()
	var sizes: Dictionary = _cache.get("timber_grades", {}).get(grade, {}).get("sizes_mm", {})
	if not sizes.has(nominal):
		return Vector2.ZERO
	return Vector2(sizes[nominal][0], sizes[nominal][1])

## Mass in kg of a solid block of `material_id` with the given size in millimetres. 0 if unknown.
static func piece_mass_kg(material_id: String, size_mm: Vector3) -> float:
	var m := MaterialDB.get_material(material_id)
	if m.is_empty():
		return 0.0
	var volume_m3 := (size_mm.x / 1000.0) * (size_mm.y / 1000.0) * (size_mm.z / 1000.0)
	return float(m["density_kg_m3"]) * volume_m3

static func sheet_thicknesses(sheet_id: String) -> Array:
	_load()
	var out: Array = []
	for t in _cache.get("sheets", {}).get(sheet_id, {}).get("thicknesses_mm", []):
		out.append(int(t))
	return out

static func timber_material(grade: String) -> String:
	_load()
	return _cache.get("timber_grades", {}).get(grade, {}).get("material", "")

static func sheet_material(sheet_id: String) -> String:
	_load()
	return _cache.get("sheets", {}).get(sheet_id, {}).get("material", "")

static func sheet_size_mm(sheet_id: String) -> Vector2:
	_load()
	var sz = _cache.get("sheets", {}).get(sheet_id, {}).get("size_mm", [])
	return Vector2(sz[0], sz[1]) if sz.size() == 2 else Vector2.ZERO
