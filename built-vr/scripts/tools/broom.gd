class_name Broom
extends Grabbable
## A yard broom for clearing sawdust off the floor. Hold it by the handle and brush the head along the ground
## (it clears about 40 cm wide). Brushing stirs dust into the air: wear a dust mask. Local frame: handle along Y,
## bristle head at the bottom (Y = -0.62), bristles pointing -Y.

const HEAD_LOCAL := Vector3(0, -0.62, 0)
const HEAD_RADIUS := 0.2
const LENGTH := 1.4

var _prev := Vector3.ZERO
var _prev_valid := false
var _scrape_cool := 0.0
var last_cleared := 0.0

func _init() -> void:
	super._init()
	mass = 0.9
	impact_kind = &"wood"
	smooth_hold = false
	var wood := ToolModels.material(Color(0.72, 0.55, 0.33), 0.0, 0.8)
	var bristle := ToolModels.material(Color(0.78, 0.62, 0.25), 0.0, 1.0)
	var block := ToolModels.material(Color(0.55, 0.38, 0.2), 0.0, 0.8)
	# Poly Haven "Wooden Broom" (CC0): handle along +Y, bristles at the bottom.
	var model := ToolModels.load_model("res://assets/models/wooden_broom/wooden_broom.gltf", Vector3.ZERO, Vector3.ONE, Vector3(0, -0.608, 0))
	if model != null:
		add_child(model)
	else:
		ToolModels.box(self, Vector3(0.028, 1.2, 0.028), Vector3(0, 0.0, 0.0), wood)           # handle
		ToolModels.box(self, Vector3(0.40, 0.04, 0.07), Vector3(0, -0.62, 0.0), block)         # head block
		ToolModels.box(self, Vector3(0.38, 0.09, 0.06), Vector3(0, -0.685, 0.0), bristle)      # bristles
	ToolModels.collider_box(self, Vector3(0.03, 1.2, 0.03), Vector3.ZERO)
	ToolModels.collider_box(self, Vector3(0.40, 0.14, 0.07), Vector3(0, -0.66, 0.0))

func head_world() -> Vector3:
	return to_global(HEAD_LOCAL + Vector3(0, -0.05, 0))

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	_scrape_cool = maxf(_scrape_cool - dt, 0.0)
	var head := head_world()
	var speed := 0.0
	if _prev_valid:
		speed = Vector2(head.x - _prev.x, head.z - _prev.z).length() / maxf(dt, 0.001)
	_prev = head
	_prev_valid = true
	if not is_held():
		return
	last_cleared = Sawdust.sweep(head, HEAD_RADIUS, speed, dt)
	if last_cleared > 0.0:
		if _scrape_cool <= 0.0:
			Sfx.play_at(&"scrape", head, 0.35, randf_range(0.8, 1.1))
			_scrape_cool = 0.35
		if holders[0].has_method("pulse"):
			holders[0].pulse(0.08, 0.02)
