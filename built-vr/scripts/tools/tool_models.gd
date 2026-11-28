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
