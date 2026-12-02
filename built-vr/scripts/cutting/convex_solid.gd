class_name ConvexSolid
extends RefCounted
## A convex polyhedron stored as polygon faces (each wound counter-clockwise seen from outside).
## Slicing by a plane yields two convex pieces, so every cut piece stays a valid rigid body shape.

const EPS := 1e-6
const MIN_VOLUME := 1e-8   # m^3 (0.01 cm^3): anything smaller is sawdust

var faces: Array = []       # Array[PackedVector3Array]
var cut_flags: Array = []   # Array[bool], parallel to faces: true = created by a cut

static func from_box(size: Vector3) -> ConvexSolid:
	var s := ConvexSolid.new()
	var h := size * 0.5
	for axis in 3:
		for sgn in [-1.0, 1.0]:
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			var corners := PackedVector3Array()
			for uv in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[axis] = sgn * h[axis]
				p[u] = uv.x * h[u]
				p[v] = uv.y * h[v]
				corners.append(p)
			var centre := Vector3.ZERO
			centre[axis] = sgn * h[axis]
			if _normal(corners).dot(centre) < 0.0:
				corners.reverse()
			s.faces.append(corners)
			s.cut_flags.append(false)
	return s

## A regular prism standing on the origin: `sides` flat faces round, radius `r`, from y = 0 up to y = `h`.
static func from_prism(r: float, h: float, sides: int = 12) -> ConvexSolid:
	var s := ConvexSolid.new()
	var centre := Vector3(0, h * 0.5, 0)
	var ring: Array = []
	for i in sides:
		var a := TAU * float(i) / float(sides)
		ring.append(Vector2(cos(a) * r, sin(a) * r))
	var polys: Array = []
	for i in sides:
		var p := ring[i] as Vector2
		var q := ring[(i + 1) % sides] as Vector2
		polys.append(PackedVector3Array([Vector3(p.x, 0, p.y), Vector3(q.x, 0, q.y), Vector3(q.x, h, q.y), Vector3(p.x, h, p.y)]))
	var top := PackedVector3Array()
	var bottom := PackedVector3Array()
	for i in sides:
		var p := ring[i] as Vector2
		top.append(Vector3(p.x, h, p.y))
		bottom.append(Vector3(p.x, 0, p.y))
	polys.append(top)
	polys.append(bottom)
	for poly in polys:
		var f: PackedVector3Array = poly
		var mid := Vector3.ZERO
		for v in f:
			mid += v
		mid /= f.size()
		if _normal(f).dot(mid - centre) < 0.0:
			f.reverse()
		s.faces.append(f)
		s.cut_flags.append(false)
	return s

static func _normal(poly: PackedVector3Array) -> Vector3:
	var n := Vector3.ZERO
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		n += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	return n.normalized()

func duplicate() -> ConvexSolid:
	var c := ConvexSolid.new()
	for i in faces.size():
		c.faces.append(faces[i].duplicate())
		c.cut_flags.append(cut_flags[i])
	return c

func has_cut_face() -> bool:
	return cut_flags.has(true)

func vertices() -> PackedVector3Array:
	var seen := {}
	var out := PackedVector3Array()
	for f in faces:
		for p in f:
			var key := Vector3i(roundi(p.x * 1e5), roundi(p.y * 1e5), roundi(p.z * 1e5))
			if not seen.has(key):
				seen[key] = true
				out.append(p)
	return out

func _mean() -> Vector3:
	var vs := vertices()
	var m := Vector3.ZERO
	for p in vs:
		m += p
	return m / maxf(vs.size(), 1)

func volume() -> float:
	return absf(_volume_and_moment()[0])

func centroid() -> Vector3:
	var vm := _volume_and_moment()
	return vm[1] / vm[0] if absf(vm[0]) > 1e-15 else Vector3.ZERO

func _volume_and_moment() -> Array:
	var c := _mean()
	var vol := 0.0
	var moment := Vector3.ZERO
	for f in faces:
		for i in range(1, f.size() - 1):
			var a: Vector3 = f[0] - c
			var b: Vector3 = f[i] - c
			var d: Vector3 = f[i + 1] - c
			var tv := a.dot(b.cross(d)) / 6.0
			vol += tv
			moment += tv * (c + (c + a) + (c + b) + (c + d)) * 0.25
	return [vol, moment]

## Approximate signed distance to the surface: negative inside, positive outside (exact on and near faces).
func sdf(p: Vector3) -> float:
	var worst := -INF
	for f in faces:
		worst = maxf(worst, _normal(f).dot(p - f[0]))
	return worst

func contains(p: Vector3) -> bool:
	for f in faces:
		var n := _normal(f)
		if n.dot(p - f[0]) > EPS:
			return false
	return true

## Distance from `origin` (inside or on the surface) along `dir` until the ray leaves the solid.
func ray_exit(origin: Vector3, dir: Vector3) -> float:
	var d := dir.normalized()
	var best := INF
	for f in faces:
		var n := _normal(f)
		var nd := n.dot(d)
		if nd <= 1e-9:
			continue
		var t := (n.dot(f[0]) - n.dot(origin)) / nd
		best = minf(best, maxf(t, 0.0))
	return 0.0 if best == INF else best

