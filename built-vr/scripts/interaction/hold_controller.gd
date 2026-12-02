class_name HoldController
extends RefCounted
## Gameplay tuning (not physics): how fast a held object may follow the hand.
## Heavier objects lag behind; a second hand helps. Weight is communicated by inertia, not force.

const MIN_SPEED := 0.3
const BASE_SPEED := 7.0
const MASS_SCALE := 4.0
const WRIST_STIFFNESS := 260.0               # N*m the wrist can resist per radian of droop
const MAX_DROOP := 0.35                      # about 20 degrees

static func max_hold_speed(mass_kg: float, hands: int, feel: float = 1.0) -> float:
	return maxf(MIN_SPEED, BASE_SPEED / (1.0 + mass_kg * feel / (maxi(hands, 1) * MASS_SCALE)))

## Where a long object should be when two hands hold it: it lines up with the line between the hands and swings round
## on them, rather than just averaging the two hand poses. `hand_*` are the hands' transforms, `offset_*` the
## hand-to-object offsets taken when each hand gripped. Short objects (hands less than 15 cm apart on it) and
## hands that coincide fall back to the plain average.
static func two_hand_pose(hand_a: Transform3D, hand_b: Transform3D, offset_a: Transform3D, offset_b: Transform3D) -> Transform3D:
	var pose_a := hand_a * offset_a
	var pose_b := hand_b * offset_b
	var qa := pose_a.basis.get_rotation_quaternion()
	var qb := pose_b.basis.get_rotation_quaternion()
	var avg_basis := Basis(qa.slerp(qb, 0.5))
	var avg_pos := (pose_a.origin + pose_b.origin) * 0.5
	var ga := offset_a.affine_inverse().origin          # where each hand is on the object, in the object's own space
	var gb := offset_b.affine_inverse().origin
	var d_local := gb - ga
	var world_d := hand_b.origin - hand_a.origin
	if d_local.length() < 0.15 or world_d.length() < 0.05:
		return Transform3D(avg_basis, avg_pos)
	var current := (avg_basis * d_local).normalized()
	var want := world_d.normalized()
	var swing := Quaternion(current, want)
	var basis := Basis(swing) * avg_basis
	var mid_hands := (hand_a.origin + hand_b.origin) * 0.5
	var mid_local := (ga + gb) * 0.5
	return Transform3D(basis, mid_hands - basis * mid_local)

## A long or heavy piece in one hand sags at the far end: gravity at its centre of mass pulls on the wrist with a
## torque, and the wrist gives by an angle in proportion. Returns [position, basis] of the drooped target (the piece
## turns about the hand). A short light piece (almost no torque) is left alone, and so is one hanging straight down.
static func wrist_droop(hand_origin: Vector3, target_pos: Vector3, target_basis: Basis, mass_kg: float, feel: float = 1.0) -> Array:
	var d := target_pos - hand_origin
	var torque := d.cross(Vector3(0.0, -mass_kg * 9.81, 0.0))
	var mag := torque.length()
	if mag < 0.5:
		return [target_pos, target_basis]
	var angle := minf(mag * feel / WRIST_STIFFNESS, MAX_DROOP)
	var rot := Basis(torque / mag, angle)
	return [hand_origin + rot * d, rot * target_basis]

## Velocity that moves `current` toward `target` this step, clamped to the hold speed.
static func hold_velocity(current: Vector3, target: Vector3, mass_kg: float, hands: int, dt: float, feel: float = 1.0) -> Vector3:
	var v := (target - current) / maxf(dt, 0.001)
	return v.limit_length(max_hold_speed(mass_kg, hands, feel))

## Angular velocity (rad/s) that rotates basis `current` toward `target`, clamped by weight.
static func hold_angular_velocity(current: Basis, target: Basis, mass_kg: float, hands: int, dt: float, feel: float = 1.0) -> Vector3:
	var q_err := target.get_rotation_quaternion() * current.get_rotation_quaternion().inverse()
	if q_err.w < 0.0:
		q_err = -q_err
	var angle := 2.0 * acos(clampf(q_err.w, -1.0, 1.0))
	if angle < 0.0001:
		return Vector3.ZERO
	var axis := Vector3(q_err.x, q_err.y, q_err.z).normalized()
	var max_rate := 12.0 / (1.0 + mass_kg * feel / (maxi(hands, 1) * 6.0))
	return axis * minf(angle / maxf(dt, 0.001), maxf(max_rate, 1.0))

## Smooth, damped following for held materials (timber, sheets, equipment): a critically damped spring toward
## the hand, capped by the weight-based speed limit, with acceleration limited so velocity never jumps.
## Heavier things ease in more slowly. (Tools keep the stiff `hold_velocity` so swings and strokes stay accurate.)
static func follow_velocity(pos: Vector3, target: Vector3, vel: Vector3, mass_kg: float, hands: int, dt: float, feel: float = 1.0) -> Vector3:
	var m := clampf(mass_kg / 60.0, 0.0, 1.0)
	var gain := lerpf(12.0, 6.0, m)
	var tau := 1.0 / (4.0 * gain)
	var a_max := lerpf(60.0, 25.0, m)
	var desired := ((target - pos) * gain).limit_length(max_hold_speed(mass_kg, hands, feel))
	var smoothed := vel.lerp(desired, 1.0 - exp(-dt / tau))
	return vel + (smoothed - vel).limit_length(a_max * dt)

static func follow_angular(current: Basis, target: Basis, avel: Vector3, mass_kg: float, hands: int, dt: float, feel: float = 1.0) -> Vector3:
	var m := clampf(mass_kg / 60.0, 0.0, 1.0)
	var q_err := target.get_rotation_quaternion() * current.get_rotation_quaternion().inverse()
	if q_err.w < 0.0:
		q_err = -q_err
	var angle := 2.0 * acos(clampf(q_err.w, -1.0, 1.0))
	var gain := lerpf(12.0, 6.0, m)
	var desired := Vector3.ZERO
	if angle > 0.0001:
		var axis := Vector3(q_err.x, q_err.y, q_err.z).normalized()
		var max_rate := maxf(12.0 / (1.0 + mass_kg * feel / (maxi(hands, 1) * 6.0)), 1.0)
		desired = axis * minf(angle * gain, max_rate)
	var tau := 1.0 / (4.0 * gain)
	var a_max := lerpf(160.0, 50.0, m)
	var smoothed := avel.lerp(desired, 1.0 - exp(-dt / tau))
	return avel + (smoothed - avel).limit_length(a_max * dt)
