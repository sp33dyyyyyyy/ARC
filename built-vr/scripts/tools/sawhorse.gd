class_name Sawhorse
extends Grabbable
## Trestle, 900 x 450 x 750 mm: a top beam on four splayed legs with a cross brace. Origin on the floor.

const HEIGHT := 0.75
const SPLAY_DEG := 14.0

func _init() -> void:
	super._init()
	mass = 9.0
	smooth_hold = true
	linear_damp = 0.08
	angular_damp = 0.8
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	physics_material_override = pm
	var wood := TimberFactory._wood_material("c16")
	var top := ToolModels.box(self, Vector3(0.9, 0.09, 0.09), Vector3(0, HEIGHT - 0.045, 0), wood)
	ToolModels.collider_box(self, Vector3(0.9, 0.09, 0.09), top.position)
	var leg_len := (HEIGHT - 0.09) / cos(deg_to_rad(SPLAY_DEG))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var leg := Node3D.new()
			leg.position = Vector3(sx * 0.36, (HEIGHT - 0.09) * 0.5, sz * 0.12)
			leg.rotation_degrees = Vector3(-sz * SPLAY_DEG, 0, sx * SPLAY_DEG * 0.0)
			add_child(leg)
			ToolModels.box(leg, Vector3(0.06, leg_len, 0.045), Vector3.ZERO, wood)
			var cs := ToolModels.collider_box(self, Vector3(0.06, leg_len, 0.045), leg.position)
			cs.rotation = leg.rotation
	ToolModels.box(self, Vector3(0.72, 0.04, 0.02), Vector3(0, 0.3, 0), wood)   # cross brace