func translate(offset: Vector3) -> void:
	for i in faces.size():
		var f: PackedVector3Array = faces[i]
		for j in f.size():
			f[j] += offset
		faces[i] = f

## Splits by the plane n.x = d. Returns [positive_side, negative_side] (pieces thinner than MIN_VOLUME are
## dropped); a plane that misses, only touches, or leaves a sliver returns just [a copy of this solid].
func slice(n_in: Vector3, d: float) -> Array:
	var n := n_in.normalized()
	var lo := INF
	var hi := -INF
	for p in vertices():
		var dist := n.dot(p) - d
		lo = minf(lo, dist)
		hi = maxf(hi, dist)
	if hi <= EPS or lo >= -EPS:
		return [duplicate()]
	var pos := ConvexSolid.new()
	var neg := ConvexSolid.new()
	var plane_pts := PackedVector3Array()
	for i in faces.size():
		var r := clip_polygon(faces[i], n, d)
		if r[0].size() >= 3:
			pos.faces.append(r[0])
			pos.cut_flags.append(cut_flags[i])
		if r[1].size() >= 3:
			neg.faces.append(r[1])
			neg.cut_flags.append(cut_flags[i])
		plane_pts.append_array(r[2])
	var cap := _order(plane_pts, n)
	if cap.size() >= 3:
		var rev := cap.duplicate()
		rev.reverse()
		pos.faces.append(rev)   # outward normal of the positive piece at the cut is -n
		pos.cut_flags.append(true)
		neg.faces.append(cap)   # outward normal of the negative piece at the cut is +n
		neg.cut_flags.append(true)
	var out: Array = []
	var keep_pos := pos.volume() >= MIN_VOLUME
	var keep_neg := neg.volume() >= MIN_VOLUME
	if keep_pos and keep_neg:
		return [pos, neg]
	return [duplicate()]

## The polygon where the plane n.x = d crosses the solid (empty if it does not).
func section(n_in: Vector3, d: float) -> PackedVector3Array:
	var n := n_in.normalized()
	var pts := PackedVector3Array()
	for f in faces:
		pts.append_array(clip_polygon(f, n, d)[2])
	return _order(pts, n)

## Clips a polygon by the plane n.x = d: returns [part with n.x>=d, part with n.x<=d, points on the plane].
static func clip_polygon(poly: PackedVector3Array, n: Vector3, d: float) -> Array:
	var pos := PackedVector3Array()
	var neg := PackedVector3Array()
	var on := PackedVector3Array()
	var count := poly.size()
	for i in count:
		var a := poly[i]
		var b := poly[(i + 1) % count]
		var da := n.dot(a) - d
		var db := n.dot(b) - d
		if da >= -EPS:
			pos.append(a)
		if da <= EPS:
			neg.append(a)
		if absf(da) <= EPS:
			on.append(a)
		if (da > EPS and db < -EPS) or (da < -EPS and db > EPS):
			var p := a + (b - a) * (da / (da - db))
			pos.append(p)
			neg.append(p)
			on.append(p)
	return [pos, neg, on]

# Orders coplanar points counter-clockwise as seen from +n.
static func _order(points: PackedVector3Array, n: Vector3) -> PackedVector3Array:
	var uniq := PackedVector3Array()
	for p in points:
		var dup := false
		for q in uniq:
			if p.distance_to(q) < 1e-5:
				dup = true
				break
		if not dup:
			uniq.append(p)
	if uniq.size() < 3:
		return PackedVector3Array()
	var c := Vector3.ZERO
	for p in uniq:
		c += p
	c /= uniq.size()
	var u := n.cross(Vector3.UP if absf(n.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	var items: Array = []
	for p in uniq:
		items.append([atan2((p - c).dot(v), (p - c).dot(u)), p])
	items.sort_custom(func(a, b): return a[0] < b[0])
	var out := PackedVector3Array()
	for it in items:
		out.append(it[1])
	return out

## Flat-shaded mesh: surface 0 = original faces, surface 1 (only if present) = cut faces.
func to_mesh(outer_mat: Material, cut_mat: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for want_cut in [false, true]:
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		for i in faces.size():
			if cut_flags[i] != want_cut:
				continue
			var f: PackedVector3Array = faces[i]
			var n := _normal(f)
			for k in range(1, f.size() - 1):
				# Godot front faces are clockwise: emit the outward-CCW triangle reversed.
				for p in [f[0], f[k + 1], f[k]]:
					verts.append(p)
					norms.append(n)
		if verts.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := cut_mat if want_cut else outer_mat
		if mat != null:
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	return mesh

## Adds this solid's collision to `body` (a compound adds one hull per part).
func add_collision(body: Node3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = to_shape()
	body.add_child(cs)

func to_shape() -> ConvexPolygonShape3D:
	var s := ConvexPolygonShape3D.new()
	s.points = vertices()
	return s
