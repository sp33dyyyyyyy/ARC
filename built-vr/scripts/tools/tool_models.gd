class_name ToolModels
extends RefCounted
## Tiny helpers for building tools out of primitives.

static func material(color: Color, metallic := 0.0, roughness := 0.6, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.metallic = metallic
	m.roughness = roughness
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

static func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

static func collider_box(body: Node3D, size: Vector3, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)
	return cs

static func label(parent: Node3D, pos: Vector3, rot_deg: Vector3, px := 0.0005, size := 48) -> Label3D:
	var l := Label3D.new()
	l.pixel_size = px
	l.font_size = size
	l.outline_size = 6
	l.modulate = Color(0.08, 0.08, 0.08)
	l.outline_modulate = Color(1, 1, 1, 0.9)
	l.position = pos
	l.rotation_degrees = rot_deg
	parent.add_child(l)
	return l

## Loads a CC0 model file as a visual-only child. Transform applied = offset * rotation * scale.
## Returns null if the file is missing so callers can fall back to primitives.
static func load_model(path: String, rot_deg: Vector3, scale: Vector3, offset: Vector3) -> Node3D:
	var packed = load(path)
	if packed == null:
		return null
	var inst: Node = packed.instantiate()
	if not (inst is Node3D):
		inst.free()
		return null
	var holder := Node3D.new()
	holder.name = "Model"
	holder.add_child(inst)
	inst.rotation_degrees = rot_deg
	inst.scale = scale
	inst.position = offset
	return holder

## Collision hull for a loaded model: every mesh vertex (thinned to a `grid`-metre lattice) wrapped in one convex shape.
static func hull_collider(body: Node3D, model: Node3D, grid := 0.015) -> CollisionShape3D:
	var pts := {}
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D()
		var n: Node = mi
		while n != model and n != null:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		for v in (mi as MeshInstance3D).mesh.get_faces():
			var p: Vector3 = xf * v
			pts[Vector3i((p / grid).round())] = p
	if pts.is_empty():
		return null
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array(pts.values())
	cs.shape = shape
	body.add_child(cs)
	return cs

## Many boxes in one mesh (one draw call): each entry is [Transform3D, size Vector3].
static func merged_boxes(parent: Node3D, boxes: Array, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in boxes:
		var bm := BoxMesh.new()
		bm.size = b[1]
		st.append_from(bm, 0, b[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi

## A small floating status text above a tool (battery, state), hidden until the tool is held.
static func status_label(parent: Node3D, pos: Vector3) -> Label3D:
	var l := Label3D.new()
	l.pixel_size = 0.0006
	l.font_size = 40
	l.outline_size = 10
	l.modulate = Color(1.0, 0.6, 0.15)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos
	l.visible = false
	parent.add_child(l)
	return l

## Orange sparks (or dust) that emit from a point while switched on.
static func particles(parent: Node3D, color: Color, amount: int, speed: float, gravity: float, life: float, size := 0.006) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 70.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := material(color)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	p.mesh = q
	parent.add_child(p)
	return p

## A tool's flat base (saw shoe, sander pad, router plate): the collision is a slab whose edges slope up, so when it
## meets the edge of a board it rides up onto it instead of shoving the board away. `size` is the slab, `pos` its centre.
static func base_plate(body: Node3D, size: Vector3, pos: Vector3, bevel := 0.012) -> CollisionShape3D:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var b := minf(bevel, minf(hx, hz) * 0.9)
	var pts := PackedVector3Array([
		Vector3(-hx + b, -size.y * 0.5, -hz + b), Vector3(hx - b, -size.y * 0.5, -hz + b),
		Vector3(hx - b, -size.y * 0.5, hz - b), Vector3(-hx + b, -size.y * 0.5, hz - b),
		Vector3(-hx, size.y * 0.5, -hz), Vector3(hx, size.y * 0.5, -hz),
		Vector3(hx, size.y * 0.5, hz), Vector3(-hx, size.y * 0.5, hz)])
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	shape.margin = 0.0005     # a thin slab: the default margin would float it off the wood
	cs.shape = shape
	cs.position = pos
	body.add_child(cs)
	return cs

## Collision for an open bucket or tub: a floor and a ring of thin wall slabs, nothing across the top and nothing for the
## handle (a convex hull of the whole model would put an invisible lid over it).
static func open_container_collider(body: Node3D, radius: float, height: float, wall := 0.02, sides := 12) -> void:
	collider_box(body, Vector3(radius * 2.0, wall, radius * 2.0), Vector3(0, wall * 0.5, 0))
	var seg := 2.0 * radius * tan(PI / float(sides)) + wall
	for i in sides:
		var a := TAU * float(i) / float(sides)
		var cs := collider_box(body, Vector3(seg, height, wall), Vector3(sin(a) * (radius - wall * 0.5), height * 0.5, cos(a) * (radius - wall * 0.5)))
		cs.rotation.y = a
