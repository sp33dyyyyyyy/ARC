class_name FramingSnap
extends RefCounted
## Framing assist (Settings > Framing snap). Let a timber go near another and it lines up the way carpenters
## place it, then a temporary tack holds it until you nail or screw it (a real joint replaces the tack) or pick it up:
##  - a bar with its end near the face of another, crossways: a STUD or JOIST, butted square, flush, at the stud spacing
##  - a bar laid across the faces of two or more others at 20-75 degrees to them: a diagonal BRACE, flat on their face
##  - a bar tilted 15-60 degrees with its lower end on a horizontal plate: a RAFTER, set to a standard pitch
##  - a sheet laid on the face of timber: SHEATHING, flat against it and squared to it

const END_REACH := 0.07
const PERP_SIN := 0.276          # sin 16 degrees: how crossways a stud must be
const RAFTER_PITCHES := [25.0, 30.0, 35.0, 40.0, 45.0]

static func enabled() -> bool:
	return bool(Settings.get_value("frame_snap"))

static func spacing_m() -> float:
	return clampf(float(Settings.get_value("frame_spacing_mm")), 200.0, 900.0) / 1000.0

# ------------------------------------------------------------------ piece geometry
static func dims(g: Grabbable) -> Dictionary:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for v in Cutter.solid_of(g).vertices():
		lo = lo.min(v)
		hi = hi.max(v)
	var ext := hi - lo
	var idx := [0, 1, 2]
	idx.sort_custom(func(a, b): return ext[a] > ext[b])
	return {"c": (lo + hi) * 0.5, "ext": ext, "L": idx[0], "W": idx[1], "T": idx[2]}

static func is_bar(d: Dictionary) -> bool:
	var e: Vector3 = d["ext"]
	return e[d["L"]] >= 2.5 * e[d["W"]] and e[d["L"]] >= 0.2

static func is_sheet(d: Dictionary) -> bool:
	var e: Vector3 = d["ext"]
	return e[d["W"]] >= 4.0 * e[d["T"]] and e[d["L"]] >= 0.3 and e[d["T"]] <= 0.05

static func col(b: Basis, i: int) -> Vector3:
	return b.x if i == 0 else (b.y if i == 1 else b.z)

static func unit(i: int) -> Vector3:
	return Vector3(1 if i == 0 else 0, 1 if i == 1 else 0, 1 if i == 2 else 0)

## A rotation whose local axis i maps to `ci` and local axis j to `cj` (unit, perpendicular); the third follows.
static func basis_from(i: int, ci: Vector3, j: int, cj: Vector3) -> Basis:
	var k := 3 - i - j
	var ck := ci.cross(cj) if j == (i + 1) % 3 else cj.cross(ci)
	var cols := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	cols[i] = ci
	cols[j] = cj
	cols[k] = ck
	return Basis(cols[0], cols[1], cols[2]).orthonormalized()

# ------------------------------------------------------------------ entry point
static func try_snap(g: Grabbable) -> bool:
	if not enabled() or not is_instance_valid(g) or not g.is_inside_tree() or g.is_held():
		return false
	if g.snap_kind != "" or g.climbable or not g.is_in_group("cuttable"):
		return false
	if int(g.get_meta("fastener_count", 0)) > 0:
		return false
	var d := dims(g)
	if is_bar(d):
		return _brace(g, d) or _rafter(g, d) or _stud(g, d)
	if is_sheet(d):
		return _sheathing(g, d)
	return false

static func _others(g: Grabbable, near: Vector3, radius: float) -> Array:
	var out: Array = []
	for n in g.get_tree().get_nodes_in_group("cuttable"):
		var o := n as Grabbable
		if o != null and o != g and is_instance_valid(o) and o.is_inside_tree() and o.global_position.distance_to(near) <= radius:
			out.append(o)
	return out

static func _finish(g: Grabbable, o: Grabbable, basis: Basis, centre_world: Vector3, d: Dictionary) -> void:
	g.global_transform = Transform3D(basis, centre_world - basis * (d["c"] as Vector3))
	g.linear_velocity = Vector3.ZERO
	g.angular_velocity = Vector3.ZERO
	Snap._join(o, g)
	Sfx.play_at(&"knock", g.global_position, 0.8, 1.0)

