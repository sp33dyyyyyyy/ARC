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

static var _catalogue: Array = []
static var _by_id: Dictionary = {}

## Every spawnable item, derived from the data files (timber grades x nominal sizes, sheets x thicknesses).
static func catalogue() -> Array:
	if _catalogue.is_empty():
		_build_catalogue()
	return _catalogue

static func catalogue_entry(id: String) -> Dictionary:
	catalogue()
	return _by_id.get(id, {})

static func _build_catalogue() -> void:
	_load()
	for grade in _cache.get("timber_grades", {}):
		for nominal in _cache["timber_grades"][grade]["sizes_mm"]:
			var tw := timber_actual_mm(grade, nominal)
			var id := "timber:%s:%s" % [grade, nominal]
			_add({
				"id": id, "kind": "timber", "category": "Timber", "grade": grade, "nominal": nominal,
				"name": "%s %s (%d x %d mm)" % [grade.to_upper(), nominal, int(tw.x), int(tw.y)],
				"material": timber_material(grade), "default_length_mm": 2400.0,
				"size_text": "%d x %d mm section, nominal %s" % [int(tw.x), int(tw.y), nominal]})
	for sheet_id in _cache.get("sheets", {}):
		var sz := sheet_size_mm(sheet_id)
		for t in sheet_thicknesses(sheet_id):
			_add({
				"id": "sheet:%s:%d" % [sheet_id, t], "kind": "sheet", "category": "Sheet materials",
				"sheet_id": sheet_id, "thickness_mm": float(t),
				"name": "%s %d mm (%d x %d)" % [_cache["sheets"][sheet_id]["name"], t, int(sz.x), int(sz.y)],
				"material": sheet_material(sheet_id), "default_length_mm": sz.x,
				"size_text": "%d x %d x %d mm" % [int(sz.x), int(sz.y), t]})
	_add_tools()
	_add_fasteners()

static func fastener_defs() -> Array:
	_load()
	return _cache.get("fasteners", [])

static func tool_def(tool_id: String) -> Dictionary:
	_load()
	for t in _cache.get("tools", []):
		if t["id"] == tool_id:
			return t
	return {}

static func _add_tools() -> void:
	for t in _cache.get("tools", []):
		_add({"id": "tool:" + t["id"], "kind": "tool", "category": t.get("category", "Tools"), "tool_id": t["id"],
			"name": t["name"], "material": "", "default_length_mm": 0.0, "spacing_m": float(t.get("spacing_m", 0.35)), "ground": bool(t.get("ground", false)),
			"size_text": t["size_text"], "description": t["description"], "mass_kg": float(t["mass_kg"]), "stack": bool(t.get("stack", false))})

static func _add_fasteners() -> void:
	for f in _cache.get("fasteners", []):
		var verb := "Drive with the claw hammer. Pull with the claw."
		if f["kind"] == "screw":
			verb = "Pick up with the screwdriver tip and twist in."
			if f.get("needs_power", false):
				verb = "A hex-head lag screw for joining thick timber. Drill a pilot hole (about half its thickness), then drive it with the impact driver or a drill fitted with the hex socket bit; a hand screwdriver cannot turn it."
		elif f["kind"] == "bolt":
			verb = "A hex-head through-bolt. Drill a clearance hole through the pieces (the bolt's size, up to 2.5 mm wider), push the bolt in and it slides through, then fit a washer and a nut on the end and tighten with the ratchet or spanner. Pick a bolt long enough to show the nut."
		_add({"id": "fastener:" + f["id"], "kind": "fastener", "category": "Fasteners", "fastener_id": f["id"],
			"name": f["name"], "material": "steel", "default_length_mm": 0.0, "spacing_m": 0.04, "ground": false,
			"size_text": "%d mm long, %.1f mm thick, %.1f g" % [int(f["length_mm"]), float(f["diameter_mm"]), float(f["mass_g"])],
			"description": "%s Holds %d N across the grain and %d N along it in good timber (game values)." % [verb, int(f["shear_n"]), int(f["withdrawal_n"])],
			"mass_kg": float(f["mass_g"]) / 1000.0})

static func _add(entry: Dictionary) -> void:
	_catalogue.append(entry)
	_by_id[entry["id"]] = entry
