class_name Locomotion
extends RefCounted
## Pure locomotion maths (no nodes), so it can be unit-tested headless.

const DEADZONE := 0.15
const SNAP_THRESHOLD := 0.7
const STEP_RATE := 3.0     # m/s the rig rises when stepping up onto a deck

## Displacement for this frame. Stick up = forward (-Z) relative to where the head faces.
static func smooth_move(stick: Vector2, head_yaw_rad: float, speed: float, dt: float) -> Vector3:
	if stick.length() < DEADZONE:
		return Vector3.ZERO
	var s := stick.limit_length(1.0)
	var local := Vector3(s.x, 0.0, -s.y)
	return local.rotated(Vector3.UP, head_yaw_rad) * speed * dt

## Rig movement while gripping a fixed handhold: the hand moved from `prev_local` to `cur_local` (rig space),
## so the rig goes the other way and the hand stays put in the world.
static func climb_shift(prev_local: Vector3, cur_local: Vector3) -> Vector3:
	return prev_local - cur_local

## One falling step for a rig above `target` height: returns [new_y, new_vertical_speed].
static func fall_step(y: float, vy: float, target: float, dt: float) -> Array:
	if y <= target + 0.0005:
		return [target, 0.0]
	var v := minf(vy + 9.8 * dt, 8.0)
	return [maxf(y - v * dt, target), v]

## Stepping up onto a surface: rises toward `target` at STEP_RATE m/s.
static func step_up(y: float, target: float, dt: float) -> float:
	return move_toward(y, target, STEP_RATE * dt)

## Degrees to turn this frame: positive = clockwise from above (turn right). 0 unless armed and deflected.
static func snap_turn(stick_x: float, armed: bool, step_deg: float) -> float:
	if not armed or absf(stick_x) <= SNAP_THRESHOLD:
		return 0.0
	return step_deg * signf(stick_x)
