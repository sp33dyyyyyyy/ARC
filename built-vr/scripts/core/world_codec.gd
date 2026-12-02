class_name WorldCodec
extends RefCounted
## Turns the pieces in the world into plain data and back: used to save and load worlds, and to send a cut piece to
## the other headsets online.
##  - a piece straight from the tablet is stored as its recipe (which item, how long) and made again;
##  - a piece that has been cut is stored as its solid (the faces of the wood), so any shape survives;
##  - on either: where it is, sanding, rough cut edges, pencil marks, saw blade wear;
##  - nails, screws and bolts: which piece, where they went in, how deep, bent or not, and which second piece they reach.
## Not saved: loose nuts and washers, ropes' bends, clamps and scaffold locks, concrete in a mould, and what a tool is
## doing right now.

const VERSION := 1

# ------------------------------------------------------------------ solids
static func solid_to_data(s: ConvexSolid) -> Dictionary:
	if s is CompoundSolid:
		var list: Array = []
		for part in (s as CompoundSolid).parts:
			list.append(solid_to_data(part))
		return {"c": list}
	var faces: Array = []
	for f in s.faces:
		faces.append((f as PackedVector3Array).duplicate())
	return {"f": faces, "k": s.cut_flags.duplicate()}

static func solid_from_data(d: Dictionary) -> ConvexSolid:
	if d.has("c"):
		var parts: Array = []
		for e in d["c"]:
			parts.append(solid_from_data(e))
		return CompoundSolid.from_parts(parts)
	var s := ConvexSolid.new()
	for f in d["f"]:
		s.faces.append((f as PackedVector3Array).duplicate())
	for k in d["k"]:
		s.cut_flags.append(bool(k))
	return s

# ------------------------------------------------------------------ one piece
static func _pack_xf(xf: Transform3D) -> Array:
	return [xf.origin, xf.basis.get_rotation_quaternion()]

static func _unpack_xf(a: Array) -> Transform3D:
	return Transform3D(Basis(a[1] as Quaternion), a[0] as Vector3)

## What is needed to make this piece again, or {} when it cannot be stored (a loose nut, a winch hook...).
## Positions are relative to `parent`.
static func piece_data(g: Grabbable, parent: Node3D) -> Dictionary:
	if not is_instance_valid(g) or not g.is_inside_tree():
		return {}
	var d := {}
	if g.has_meta("solid"):
		d["solid"] = solid_to_data(g.get_meta("solid"))
		d["mat"] = String(g.get_meta("material_id", ""))
	elif g.has_meta("net_recipe"):
		d["recipe"] = (g.get_meta("net_recipe") as Dictionary).duplicate()
	else:
		return {}
	d["xf"] = _pack_xf(parent.global_transform.affine_inverse() * g.global_transform)
	d["anchored"] = g.anchored
	if g.has_meta("smoothness"):
		d["smooth"] = float(g.get_meta("smoothness"))
	if g.has_meta("ragged"):
		d["ragged"] = float(g.get_meta("ragged"))
	if g.has_meta("marks"):
		var marks: Array = []
		for stroke in g.get_meta("marks"):
			marks.append((stroke as PackedVector3Array).duplicate())
		d["marks"] = marks
	var blade = g.get("blade")
	if blade is BladeWear:
		d["wear"] = (blade as BladeWear).wear
	elif g is SpareBlade:
		d["wear"] = (g as SpareBlade).wear
	return d

## Makes the piece again (not yet in the tree). Null when it cannot be made.
static func make_piece(d: Dictionary) -> Grabbable:
	var g: Grabbable = null
	if d.has("solid"):
		g = Cutter.make_piece(solid_from_data(d["solid"]), String(d.get("mat", "")), float(d.get("ragged", 0.0)), float(d.get("smooth", 0.0)))
	elif d.has("recipe"):
		var r: Dictionary = d["recipe"]
		var entry := ItemDB.catalogue_entry(String(r["entry_id"]))
		if entry.is_empty():
			return null
		g = Spawner.build_entry(entry, float(r["length_mm"]))
		if g != null:
			g.set_meta("net_recipe", r.duplicate())
			if d.has("smooth"):
				Sanding.set_smoothness(g, float(d["smooth"]))
			if d.has("ragged"):
				g.set_meta("ragged", float(d["ragged"]))
	if g == null:
		return null
	if d.has("marks"):
		var marks: Array = []
		for stroke in d["marks"]:
			marks.append((stroke as PackedVector3Array).duplicate())
		g.set_meta("marks", marks)
	if d.has("wear"):
		var blade = g.get("blade")
		if blade is BladeWear:
			(blade as BladeWear).wear = float(d["wear"])
		elif g is SpareBlade:
			(g as SpareBlade).set_wear(float(d["wear"]))
	return g

## Adds a made piece to `parent` where the data says.
static func place_piece(g: Grabbable, d: Dictionary, parent: Node3D) -> void:
	parent.add_child(g)
	g.global_transform = parent.global_transform * _unpack_xf(d["xf"])
	if g.has_meta("marks"):
		Marks.rebuild(g)

# ------------------------------------------------------------------ fasteners
## The fields of a fastener that do not say which pieces it joins.
static func fastener_core(rec: Embedded) -> Dictionary:
	var d := {"spec": String(rec.spec["id"]), "entry": rec.entry_local, "axis": rec.axis_local,
		"depth": rec.depth_mm, "bent": rec.bent_deg, "spin": rec.spin, "quality": rec.quality, "split": rec.split, "found": rec.found_at_mm}
	if rec.spec.get("kind", "") == "bolt":
		d["washer"] = rec.has_washer
		d["nut"] = rec.has_nut
		d["nut_turns"] = rec.nut_turns
		d["stripped"] = rec.stripped
		d["limit"] = rec.limit_mm
		d["stack"] = rec.stack_mm
	return d

