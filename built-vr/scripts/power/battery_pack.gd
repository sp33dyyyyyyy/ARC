class_name BatteryPack
extends Grabbable
## A removable 18 V battery pack. Touch a held pack to a tool's battery to swap charges; put it on the charger.

var charge := 1.0
var capacity_ah := 2.0
var _label: Label3D
var _band: StandardMaterial3D

func setup(ah: float, c := 1.0) -> void:
	capacity_ah = ah
	charge = c
	mass = 0.35 if ah <= 2.0 else 0.6
	smooth_hold = false
	var body_mat := ToolModels.material(Color(0.12, 0.12, 0.13), 0.1, 0.6)
	_band = ToolModels.material(Color(1.0, 0.8, 0.1) if ah <= 2.0 else Color(1.0, 0.45, 0.1), 0.0, 0.5)
	ToolModels.box(self, Vector3(0.07, 0.06, 0.1), Vector3.ZERO, body_mat)
	ToolModels.box(self, Vector3(0.072, 0.012, 0.102), Vector3(0, 0.024, 0), _band)
	ToolModels.collider_box(self, Vector3(0.07, 0.06, 0.1), Vector3.ZERO)
	_label = ToolModels.label(self, Vector3(0, 0.0, 0.0505), Vector3.ZERO, 0.0005, 44)
	_label.modulate = Color(1, 1, 1)
	_label.outline_modulate = Color(0.1, 0.1, 0.1)
	add_to_group("battery_packs")
	_refresh()

func set_charge(c: float, ah: float) -> void:
	charge = clampf(c, 0.0, 1.0)
	capacity_ah = ah
	_refresh()

func _refresh() -> void:
	if _label != null:
		_label.text = "%d%%\n%.0f Ah" % [roundi(charge * 100.0), capacity_ah]
	if _band != null:
		_band.albedo_color = Color(0.9, 0.2, 0.1) if charge < 0.15 else (Color(1.0, 0.8, 0.1) if capacity_ah <= 2.0 else Color(1.0, 0.45, 0.1))
