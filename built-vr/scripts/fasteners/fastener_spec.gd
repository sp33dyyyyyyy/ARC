class_name FastenerSpec
extends RefCounted
## Fastener catalogue and holding strength. Game approximations, not engineering data.

static func all_ids() -> Array:
	var out: Array = []
	for d in ItemDB.fastener_defs():
		out.append(d["id"])
	return out

static func get_spec(id: String) -> Dictionary:
	for d in ItemDB.fastener_defs():
		if d["id"] == id:
			return d
	return {}

## Fraction of full holding power for `embed_mm` of fastener in the receiving piece
## (full at 8 x diameter for nails, 6 x diameter for screws).
static func embed_fraction(spec: Dictionary, embed_mm: float) -> float:
	if spec["kind"] == "bolt":     # a through-bolt holds with its nut, not by thread depth: any real grip in the second piece will do
		return clampf(embed_mm / 15.0, 0.0, 1.0)
	var need := (8.0 if spec["kind"] == "nail" else 6.0) * float(spec["diameter_mm"])
	return clampf(embed_mm / need, 0.0, 1.0)

## Holding capacity in newtons for a load whose direction makes `load_angle_deg` with the fastener axis
## (0 = pulling it straight out, 90 = shearing it across). `quality` is 1.0 for a good fastener and falls
## for splitting, bending or overdriving.
static func capacity_n(spec: Dictionary, embed_mm: float, wood_factor: float, load_angle_deg: float, quality: float) -> float:
	var frac := embed_fraction(spec, embed_mm)
	if frac <= 0.0:
		return 0.0
	var scale := wood_factor * quality
	var w := float(spec["withdrawal_n"]) * frac * scale
	var s := float(spec["shear_n"]) * sqrt(frac) * scale
	var a := deg_to_rad(clampf(load_angle_deg, 0.0, 90.0))
	var denom := cos(a) / w + sin(a) / s
	return 1.0 / denom if denom > 0.0 else 0.0
