class_name MasonryBond
extends RefCounted
## Laying masonry: a brick or block let go against a face that has a bed of WET mortar snaps onto it, squared up, on a 10 mm
## joint (half-brick bond along a course), and is bonded by a rigid joint until picked up. Mortar that has dried (30 s after
## it went on the brick) no longer works.

const REACH := 0.10

static func try_lay(g: Grabbable) -> bool:
	if not is_instance_valid(g) or not g.is_inside_tree() or g.is_held() or not (g is MasonryUnit):
		return false
	var u := g as MasonryUnit
	var us := u.size_m()
	var best_o: MasonryUnit = null
	var best_f := -1
	var best_score := INF
	var best_ku := 0
	for n in u.get_tree().get_nodes_in_group("masonry"):
		var o := n as MasonryUnit
		if o == null or o == u or not is_instance_valid(o) or not o.is_inside_tree():
			continue
		for f in o.wet_faces():
			var n_w: Vector3 = (o.global_basis * MasonryUnit.face_normal_local(f)).normalized()
			var c_w: Vector3 = o.global_position + o.global_basis * o.face_centre_local(f)
			# which of u's axes would face the joint
			var ku := 0
			var bestd := -1.0
			for k in 3:
				var dd := absf(u.global_basis[k].dot(n_w))
				if dd > bestd:
					bestd = dd
					ku = k
			if bestd < 0.8:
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
				best_o = o
				best_f = f
				best_ku = ku
	if best_o == null:
		return false
	_place(u, best_o, best_f, best_ku)
	return true

static func _place(u: MasonryUnit, o: MasonryUnit, f: int, ku: int) -> void:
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
	u.global_transform = Transform3D(basis, pos)
	u.linear_velocity = Vector3.ZERO
	u.angular_velocity = Vector3.ZERO
	o.use_bed(f)
	Snap._join(o, u)
	Sfx.play_at(&"squish", pos, 0.6, 1.1)
