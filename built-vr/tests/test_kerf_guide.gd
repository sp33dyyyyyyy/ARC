extends RefCounted
## The saw follows the groove it started: hand wobble is soaked up, a hard pull or lifting out releases it.

func _kerf() -> CutProgress:
	# a crosscut plane z = 0 through a 100 mm wide board, cutting downward from the top face (y = 0.05)
	var solid := ConvexSolid.from_box(Vector3(0.047, 0.1, 1.0))
	var k := CutProgress.create(solid, Vector3(0, 0, 1), 0.0, Vector3(0, -1, 0), Vector3(0, 0.049, 0))
	k.depth = 0.02
	return k

func _tool_pose(origin: Vector3, roll_deg := 0.0, yaw_deg := 0.0) -> Transform3D:
	# saw frame: blade normal = local X; give it the orientation of the aligned saw (normal along z)
	var base := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))
	return Transform3D(base * Basis.from_euler(Vector3(deg_to_rad(roll_deg), deg_to_rad(yaw_deg), 0)), origin)

const PARAMS := {"clamp_depth": true, "margin": 0.006, "lateral_release_m": 0.06, "tilt_release_deg": 28.0, "lift_release_m": 0.03}
const REF := Vector3(0, -0.067, -0.30)

func run() -> void:
	var k := _kerf()
	var piece := Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 0))   # the board sits at y = 1 in the world
	var inv_off := Vector3(0, 1.0, 0)

	var on_line := KerfGuide.constrain(piece, k, _tool_pose(inv_off + Vector3(0.1, 0.08, 0.0)), REF, PARAMS)
	T.eq(on_line["released"], false, "a saw on the line stays guided")
	T.near((piece.affine_inverse() * on_line["transform"]).origin.z, 0.0, 1e-6, "on the line it stays on the line")

	var drift := KerfGuide.constrain(piece, k, _tool_pose(inv_off + Vector3(0.1, 0.08, 0.03)), REF, PARAMS)
	T.eq(drift["released"], false, "3 cm of sideways wobble is still guided")
	T.near((piece.affine_inverse() * drift["transform"]).origin.z, 0.0, 1e-6, "wobble is soaked up: the saw stays on the kerf plane")

	var tilt := KerfGuide.constrain(piece, k, _tool_pose(inv_off + Vector3(0.1, 0.08, 0.0), 0.0, 15.0), REF, PARAMS)
	T.eq(tilt["released"], false, "a 15 degree twist is still guided")
	var n_after: Vector3 = (tilt["transform"] as Transform3D).basis.x
	T.truthy(absf(n_after.dot(Vector3(0, 0, 1))) > 0.9999, "the blade is turned back into the kerf plane")

	var yank := KerfGuide.constrain(piece, k, _tool_pose(inv_off + Vector3(0.1, 0.08, 0.09)), REF, PARAMS)
	T.eq(yank["released"], true, "pulling 9 cm sideways tears the saw out of the kerf")
	var twist := KerfGuide.constrain(piece, k, _tool_pose(inv_off + Vector3(0.1, 0.08, 0.0), 0.0, 40.0), REF, PARAMS)
	T.eq(twist["released"], true, "a 40 degree wrench tears it out too")

	# depth: the teeth may only go as deep as the cut has got (+ margin)
	var deep_target := _tool_pose(inv_off + Vector3(0.1, 0.0, 0.0))        # teeth far below the groove bottom
	var limited := KerfGuide.constrain(piece, k, deep_target, REF, PARAMS)
	var teeth_local := (piece.affine_inverse() * (limited["transform"] as Transform3D)) * REF
	T.truthy(teeth_local.dot(k.dir) <= k.s0 + k.depth + 0.006 + 1e-6, "the blade cannot go deeper than the cut")
	T.eq(limited["released"], false, "pressing down hard does not release it")

	# lifting the saw out of the wood releases it
	var out := KerfGuide.constrain(piece, k, _tool_pose(inv_off + Vector3(0.1, 0.22, 0.0)), REF, PARAMS)
	T.eq(out["released"], true, "lifting the teeth well above the surface frees the saw")

	# circular-saw style: no depth clamp
	var free_depth := {"clamp_depth": false, "margin": 0.0, "lateral_release_m": 0.06, "tilt_release_deg": 28.0, "lift_release_m": 1e9}
	var travel := KerfGuide.constrain(piece, k, deep_target, REF, free_depth)
	T.eq(travel["released"], false, "without a depth clamp only sideways force matters")
	T.near((piece.affine_inverse() * (travel["transform"] as Transform3D)).origin.y, 0.0, 1e-6, "and height is left to the hand")

	# the grip a held, smoothed material uses
	var v := Vector3.ZERO
	var pos := Vector3.ZERO
	var target := Vector3(1.0, 0.0, 0.0)
	var peak_accel := 0.0
	var overshoot := 0.0
	var dt := 1.0 / 72.0
	for i in 72 * 4:
		var nv := HoldController.follow_velocity(pos, target, v, 4.0, 1, dt, 1.0)
		peak_accel = maxf(peak_accel, (nv - v).length() / dt)
		v = nv
		pos += v * dt
		overshoot = maxf(overshoot, pos.x - 1.0)
	T.truthy(pos.distance_to(target) < 0.003, "a smooth-held 4 kg board settles on the hand, off by %f" % pos.distance_to(target))
	T.truthy(overshoot < 0.02, "and does not overshoot, by %f" % overshoot)
	T.truthy(peak_accel < 90.0, "and never jerks harder than 90 m/s2, peak %f" % peak_accel)
	var first := HoldController.follow_velocity(Vector3.ZERO, Vector3(1, 0, 0), Vector3.ZERO, 4.0, 1, dt, 1.0)
	var old := HoldController.hold_velocity(Vector3.ZERO, Vector3(1, 0, 0), 4.0, 1, dt, 1.0)
	T.truthy(first.length() < old.length() * 0.6, "the first frame is gentler than the old stiff grip")
	var light := HoldController.follow_velocity(Vector3.ZERO, Vector3(0.1, 0, 0), Vector3.ZERO, 0.5, 1, dt, 1.0).length()
	var heavy := HoldController.follow_velocity(Vector3.ZERO, Vector3(0.1, 0, 0), Vector3.ZERO, 40.0, 1, dt, 1.0).length()
	T.truthy(heavy < light, "heavy things ease into motion more slowly")
	var turn_v := Vector3.ZERO
	var cur := Basis.IDENTITY
	var goal := Basis(Vector3.UP, deg_to_rad(80.0))
	for i in 72 * 3:
		turn_v = HoldController.follow_angular(cur, goal, turn_v, 4.0, 1, dt, 1.0)
		cur = (Basis(turn_v.normalized(), turn_v.length() * dt) * cur).orthonormalized() if turn_v.length() > 1e-6 else cur
	var left := rad_to_deg((goal.get_rotation_quaternion() * cur.get_rotation_quaternion().inverse()).get_angle())
	T.truthy(left < 1.0, "orientation settles too, %f degrees off" % left)
