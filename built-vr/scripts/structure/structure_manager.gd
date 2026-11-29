class_name StructureManager
extends Node
## Turns fasteners that pass through one piece into another into joints, estimates the load on every joint a few
## times a second, and breaks joints that are overloaded (the physics engine then does the collapsing).
## One fastener = a hinge about its axis; two or more at least 30 mm apart = a rigid joint.

signal joint_failed(conn_id: int)

const STEP := 0.25
const GRACE := 1.0               # a new joint is not judged for this many seconds
const RIGID_SPACING := 0.03
const FAST_SPEED := 2.0          # m/s: moving this fast adds dynamic load
const DYNAMIC_FACTOR := 1.5

static var instance: StructureManager

class Conn:
	var id := 0
	var a: Grabbable
	var b: Grabbable
	var fasteners: Array = []
	var joint: Generic6DOFJoint3D
	var age := 0.0
	var load_n := 0.0
	var capacity_n := 0.0
	var utilization := 0.0
	var marker: MeshInstance3D
	var kind := "hinge"

var conns: Array = []
var _next_id := 1
var _accum := 0.0
var last_result := {}

func _ready() -> void:
	instance = self

func _exit_tree() -> void:
	if instance == self:
		instance = null

func connection_count() -> int:
	return conns.size()

func conn_between(a: Grabbable, b: Grabbable) -> Conn:
	for c in conns:
		if (c.a == a and c.b == b) or (c.a == b and c.b == a):
			return c
	return null

func joint_kind(c: Conn) -> String:
	return c.kind

# ------------------------------------------------------------------ fasteners <-> joints
func host_pass_mm(rec: Embedded) -> float:
	return Cutter.solid_of(rec.host).ray_exit(rec.entry_local, rec.axis_local) * 1000.0

## Millimetres of the fastener that are inside the second piece it joins (the part sticking out of the far side,
## into air or a third piece, holds nothing here). Falls back to depth minus the host pass while no second piece is found.
func embed_mm(rec: Embedded) -> float:
	var pass_mm := host_pass_mm(rec)
	if rec.other == null or not is_instance_valid(rec.other):
		return maxf(rec.depth_mm - pass_mm, 0.0)
	var solid := Cutter.solid_of(rec.other)
	var inv := rec.other.global_transform.affine_inverse()
	var inside := 0.0
	var k := pass_mm
	while k < rec.depth_mm:
		var step := minf(2.0, rec.depth_mm - k)
		var mid := rec.host.to_global(rec.entry_local + rec.axis_local * ((k + step * 0.5) / 1000.0))
		if solid.contains(inv * mid):
			inside += step
		k += step
	return inside

## Call after a fastener's depth changed: finds whether its shank has reached a second piece. The shank is walked
## from where it leaves the host towards the tip, only over the part driven since the last call, so a long screw
## going into one board costs nothing extra each frame; the first other piece it meets is the one it joins.
func update_fastener(rec: Embedded) -> void:
	if not is_instance_valid(rec.host):
		return
	rec.scan_mm = minf(rec.scan_mm, rec.depth_mm)       # backed out: the part beyond is unchecked again
	if rec.other != null and not is_instance_valid(rec.other):
		_detach(rec)                                    # the second piece is gone (deleted or replaced)
		rec.other = null
		rec.scan_mm = 0.0
	if rec.other != null and rec.depth_mm < rec.found_at_mm - 0.01:
		_detach(rec)                                    # pulled back out of the second piece
		rec.other = null
		rec.scan_mm = rec.depth_mm
	if rec.other != null:
		var c := _conn_of(rec)
		if c != null:
			_refresh_capacity(c)
		return
	var pass_mm := host_pass_mm(rec)
	if rec.depth_mm <= pass_mm + 0.5:
		rec.scan_mm = rec.depth_mm
		return
	var candidates: Array = []
	var tip := rec.tip_world()
	for node in get_tree().get_nodes_in_group("cuttable") + get_tree().get_nodes_in_group("connectors"):
		var g := node as Grabbable
		if g == null or g == rec.host or not is_instance_valid(g) or not g.is_inside_tree():
			continue
		if g.global_position.distance_to(tip) > 3.6:
			continue
		candidates.append(g)
	var found: Grabbable = null
	var found_at := 0.0
	var k := maxf(rec.scan_mm, pass_mm + 0.5)
	while found == null:
		var at := minf(k, rec.depth_mm)
		var p := rec.host.to_global(rec.entry_local + rec.axis_local * (at / 1000.0))
		for g in candidates:
			if Cutter.solid_of(g).contains((g as Grabbable).to_local(p)):
				found = g
				found_at = at
				break
		if at >= rec.depth_mm - 1e-6:
			break
		k += 4.0
	rec.scan_mm = rec.depth_mm
	if found != null:
		rec.other = found
		rec.found_at_mm = found_at
		_attach(rec)

