class_name MasonryBond
extends RefCounted
## Laying masonry: a brick or block let go above a unit that has a bed of mortar snaps onto it, squared up and
## shifted to a half-unit bond, with a 10 mm joint, and is held by a rigid joint until picked up.

const REACH := 0.09

static func try_lay(g: Grabbable) -> bool:
	if not is_instance_valid(g) or not g.is_inside_tree() or g.is_held() or not (g is MasonryUnit):
		return false
	var unit := g as MasonryUnit
	if unit.global_basis.y.y < 0.9:
		return false
	var size := unit.size_m()
	var bottom := unit.global_position - Vector3.UP * (size.y * 0.5)
	var best: MasonryUnit = null
	var best_score := INF
	for n in unit.get_tree().get_nodes_in_group("masonry"):
		var o := n as MasonryUnit
		if o == null or o == unit or not is_instance_valid(o) or not o.has_bed or o.global_basis.y.y < 0.9:
			continue
		var osize := o.size_m()
		var top := o.global_position + Vector3.UP * (osize.y * 0.5)
		var d := Vector2(bottom.x - top.x, bottom.z - top.z).length()
		var dy := absf(bottom.y - top.y)
		if d < osize.x * 0.75 and dy < REACH:
			var score := dy + d * 0.5
			if score < best_score:
				best_score = score
				best = o
	if best == null:
		return false
	var osize2 := best.size_m()
	# line up with the unit below: along it, or crossways, whichever the unit already is
	var by := best.global_basis
	var gx := unit.global_basis.x
	var axis: Vector3 = by.x if absf(gx.dot(by.x)) >= absf(gx.dot(by.z)) else by.z
	var xdir := axis * (1.0 if gx.dot(axis) >= 0.0 else -1.0)
	var basis := Basis(xdir, Vector3.UP, xdir.cross(Vector3.UP)).orthonormalized()
	# running bond: along the lower unit's long axis, slide to the nearest half-unit step; centred across it
	var rel: Vector3 = by.inverse() * (unit.global_position - best.global_position)
	var step := osize2.x * 0.5
	var rx := clampf(roundf(rel.x / step) * step, -osize2.x, osize2.x)
	var local_target := Vector3(rx, osize2.y * 0.5 + MasonryUnit.JOINT + size.y * 0.5, 0.0)
	var pos := best.global_position + by * local_target
	unit.global_transform = Transform3D(basis, pos)
	unit.linear_velocity = Vector3.ZERO
	unit.angular_velocity = Vector3.ZERO
	best.use_bed()
	Snap._join(best, unit)
	Sfx.play_at(&"squish", pos, 0.6, 1.1)
	return true
