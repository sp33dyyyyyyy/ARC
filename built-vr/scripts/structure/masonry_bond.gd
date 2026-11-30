class_name MasonryBond
extends RefCounted
## Laying masonry: a brick or block let go against a face that has a bed of WET mortar snaps onto it, squared up, on a 10 mm
## joint (half-brick bond along a course), and is bonded by a rigid joint until picked up. Mortar that has dried (30 s after
## it went on the brick) no longer works.

const REACH := 0.16            # how far from its seat a unit can be let go and still snap on
const MIN_ALIGN := 0.65        # how square to the joint it must be (cosine: about 50 degrees off is still fine)

## Where `u` would be laid, or {} if nothing would take it: {o, f, ku, uf, wet_on_o, score}. The unit `o` the bed is on
## may be the neighbour (a bed trowelled on its face) or `u` itself (a bed on `u`'s own face, from dipping it).
static func find_target(u: MasonryUnit) -> Dictionary:
	var us := u.size_m()
	var best := {}
	var best_score := INF
	for n in u.get_tree().get_nodes_in_group("masonry"):
		var o := n as MasonryUnit
		if o == null or o == u or not is_instance_valid(o) or not o.is_inside_tree():
			continue
		for f in 6:
			var wet_o := o.bed_wet(f)
			var n_w: Vector3 = (o.global_basis * MasonryUnit.face_normal_local(f)).normalized()
			var c_w: Vector3 = o.global_position + o.global_basis * o.face_centre_local(f)
			# which of u's axes would face the joint, and which of its faces
			var ku := 0
			var bestd := -1.0
			for k in 3:
				var dd := absf(u.global_basis[k].dot(n_w))
				if dd > bestd:
					bestd = dd
					ku = k
			if bestd < MIN_ALIGN:
				continue
			var uf := ku * 2 + (0 if u.global_basis[ku].dot(-n_w) >= 0.0 else 1)       # u's face turned towards the joint
			if not wet_o and not u.bed_wet(uf):
				continue
			var hu := us[ku] * 0.5
			var delta := u.global_position - c_w
			var along := delta.dot(n_w)
			var lateral := delta - n_w * along
			if absf(along - (hu + MasonryUnit.JOINT)) > REACH or lateral.length() > o.size_m().length() * 0.6 + us.length() * 0.3:
				continue
			var score := absf(along - (hu + MasonryUnit.JOINT)) + lateral.length() * 0.5
			if score < best_score:
				best_score = score
				best = {"o": o, "f": f, "ku": ku, "uf": uf, "wet_on_o": wet_o, "score": score}
	# a set concrete slab with mortar on it (or a unit with mortar on its base) takes the first course
	for n in u.get_tree().get_nodes_in_group("concrete_moulds"):
		var m := n as ConcreteMould
		if m == null or not is_instance_valid(m) or not m.is_inside_tree() or not m.hard:
			continue
		var n_w := m.global_basis.y.normalized()
		var ku := 0
		var bestd := -1.0
		for k in 3:
			var dd := absf(u.global_basis[k].dot(n_w))
			if dd > bestd:
				bestd = dd
				ku = k
		if bestd < MIN_ALIGN:
			continue
		var uf := ku * 2 + (0 if u.global_basis[ku].dot(-n_w) >= 0.0 else 1)
		var wet_m := m.bed_wet()
		if not wet_m and not u.bed_wet(uf):
			continue
		var c_w := m.to_global(Vector3(0, m.top_local_y(), 0))
		var hu := us[ku] * 0.5
		var delta := u.global_position - c_w
		var along := delta.dot(n_w)
		var local := m.global_basis.inverse() * (delta - n_w * along)
		if absf(along - (hu + MasonryUnit.JOINT)) > REACH or absf(local.x) > ConcreteMould.INTERIOR.x * 0.5 + 0.05 or absf(local.z) > ConcreteMould.INTERIOR.y * 0.5 + 0.05:
			continue
		var score := absf(along - (hu + MasonryUnit.JOINT)) + Vector2(local.x, local.z).length() * 0.5
		if score < best_score:
			best_score = score
			best = {"o": null, "mould": m, "f": 2, "ku": ku, "uf": uf, "wet_on_o": wet_m, "score": score}
	return best