## Position along a plate's length at stud spacing, measured from its start, flush to the far end near it.
static func _spaced(u: float, piece_w: float, plate_len: float) -> float:
	var sp := spacing_m()
	var k := roundf((u - piece_w * 0.5) / sp)
	var snapped := piece_w * 0.5 + maxf(k, 0.0) * sp
	var last := plate_len - piece_w * 0.5
	if snapped > last - 0.002 or absf(u - last) < absf(u - snapped):
		snapped = last
	return clampf(snapped, piece_w * 0.5, maxf(last, piece_w * 0.5))

# ------------------------------------------------------------------ studs, joists, noggins
static func _stud(g: Grabbable, d: Dictionary) -> bool:
	var gb := g.global_basis
	var ext: Vector3 = d["ext"]
	var L: int = d["L"]
	var half := ext[L] * 0.5
	var best_o: Grabbable = null
	var best_gap := INF
	var best_s := 1
	var best_k := 0
	var best_sg := 1.0
	var best_rel := Vector3.ZERO
	var best_od := {}
	for o in _others(g, g.global_position, ext[L] + 2.0):
		var od := dims(o)
		if not is_bar(od):
			continue
		var ob: Basis = o.global_basis
		if absf(col(gb, L).dot(col(ob, od["L"]))) > PERP_SIN:
			continue
		for s in [-1, 1]:
			var e: Vector3 = g.to_global((d["c"] as Vector3) + unit(L) * float(s) * half)
			var rel: Vector3 = o.to_local(e) - (od["c"] as Vector3)
			var oext: Vector3 = od["ext"]
			var k_out := -1
			var gap := -INF
			var inside_ok := true
			for k in 3:
				var gp := absf(rel[k]) - oext[k] * 0.5
				if gp > gap:
					gap = gp
					k_out = k
			for k in 3:
				if k != k_out and absf(rel[k]) - oext[k] * 0.5 > 0.04:
					inside_ok = false
			if not inside_ok or k_out == od["L"] or gap > END_REACH or gap < -0.02:
				continue
			if gap < best_gap:
				best_gap = gap
				best_o = o
				best_s = s
				best_k = k_out
				best_sg = signf(rel[k_out])
				best_rel = rel
				best_od = od
	if best_o == null:
		return false
	var o := best_o
	var od := best_od
	var oext: Vector3 = od["ext"]
	var ob: Basis = o.global_basis
	var n_w: Vector3 = col(ob, best_k) * best_sg
	var la: int = od["L"]
	var other_axes := [0, 1, 2]
	other_axes.erase(best_k)
	# g's width axis lies along whichever of o's two remaining axes it already is closest to
	var W: int = d["W"]
	var p: int = other_axes[0] if absf(col(gb, W).dot(col(ob, other_axes[0]))) >= absf(col(gb, W).dot(col(ob, other_axes[1]))) else other_axes[1]
	var q: int = other_axes[0] if p == other_axes[1] else other_axes[1]
	var wdir: Vector3 = col(ob, p) * (1.0 if col(gb, W).dot(col(ob, p)) >= 0.0 else -1.0)
	var basis := basis_from(L, -float(best_s) * n_w, W, wdir)
	var piece_along_la: float = ext[W] if p == la else ext[d["T"]]
	var u: float = best_rel[la] + oext[la] * 0.5
	var u_snap := _spaced(u, piece_along_la, oext[la])
	var r := Vector3.ZERO
	r[best_k] = best_sg * (oext[best_k] * 0.5 + half + 0.0003)
	r[la] = u_snap - oext[la] * 0.5
	r[q] = 0.0 if ext[W if q == p else d["T"]] <= oext[q] + 0.001 else best_rel[q]
	var centre_world: Vector3 = o.to_global((od["c"] as Vector3) + r)
	_finish(g, o, basis, centre_world, d)
	return true

# ------------------------------------------------------------------ diagonal braces
const BRACE_MIN_DEG := 20.0
const BRACE_MAX_DEG := 75.0
const BRACE_REACH := 0.045      # how far off the face (m) a board can be and still lie down on it

