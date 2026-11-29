class_name Rebar
extends Grabbable
## Reinforcing bar, 12 mm ribbed steel (0.89 kg a metre). Lay bars in a concrete mould while it is soft: when the slab
## sets they are cast in, and a slab with two or more bars is reinforced.

const DIAMETER := 0.012
const KG_PER_M := 0.89

var length_m := 1.2

func setup(len_m: float) -> void:
	length_m = len_m
	mass = KG_PER_M * len_m
	smooth_hold = true
	impact_kind = &"metal"
	var pm := PhysicsMaterial.new()
	pm.friction = 0.6
	physics_material_override = pm
	var steel := TimberFactory._wood_material("steel")
	ToolModels.box(self, Vector3(DIAMETER, DIAMETER, len_m), Vector3.ZERO, steel)
	var ribs: Array = []       # all the ribs in one mesh: one draw call however long the bar is
	for i in int(len_m / 0.08):
		ribs.append([Transform3D(Basis.IDENTITY, Vector3(0, 0, -len_m * 0.5 + 0.04 + i * 0.08)), Vector3(DIAMETER * 1.25, DIAMETER * 0.5, 0.008)])
	ToolModels.merged_boxes(self, ribs, steel)
	ToolModels.collider_box(self, Vector3(DIAMETER * 1.2, DIAMETER * 1.2, len_m), Vector3.ZERO)
	set_meta("material_id", "steel")
	add_to_group("rebar")