static func try_lay(g: Grabbable) -> bool:
	if not is_instance_valid(g) or not g.is_inside_tree() or g.is_held() or not (g is MasonryUnit):
		return false
	var u := g as MasonryUnit
	var t := find_target(u)
	if t.is_empty():
		return false
	if t.has("mould"):
		var m: ConcreteMould = t["mould"]
		u.global_transform = _pose_on_slab(u, m, t["ku"])
		u.linear_velocity = Vector3.ZERO
		u.angular_velocity = Vector3.ZERO
		if t["wet_on_o"]:
			m.use_bed()
		else:
			u.use_bed(t["uf"])
		Snap._join(m, u)
		Sfx.play_at(&"squish", u.global_position, 0.6, 1.1)
		FlightLog.log("laid %s on the concrete slab" % u.unit_id)
		return true
	_place(u, t["o"], t["f"], t["ku"])
	if t["wet_on_o"]:
		(t["o"] as MasonryUnit).use_bed(t["f"])
	else:
		u.use_bed(t["uf"])
	Snap._join(t["o"], u)
	Sfx.play_at(&"squish", u.global_position, 0.6, 1.1)
	FlightLog.log("laid %s on a %s bed (score %.3f)" % [u.unit_id, "neighbour's" if t["wet_on_o"] else "own", float(t["score"])])
	return true

## What happens when a unit is let go: it is laid if it can be, otherwise it says why not (when it is near other masonry).
static func release(g: Grabbable) -> bool:
	if try_lay(g):
		return true
	if is_instance_valid(g) and g is MasonryUnit and g.is_inside_tree():
		(g as MasonryUnit).explain_not_laid()
	return false

## The pose `u` would be snapped to right now (a ghost shows it while the unit is held), or null.
static func preview(u: MasonryUnit) -> Variant:
	var t := find_target(u)
	if t.is_empty():
		return null
	if t.has("mould"):
		return _pose_on_slab(u, t["mould"], t["ku"])
	return _pose(u, t["o"], t["f"], t["ku"])

## Everything bonded to `g`, directly or through other bonds.
static func cluster(g: Grabbable) -> Array:
	var seen := {g.get_instance_id(): g}
	var frontier: Array = [g]
	while not frontier.is_empty():
		var cur: Grabbable = frontier.pop_back()
		for e in cur.get_meta("snap_joints", []):
			var other = e["other"]
			if is_instance_valid(other) and not seen.has(other.get_instance_id()):
				seen[other.get_instance_id()] = other
				frontier.append(other)
	return seen.values()

## `u` sitting on the set slab: flat on its top on a 10 mm bed, lined up with the slab's long side, kept inside its edges.
static func _pose_on_slab(u: MasonryUnit, m: ConcreteMould, ku: int) -> Transform3D:
	var us := u.size_m()
	var mb := m.global_basis
	var n_w := mb.y.normalized()
	var other_u: Array = []
	for k in 3:
		if k != ku:
			other_u.append(k)
	var j: int = other_u[0]
	var ub := u.global_basis
	var along_x := absf(ub[j].dot(mb.x)) >= absf(ub[j].dot(mb.z))
	var cj: Vector3 = (mb.x if along_x else mb.z) * (1.0 if ub[j].dot(mb.x if along_x else mb.z) >= 0.0 else -1.0)
	var ck: Vector3 = n_w * (1.0 if ub[ku].dot(n_w) >= 0.0 else -1.0)
	var basis := FramingSnap.basis_from(ku, ck, j, cj)
	var local := m.global_basis.inverse() * (u.global_position - m.to_global(Vector3(0, m.top_local_y(), 0)))
	var half_x: float = (us[j] if along_x else us[other_u[1]]) * 0.5
	var half_z: float = (us[other_u[1]] if along_x else us[j]) * 0.5
	var x := clampf(local.x, -ConcreteMould.INTERIOR.x * 0.5 + half_x, ConcreteMould.INTERIOR.x * 0.5 - half_x)
	var z := clampf(local.z, -ConcreteMould.INTERIOR.y * 0.5 + half_z, ConcreteMould.INTERIOR.y * 0.5 - half_z)
	var pos := m.to_global(Vector3(x, m.top_local_y(), z)) + n_w * (us[ku] * 0.5 + MasonryUnit.JOINT)
	return Transform3D(basis, pos)

