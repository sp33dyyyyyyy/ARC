class_name TestWeight
extends Grabbable
## A steel block of a chosen mass for load-testing structures. Origin at the centre.

var kg := 25
var _side := 0.1

func setup(mass_kg: int) -> void:
	kg = mass_kg
	impact_kind = &"metal"
	mass = float(mass_kg)
	smooth_hold = true
	angular_damp = 0.8
	_side = pow(float(mass_kg) / 7850.0, 1.0 / 3.0)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.7
	physics_material_override = pm
	ToolModels.box(self, Vector3(_side, _side, _side), Vector3.ZERO, ToolModels.material(Color(0.28, 0.3, 0.33), 0.8, 0.5))
	var handle := MeshInstance3D.new()          # a cast loop handle on top
	var ht := TorusMesh.new()
	ht.inner_radius = _side * 0.17
	ht.outer_radius = _side * 0.24
	handle.mesh = ht
	handle.material_override = ToolModels.material(Color(0.2, 0.22, 0.25), 0.6, 0.5)
	handle.rotation_degrees = Vector3(90, 0, 0)
	handle.position = Vector3(0, _side * 0.5 + _side * 0.12, 0)
	add_child(handle)
	ToolModels.collider_box(self, Vector3(_side, _side, _side), Vector3.ZERO)
	var l := ToolModels.label(self, Vector3(0, _side * 0.5 + 0.0005, 0), Vector3(-90, 0, 0), maxf(_side * 0.004, 0.0004), 56)
	l.modulate = Color(1, 1, 1)
	l.outline_modulate = Color(0.1, 0.1, 0.1)
	l.text = "%d kg" % mass_kg
	var side_l := ToolModels.label(self, Vector3(0, 0, _side * 0.5 + 0.0005), Vector3.ZERO, maxf(_side * 0.004, 0.0004), 56)
	side_l.modulate = Color(1, 1, 1)
	side_l.outline_modulate = Color(0.1, 0.1, 0.1)
	side_l.text = "%d kg" % mass_kg

func half_size() -> float:
	return _side * 0.5
