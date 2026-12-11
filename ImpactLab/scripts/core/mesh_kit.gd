class_name MeshKit
extends RefCounted
## Small helpers for building detailed procedural meshes from code.

static func box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m

static func cyl(top_r: float, bottom_r: float, h: float, seg: int = 16) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m

static func sphere(r: float, seg: int = 16, rings: int = 8) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = seg
	m.rings = rings
	return m

static func capsule(r: float, h: float, seg: int = 12) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, r * 2.0)
	m.radial_segments = seg
	m.rings = 4
	return m

static func torus(inner: float, outer: float, seg: int = 16) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = seg
	m.ring_segments = 8
	return m

## Adds a MeshInstance3D to parent. Rotation in degrees.
static func add(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mat:
		mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi

## Surface of revolution around Y. profile.x = radius, profile.y = height.
static func lathe(profile: PackedVector2Array, segments: int = 20) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := profile.size()
	var normals2: Array[Vector2] = []
	for j in n:
		var a: Vector2 = profile[maxi(j - 1, 0)]
		var b: Vector2 = profile[mini(j + 1, n - 1)]
		var t := (b - a).normalized()
		normals2.append(Vector2(t.y, -t.x))
	for i in segments + 1:
		var ang := TAU * float(i) / float(segments)
		var c := cos(ang)
		var s := sin(ang)
		for j in n:
			var p: Vector2 = profile[j]
			var n2: Vector2 = normals2[j]
			st.set_normal(Vector3(n2.x * c, n2.y, n2.x * s).normalized())
			st.set_uv(Vector2(float(i) / float(segments), float(j) / float(n - 1)))
			st.add_vertex(Vector3(p.x * c, p.y, p.x * s))
	for i in segments:
		for j in n - 1:
			var a0 := i * n + j
			var a1 := a0 + 1
			var b0 := (i + 1) * n + j
			var b1 := b0 + 1
			st.add_index(a0); st.add_index(b0); st.add_index(a1)
			st.add_index(a1); st.add_index(b0); st.add_index(b1)
	return st.commit()

## Prism from a 2D polygon (XY plane), extruded along Z and centred.
static func extrude(poly: PackedVector2Array, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(poly)
	var hz := depth * 0.5
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for p in poly:
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
	var span := (mx - mn)
	span.x = maxf(span.x, 0.0001)
	span.y = maxf(span.y, 0.0001)
	for side in [1.0, -1.0]:
		var z: float = hz * side
		for k in range(0, tris.size(), 3):
			var idx := [tris[k], tris[k + 1], tris[k + 2]]
			if side < 0.0:
				idx = [tris[k], tris[k + 2], tris[k + 1]]
			for t in idx:
				var p: Vector2 = poly[t]
				st.set_normal(Vector3(0, 0, side))
				st.set_uv((p - mn) / span)
				st.add_vertex(Vector3(p.x, p.y, z))
	# Signed area decides which way is "outside".
	var area := 0.0
	for i in poly.size():
		var p0: Vector2 = poly[i]
		var p1: Vector2 = poly[(i + 1) % poly.size()]
		area += p0.x * p1.y - p1.x * p0.y
	var flip := 1.0 if area > 0.0 else -1.0
	for i in poly.size():
		var p0: Vector2 = poly[i]
		var p1: Vector2 = poly[(i + 1) % poly.size()]
		var e := (p1 - p0).normalized()
		var nrm := Vector3(e.y, -e.x, 0.0) * flip
		var v := [Vector3(p0.x, p0.y, hz), Vector3(p1.x, p1.y, hz), Vector3(p1.x, p1.y, -hz), Vector3(p0.x, p0.y, -hz)]
		for t in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nrm)
			st.set_uv(Vector2(float(t % 2), 0.0))
			st.add_vertex(v[t])
	return st.commit()

## Static collider box helper (used by the map builder).
static func static_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, surface: String = "concrete", rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = Layers.WORLD
	sb.collision_mask = 0
	sb.position = pos
	sb.rotation_degrees = rot_deg
	sb.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	if mat:
		add(sb, box(size), mat)
	parent.add_child(sb)
	return sb
