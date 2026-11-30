class_name Bolts
extends RefCounted
## Through-bolts: press a bolt against the wood and it bores its own clearance hole through the pieces behind, slides through, put a washer and a nut on the end
## and tighten it with a ratchet or spanner. An untightened bolt is only a pin (it holds sideways, not against being
## pulled apart); turns on the nut clamp the pieces and bring the strength up. Too many turns strips the thread.
## All the maths is here; the bolt itself is an Embedded record (kind "bolt") on the first piece.

const INSERT_MM_S := 90.0          # how fast a bolt slides along a hole
const TURNS_TO_TIGHT := 6.0
const STRIP_TURNS := 10.0
const WASHER_T := 1.6              # mm
const FIT_REACH := 0.03            # a nut or washer this close to the bolt's end fits on it
const RECHECK_S := 0.5
const MAX_PIECES := 5

static func is_bolt(spec: Dictionary) -> bool:
	return spec.get("kind", "") == "bolt"

static func nut_thickness_mm(spec: Dictionary) -> float:
	return float(spec["diameter_mm"]) * 0.8

## Strength factors for the current nut state.
static func tightness(rec: Embedded) -> float:
	return clampf(rec.nut_turns / TURNS_TO_TIGHT, 0.0, 1.0) if rec.has_nut else 0.0

## Sets the record's capacity numbers from its nut, washer and tightness. Call after anything changes.
static func refresh(rec: Embedded) -> void:
	var t := tightness(rec)
	var pull := 0.0
	if rec.has_nut:
		pull = lerpf(0.1, 1.0, t)
	var q := 1.0
	if rec.has_nut and not rec.has_washer:
		q *= 0.7                 # the nut bites into the wood
	if rec.stripped:
		q *= 0.5
	rec.spec["withdrawal_n"] = float(rec.spec["base_withdrawal_n"]) * pull
	rec.spec["shear_n"] = float(rec.spec["base_shear_n"]) * (0.55 + 0.45 * t)
	rec.quality = q

static func status(rec: Embedded) -> String:
	if not rec.has_nut:
		return "Bolt in - put a nut on the end" if rec.stack_mm > 0.0 else "Bolt in"
	if rec.stripped:
		return "Thread stripped!"
	var t := tightness(rec)
	if t >= 1.0:
		return "Tight"
	return "Nut %d%%" % roundi(t * 100.0)

# ---------------------------------------------------------------- finding what is around
static func _candidates(tree: SceneTree, near: Vector3) -> Array:
	var out: Array = []
	for node in tree.get_nodes_in_group("cuttable") + tree.get_nodes_in_group("connectors"):
		var g := node as Grabbable
		if g == null or not is_instance_valid(g) or not g.is_inside_tree():
			continue
		if g.global_position.distance_to(near) > 3.6:
			continue
		out.append(g)
	return out

## A drilled hole on `piece` this bolt can go in: starts within 4 mm of `entry`, runs along `axis` (within 10
## degrees) and is a clearance hole (the bolt's thickness up to 2.5 mm wider).
static func hole_for(piece: Grabbable, entry: Vector3, axis: Vector3, diameter_mm: float) -> Dictionary:
	for h in Holes.list(piece):
		var d: float = h["diameter_mm"]
		if d < diameter_mm - 0.01 or d > diameter_mm + 2.5:
			continue
		if (h["entry"] as Vector3).distance_to(entry) > 0.004:
			continue
		if rad_to_deg(acos(clampf((h["axis"] as Vector3).dot(axis.normalized()), -1.0, 1.0))) <= 10.0:
			return h
	return {}