## Snaps `u` into its seat against face `f` of `o`.
static func _place(u: MasonryUnit, o: MasonryUnit, f: int, ku: int) -> void:
	u.global_transform = _pose(u, o, f, ku)
	u.linear_velocity = Vector3.ZERO
	u.angular_velocity = Vector3.ZERO

static func _pose(u: MasonryUnit, o: MasonryUnit, f: int, ku: int) -> Transform3D:
	var us := u.size_m()
	var os_ := o.size_m()
	var ob := o.global_basis
	var n_w: Vector3 = (ob * MasonryUnit.face_normal_local(f)).normalized()
	var fa := MasonryUnit.face_axis(f)
	var ub := u.global_basis
	# u's axis ku faces the joint; its other two axes line up with o's two in-plane axes
	var in_plane: Array = []
	for k in 3:
		if k != fa:
			in_plane.append(k)
	var other_u: Array = []
	for k in 3:
		if k != ku:
			other_u.append(k)
	var j: int = other_u[0]
	var pa: int = in_plane[0] if absf(ub[j].dot(ob[in_plane[0]])) >= absf(ub[j].dot(ob[in_plane[1]])) else in_plane[1]
	var cj: Vector3 = ob[pa] * (1.0 if ub[j].dot(ob[pa]) >= 0.0 else -1.0)
	var ck: Vector3 = n_w * (1.0 if ub[ku].dot(n_w) >= 0.0 else -1.0)
	var basis := FramingSnap.basis_from(ku, ck, j, cj)
	# where along the face
	var rel: Vector3 = ob.inverse() * (u.global_position - (o.global_position + ob * o.face_centre_local(f)))
	var lat := Vector3.ZERO
	var long_axis: int = in_plane[0] if os_[in_plane[0]] >= os_[in_plane[1]] else in_plane[1]
	var short_axis: int = in_plane[1] if long_axis == in_plane[0] else in_plane[0]
	if n_w.dot(Vector3.UP) > 0.8:
		# a bed joint: running bond, half a unit at a time along the long axis, centred across it
		var step := os_[long_axis] * 0.5
		lat[long_axis] = clampf(roundf(rel[long_axis] / step) * step, -os_[long_axis], os_[long_axis])
		lat[short_axis] = 0.0
	else:
		# a perpend: keep the same course height as the unit it butts against, and slide along as it was
		lat[long_axis] = clampf(rel[long_axis], -os_[long_axis], os_[long_axis])
		lat[short_axis] = clampf(rel[short_axis], -os_[short_axis], os_[short_axis])
		if absf(n_w.y) < 0.3:
			var up_axis := -1
			for k in in_plane:
				if absf(ob[k].dot(Vector3.UP)) > 0.8:
					up_axis = k
			if up_axis >= 0:
				lat[up_axis] = 0.0       # same course
	var hu: float = us[ku] * 0.5
	var pos: Vector3 = o.global_position + ob * o.face_centre_local(f) + ob * lat + n_w * (hu + MasonryUnit.JOINT)
	return Transform3D(basis, pos)
