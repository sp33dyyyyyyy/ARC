class_name SpiritLevel
extends RefCounted
## Bubble maths for the spirit level. Offsets run -1..1 along the vial; +-2 degrees pins the bubble.

const FULL_SCALE_DEG := 2.0

## Angle of the level's long axis above the horizontal (degrees, signed).
static func tilt_deg(axis_world: Vector3) -> float:
	if axis_world.length() < 0.0001:
		return 0.0
	return rad_to_deg(asin(clampf(axis_world.normalized().y, -1.0, 1.0)))

## The bubble floats toward the high end.
static func bubble_offset(axis_world: Vector3) -> float:
	return clampf(tilt_deg(axis_world) / FULL_SCALE_DEG, -1.0, 1.0)

## Plumb vial: tilt of the (upright) long axis toward `across_world`.
static func plumb_offset(axis_world: Vector3, across_world: Vector3) -> float:
	if axis_world.length() < 0.0001 or across_world.length() < 0.0001:
		return 0.0
	var t := rad_to_deg(asin(clampf(axis_world.normalized().dot(across_world.normalized()), -1.0, 1.0)))
	return clampf(t / FULL_SCALE_DEG, -1.0, 1.0)

static func is_plumb_mode(axis_world: Vector3) -> bool:
	return axis_world.length() > 0.0001 and absf(axis_world.normalized().y) > 0.7

static func label(axis_world: Vector3) -> String:
	if axis_world.length() < 0.0001:
		return "Level 0.0°"
	var a := axis_world.normalized()
	if is_plumb_mode(a):
		return "Plumb %.1f°" % rad_to_deg(acos(clampf(absf(a.y), 0.0, 1.0)))
	return "Level %.1f°" % absf(tilt_deg(a))