func remove_fastener(rec: Embedded) -> void:
	if rec.other != null:
		_detach(rec)
		rec.other = null

func _conn_of(rec: Embedded) -> Conn:
	for c in conns:
		if rec in c.fasteners:
			return c
	return null

func _attach(rec: Embedded) -> void:
	var c := conn_between(rec.host, rec.other)
	if c == null:
		c = Conn.new()
		c.id = _next_id
		_next_id += 1
		c.a = rec.host
		c.b = rec.other
		conns.append(c)
		for p in [c.a, c.b]:
			p.contact_monitor = true
			p.max_contacts_reported = 8
			p.can_sleep = false   # keep contact reports flowing for the load estimate
	c.fasteners.append(rec)
	Snap.unlock_pair(c.a, c.b)      # a real joint replaces any temporary snap tack
	_rebuild_joint(c)

func _detach(rec: Embedded) -> void:
	var c := _conn_of(rec)
	if c == null:
		return
	c.fasteners.erase(rec)
	if c.fasteners.is_empty():
		_destroy(c)
	else:
		_rebuild_joint(c)

func _destroy(c: Conn) -> void:
	if is_instance_valid(c.joint):
		c.joint.queue_free()
	if is_instance_valid(c.marker):
		c.marker.queue_free()
	for p in [c.a, c.b]:
		if is_instance_valid(p):
			p.can_sleep = true
	conns.erase(c)

func _rebuild_joint(c: Conn) -> void:
	if is_instance_valid(c.joint):
		c.joint.free()
	var rigid := false
	var pts: Array = []
	for rec in c.fasteners:
		pts.append(rec.tip_world())
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			if pts[i].distance_to(pts[j]) >= RIGID_SPACING:
				rigid = true
	c.kind = "rigid" if rigid else "hinge"
	var anchor := Vector3.ZERO
	for p in pts:
		anchor += p
	anchor /= maxf(pts.size(), 1)
	var axis: Vector3 = (c.fasteners[0] as Embedded).axis_world()
	var up := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var x := up.cross(axis).normalized()
	var y := axis.cross(x).normalized()
	var j := Generic6DOFJoint3D.new()
	add_child(j)
	j.global_transform = Transform3D(Basis(x, y, axis), anchor)
	j.node_a = j.get_path_to(c.a)
	j.node_b = j.get_path_to(c.b)
	for ax in ["x", "y", "z"]:
		j.call("set_flag_" + ax, Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
		j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
		j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
		var lock_angle: bool = rigid or ax != "z"
		j.call("set_flag_" + ax, Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, lock_angle)
		j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, 0.0)
		j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.0)
	c.joint = j
	_refresh_capacity(c)

# Holding capacity: sum over fasteners, each for a load that is gravity (angle between its axis and vertical).
func _refresh_capacity(c: Conn) -> void:
	var total := 0.0
	for rec in c.fasteners:
		var axis: Vector3 = rec.axis_world()
		var angle := rad_to_deg(acos(clampf(absf(axis.y), 0.0, 1.0)))
		var q: float = rec.quality * maxf(0.3, 1.0 - rec.bent_deg / 60.0)
		total += FastenerSpec.capacity_n(rec.spec, embed_mm(rec), FastenerDriver.wood_factor(rec.other), angle, q)
	c.capacity_n = total

# ------------------------------------------------------------------ load estimate and failure
func _physics_process(dt: float) -> void:
	for rec in Embedded.registry:
		if rec.spec.get("kind", "") == "bolt":
			Bolts.tick(rec, dt)
	for c in conns:
		c.age += dt
	_accum += dt
	if _accum >= STEP:
		_accum = 0.0
		evaluate()

