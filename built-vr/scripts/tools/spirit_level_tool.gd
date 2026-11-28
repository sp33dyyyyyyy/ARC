class_name SpiritLevelTool
extends Grabbable
## 600 mm spirit level. Long axis is local X. A horizontal vial along X and an end vial along Y
## (which reads level when the level stands upright, i.e. plumb).

const HALF_TRAVEL := 0.022

var _bubble_h: MeshInstance3D
var _bubble_v: MeshInstance3D
var _label: Label3D
var _offset_h := 0.0

func _init() -> void:
	super._init()
	mass = 0.9
	ToolModels.box(self, Vector3(0.6, 0.04, 0.025), Vector3.ZERO, ToolModels.material(Color(0.95, 0.55, 0.1), 0.2, 0.45))
	ToolModels.box(self, Vector3(0.6, 0.006, 0.027), Vector3(0, 0.0, 0.0), ToolModels.material(Color(0.2, 0.2, 0.2)))
	ToolModels.collider_box(self, Vector3(0.6, 0.04, 0.025), Vector3.ZERO)
	var glass := ToolModels.material(Color(0.7, 0.95, 0.5), 0.0, 0.1, 0.55)
	var bubble_mat := ToolModels.material(Color(1, 1, 1), 0.0, 0.1)
	var vial_h := ToolModels.box(self, Vector3(0.06, 0.012, 0.004), Vector3(0, 0.0, 0.0135), glass)
	_bubble_h = _bubble(vial_h, bubble_mat)
	var vial_v := ToolModels.box(self, Vector3(0.012, 0.03, 0.004), Vector3(0.26, 0.0, 0.0135), glass)
	_bubble_v = _bubble(vial_v, bubble_mat)
	_label = ToolModels.label(self, Vector3(-0.2, 0.0, 0.0138), Vector3.ZERO, 0.0004, 40)

func _bubble(vial: Node3D, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.005
	s.height = 0.01
	mi.mesh = s
	mi.material_override = mat
	mi.position = Vector3(0, 0, 0.003)
	vial.add_child(mi)
	return mi

func current_offset() -> float:
	return _offset_h

func label_text() -> String:
	return SpiritLevel.label(global_basis.x)

## Moves the bubbles for the current orientation (called every physics frame).
func update_bubble() -> void:
	_offset_h = SpiritLevel.bubble_offset(global_basis.x)
	_bubble_h.position.x = _offset_h * HALF_TRAVEL
	_bubble_v.position.y = SpiritLevel.bubble_offset(global_basis.y) * HALF_TRAVEL * 0.6
	var t := label_text()
	if t != _label.text:
		_label.text = t

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	update_bubble()
