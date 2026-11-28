class_name Locomotion
extends RefCounted
## Pure locomotion maths (no nodes), so it can be unit-tested headless.

const DEADZONE := 0.15
const SNAP_THRESHOLD := 0.7

## Displacement for this frame. Stick up = forward (-Z) relative to where the head faces.
static func smooth_move(stick: Vector2, head_yaw_rad: float, speed: float, dt: float) -> Vector3:
	if stick.length() < DEADZONE:
		return Vector3.ZERO
	var s := stick.limit_length(1.0)
	var local := Vector3(s.x, 0.0, -s.y)
	return local.rotated(Vector3.UP, head_yaw_rad) * speed * dt

## Degrees to turn this frame: positive = clockwise from above (turn right). 0 unless armed and deflected.
static func snap_turn(stick_x: float, armed: bool, step_deg: float) -> float:
	if not armed or absf(stick_x) <= SNAP_THRESHOLD:
		return 0.0
	return step_deg * signf(stick_x)
