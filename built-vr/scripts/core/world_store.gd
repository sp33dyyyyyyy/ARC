class_name WorldStore
extends RefCounted
## Where saved worlds live: three slots you save to by hand, and three rolling autosaves (the newest is "auto1").
## Files are compressed and sit in user://worlds/.

const DIR := "user://worlds"
const SLOTS := ["slot1", "slot2", "slot3"]
const AUTOS := ["auto1", "auto2", "auto3"]

static var dir := DIR          # (the tests point this somewhere else)

static func _path(name: String) -> String:
	return "%s/%s.world" % [dir, name]

static func label(name: String) -> String:
	if name.begins_with("slot"):
		return "Slot " + name.substr(4)
	if name.begins_with("auto"):
		return "Autosave " + name.substr(4)
	return name

static func save(name: String, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var f := FileAccess.open_compressed(_path(name), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	f.store_var(data, false)
	f.close()
	return true

static func load_world(name: String) -> Dictionary:
	if not FileAccess.file_exists(_path(name)):
		return {}
	var f := FileAccess.open_compressed(_path(name), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var v = f.get_var(false)
	f.close()
	return v if v is Dictionary and (v as Dictionary).has("pieces") else {}

static func exists(name: String) -> bool:
	return FileAccess.file_exists(_path(name))

static func delete(name: String) -> void:
	if exists(name):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path(name)))

## Short facts about a saved world, or {} when the slot is empty or unreadable.
static func info(name: String) -> Dictionary:
	var d := load_world(name)
	if d.is_empty():
		return {}
	return {"time": float(d.get("time", 0.0)), "pieces": (d["pieces"] as Array).size(), "fasteners": (d["fasteners"] as Array).size()}

## Saves as the newest autosave and moves the older ones down one (the oldest is dropped).
static func save_auto(data: Dictionary) -> bool:
	for i in range(AUTOS.size() - 1, 0, -1):
		var older: String = AUTOS[i]
		var newer: String = AUTOS[i - 1]
		if exists(newer):
			delete(older)
			DirAccess.rename_absolute(ProjectSettings.globalize_path(_path(newer)), ProjectSettings.globalize_path(_path(older)))
	return save(AUTOS[0], data)

## "3 min ago", "2 h ago", "yesterday".
static func ago(unix: float) -> String:
	var s := maxf(Time.get_unix_time_from_system() - unix, 0.0)
	if s < 90.0:
		return "just now"
	if s < 3600.0:
		return "%d min ago" % roundi(s / 60.0)
	if s < 86400.0:
		return "%d h ago" % roundi(s / 3600.0)
	return "%d days ago" % roundi(s / 86400.0)

static func summary(name: String) -> String:
	var i := info(name)
	if i.is_empty():
		return "empty"
	return "%d pieces, %d nails and screws, %s" % [i["pieces"], i["fasteners"], ago(float(i["time"]))]
