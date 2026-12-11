extends Node
## Local save slots (JSON in user://saves, plus a small screenshot per slot).
## Saves props, NPC placements and condition, ropes, blood decals, hotbar, player,
## sandbox environment (gravity, time scale, time of day, light level).
## Version 2 targets the concrete sandbox map. Version 1 saves (old test facility)
## are migrated on load: everything is moved into the new plaza and lifted slightly so
## nothing starts inside a wall.

const DIR := "user://saves"
const SLOTS := 6
const VERSION := 2
const MIGRATE_OFFSET := Vector3(0, 0.6, 14.0)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)

func slot_path(i: int) -> String:
	return "%s/slot_%d.json" % [DIR, i]

func thumb_path(i: int) -> String:
	return "%s/slot_%d.png" % [DIR, i]

func _read(i: int) -> Variant:
	var p := slot_path(i)
	if not FileAccess.file_exists(p):
		return null
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())

func slot_info(i: int) -> Dictionary:
	if not FileAccess.file_exists(slot_path(i)):
		return {}
	var d = _read(i)
	if typeof(d) != TYPE_DICTIONARY:
		return {"name": "Damaged save", "date": "", "props": 0, "npcs": 0, "broken": true}
	return {"name": d.get("name", "Slot %d" % i), "date": d.get("date", ""), "props": d.get("props", []).size() + d.get("ropes", []).size(),
		"npcs": d.get("npcs", []).size(), "version": int(d.get("version", 1)), "has_thumb": FileAccess.file_exists(thumb_path(i))}

func thumbnail(i: int) -> Texture2D:
	if not FileAccess.file_exists(thumb_path(i)):
		return null
	var img := Image.load_from_file(thumb_path(i))
	return ImageTexture.create_from_image(img) if img else null

# ------------------------------------------------------------------ object (de)serialisation, shared with undo

static func serialize_node(c: Node) -> Dictionary:
	if c is Prop:
		return {"t": "prop", "id": c.item_id, "xf": _xf_to_arr(c.global_transform), "frozen": c.freeze and not c.has_meta("fz")}
	if c is RangeTarget and c.item_id != "":
		return {"t": "prop", "id": c.item_id, "xf": _xf_to_arr(c.global_transform), "frozen": false}
	if c is Rope:
		return {"t": "rope", "d": c.serialize()}
	if c.is_in_group("npc") and c.has_method("serialize"):
		return {"t": "npc", "d": c.serialize()}
	return {}

static func restore_node(d: Dictionary) -> Node3D:
	match str(d.get("t", "")):
		"prop":
			var node := Game.spawn(str(d["id"]), _arr_to_xf(d["xf"]), false)
			if node and d.get("frozen", false) and node is RigidBody3D:
				(node as RigidBody3D).freeze = true
			return node
		"rope":
			var r := Rope.from_data(d["d"])
			if r:
				Game.props_root.add_child(r)
			return r
		"npc":
			var nd: Dictionary = d["d"]
			var npc := Npc.create(str(nd.get("kind", "neutral")), Npc.app_from_json(nd.get("app", {})))
			Game.npcs_root.add_child(npc)
			npc.deserialize(nd)
			return npc
	return null

static func shift_entry(e: Dictionary, off: Vector3) -> void:
	match str(e.get("t", "")):
		"prop":
			var a: Array = e["xf"]
			if a.size() >= 12:
				a[9] += off.x
				a[10] += off.y
				a[11] += off.z
		"rope":
			var rd: Dictionary = e["d"]
			rd["a"] = a3(v3(rd.get("a")) + off)
			rd["b"] = a3(v3(rd.get("b")) + off)
		"npc":
			var nd: Dictionary = e["d"]
			nd["pos"] = a3(v3(nd.get("pos")) + off)

# ------------------------------------------------------------------ save / load

