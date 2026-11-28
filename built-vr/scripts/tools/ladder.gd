class_name Ladder
extends Grabbable
## Ladders with CC0 Poly Haven models: two wooden stepladders and a straight three-section ladder.
## Grip a standing ladder to climb it (pull yourself up hand over hand); hold the trigger as well to carry it.
## A ladder that stands still is frozen where it is, so it never slips under you; picking it up frees it.

const KINDS := {
	"ladder_step_1m3": {"model": "res://assets/models/wooden_ladder/wooden_ladder.gltf", "mass": 9.0, "impact": &"wood", "lean_deg": 0.0, "walk": true},
	"ladder_step_1m7": {"model": "res://assets/models/wooden_ladder_02/wooden_ladder_02.gltf", "mass": 11.0, "impact": &"wood", "lean_deg": 0.0, "walk": true},
	"ladder_straight_2m1": {"model": "res://assets/models/ladder_sectioned_01/ladder_sectioned_01.gltf", "mass": 12.0, "impact": &"metal", "lean_deg": 12.0, "walk": false},
}

var kind_id := ""
var lean_deg := 0.0

func setup(id: String) -> void:
	kind_id = id
	var spec: Dictionary = KINDS[id]
	mass = float(spec["mass"])
	impact_kind = spec["impact"]
	lean_deg = float(spec["lean_deg"])
	walkable = bool(spec["walk"])
	climbable = true
	smooth_hold = true
	linear_damp = 0.08
	angular_damp = 0.8
	var pm := PhysicsMaterial.new()
	pm.friction = 1.0
	physics_material_override = pm
	var model := ToolModels.load_model(spec["model"], Vector3.ZERO, Vector3.ONE, Vector3.ZERO)
	if model != null:
		add_child(model)
		ToolModels.hull_collider(self, model)
	else:
		ToolModels.box(self, Vector3(0.6, 1.5, 0.05), Vector3(0, 0.75, 0), ToolModels.material(Color(0.6, 0.45, 0.3)))
		ToolModels.collider_box(self, Vector3(0.6, 1.5, 0.05), Vector3(0, 0.75, 0))

## Straight ladders appear leaning back and standing still, ready to be picked up and placed.
func apply_spawn_pose() -> void:
	if lean_deg > 0.0:
		rotation_degrees.x = -lean_deg
		anchor_here()