## How far this bolt can go in: along its hole through every piece it passes, stopping at the first undrilled surface
## or blind hole, or the bolt's whole length once it comes out into the air.
static func max_depth_mm(rec: Embedded, bore := false) -> float:
	var length := float(rec.spec["length_mm"])
	var d := float(rec.spec["diameter_mm"])
	var tree := rec.host.get_tree()
	var axis_w := rec.axis_world()
	var piece: Grabbable = rec.host
	var entry_local: Vector3 = rec.entry_local
	var axis_local: Vector3 = rec.axis_local
	var pos_mm := 0.0
	var cands := _candidates(tree, rec.host.global_position)
	for i in MAX_PIECES:
		var hole := hole_for(piece, entry_local, axis_local, d)
		var pass_mm := Cutter.solid_of(piece).ray_exit(entry_local + axis_local * 0.0005, axis_local) * 1000.0 + 0.5
		if hole.is_empty() and bore:
			hole = Holes.create(piece, entry_local, axis_local, d + 0.5)      # the bolt bores its own clearance hole
			hole["depth_mm"] = pass_mm
			hole["through"] = true
			Holes.update_visual(piece, hole)
		if hole.is_empty():
			return pos_mm
		if float(hole["depth_mm"]) < pass_mm - 0.6:
			return pos_mm + float(hole["depth_mm"])
		pos_mm += pass_mm
		var p_world := piece.to_global(entry_local + axis_local * (pass_mm / 1000.0 + 0.0008))
		var next: Grabbable = null
		for g in cands:
			if g != piece and Cutter.solid_of(g).contains(g.to_local(p_world)):
				next = g
				break
		if next == null:
			return length
		entry_local = next.to_local(p_world - axis_w * 0.0008)
		axis_local = (next.global_basis.transposed() * axis_w).normalized()
		piece = next
	return length

## Thickness in mm of everything the shank passes through (host and the pieces after it), by walking the shank.
static func measure_stack(rec: Embedded) -> float:
	var tree := rec.host.get_tree()
	var cands := _candidates(tree, rec.host.global_position)
	cands.append(rec.host)
	var last_inside := 0.0
	var k := 0.5
	var limit := minf(rec.depth_mm, float(rec.spec["length_mm"]))
	while k <= limit:
		var p := rec.host.to_global(rec.entry_local + rec.axis_local * (k / 1000.0))
		var inside := false
		for g in cands:
			if Cutter.solid_of(g).contains(g.to_local(p)):
				inside = true
				break
		if inside:
			last_inside = k
		elif k - last_inside > 4.0:
			break
		k += 1.0
	return minf(last_inside + 0.5, limit)       # the sample is within half a step of the true face

# ---------------------------------------------------------------- inserting
## A loose bolt whose tip is at the mouth of a clearance hole, pointing along it, slides in: the item becomes a
## bolt record and the hand (if any) is empty. Returns the new record or null.
static func try_insert(item: FastenerItem) -> Embedded:
	var spec := item.spec
	if not is_bolt(spec) or item.linear_velocity.length() > 1.5:
		return null
	var axis_w := item.axis_world()
	var found := FastenerDriver.find_host(item.tip_world(), axis_w, item.get_tree())
	if found.is_empty():
		return null
	var host: Grabbable = found["host"]
	var axis_local := (host.global_basis.transposed() * axis_w).normalized()
	var hole := hole_for(host, found["entry_local"], axis_local, float(spec["diameter_mm"]))
	if hole.is_empty():
		hole = Holes.create(host, found["entry_local"], axis_local, float(spec["diameter_mm"]) + 0.5)
		hole["depth_mm"] = Cutter.solid_of(host).ray_exit(found["entry_local"] + axis_local * 0.0005, axis_local) * 1000.0 + 0.5
		hole["through"] = true
		Holes.update_visual(host, hole)
	var rec := Embedded.create(spec, host, hole["entry"], hole["axis"])
	rec.depth_mm = 2.0
	rec.inserting = true
	rec.limit_mm = max_depth_mm(rec, true)
	for h in item.holders.duplicate():
		item.release(h)
	var p := item.get_parent()
	if p != null:
		p.remove_child(item)
	item.queue_free()
	rec.update_visual()
	if StructureManager.instance != null:
		StructureManager.instance.update_fastener(rec)
	Sfx.play_at(&"clunk", host.global_position, 0.3, 1.8)
	FlightLog.log("bolt %s in, limit %.0f mm" % [String(spec["id"]), rec.limit_mm])
	return rec