static func fastener_data(rec: Embedded, index: Dictionary) -> Dictionary:
	if not is_instance_valid(rec.host) or not index.has(rec.host.get_instance_id()):
		return {}
	var d := fastener_core(rec)
	d["host"] = int(index[rec.host.get_instance_id()])
	d["other"] = -1
	if is_instance_valid(rec.other) and index.has(rec.other.get_instance_id()):
		d["other"] = int(index[rec.other.get_instance_id()])
	return d

## Brings an existing fastener up to the state in `d` (how deep, bent, nut turns...).
static func apply_fastener_state(rec: Embedded, d: Dictionary) -> void:
	rec.depth_mm = float(d["depth"])
	rec.bent_deg = float(d["bent"])
	rec.spin = float(d["spin"])
	rec.quality = float(d["quality"])
	rec.split = bool(d["split"])
	if rec.spec.get("kind", "") == "bolt":
		rec.has_washer = bool(d.get("washer", false))
		rec.has_nut = bool(d.get("nut", false))
		rec.nut_turns = float(d.get("nut_turns", 0.0))
		rec.stripped = bool(d.get("stripped", false))
		rec.limit_mm = float(d.get("limit", 0.0))
		rec.stack_mm = float(d.get("stack", 0.0))
		Bolts._refresh_hardware(rec)
	rec.update_visual()

static func restore_fastener(d: Dictionary, objs: Array) -> Embedded:
	var host: Grabbable = objs[int(d["host"])]
	var oi := int(d.get("other", -1))
	var other: Grabbable = objs[oi] if oi >= 0 and oi < objs.size() else null
	return restore_fastener_between(d, host, other)

## Makes a saved fastener again in `host`, reaching `other` (or null).
static func restore_fastener_between(d: Dictionary, host: Grabbable, other: Grabbable) -> Embedded:
	if not is_instance_valid(host):
		return null
	var spec := FastenerSpec.get_spec(String(d["spec"]))
	if spec.is_empty():
		return null
	var rec := Embedded.create(spec, host, d["entry"], d["axis"])
	apply_fastener_state(rec, d)
	if is_instance_valid(other) and StructureManager.instance != null:
		rec.other = other
		rec.found_at_mm = float(d["found"])
		rec.scan_mm = rec.depth_mm
		StructureManager.instance.restore_fastener(rec)
	return rec

# ------------------------------------------------------------------ the world
## Everything under `parent` that can be stored.
static func encode(parent: Node3D) -> Dictionary:
	var tree := parent.get_tree()
	var pieces: Array = []
	var index := {}
	var skipped := 0
	for n in tree.get_nodes_in_group("grabbables"):
		var g := n as Grabbable
		if g == null or not parent.is_ancestor_of(g):
			continue
		var d := piece_data(g, parent)
		if d.is_empty():
			skipped += 1
			continue
		index[g.get_instance_id()] = pieces.size()
		pieces.append(d)
	var fasteners: Array = []
	for rec in Embedded.registry:
		var f := fastener_data(rec, index)
		if not f.is_empty():
			fasteners.append(f)
	var dust: Array = []
	for k in Sawdust.cells:
		dust.append([(k as Vector2i).x, (k as Vector2i).y, float(Sawdust.cells[k])])
	return {"version": VERSION, "time": Time.get_unix_time_from_system(), "pieces": pieces, "fasteners": fasteners, "dust": dust, "skipped": skipped}

## A fingerprint of what is in the world (ignores the time), to tell whether it changed since the last save.
static func fingerprint(data: Dictionary) -> int:
	return hash([data["pieces"], data["fasteners"]])

## Replaces the world under `parent` with the saved one. A coroutine: await it. Returns the number of pieces made.
static func decode(data: Dictionary, parent: Node3D, spawner: Spawner) -> int:
	var tree := parent.get_tree()
	if int(data.get("version", 0)) != VERSION:
		return -1
	spawner.clear_all()
	Embedded.prune()
	await tree.physics_frame
	if StructureManager.instance != null:
		StructureManager.instance._prune()           # forget the joints of the pieces that were just cleared
	var objs: Array = []
	for d in data["pieces"]:
		var g := make_piece(d)
		if g == null:
			objs.append(null)
			continue
		place_piece(g, d, parent)
		g.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		g.freeze = true                 # held still while the joints are rebuilt
		objs.append(g)
	for f in data["fasteners"]:
		restore_fastener(f, objs)
	for e in data.get("dust", []):
		Sawdust.cells[Vector2i(int(e[0]), int(e[1]))] = float(e[2])
	await tree.physics_frame
	await tree.physics_frame
	var made := 0
	for i in objs.size():
		var g = objs[i]
		if not is_instance_valid(g):
			continue
		made += 1
		if bool(data["pieces"][i].get("anchored", false)):
			g.anchor_here()
		else:
			g.freeze = false
			g.sleeping = false
			g.linear_velocity = Vector3.ZERO
			g.angular_velocity = Vector3.ZERO
	FlightLog.log("loaded a world: %d pieces, %d fasteners" % [made, data["fasteners"].size()])
	return made