func save_slot(i: int, name: String = "") -> bool:
	var old_name := ""
	var od = _read(i)
	if typeof(od) == TYPE_DICTIONARY:
		old_name = str(od.get("name", ""))
	var d := {
		"version": VERSION,
		"name": name if name != "" else (old_name if old_name != "" else "Sandbox %d" % i),
		"date": Time.get_datetime_string_from_system(false, true),
		"gravity": Game.gravity,
		"time_scale": Game.time_scale,
		"hotbar": Game.hotbar.duplicate(),
		"hotbar_index": Game.hotbar_index,
		"env": {"time_of_day": float(Settings.g("time_of_day", 14.0)), "indoor_light": float(Settings.g("indoor_light", 1.0))},
		"props": [],
		"ropes": [],
		"npcs": [],
		"blood": [],
		"player": {},
	}
	for c in Game.props_root.get_children():
		if c.is_queued_for_deletion():
			continue
		var e := serialize_node(c)
		if e.is_empty():
			continue
		if e["t"] == "prop":
			d["props"].append({"id": e["id"], "xf": e["xf"], "frozen": e["frozen"]})
		elif e["t"] == "rope":
			d["ropes"].append(e["d"])
	for n in Game.npcs_root.get_children():
		if n.is_queued_for_deletion():
			continue
		if n.has_method("serialize"):
			d["npcs"].append(n.serialize())
	if Game.blood:
		d["blood"] = Game.blood.serialize()
	if Game.player and Game.player.has_method("serialize"):
		d["player"] = Game.player.serialize()
	var f := FileAccess.open(slot_path(i), FileAccess.WRITE)
	if f == null:
		Game.say("Couldn't write save file (error %d)" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	if Game.world_shot:
		Game.world_shot.save_png(thumb_path(i))
	Game.say("Saved to slot %d" % i)
	return true

func load_slot(i: int) -> bool:
	var d = _read(i)
	if d == null:
		Game.say("Slot %d is empty" % i)
		return false
	if typeof(d) != TYPE_DICTIONARY:
		Game.say("Save in slot %d is damaged" % i)
		return false
	var ver := int(d.get("version", 1))
	Game.reset_environment(false)
	# Spawn on the next frame so the reset's queue_free calls have finished.
	await get_tree().process_frame
	await get_tree().physics_frame
	var off := MIGRATE_OFFSET if ver < 2 else Vector3.ZERO
	Game.set_gravity(float(d.get("gravity", Game.DEFAULT_GRAVITY)))
	Game.set_time_scale(float(d.get("time_scale", 1.0)))
	var env: Dictionary = d.get("env", {})
	if not env.is_empty():
		Settings.set_value("time_of_day", float(env.get("time_of_day", 14.0)))
		Settings.set_value("indoor_light", float(env.get("indoor_light", 1.0)))
		if Game.facility:
			Game.facility.set_time_of_day(float(env.get("time_of_day", 14.0)))
			Game.facility.set_light_level(float(env.get("indoor_light", 1.0)))
	var hb: Array = d.get("hotbar", [])
	if not hb.is_empty():
		Game.hotbar.clear()
		for id in hb:
			if not ItemDB.get_def(str(id)).is_empty():
				Game.hotbar.append(str(id))
		if Game.hotbar.is_empty():
			Game.hotbar.append("pistol")
		Game.hotbar_index = clampi(int(d.get("hotbar_index", 0)), 0, maxi(Game.hotbar.size() - 1, 0))
		Game.hotbar_changed.emit()
	for pd in d.get("props", []):
		var e := {"t": "prop", "id": pd.get("id", ""), "xf": pd.get("xf", []), "frozen": pd.get("frozen", false)}
		if off != Vector3.ZERO:
			shift_entry(e, off)
		restore_node(e)
	for rd in d.get("ropes", []):
		var e := {"t": "rope", "d": rd}
		if off != Vector3.ZERO:
			shift_entry(e, off)
		restore_node(e)
	for nd in d.get("npcs", []):
		var e := {"t": "npc", "d": nd}
		if off != Vector3.ZERO:
			shift_entry(e, off)
		restore_node(e)
	if Game.blood and ver >= 2:
		Game.blood.deserialize(d.get("blood", []))
	if Game.player and Game.player.has_method("deserialize"):
		var pdat: Dictionary = d.get("player", {})
		if ver < 2 and not pdat.is_empty():
			pdat["pos"] = a3(v3(pdat.get("pos")) + off)
		Game.player.deserialize(pdat)
	Game._emit_npc_count()
	Game.undo_stack.clear()
	Game.undo_changed.emit()
	Game.say("Loaded slot %d%s" % [i, " (moved from the old map)" if ver < 2 else ""])
	return true

func delete_slot(i: int) -> void:
	for p in [slot_path(i), thumb_path(i)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	Game.say("Slot %d cleared" % i)

func rename_slot(i: int, name: String) -> void:
	var d = _read(i)
	if typeof(d) != TYPE_DICTIONARY:
		return
	d["name"] = name.strip_edges().substr(0, 28)
	var f := FileAccess.open(slot_path(i), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))

func copy_slot(from_i: int, to_i: int) -> void:
	if not FileAccess.file_exists(slot_path(from_i)):
		return
	DirAccess.copy_absolute(slot_path(from_i), slot_path(to_i))
	if FileAccess.file_exists(thumb_path(from_i)):
		DirAccess.copy_absolute(thumb_path(from_i), thumb_path(to_i))
	Game.say("Copied slot %d to slot %d" % [from_i, to_i])

func delete_all() -> void:
	for i in range(1, SLOTS + 1):
		delete_slot(i)

static func _xf_to_arr(t: Transform3D) -> Array:
	var b := t.basis
	return [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, t.origin.x, t.origin.y, t.origin.z]

static func _arr_to_xf(a: Array) -> Transform3D:
	if a.size() < 12:
		return Transform3D.IDENTITY
	var b := Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8]))
	return Transform3D(b.orthonormalized(), Vector3(a[9], a[10], a[11]))

static func v3(a: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if typeof(a) == TYPE_ARRAY and a.size() >= 3:
		return Vector3(a[0], a[1], a[2])
	return fallback

static func a3(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
