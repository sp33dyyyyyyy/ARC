class_name KerfVisual
extends RefCounted
## The dark groove a saw leaves, drawn where the cut plane meets the piece faces.

## Draws the kerf as a dark groove where the cut plane meets the piece's faces, down to the current depth.
static func draw(piece: Grabbable, solid: ConvexSolid, kerf: CutProgress, index: int) -> void:
	kerf.drawn_depth = kerf.depth
	var node_name := "Kerf%d" % index
	var old := piece.get_node_or_null(node_name)
	if old != null:
		piece.remove_child(old)
		old.free()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var lo := kerf.s0 - 0.01    # include the surface the saw entered through
	var hi := kerf.s0 + kerf.depth
	var side := kerf.n * (CutProgress.KERF_WIDTH * 0.5)
	for f in solid.faces:
		var on: PackedVector3Array = ConvexSolid.clip_polygon(f, kerf.n, kerf.d)[2]
		var uniq: Array = []
		for p in on:
			var dup := false
			for q in uniq:
				if q.distance_to(p) < 1e-5:
					dup = true
			if not dup:
				uniq.append(p)
		if uniq.size() != 2:
			continue
		var a: Vector3 = uniq[0]
		var b: Vector3 = uniq[1]
		var sa := a.dot(kerf.dir)
		var sb := b.dot(kerf.dir)
		var t0 := 0.0
		var t1 := 1.0
		if absf(sb - sa) < 1e-9:
			if sa < lo or sa > hi:
				continue
		else:
			var ta := (lo - sa) / (sb - sa)
			var tb := (hi - sa) / (sb - sa)
			t0 = maxf(t0, minf(ta, tb))
			t1 = minf(t1, maxf(ta, tb))
			if t1 <= t0:
				continue
		var pa := a.lerp(b, t0)
		var pb := a.lerp(b, t1)
		var nrm := ConvexSolid._normal(f)
		var lift := nrm * 0.0006
		var quad := [pa - side + lift, pa + side + lift, pb + side + lift, pb - side + lift]
		for idx in [0, 1, 2, 0, 2, 3]:
			verts.append(quad[idx])
			norms.append(nrm)
	if verts.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ToolModels.material(Color(0.07, 0.045, 0.03), 0.0, 1.0)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	piece.add_child(mi)
