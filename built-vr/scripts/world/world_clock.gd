class_name WorldClock
extends RefCounted
## Pure time-of-day maths for the sun.

const SUN_YAW_DEG := -30.0

static func _wrap(hour: float) -> float:
	return fposmod(hour, 24.0)

## 90 at noon, 0 at 06:00 and 18:00, -90 at midnight.
static func sun_elevation_deg(hour: float) -> float:
	return 90.0 - absf(_wrap(hour) - 12.0) * 15.0

static func sun_rotation_deg(hour: float) -> Vector3:
	return Vector3(-sun_elevation_deg(hour), SUN_YAW_DEG, 0.0)

## Direct light strength: 0 below -4 degrees, full from 20 degrees up.
static func light_energy(hour: float) -> float:
	return clampf((sun_elevation_deg(hour) + 4.0) / 24.0, 0.0, 1.0)
