extends RefCounted

func _vol_sum(parts: Array) -> float:
	var v := 0.0
	for p in parts:
		v += p.volume()
	return v

func run() -> void:
	var box := ConvexSolid.from_box(Vector3(0.1, 0.2, 1.0))
	T.near(box.volume(), 0.02, 1e-6, "box volume")
	T.near(box.centroid().length(), 0.0, 1e-6, "box centroid at origin")
	T.eq(box.vertices().size(), 8, "box has 8 vertices")
	T.truthy(box.contains(Vector3.ZERO), "origin inside box")
	T.truthy(not box.contains(Vector3(0.06, 0, 0)), "point outside box")
	T.truthy(box.contains(Vector3(0.049, 0.099, 0.499)), "point near corner inside")

	var halves := box.slice(Vector3(0, 0, 1), 0.25)
	T.eq(halves.size(), 2, "slice gives two pieces")
	T.near(_vol_sum(halves), 0.02, 1e-6, "volume conserved by slice")
	var pos: ConvexSolid = halves[0]
	var neg: ConvexSolid = halves[1]
	T.near(pos.volume(), 0.1 * 0.2 * 0.25, 1e-6, "positive side volume")
	T.near(neg.volume(), 0.1 * 0.2 * 0.75, 1e-6, "negative side volume")
	T.near(pos.centroid().z, 0.375, 1e-6, "positive side centroid")
	T.truthy(pos.has_cut_face() and neg.has_cut_face(), "both pieces have a cut face")
	T.eq(pos.vertices().size(), 8, "box half has 8 vertices")

	var diag := box.slice(Vector3(0, 1, 1).normalized(), 0.0)
	T.eq(diag.size(), 2, "angled slice gives two pieces")
	T.near(_vol_sum(diag), 0.02, 1e-6, "volume conserved by angled slice")
	T.truthy(diag[0].volume() > 0.001 and diag[1].volume() > 0.001, "both angled pieces have volume")

	var miss := box.slice(Vector3(0, 0, 1), 2.0)
	T.eq(miss.size(), 1, "plane missing the box returns one piece")
	T.near(miss[0].volume(), 0.02, 1e-6, "missed slice keeps volume")
	var touch := box.slice(Vector3(0, 0, 1), 0.5)
	T.eq(touch.size(), 1, "plane touching only a face returns one piece")
	var sliver := box.slice(Vector3(0, 0, 1), 0.4999999)
	T.eq(sliver.size(), 1, "sliver thinner than the minimum is discarded")

	var again := (halves[1] as ConvexSolid).slice(Vector3(1, 0, 0), 0.0)
	T.eq(again.size(), 2, "an already-cut piece can be cut again")
	T.near(_vol_sum(again), neg.volume(), 1e-6, "second cut conserves volume")

	var mesh := box.to_mesh(null, null)
	T.eq(mesh.get_surface_count(), 1, "uncut box has one surface")
	T.eq(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(), 36, "box mesh has 36 vertices (12 triangles)")
	var cut_mesh := (halves[0] as ConvexSolid).to_mesh(null, null)
	T.eq(cut_mesh.get_surface_count(), 2, "cut piece has a separate cut-face surface")
	# winding: first triangle's geometric normal must point away from the centre (Godot front faces are clockwise)
	var arr := mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var tri_n := (vs[1] - vs[0]).cross(vs[2] - vs[0]).normalized()
	var centre := (vs[0] + vs[1] + vs[2]) / 3.0
	T.truthy(tri_n.dot(centre) < 0.0, "triangle winding is clockwise seen from outside")

	var sec := box.section(Vector3(0, 0, 1), 0.1)
	T.eq(sec.size(), 4, "section of a box by a z-plane is a quad")
	T.eq(box.section(Vector3(0, 0, 1), 2.0).size(), 0, "section outside the box is empty")
	T.eq(box.vertices().size(), 8, "original untouched by slicing")
