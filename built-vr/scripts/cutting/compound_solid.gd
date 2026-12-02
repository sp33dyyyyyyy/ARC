class_name CompoundSolid
extends ConvexSolid
## Several convex parts that together make one solid that need not be convex: what a curved cut leaves.
## `faces` holds only the outside faces (a wall shared by two parts is dropped), so everything that walks the
## surface of a ConvexSolid (marks, fasteners, meshes) works unchanged. Each part gets its own collision hull.

var parts: Array = []   # Array[ConvexSolid], never a CompoundSolid

## Builds a solid from convex parts: a single part stays a plain ConvexSolid.
static func from_parts(list: Array) -> ConvexSolid:
	var flat: Array = []
	for p in list:
		if p is CompoundSolid:
			flat.append_array((p as CompoundSolid).parts)
		else:
			flat.append(p)
	if flat.size() == 1:
		return flat[0]
	var c := CompoundSolid.new()
	c.parts = flat
	c._rebuild()
	return c

func part_list() -> Array:
	return parts

func _rebuild() -> void:
	faces.clear()
	cut_flags.clear()
	var buckets := {}    # 1 mm cell of a face's centre -> [[normal, centre, area, part index]]
	var info: Array = []
	for pi in parts.size():
		var rows: Array = []
		var part: ConvexSolid = parts[pi]
		for fi in part.faces.size():
			var f: PackedVector3Array = part.faces[fi]
			var c := Vector3.ZERO
			for p in f:
				c += p
			c /= f.size()
			var area_vec := Vector3.ZERO
			for k in range(1, f.size() - 1):
				area_vec += (f[k] - f[0]).cross(f[k + 1] - f[0])
			var row := [ConvexSolid._normal(f), c, area_vec.length() * 0.5, pi]
			rows.append(row)
			var key := Vector3i((c * 1000.0).round())
			if not buckets.has(key):
				buckets[key] = []
			buckets[key].append(row)
		info.append(rows)
	for pi in parts.size():
		var part: ConvexSolid = parts[pi]
		for fi in part.faces.size():
			var row: Array = info[pi][fi]
			if _has_twin(row, buckets):
				continue
			faces.append(part.faces[fi])
			cut_flags.append(part.cut_flags[fi])

# A twin is a face of another part lying in the same plane, facing the opposite way, covering the same area.
func _has_twin(row: Array, buckets: Dictionary) -> bool:
	var c: Vector3 = row[1]
	var base := Vector3i((c * 1000.0).round())
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var key := base + Vector3i(dx, dy, dz)
				if not buckets.has(key):
					continue
				for other in buckets[key]:
					if other[3] == row[3]:
						continue
					if (other[0] as Vector3).dot(row[0]) < -0.9999 and (other[1] as Vector3).distance_to(c) < 3e-4 \
							and absf(other[2] - row[2]) <= 1e-3 * maxf(row[2], 1e-9) + 1e-9:
						return true
	return false

func duplicate() -> ConvexSolid:
	var list: Array = []
	for p in parts:
		list.append(p.duplicate())
	var c := CompoundSolid.new()
	c.parts = list
	c._rebuild()
	return c

func vertices() -> PackedVector3Array:
	var seen := {}
	var out := PackedVector3Array()
	for part in parts:
		for p in part.vertices():
			var key := Vector3i(roundi(p.x * 1e5), roundi(p.y * 1e5), roundi(p.z * 1e5))
			if not seen.has(key):
				seen[key] = true
				out.append(p)
	return out

func volume() -> float:
	var v := 0.0
	for p in parts:
		v += p.volume()
	return v

func centroid() -> Vector3:
	var total := 0.0
	var m := Vector3.ZERO
	for p in parts:
		var v: float = p.volume()
		total += v
		m += p.centroid() * v
	return m / total if total > 1e-15 else Vector3.ZERO

func contains(p: Vector3) -> bool:
	for part in parts:
		if part.contains(p):
			return true
	return false

func sdf(p: Vector3) -> float:
	var best := INF
	for part in parts:
		best = minf(best, part.sdf(p))
	return best

## Distance from `origin` along `dir` until the ray is out of every part, stepping from part to part.
func ray_exit(origin: Vector3, dir: Vector3) -> float:
	var d := dir.normalized()
	var t := 0.0
	for i in 64:
		var here := origin + d * (t + 1e-5)
		var advanced := false
		for part in parts:
			if part.contains(here):
				t += part.ray_exit(here, d) + 1e-5
				advanced = true
				break
		if not advanced:
			break
	return t

func translate(offset: Vector3) -> void:
	for p in parts:
		p.translate(offset)
	_rebuild()

func slice(n_in: Vector3, d: float) -> Array:
	var n := n_in.normalized()
	var pos_parts: Array = []
	var neg_parts: Array = []
	for p in parts:
		var r: Array = p.slice(n, d)
		if r.size() == 2:
			pos_parts.append(r[0])
			neg_parts.append(r[1])
		elif n.dot(p.centroid()) - d >= 0.0:
			pos_parts.append(r[0])
		else:
			neg_parts.append(r[0])
	if pos_parts.is_empty() or neg_parts.is_empty():
		return [duplicate()]
	var pos := CompoundSolid.from_parts(pos_parts)
	var neg := CompoundSolid.from_parts(neg_parts)
	if pos.volume() < MIN_VOLUME or neg.volume() < MIN_VOLUME:
		return [duplicate()]
	return [pos, neg]

func section(n_in: Vector3, d: float) -> PackedVector3Array:
	var n := n_in.normalized()
	var pts := PackedVector3Array()
	for part in parts:
		pts.append_array(part.section(n, d))
	return ConvexSolid._order(pts, n)

func add_collision(body: Node3D) -> void:
	for part in parts:
		var cs := CollisionShape3D.new()
		cs.shape = part.to_shape()
		body.add_child(cs)
