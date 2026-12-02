class_name ScaffoldDeck
extends Grabbable
## Timber scaffold board panel, 1.09 x 0.58 m: drops into a scaffold section onto a ledger and locks there.
## You can stand on it.

const SIZE := Vector3(1.09, 0.04, 0.58)

func _init() -> void:
	super._init()
	mass = 11.0
	impact_kind = &"wood"
	walkable = true
	snap_kind = "deck"
	smooth_hold = true
	linear_damp = 0.08
	angular_damp = 0.8
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	physics_material_override = pm
	add_to_group("scaffold_decks")
	var wood := TimberFactory._wood_material("c24")
	ToolModels.box(self, SIZE, Vector3.ZERO, wood)
	ToolModels.box(self, Vector3(SIZE.x, 0.03, 0.03), Vector3(0, -0.035, 0.22), ToolModels.material(Color(0.72, 0.74, 0.77), 0.55, 0.5))
	ToolModels.box(self, Vector3(SIZE.x, 0.03, 0.03), Vector3(0, -0.035, -0.22), ToolModels.material(Color(0.72, 0.74, 0.77), 0.55, 0.5))
	ToolModels.collider_box(self, SIZE, Vector3.ZERO)
