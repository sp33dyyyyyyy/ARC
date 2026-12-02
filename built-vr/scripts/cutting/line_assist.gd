class_name LineAssist
extends RefCounted
## Cut on the pencil line you drew. When a saw starts a kerf close to, and roughly along, a straight pencil stroke, the
## kerf plane is moved onto the stroke (so the guide then holds the blade exactly on your line). Pure maths on the
## piece's "marks" meta, in the piece's own space.

const MAX_OFFSET := 0.02           # the stroke has to be this close to where the blade is
const MAX_ANGLE_DEG := 8.0         # and this close to the blade's angle
const MIN_LENGTH := 0.05
const MAX_WOBBLE := 0.004          # a stroke that wanders further than this off its own straight line is not a line

## Returns {n, d, snapped} for the kerf plane the saw is making (normal `n`, offset `d`, cutting along `dir`).
static func snap(piece: Grabbable, n: Vector3, d: float, dir: Vector3) -> Dictionary:
	var out := {"n": n, "d": d, "snapped": false}
	if not bool(Settings.get_value("line_assist")):
		return out
	var best_off := MAX_OFFSET
	for stroke in piece.get_meta("marks", []):
		var plane := _plane_of(stroke, dir)
		if plane.is_empty():
			continue
		var pn: Vector3 = plane["n"]
		if pn.dot(n) < 0.0:
			pn = -pn
		var angle := rad_to_deg(acos(clampf(pn.dot(n), -1.0, 1.0)))
		if angle > MAX_ANGLE_DEG:
			continue
		var pd: float = plane["d"] if pn.dot(plane["n"]) > 0.0 else -float(plane["d"])
		var off := absf(pd - d)
		if off < best_off:
			best_off = off
			out = {"n": pn, "d": pd, "snapped": true}
	return out

## The plane a straight stroke lies in together with the cutting direction `dir`, or {}.
static func _plane_of(stroke: PackedVector3Array, dir: Vector3) -> Dictionary:
	if stroke.size() < 4:
		return {}
	var k := mini(3, stroke.size() / 2)
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	for i in k:
		a += stroke[i]
		b += stroke[stroke.size() - 1 - i]
	a /= float(k)
	b /= float(k)
	var line := b - a
	if line.length() < MIN_LENGTH:
		return {}
	line = line.normalized()
	for p in stroke:
		var off := (p - a) - line * (p - a).dot(line)
		if off.length() > MAX_WOBBLE:
			return {}
	var n := line.cross(dir.normalized())
	if n.length() < 0.2:
		return {}
	n = n.normalized()
	return {"n": n, "d": n.dot(a)}
