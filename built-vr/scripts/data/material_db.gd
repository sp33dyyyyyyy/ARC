class_name MaterialDB
extends RefCounted
## Read-only material property lookup, loaded once from res://data/materials.json.

const PATH := "res://data/materials.json"
static var _cache: Dictionary = {}
static var _loaded := false

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("MaterialDB: cannot open " + PATH)
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_cache = parsed

static func get_material(id: String) -> Dictionary:
	_load()
	return _cache.get(id, {})
