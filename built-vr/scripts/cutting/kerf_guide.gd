class_name KerfGuide
extends RefCounted
## Keeps a saw in the groove it started. Pure maths on transforms.
## The tool's origin lies on its blade plane (local X is the blade normal).

## `piece_xf`: the timber's world transform. `target`: where the hand wants the tool (world).
## `ref_local`: a point on the tool near the teeth, in tool space.
## params: clamp_depth, margin, lateral_release_m, tilt_release_deg, lift_release_m.
## Returns {transform, released}: the pose the tool is allowed to take, or released = true when the hand
## has pulled it out (too far sideways, twisted too hard, or lifted out of the wood).
static func constrain(piece_xf: Transform3D, kerf: CutProgress, target: Transform3D, ref_local: Vector3, p: Dictionary) -> Dictionary:
	var out := piece_xf.affine_inverse() * target
	var n_cur := out.basis.x.normalized()
	var sgn := 1.0 if n_cur.dot(kerf.n) >= 0.0 else -1.0
	var n_goal := kerf.n * sgn
	var tilt := rad_to_deg(acos(clampf(n_cur.dot(n_goal), -1.0, 1.0)))
	if tilt > float(p["tilt_release_deg"]):
		return {"transform": target, "released": true}
	if tilt > 0.001:
		out.basis = Basis(Quaternion(n_cur, n_goal)) * out.basis
	var dist := kerf.n.dot(out.origin) - kerf.d
	if absf(dist) > float(p["lateral_release_m"]):
		return {"transform": target, "released": true}
	out.origin -= kerf.n * dist
	if p["clamp_depth"]:
		var s := (out * ref_local).dot(kerf.dir)
		var max_s := kerf.s0 + kerf.depth + float(p["margin"])
		if s > max_s:
			out.origin -= kerf.dir * (s - max_s)
		if (out * ref_local).dot(kerf.dir) < kerf.s0 - float(p["lift_release_m"]):
			return {"transform": target, "released": true}
	return {"transform": piece_xf * out, "released": false}
