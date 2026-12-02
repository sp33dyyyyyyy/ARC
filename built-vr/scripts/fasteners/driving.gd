class_name Driving
extends RefCounted
## Rules for driving fasteners by hand. Pure maths.

const MIN_EFFECTIVE_SPEED := 0.6   # m/s of hammer head along the nail; slower is a tap that does nothing
const NAIL_K := 0.4
const GLANCING_DEG := 60.0
const BEND_START_DEG := 15.0
const STUCK_BEND_DEG := 45.0
const SCREW_MAX_MISALIGN_DEG := 25.0

## One hammer blow. Returns {advance_mm, bend_deg} (bend_deg is what this blow adds).
static func nail_advance_mm(head_speed: float, angle_deg: float, resistance: float, length_mm: float, depth_mm: float, bend_deg: float = 0.0) -> Dictionary:
	var none := {"advance_mm": 0.0, "bend_deg": 0.0}
	if bend_deg >= STUCK_BEND_DEG or angle_deg >= GLANCING_DEG:
		return none
	var eff := head_speed * cos(deg_to_rad(angle_deg))
	if eff < MIN_EFFECTIVE_SPEED:
		return none
	var adv := NAIL_K * pow(eff, 1.5) / maxf(resistance, 0.1)
	adv *= maxf(0.2, 1.0 - bend_deg / STUCK_BEND_DEG)
	adv = minf(adv, maxf(length_mm - depth_mm, 0.0))
	var bend := 0.0
	if angle_deg > BEND_START_DEG:
		bend = (angle_deg - BEND_START_DEG) * 0.5 * clampf(eff / 3.0, 0.3, 2.0)
	return {"advance_mm": adv, "bend_deg": bend}

## A screwdriver twist. `delta_rad` > 0 is clockwise (drives in). Harder wood slows it a little.
static func screw_advance_mm(delta_rad: float, pitch_mm: float, resistance: float, misalign_deg: float) -> float:
	if delta_rad <= 0.0 or misalign_deg > SCREW_MAX_MISALIGN_DEG:
		return 0.0
	var hard := 1.0 if resistance <= 0.6 else 0.6 / resistance
	return delta_rad / TAU * pitch_mm * hard

static func screw_extract_mm(delta_rad: float, pitch_mm: float) -> float:
	return -delta_rad / TAU * pitch_mm if delta_rad < 0.0 else 0.0
