class_name MortarBucket
extends Grabbable
## A wooden bucket of mixed mortar (Poly Haven model). About 12 trowelfuls; tip a mortar bag over it to refill.

const LOADS := 12.0
const EMPTY_MASS := 3.0
const FULL_MASS := 25.0
const MOUTH_LOCAL := Vector3(0, 0.32, 0)

var level := 1.0           # 0 .. 1
var _fill: MeshInstance3D
var _label: Label3D

func _init() -> void:
	super._init()
	smooth_hold = true
	linear_damp = 0.08
	angular_damp = 0.8
	impact_kind = &"wood"
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	physics_material_override = pm
	var model := ToolModels.load_model("res://assets/models/wooden_bucket_01/wooden_bucket_01.gltf", Vector3.ZERO, Vector3.ONE, Vector3.ZERO)
	if model != null:
		add_child(model)
		ToolModels.hull_collider(self, model)
	else:
		ToolModels.box(self, Vector3(0.34, 0.35, 0.34), Vector3(0, 0.175, 0), ToolModels.material(Color(0.5, 0.35, 0.2)))
		ToolModels.collider_box(self, Vector3(0.34, 0.35, 0.34), Vector3(0, 0.175, 0))
	_fill = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.15
	cm.bottom_radius = 0.15
	cm.height = 0.01
	_fill.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/masonry/mortar.jpg")
	m.uv1_triplanar = true
	m.roughness = 0.7
	_fill.material_override = m
	add_child(_fill)
	_label = ToolModels.status_label(self, Vector3(0, 0.62, 0))
	add_to_group("mortar_buckets")
	set_level(1.0)

func set_level(v: float) -> void:
	level = clampf(v, 0.0, 1.0)
	mass = EMPTY_MASS + (FULL_MASS - EMPTY_MASS) * level
	_fill.visible = level > 0.02
	_fill.position = Vector3(0, 0.1 + 0.19 * level, 0)

func mouth_world() -> Vector3:
	return to_global(MOUTH_LOCAL)

## Takes one trowelful. Returns true if there was mortar.
func take_load() -> bool:
	if level <= 0.0:
		return false
	set_level(level - 1.0 / LOADS)
	if level < 0.005:
		set_level(0.0)
	return true

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	_label.visible = is_held()
	_label.text = "Mortar %d%%" % roundi(level * 100.0)