## A bar lying roughly on the faces of two or more bars that it crosses diagonally: it lies flat on that face, keeping
## its direction. (A let-in brace across studs, or a brace from a stud down to a plate.)
static func _brace(g: Grabbable, d: Dictionary) -> bool:
	var gb := g.global_basis
	var ext: Vector3 = d["ext"]
	var L: int = d["L"]
	var centre: Vector3 = g.to_global(d["c"])
	var l_dir := col(gb, L)
	var best_n := 0
	var best_m := Vector3.ZERO
	var best_o: Grabbable = null
	var best_dist := 0.0
	var best_face := -1
	var near := _others(g, centre, ext[L] * 0.5 + 1.2)
	for o in near:
		var od := dims(o)
		if not is_bar(od):
			continue
		var ob: Basis = o.global_basis
		var oext: Vector3 = od["ext"]
		var oc: Vector3 = o.to_global(od["c"])
		for k in 3:
			if k == od["L"]:
				continue
			for sg in [-1.0, 1.0]:
				var m: Vector3 = col(ob, k) * sg
				# which of g's two cross axes lies against this face
				var fa := -1
				for cand in [d["T"], d["W"]]:
					if absf(col(gb, cand).dot(m)) > 0.95:
						fa = cand
						break
				if fa < 0:
					continue
				var face_pt: Vector3 = oc + m * oext[k] * 0.5
				var dist := (centre - face_pt).dot(m)
				if absf(dist - ext[fa] * 0.5) > BRACE_REACH:
					continue
				# count the bars that share this face plane and that g crosses diagonally
				var n := 0
				for o2 in near:
					var o2d := dims(o2)
					if not is_bar(o2d):
						continue
					var o2b: Basis = o2.global_basis
					var o2ext: Vector3 = o2d["ext"]
					var o2c: Vector3 = o2.to_global(o2d["c"])
					var l2 := col(o2b, o2d["L"])
					var in_plane := (l2 - m * l2.dot(m)).normalized()
					var lg := (l_dir - m * l_dir.dot(m)).normalized()
					var ang := rad_to_deg(acos(clampf(absf(in_plane.dot(lg)), 0.0, 1.0)))
					if ang < BRACE_MIN_DEG or ang > BRACE_MAX_DEG:
						continue
					# o2 must have a face in this plane, and sit under g's length
					var shares := false
					for k2 in 3:
						if k2 != o2d["L"] and absf(col(o2b, k2).dot(m)) > 0.95:
							var fp2 := o2c + col(o2b, k2) * signf(col(o2b, k2).dot(m)) * o2ext[k2] * 0.5
							if absf((fp2 - face_pt).dot(m)) < 0.02:
								shares = true
					if not shares:
						continue
					# do the two centre lines actually cross, inside both boards?
					var e1 := lg
					var e2 := m.cross(lg).normalized()
					var bb2 := in_plane.dot(e2)
					if absf(bb2) < 0.05:
						continue
					var u := (centre.dot(e2) - o2c.dot(e2)) / bb2
					var t := o2c.dot(e1) + u * in_plane.dot(e1) - centre.dot(e1)
					if absf(t) > ext[L] * 0.5 + 0.03 or absf(u) > o2ext[o2d["L"]] * 0.5 + 0.03:
						continue
					n += 1
				if n > best_n:
					best_n = n
					best_m = m
					best_o = o
					best_dist = dist
					best_face = fa
	if best_n < 2 or best_o == null:
		return false
	var lg2 := (l_dir - best_m * l_dir.dot(best_m)).normalized()
	var basis := basis_from(best_face, best_m, L, lg2)
	var centre_world := centre + best_m * (ext[best_face] * 0.5 + 0.0003 - best_dist)
	_finish(g, best_o, basis, centre_world, d)
	return true

