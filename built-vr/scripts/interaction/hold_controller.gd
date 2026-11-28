class_name HoldController
extends RefCounted
## Gameplay tuning (not physics): how fast a held object may follow the hand.
## Heavier objects lag behind; a second hand helps. Weight is communicated by inertia, not force.

const MIN_SPEED := 0.3
const BASE_SPEED := 7.0
const MASS_SCALE := 4.0

static func max_hold_speed(mass_kg: float, hands: int, feel: float = 1.0) -> float:
	return maxf(MIN_SPEED, BASE_SPEED / (1.0 + mass_kg * feel / (maxi(hands, 1) * MASS_SCALE)))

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
