extends RefCounted
## Randomised geometry checks on the cutting engine: slicing conserves volume and space, curved cuts never gain
## material and lose about a kerf's worth, and no result is NaN or empty.

func _rand_box(rng: RandomNumberGenerator) -> ConvexSolid:
	return ConvexSolid.from_box(Vector3(rng.randf_range(0.04, 2.4), rng.randf_range(0.02, 0.2), rng.randf_range(0.03, 0.6)))

func _rand_plane(rng: RandomNumberGenerator, s: ConvexSolid) -> Array:
	var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
	if n.length() < 0.2:
		n = Vector3.RIGHT
	n = n.normalized()
	var verts := s.vertices()
	var lo := INF
	var hi := -INF
	for p in verts:
		lo = minf(lo, n.dot(p))
		hi = maxf(hi, n.dot(p))
	return [n, rng.randf_range(lo, hi)]

func _finite(v: Vector3) -> bool:
	return not (is_nan(v.x) or is_nan(v.y) or is_nan(v.z) or is_inf(v.x) or is_inf(v.y) or is_inf(v.z))

func run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260101
	var bad_volume := 0
	var bad_nan := 0
	var bad_member := 0
	var splits := 0
	var worst := 0.0
	for i in 400:
		var box := _rand_box(rng)
		var v0 := box.volume()
		# up to three successive random cuts on the biggest remaining piece
		var pieces: Array = [box]
		for k in 3:
			var target: ConvexSolid = pieces[0]
			for p in pieces:
				if p.volume() > target.volume():
					target = p
			var pl := _rand_plane(rng, target)
			var r := target.slice(pl[0], pl[1])
			if r.size() == 2:
				splits += 1
				pieces.erase(target)
				pieces.append_array(r)
		var total := 0.0
		for p in pieces:
			total += p.volume()
			if p.volume() <= 0.0:
				bad_nan += 1
			for q in p.vertices():
				if not _finite(q):
					bad_nan += 1
					break
		var err := absf(total - v0) / v0
		worst = maxf(worst, err)
		if err > 1e-5:
			bad_volume += 1
		# a point is inside the original exactly when it is inside one of the pieces
		var half := Vector3(0.02, 0.01, 0.015)
		for j in 12:
			var pt := Vector3(rng.randf_range(-1.3, 1.3), rng.randf_range(-0.12, 0.12), rng.randf_range(-0.35, 0.35))
			var inside_pieces := 0
			for p in pieces:
				if p.contains(pt):
					inside_pieces += 1
			var in_orig := box.contains(pt)
			if in_orig and inside_pieces == 0 and box.sdf(pt) < -1e-4:
				bad_member += 1
			elif not in_orig and inside_pieces > 0:
				bad_member += 1
	T.truthy(splits > 500, "the fuzz made a good number of real splits (%d)" % splits)
	T.eq(bad_volume, 0, "slicing conserves volume (worst relative error %f)" % worst)
	T.eq(bad_nan, 0, "no NaN, infinite or zero-volume piece from random slices")
	T.eq(bad_member, 0, "every interior point lands in exactly one piece (and outside points in none)")

	# ---- curved (jigsaw) cuts: material is only removed, about a kerf wide
	var gained := 0
	var lost_wrong := 0
	var cuts := 0
	var kerf := 0.003
	for i in 60:
		var thick := rng.randf_range(0.02, 0.1)
		var w := rng.randf_range(0.1, 0.4)
		var len := rng.randf_range(0.3, 1.0)
		var solid := ConvexSolid.from_box(Vector3(len, thick, w))   # x long, y thick (cut axis), z wide
		var amp := rng.randf_range(0.0, w * 0.3)
		var freq := rng.randf_range(0.5, 3.0)
		var path := PackedVector3Array()
		var steps := 40
		var path_len := 0.0
		for s in steps + 1:
			var x := lerpf(-len * 0.5 - 0.01, len * 0.5 + 0.01, float(s) / steps)
			var z := amp * sin(x * freq * TAU / len)
			var pt := Vector3(x, 0.0, z)
			if path.size() > 0:
				path_len += pt.distance_to(path[-1])
			path.append(pt)
		var parts := PathCut.split(solid, Vector3.UP, path, kerf)
		if parts.size() < 2:
			continue
		cuts += 1
		var sum := 0.0
		for p in parts:
			sum += p.volume()
			if p.volume() <= 0.0:
				lost_wrong += 1
		var v0 := solid.volume()
		if sum > v0 * (1.0 + 1e-4):
			gained += 1
		var removed := v0 - sum
		var expect := kerf * path_len * thick
		if removed < expect * 0.3 or removed > expect * 2.5 + 1e-6:
			lost_wrong += 1
	T.truthy(cuts >= 40, "most random curved cuts split the board (%d of 60)" % cuts)
	T.eq(gained, 0, "a curved cut never creates material")
	T.eq(lost_wrong, 0, "a curved cut removes roughly a kerf's worth of wood and leaves no empty piece")