# ------------------------------------------------------------------ rafters
static func _rafter(g: Grabbable, d: Dictionary) -> bool:
	var gb := g.global_basis
	var ext: Vector3 = d["ext"]
	var L: int = d["L"]
	var axis := col(gb, L)
	var tilt := rad_to_deg(asin(clampf(absf(axis.y), 0.0, 1.0)))
	if tilt < 15.0 or tilt > 62.0:
		return false
	var half := ext[L] * 0.5
	var up_sign := 1.0 if axis.y >= 0.0 else -1.0
	var low_s := -1 if up_sign > 0.0 else 1   # local end sign of the lower end
	var low: Vector3 = g.to_global((d["c"] as Vector3) + unit(L) * float(low_s) * half)
	var best_o: Grabbable = null
	var best_gap := INF
	var best_od := {}
	var best_rel := Vector3.ZERO
	for o in _others(g, low, 3.0):
		var od := dims(o)
		if not is_bar(od):
			continue
		var ob: Basis = o.global_basis
		if absf(col(ob, od["L"]).y) > 0.25:
			continue
		var oext: Vector3 = od["ext"]
		var top_y: float = o.global_position.y
		var cw: Vector3 = o.to_global(od["c"])
		top_y = cw.y
		for k in 3:
			top_y += absf(col(ob, k).y) * oext[k] * 0.5
		var rel: Vector3 = o.to_local(low) - (od["c"] as Vector3)
		var la: int = od["L"]
		if absf(rel[la]) > oext[la] * 0.5 + 0.05:
			continue
		var gap: float = low.y - top_y
		if gap < -0.06 or gap > 0.1:
			continue
		if absf(gap) < best_gap:
			best_gap = absf(gap)
			best_o = o
			best_od = od
			best_rel = rel
	if best_o == null:
		return false
	var o := best_o
	var od := best_od
	var ob: Basis = o.global_basis
	var oext: Vector3 = od["ext"]
	var la: int = od["L"]
	var plate_dir := col(ob, la)
	plate_dir.y = 0.0
	plate_dir = plate_dir.normalized()
	var perp := Vector3(-plate_dir.z, 0.0, plate_dir.x)
	var dir_h := axis
	dir_h.y = 0.0
	dir_h = dir_h.normalized()
	if dir_h.dot(perp) < 0.0:
		perp = -perp
	var u: float = best_rel[la] + oext[la] * 0.5
	var piece_along_plate: float = ext[d["T"]]
	var u_snap := _spaced(u, piece_along_plate, oext[la])
	var plate_point: Vector3 = o.to_global((od["c"] as Vector3) + unit(la) * (u_snap - oext[la] * 0.5))
	var plate_top := o.to_global(od["c"]).y
	for k in 3:
		plate_top += absf(col(ob, k).y) * oext[k] * 0.5
	var pitch := 45.0
	var best_diff := INF
	for pc in RAFTER_PITCHES:
		if absf(float(pc) - tilt) < best_diff:
			best_diff = absf(float(pc) - tilt)
			pitch = pc
	# a ridge board near the top end sets the pitch exactly: the rafter runs from the plate up to meet it
	var ridge := _ridge_for(g, d, perp, plate_dir, Vector3(plate_point.x, plate_top, plate_point.z), up_sign)
	if not ridge.is_empty():
		pitch = ridge["pitch"]
	var pr := deg_to_rad(pitch)
	var long_dir := (perp * cos(pr) + Vector3.UP * sin(pr)) * up_sign
	var up_long := perp * cos(pr) + Vector3.UP * sin(pr)
	var face_up := Vector3(-perp.x * sin(pr), cos(pr), -perp.z * sin(pr))   # across the width, in the slope's vertical plane
	var W: int = d["W"]
	var wdir := face_up * (1.0 if col(gb, W).dot(face_up) >= 0.0 else -1.0)
	var basis := basis_from(L, long_dir, W, wdir)
	# the end centre sits so that the end's lowest corner rests on the plate's top face
	var end_point := Vector3(plate_point.x, plate_top + ext[W] * 0.5 * cos(pr) + 0.0003, plate_point.z)
	var centre_world := end_point + up_long * half
	_finish(g, o, basis, centre_world, d)
	return true