## Returns {conn_id: {load_n, utilization}} and breaks overloaded joints.
func evaluate() -> Dictionary:
	_prune()
	if conns.is_empty():
		_clear_markers()
		return {}
	var ids := {}
	for c in conns:
		ids[c.a.get_instance_id()] = c.a
		ids[c.b.get_instance_id()] = c.b
	var nodes := {}
	for id in ids:
		var p: Grabbable = ids[id]
		nodes[id] = {"mass": p.mass, "supported": _is_supported(p, {}, 0), "rest_mass": _resting_mass(p, ids)}
	var edges: Array = []
	for c in conns:
		_refresh_capacity(c)
		var dyn := DYNAMIC_FACTOR if (c.a.linear_velocity.length() > FAST_SPEED or c.b.linear_velocity.length() > FAST_SPEED) else 1.0
		edges.append({"id": c.id, "a": c.a.get_instance_id(), "b": c.b.get_instance_id(), "capacity_n": c.capacity_n / dyn})
	var result := StructureSolver.analyze(nodes, edges)
	last_result = result
	var failed: Array = []
	for c in conns:
		var r: Dictionary = result.get(c.id, {})
		c.load_n = float(r.get("load_n", 0.0))
		c.utilization = float(r.get("utilization", 0.0))
		if c.utilization >= 1.0 and c.age > GRACE:
			failed.append(c)
	for c in failed:
		_fail(c)
	_update_markers()
	return result

func _fail(c: Conn) -> void:
	for rec in c.fasteners:
		rec.other = null
		rec.depth_mm = minf(rec.depth_mm, host_pass_mm(rec))   # the tip pulled back out of the second piece
		rec.update_visual()
	var cid := c.id
	_destroy(c)
	joint_failed.emit(cid)

func _prune() -> void:
	Embedded.prune()
	for c in conns.duplicate():
		if not is_instance_valid(c.a) or not is_instance_valid(c.b):
			for rec in c.fasteners:
				rec.other = null
			_destroy(c)

func _is_supported(p: Grabbable, seen: Dictionary, depth: int) -> bool:
	if p.freeze or p.is_held() or p.is_in_group("support"):
		return true
	if depth >= 3 or seen.has(p.get_instance_id()):
		return false
	seen[p.get_instance_id()] = true
	if not p.contact_monitor:
		p.contact_monitor = true
		p.max_contacts_reported = 8
	for body in p.support_bodies:
		if body is StaticBody3D:
			return true
		if body is Grabbable and body != p and _is_supported(body, seen, depth + 1):
			return true
	return false

func _resting_mass(p: Grabbable, graph_ids: Dictionary) -> float:
	var m := 0.0
	for body in p.load_bodies:
		if body is Grabbable and not graph_ids.has(body.get_instance_id()) and not body.is_held():
			m += body.mass
	return m

# ------------------------------------------------------------------ stress view
func _clear_markers() -> void:
	for c in conns:
		if is_instance_valid(c.marker):
			c.marker.queue_free()
			c.marker = null

func _update_markers() -> void:
	var on := bool(Settings.get_value("inspection"))
	if not on:
		_clear_markers()
		return
	for c in conns:
		if not is_instance_valid(c.marker):
			var mi := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.02
			s.height = 0.04
			mi.mesh = s
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mi.material_override = m
			var l := Label3D.new()
			l.pixel_size = 0.0006
			l.font_size = 40
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			l.position = Vector3(0, 0.05, 0)
			l.name = "Text"
			mi.add_child(l)
			mi.top_level = true
			add_child(mi)
			c.marker = mi
		var anchor := Vector3.ZERO
		for rec in c.fasteners:
			anchor += rec.tip_world()
		c.marker.global_position = anchor / maxf(c.fasteners.size(), 1)
		var u := clampf(c.utilization, 0.0, 1.0)
		var col := Color(0.2, 0.9, 0.3).lerp(Color(1.0, 0.85, 0.1), clampf(u * 2.0, 0.0, 1.0)).lerp(Color(1.0, 0.15, 0.1), clampf(u * 2.0 - 1.0, 0.0, 1.0))
		(c.marker.material_override as StandardMaterial3D).albedo_color = col
		var t := c.marker.get_node("Text") as Label3D
		t.modulate = col
		t.text = "%s  %d / %d N" % [c.kind, roundi(c.load_n), roundi(c.capacity_n)]
