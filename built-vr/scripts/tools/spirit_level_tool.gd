class_name SpiritLevelTool
extends Grabbable
## 600 mm spirit level. Long axis is local X. A horizontal vial along X (bubble sphere in the top slot) and
## an end vial along Y (reads level when the level stands upright, i.e. plumb).
## Visual mesh: CC0 "Low Poly Tools" level (Squareish Design), stretched to 600 mm.

const HALF_TRAVEL := 0.05
const TOP_Y := 0.03   # top face height after scaling

var _bubble_h: MeshInstance3D
var _bubble_v: MeshInstance3D
var _label: Label3D
var _offset_h := 0.0

func _init() -> void:
	super._init()
	mass = 0.9
	var model := ToolModels.load_model("res://assets/models/low_poly_tools/leveling01.gltf",
		Vector3.ZERO, Vector3(2.64, 1.5, 1.6), Vector3(0, -0.03, 0))
	if model != null:
		add_child(model)
	else:
		ToolModels.box(self, Vector3(0.6, 0.06, 0.029), Vector3.ZERO, ToolModels.material(Color(0.95, 0.55, 0.1), 0.2, 0.45))
	ToolModels.collider_box(self, Vector3(0.6, 0.06, 0.029), Vector3.ZERO)
	var bubble_mat := ToolModels.material(Color(0.85, 1.0, 0.7), 0.0, 0.1)
	bubble_mat.emission_enabled = true
	bubble_mat.emission = Color(0.4, 0.6, 0.3)
	_bubble_h = _bubble(Vector3(0, TOP_Y, 0), bubble_mat)
	_bubble_v = _bubble(Vector3(-0.2, 0.0, 0.0150), bubble_mat)
	_label = ToolModels.label(self, Vector3(0.14, 0.0, 0.0151), Vector3.ZERO, 0.0004, 40)

func _bubble(pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.007
	s.height = 0.014
	mi.mesh = s
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi

func current_offset() -> float:
	return _offset_h

func label_text() -> String:
	return SpiritLevel.label(global_basis.x)

## Moves the bubbles for the current orientation (called every physics frame).
func update_bubble() -> void:
	_offset_h = SpiritLevel.bubble_offset(global_basis.x)
	_bubble_h.position.x = _offset_h * HALF_TRAVEL
	_bubble_v.position.y = SpiritLevel.bubble_offset(global_basis.y) * 0.02
	var t := label_text()
	if t != _label.text:
		_label.text = t

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	update_bubble()