## A horizontal ridge board running along the plate, higher than it, whose face the rafter's top end reaches.
## Returns {} or {"pitch": degrees, "ridge": the board}.
static func _ridge_for(g: Grabbable, d: Dictionary, perp: Vector3, plate_dir: Vector3, heel: Vector3, up_sign: float) -> Dictionary:
	var ext: Vector3 = d["ext"]
	var L: int = d["L"]
	var top: Vector3 = g.to_global((d["c"] as Vector3) + unit(L) * (ext[L] * 0.5) * up_sign)
	for o in _others(g, top, 2.5):
		var od := dims(o)
		if not is_bar(od):
			continue
		var ob: Basis = o.global_basis
		var oext: Vector3 = od["ext"]
		var rd := col(ob, od["L"])
		if absf(rd.y) > 0.25 or absf(rd.dot(plate_dir)) < 0.9:
			continue
		var oc: Vector3 = o.to_global(od["c"])
		# the ridge's extent across the plate direction (horizontal) and in height
		var half_h := 0.0
		var half_v := 0.0
		for k in 3:
			if k == od["L"]:
				continue
			half_h += absf(col(ob, k).dot(perp)) * oext[k] * 0.5
			half_v += absf(col(ob, k).y) * oext[k] * 0.5
		# its position in the vertical plane of the rafter
		var run := (oc - heel).dot(perp)
		var rise := oc.y - heel.y
		if run < 0.2 or rise < 0.15:
			continue
		# does the rafter's top end come near the ridge's face (not the ridge's centre line, which is a rafter's width off)?
		var gap_h := absf((top - oc).dot(perp)) - half_h
		var gap_v := absf(top.y - oc.y) - half_v
		if gap_h > 0.3 or gap_v > 0.3:
			continue
		var face_run := run - half_h                 # the ridge's near face
		var target_rise := rise                      # meet it at its centre height
		var pitch := rad_to_deg(atan2(target_rise, face_run))
		if pitch < 15.0 or pitch > 62.0:
			continue
		return {"pitch": pitch, "ridge": o}
	return {}

# ------------------------------------------------------------------ sheathing
static func _sheathing(g: Grabbable, d: Dictionary) -> bool:
	var gb := g.global_basis
	var ext: Vector3 = d["ext"]
	var T: int = d["T"]
	var n_g := col(gb, T)
	var centre: Vector3 = g.to_global(d["c"])
	var best_o: Grabbable = null
	var best_gap := INF
	var best_m := Vector3.ZERO
	var best_dist := 0.0
	var best_od := {}
	for o in _others(g, centre, ext[d["L"]] + 1.5):
		var od := dims(o)
		if not is_bar(od):
			continue
		var ob: Basis = o.global_basis
		var oext: Vector3 = od["ext"]
		var oc: Vector3 = o.to_global(od["c"])
		# o's centre must lie under the sheet
		var rel_g: Vector3 = g.to_local(oc) - (d["c"] as Vector3)
		if absf(rel_g[d["L"]]) > ext[d["L"]] * 0.5 or absf(rel_g[d["W"]]) > ext[d["W"]] * 0.5:
			continue
		for k in 3:
			for sg in [-1.0, 1.0]:
				var m: Vector3 = col(ob, k) * sg
				if absf(m.dot(n_g)) < 0.978:
					continue
				var face_pt: Vector3 = oc + m * oext[k] * 0.5
				var dist := (centre - face_pt).dot(m)
				var gap := absf(dist - ext[T] * 0.5)
				if gap < best_gap and dist > -0.01 and gap < 0.05:
					best_gap = gap
					best_o = o
					best_m = m
					best_dist = dist
					best_od = od
	if best_o == null:
		return false
	var ob: Basis = best_o.global_basis
	var m := best_m
	var in_plane: Array = []
	for k in 3:
		if absf(col(ob, k).dot(m)) < 0.2:
			in_plane.append(k)
	var Ld: int = d["L"]
	var p: int = in_plane[0] if absf(col(gb, Ld).dot(col(ob, in_plane[0]))) >= absf(col(gb, Ld).dot(col(ob, in_plane[1]))) else in_plane[1]
	var ldir: Vector3 = col(ob, p) * (1.0 if col(gb, Ld).dot(col(ob, p)) >= 0.0 else -1.0)
	var basis := basis_from(T, m, Ld, ldir)
	var centre_world := centre + m * (ext[T] * 0.5 + 0.0003 - best_dist)
	_finish(g, best_o, basis, centre_world, d)
	return true