## Runs every physics frame for every bolt record (called by the structure manager).
static func tick(rec: Embedded, dt: float) -> void:
	if not is_instance_valid(rec.host):
		return
	var length := float(rec.spec["length_mm"])
	if rec.inserting:
		rec.depth_mm = minf(rec.depth_mm + INSERT_MM_S * dt, minf(rec.limit_mm, length))
		rec.update_visual()
		if StructureManager.instance != null:
			StructureManager.instance.update_fastener(rec)
		if rec.depth_mm >= minf(rec.limit_mm, length) - 0.01:
			rec.inserting = false
			rec.stack_mm = measure_stack(rec)
			refresh(rec)
			_refresh_hardware(rec)
		return
	if rec.depth_mm < length - 0.5 and not rec.has_nut:
		rec.recheck += dt
		if rec.recheck >= RECHECK_S:
			rec.recheck = 0.0
			var lim := max_depth_mm(rec)
			if lim > rec.depth_mm + 0.5:        # a hole has been drilled further
				rec.limit_mm = lim
				rec.inserting = true

# ---------------------------------------------------------------- nuts and washers
## Where along the shank (mm from the entry) a part sits: stack end, then washer, then nut.
static func washer_at_mm(rec: Embedded) -> float:
	return rec.stack_mm + WASHER_T * 0.5

static func nut_at_mm(rec: Embedded) -> float:
	return rec.stack_mm + (WASHER_T if rec.has_washer else 0.0) + nut_thickness_mm(rec.spec) * 0.5

static func point_at_mm(rec: Embedded, s_mm: float) -> Vector3:
	return rec.host.to_global(rec.entry_local + rec.axis_local * (s_mm / 1000.0))

## Mm of bolt sticking out beyond the stack (and beyond a washer, if one is on).
static func exposed_mm(rec: Embedded) -> float:
	return float(rec.spec["length_mm"]) - rec.stack_mm - (WASHER_T if rec.has_washer else 0.0)

## Try to fit `kind` ("washer" or "nut") of `size_mm` held at `pos`. Returns "" on success, or why not.
static func fit(rec: Embedded, kind: String, size_mm: float) -> String:
	if rec.inserting or rec.depth_mm < float(rec.spec["length_mm"]) - 0.5:
		return "Push the bolt all the way in first"
	if absf(size_mm - float(rec.spec["diameter_mm"])) > 0.01:
		return "That is the wrong size for this bolt"
	if kind == "washer":
		if rec.has_washer or rec.has_nut:
			return "Washer goes on before the nut"
		if exposed_mm(rec) < WASHER_T + 1.0:
			return "Bolt too short"
		rec.has_washer = true
	else:
		if rec.has_nut:
			return "Already has a nut"
		if exposed_mm(rec) < nut_thickness_mm(rec.spec) + 1.0:
			return "Bolt too short for a nut: use a longer bolt"
		rec.has_nut = true
		rec.nut_turns = 0.3          # run on by hand
	refresh(rec)
	_refresh_hardware(rec)
	if StructureManager.instance != null:
		StructureManager.instance.update_fastener(rec)
	return ""

## Turns the nut `turns` (positive tightens). Returns a short status. Backing right off removes the nut.
static func turn_nut(rec: Embedded, turns: float, parent: Node) -> String:
	if not rec.has_nut:
		return ""
	rec.nut_turns = maxf(rec.nut_turns + turns, 0.0)
	if rec.nut_turns > STRIP_TURNS and not rec.stripped:
		rec.stripped = true
	if rec.nut_turns <= 0.0 and turns < 0.0:
		rec.has_nut = false
		rec.nut_turns = 0.0
		refresh(rec)
		_refresh_hardware(rec)
		var item := Hardware.build("nut", int(rec.spec["diameter_mm"]))
		if item != null and parent != null:
			parent.add_child(item)
			item.global_position = point_at_mm(rec, nut_at_mm(rec)) + rec.axis_world() * 0.02
		if StructureManager.instance != null:
			StructureManager.instance.update_fastener(rec)
		return "Nut off"
	refresh(rec)
	if is_instance_valid(rec.nut_node):
		rec.nut_node.rotation = Vector3(0, 0, rec.nut_turns * TAU)
	if StructureManager.instance != null:
		StructureManager.instance.update_fastener(rec)
	return status(rec)

## Takes the washer off (when the nut is off) and drops it as an item.
static func remove_washer(rec: Embedded, parent: Node) -> bool:
	if not rec.has_washer or rec.has_nut:
		return false
	rec.has_washer = false
	_refresh_hardware(rec)
	var item := Hardware.build("washer", int(rec.spec["diameter_mm"]))
	if item != null and parent != null:
		parent.add_child(item)
		item.global_position = point_at_mm(rec, washer_at_mm(rec)) + rec.axis_world() * 0.02
	return true

