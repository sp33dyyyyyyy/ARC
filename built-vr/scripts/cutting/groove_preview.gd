class_name GroovePreview
extends RefCounted
## A dark ribbon drawn on a piece's top face along a path, so a cut that is still under way is visible.

static func update(piece: Grabbable, axis_world: Vector3, path: PackedVector3Array, half_width: float, current: MeshInstance3D) -> MeshInstance3D:
	var node := current
	if node == null or not is_instance_valid(node):
		node = MeshInstance3D.new()
		var m := ToolModels.material(Color(0.12, 0.08, 0.05))
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		node.material_override = m
		piece.add_child(node)
	var solid := Cutter.solid_of(piece)
	var inv := piece.global_transform.affine_inverse()
	var axis_l := (piece.global_transform.basis.transposed() * axis_world).normalized()
	var top: Array = []
	for p in path:
		var pl: Vector3 = inv * p
		top.append(pl - axis_l * (solid.ray_exit(pl, -axis_l) - 0.0006))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, top.size()):
		var a: Vector3 = top[i - 1]
		var b: Vector3 = top[i]
		var side := axis_l.cross((b - a).normalized()) * half_width
		st.add_vertex(a - side)
		st.add_vertex(a + side)
		st.add_vertex(b + side)
		st.add_vertex(a - side)
		st.add_vertex(b + side)
		st.add_vertex(b - side)
	node.mesh = st.commit()
	return node
