class_name Sanding
extends RefCounted
## How smooth a piece has been sanded (0..1, kept in its "smoothness" meta, carried through cuts) and how it looks.

static func smoothness(g: Grabbable) -> float:
	return float(g.get_meta("smoothness", 0.0))

static func set_smoothness(g: Grabbable, v: float) -> void:
	g.set_meta("smoothness", clampf(v, 0.0, 1.0))
	if g.has_meta("ragged"):
		g.set_meta("ragged", float(g.get_meta("ragged")) * (1.0 - clampf(v, 0.0, 1.0)))     # sanding takes the fuzz off a bad cut
	apply_look(g)

## Smoother wood is paler and less rough (a material of its own per piece).
static func apply_look(g: Grabbable) -> void:
	var v := smoothness(g)
	if v <= 0.01:
		return
	for c in g.get_children():
		if c is MeshInstance3D:
			var base := TimberFactory._wood_material(String(g.get_meta("material_id", "")))
			var m := base.duplicate() as StandardMaterial3D
			m.roughness = lerpf(base.roughness, 0.35, v)
			m.albedo_color = base.albedo_color.lightened(0.14 * v)
			(c as MeshInstance3D).material_override = m
			return