## Draws the washer and nut on the bolt's record node.
static func _refresh_hardware(rec: Embedded) -> void:
	if rec.node == null or not is_instance_valid(rec.node):
		return
	var len_m := float(rec.spec["length_mm"]) / 1000.0
	var steel := ToolModels.material(Color(0.6, 0.62, 0.66), 0.9, 0.35)
	if rec.has_washer and not is_instance_valid(rec.washer_node):
		var w := MeshInstance3D.new()
		var wc := CylinderMesh.new()
		wc.top_radius = float(rec.spec["diameter_mm"]) / 1000.0
		wc.bottom_radius = wc.top_radius
		wc.height = WASHER_T / 1000.0
		w.mesh = wc
		w.material_override = steel
		w.rotation_degrees = Vector3(90, 0, 0)
		rec.node.add_child(w)
		rec.washer_node = w
	elif not rec.has_washer and is_instance_valid(rec.washer_node):
		rec.washer_node.queue_free()
		rec.washer_node = null
	if rec.has_nut and not is_instance_valid(rec.nut_node):
		var n := MeshInstance3D.new()
		var nc := CylinderMesh.new()
		nc.radial_segments = 6
		nc.top_radius = float(rec.spec["head_mm"]) / 1000.0 / 1.7321
		nc.bottom_radius = nc.top_radius
		nc.height = nut_thickness_mm(rec.spec) / 1000.0
		n.mesh = nc
		n.material_override = steel
		rec.node.add_child(n)
		rec.nut_node = n
	elif not rec.has_nut and is_instance_valid(rec.nut_node):
		rec.nut_node.queue_free()
		rec.nut_node = null
	# positions along the shank: node-local z runs from head (+len/2) to tip (-len/2)
	var shift := (rec.stack_mm - rec.depth_mm + float(rec.spec["length_mm"])) / 1000.0
	if is_instance_valid(rec.washer_node):
		rec.washer_node.position = Vector3(0, 0, len_m * 0.5 - shift - WASHER_T / 2000.0)
	if is_instance_valid(rec.nut_node):
		var wash_m: float = (WASHER_T if rec.has_washer else 0.0) / 1000.0
		var nz: float = len_m * 0.5 - shift - wash_m - nut_thickness_mm(rec.spec) / 2000.0
		rec.nut_node.position = Vector3(0, 0, nz)
		rec.nut_node.basis = Basis(Vector3(0, 0, 1), rec.nut_turns * TAU) * Basis(Vector3.RIGHT, PI * 0.5)

## The bolt record whose nut (or, with no nut, whose head) is within `reach` of `point`, or null.
static func nearest_nut(point: Vector3, reach: float) -> Embedded:
	var best: Embedded = null
	var best_d := reach
	for rec in Embedded.registry:
		if not is_instance_valid(rec.host) or not is_bolt(rec.spec) or not rec.has_nut or rec.inserting:
			continue
		var d := point.distance_to(point_at_mm(rec, nut_at_mm(rec)))
		if d < best_d:
			best_d = d
			best = rec
	return best

static func nearest_head(point: Vector3, reach: float) -> Embedded:
	var best: Embedded = null
	var best_d := reach
	for rec in Embedded.registry:
		if not is_instance_valid(rec.host) or not is_bolt(rec.spec) or rec.has_nut or rec.inserting:
			continue
		var d := point.distance_to(rec.head_world())
		if d < best_d:
			best_d = d
			best = rec
	return best

## The bolt that wants a part at `point` (its free end), or null.
static func nearest_end(point: Vector3, reach: float) -> Embedded:
	var best: Embedded = null
	var best_d := reach
	for rec in Embedded.registry:
		if not is_instance_valid(rec.host) or not is_bolt(rec.spec) or rec.inserting or rec.has_nut:
			continue
		if rec.depth_mm < float(rec.spec["length_mm"]) - 0.5:
			continue
		var s: float = rec.stack_mm + (WASHER_T if rec.has_washer else 0.0)
		var a := point_at_mm(rec, s)
		var b := point_at_mm(rec, float(rec.spec["length_mm"]))
		var d := point.distance_to(Geometry3D.get_closest_point_to_segment(point, a, b))
		if d < best_d:
			best_d = d
			best = rec
	return best
