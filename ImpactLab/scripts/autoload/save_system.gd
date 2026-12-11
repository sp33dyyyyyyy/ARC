extends Node
## Local save slots (JSON in user://saves). No account or connection needed.
## Saves props, NPC placements and condition, ropes, blood decals, hotbar
## layout, player position and sandbox settings (gravity, time scale).

const DIR := "user://saves"
const SLOTS := 6
const VERSION := 1

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)

func slot_path(i: int) -> String:
	return "%s/slot_%d.json" % [DIR, i]

func slot_info(i: int) -> Dictionary:
	var p := slot_path(i)
	if not FileAccess.file_exists(p):
		return {}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return {"name": "Damaged save", "date": "", "props": 0, "npcs": 0, "broken": true}
	return {"name": d.get("name", "Slot %d" % i), "date": d.get("date", ""), "props": d.get("props", []).size(), "npcs": d.get("npcs", []).size()}

func save_slot(i: int, name: String = "") -> bool:
	var d := {
		"version": VERSION,
		"name": name if name != "" else "Sandbox %d" % i,
		"date": Time.get_datetime_string_from_system(false, true),
		"gravity": Game.gravity,
		"time_scale": Game.time_scale,
		"hotbar": Game.hotbar.duplicate(),
		"hotbar_index": Game.hotbar_index,
		"props": [],
		"ropes": [],
		"npcs": [],
		"blood": [],
		"player": {},
	}
	for c in Game.props_root.get_children():
		if c.is_queued_for_deletion():
			continue
		if c is Prop:
			d["props"].append({"id": c.item_id, "xf": _xf_to_arr(c.global_transform), "frozen": c.freeze and not c.has_meta("fz")})
		elif c is Rope:
			d["ropes"].append(c.serialize())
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
	Game.say("Saved to slot %d" % i)
	return true

func load_slot(i: int) -> bool:
	var p := slot_path(i)
	if not FileAccess.file_exists(p):
		Game.say("Slot %d is empty" % i)
		return false
	var f := FileAccess.open(p, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		Game.say("Save in slot %d is damaged" % i)
		return false
	Game.reset_environment()
	# Spawn on the next frame so the reset's queue_free calls have finished.
	await get_tree().process_frame
	await get_tree().physics_frame
	Game.set_gravity(float(d.get("gravity", Game.DEFAULT_GRAVITY)))
	Game.set_time_scale(float(d.get("time_scale", 1.0)))
	var hb: Array = d.get("hotbar", [])
	if not hb.is_empty():
		Game.hotbar.clear()
		for id in hb:
			if not ItemDB.get_def(str(id)).is_empty():
				Game.hotbar.append(str(id))
		Game.hotbar_index = clampi(int(d.get("hotbar_index", 0)), 0, maxi(Game.hotbar.size() - 1, 0))
		Game.hotbar_changed.emit()
	for pd in d.get("props", []):
		var node := Game.spawn(str(pd["id"]), _arr_to_xf(pd["xf"]), false)
		if node and pd.get("frozen", false) and node is RigidBody3D:
			node.freeze = true
	for rd in d.get("ropes", []):
		var r := Rope.from_data(rd)
		if r:
			Game.props_root.add_child(r)
	for nd in d.get("npcs", []):
		var npc := Npc.create(str(nd.get("kind", "neutral")), Npc.app_from_json(nd.get("app", {})))
		Game.npcs_root.add_child(npc)
		npc.deserialize(nd)
	if Game.blood:
		Game.blood.deserialize(d.get("blood", []))
	if Game.player and Game.player.has_method("deserialize"):
		Game.player.deserialize(d.get("player", {}))
	Game._emit_npc_count()
	Game.say("Loaded slot %d" % i)
	return true

func delete_slot(i: int) -> void:
	var p := slot_path(i)
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)
		Game.say("Slot %d reset" % i)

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
