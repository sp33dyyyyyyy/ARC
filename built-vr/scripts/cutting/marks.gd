class_name Marks
extends RefCounted
## Pencil marks: strokes of points in a piece's local space, stored in the piece's "marks" meta
## and drawn as thin ribbons lying on the nearest face.

const WIDTH := 0.0025
const LIFT := 0.0005
const MAX_POINTS := 4000

static func add_point(g: Grabbable, local_p: Vector3, new_stroke: bool) -> void:
	var strokes: Array = g.get_meta("marks", [])
	if new_stroke or strokes.is_empty():
		strokes.append(PackedVector3Array())
	var last: PackedVector3Array = strokes[strokes.size() - 1]
	last.append(local_p)
	strokes[strokes.size() - 1] = last
	var total := 0
	for s in strokes:
		total += s.size()
	while total > MAX_POINTS and strokes.size() > 1:
		total -= strokes[0].size()
		strokes.remove_at(0)
	g.set_meta("marks", strokes)

static func rebuild(g: Grabbable) -> void:
	var old := g.get_node_or_null("Marks")
	if old != null:
		g.remove_child(old)
		old.free()
	var strokes: Array = g.get_meta("marks", [])
	if strokes.is_empty():
		return
	var solid := Cutter.solid_of(g)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for stroke in strokes:
		for i in range(stroke.size() - 1):
			var a: Vector3 = stroke[i]
			var b: Vector3 = stroke[i + 1]
			if a.distance_to(b) < 1e-5:
				continue
			var n := _surface_normal(solid, a)
			var side := n.cross((b - a).normalized()).normalized() * WIDTH * 0.5
			var lift := n * LIFT
			var q := [a - side + lift, a + side + lift, b + side + lift, b - side + lift]
			for idx in [0, 1, 2, 0, 2, 3]:
				verts.append(q[idx])
				norms.append(n)
	if verts.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.12, 0.13)
	mat.roughness = 0.6
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "Marks"
	mi.mesh = mesh
	g.add_child(mi)

static func _surface_normal(solid: ConvexSolid, p: Vector3) -> Vector3:
	var best := Vector3.UP
	var best_d := INF
	for f in solid.faces:
		var n := ConvexSolid._normal(f)
		var dist := absf(n.dot(p - f[0]))
		if dist < best_d:
			best_d = dist
			best = n
	return best
