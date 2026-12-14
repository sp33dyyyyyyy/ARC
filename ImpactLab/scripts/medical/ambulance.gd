class_name Ambulance
extends RefCounted
## "Call an ambulance": after a delay (setting `ambulance_eta`, default 60 s) two paramedics
## walk in from the edge of the area and treat whoever is worst. Paramedics are NPCs with the
## `medic` flag: they are not frightened off, they check arrests first, shock a shockable
## rhythm, give epinephrine for a flat line, then do CPR; they bandage and drip the rest.
## Fictional. There is no vehicle: they simply arrive.

static var pending := 0               # calls waiting to arrive (tests read this)
static var arrived: Array = []        # the paramedics from the latest call

static func eta() -> float:
	return float(Settings.g("ambulance_eta", 60.0))

## Calls for help from `pos`. Returns the delay in seconds, or -1 when one is already on the way.
static func call_for_help(pos: Vector3) -> float:
	if pending > 0:
		Game.say("An ambulance is already on its way")
		return -1.0
	var t := eta()
	pending += 1
	Game.say("Ambulance called. Paramedics in about %d s" % int(t))
	Game.get_tree().create_timer(t, false).timeout.connect(func(): _arrive(pos))
	return t

static func _arrive(pos: Vector3) -> void:
	pending = maxi(0, pending - 1)
	arrived.clear()
	if Game.npcs_root == null:
		return
	var spots := _entry_points(pos, 2)
	for i in spots.size():
		if Game.npc_count() >= int(Settings.g("max_npcs", 10)) + 2:
			break
		var app := {"female": i == 1, "skin": Color(0.87, 0.68, 0.55) if i == 0 else Color(0.55, 0.38, 0.26), "shirt": Color(0.1, 0.55, 0.3), "pants": Color(0.1, 0.12, 0.16),
			"hair": Color(0.1, 0.07, 0.05), "height": 1.0, "build": 1.0, "girth": 1.0, "limb": 1.0, "head": 1.0, "hair_style": "short", "hat": "cap", "glasses": false, "beard": false,
			"name": "Paramedic %d" % (i + 1), "f0": 210.0 if i == 1 else 115.0, "medic": true, "body_type": "average"}
		var n := Npc.create("neutral", app)
		Game.npcs_root.add_child(n)
		n.global_position = spots[i]
		n.medic = true
		arrived.append(n)
	Game.say("The paramedics have arrived")
	Sfx.play3d("door_slide", pos, -10.0, 1.0)

## Two floor points 8 to 16 m from the caller, clear of walls (a ray to the caller is checked).
static func _entry_points(pos: Vector3, count: int) -> Array:
	var out: Array = []
	var space := Game.get_tree().root.get_world_3d().direct_space_state
	var base := randf() * TAU
	for k in 16:
		if out.size() >= count:
			break
		var a := base + k * TAU / 16.0
		var d := 9.0 + float(k % 3) * 3.0
		var p := pos + Vector3(cos(a) * d, 0.0, sin(a) * d)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3.0, 0), p + Vector3(0, -3.0, 0), Layers.CHAR_WORLD)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var col: Object = hit["collider"]
		if col is Node and (col as Node).is_in_group("glass_window"):
			continue
		var floor_pt: Vector3 = hit["position"] + Vector3(0, 0.1, 0)
		if absf(floor_pt.y - pos.y) > 1.2:
			continue
		var wall := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 1.0, 0), floor_pt + Vector3(0, 1.0, 0), Layers.WORLD_ALL)
		if not space.intersect_ray(wall).is_empty():
			continue
		out.append(floor_pt)
	if out.size() < count:
		for i in count - out.size():
			out.append(pos + Vector3(3.0 + i * 1.5, 0.1, 3.0))
	return out
