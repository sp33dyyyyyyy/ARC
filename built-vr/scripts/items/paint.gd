class_name Paint
extends RefCounted
## Paint on a piece: its colour and how many coats ("paint" meta {colour, coat}, carried through cuts). It is drawn as
## a translucent overlay on the piece's mesh, so it sits on top of whatever the wood looks like (grain, sanding),
## and a second colour over a first mixes with it until the coats build up.

const COLOURS := {
	"white": Color(0.93, 0.93, 0.9), "red": Color(0.78, 0.12, 0.10), "blue": Color(0.12, 0.30, 0.70),
	"green": Color(0.15, 0.55, 0.25), "yellow": Color(0.95, 0.78, 0.12), "black": Color(0.07, 0.07, 0.08),
}
const MAX_DRIPS := 14

static func coat_of(g: Grabbable) -> float:
	return float((g.get_meta("paint", {}) as Dictionary).get("coat", 0.0))

static func colour_of(g: Grabbable) -> Color:
	return (g.get_meta("paint", {}) as Dictionary).get("colour", Color.WHITE)

## Adds `coat` (1.0 = fully covered) of `colour` to the piece.
static func apply(g: Grabbable, colour: Color, coat: float) -> void:
	if coat <= 0.0:
		return
	var old: Dictionary = g.get_meta("paint", {})
	var c0 := float(old.get("coat", 0.0))
	var col := colour
	if c0 > 0.01:
		col = (old["colour"] as Color).lerp(colour, coat / (c0 + coat))
	g.set_meta("paint", {"colour": col, "coat": clampf(c0 + coat, 0.0, 1.0)})
	apply_look(g)

static func apply_look(g: Grabbable) -> void:
	var data: Dictionary = g.get_meta("paint", {})
	if data.is_empty():
		return
	for c in g.get_children():
		if c is MeshInstance3D:
			var m := StandardMaterial3D.new()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var col: Color = data["colour"]
			col.a = clampf(float(data["coat"]), 0.0, 1.0) * 0.96
			m.albedo_color = col
			m.roughness = 0.5
			(c as MeshInstance3D).material_overlay = m
			return

## Surface area of a piece's solid, m2.
static func area_of(solid: ConvexSolid) -> float:
	var total := 0.0
	for f in solid.faces:
		var v := Vector3.ZERO
		for k in range(1, f.size() - 1):
			v += (f[k] - f[0]).cross(f[k + 1] - f[0])
		total += v.length() * 0.5
	return maxf(total, 0.0001)

## Paint a freshly cut piece like the one it came from.
static func carry(from_meta: Dictionary, to: Grabbable) -> void:
	if from_meta.is_empty():
		return
	to.set_meta("paint", from_meta.duplicate())
	apply_look(to)
