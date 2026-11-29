class_name ImpactDriver
extends Screwdriver
## 18 V impact driver: a compact driver with a hex bit already fitted. Drives screws like the screwdriver but at
## 14 turns a second. Magnetic tip, B / Y reverses. Local frame: tip toward -Z.

const PORT_LOCAL := Vector3(0, -0.09, 0.02)
const IMPACT_RPS := 14.0
const TIP := Vector3(0, 0.03, -0.17)

var battery := BatteryPort.new()
var _label: Label3D

func _init() -> void:
	super._init()
	mass = 1.1
	for c in get_children():   # replace the screwdriver's visuals and colliders
		if not (c is AudioStreamPlayer3D):
			c.free()
	var orange := ToolModels.material(Color(1.0, 0.48, 0.1), 0.1, 0.5)
	var black := ToolModels.material(Color(0.1, 0.1, 0.11), 0.1, 0.6)
	var steel := ToolModels.material(Color(0.75, 0.77, 0.8), 0.9, 0.3)
	ToolModels.box(self, Vector3(0.05, 0.055, 0.12), Vector3(0, 0.03, -0.04), orange)         # head
	ToolModels.box(self, Vector3(0.022, 0.022, 0.03), Vector3(0, 0.03, -0.115), black)         # anvil
	ToolModels.box(self, Vector3(0.007, 0.007, 0.05), Vector3(0, 0.03, -0.145), steel)         # hex bit
	ToolModels.box(self, Vector3(0.035, 0.1, 0.042), Vector3(0, -0.03, 0.0), black)            # handle
	ToolModels.box(self, Vector3(0.05, 0.04, 0.085), Vector3(0, -0.095, 0.02), ToolModels.material(Color(1.0, 0.8, 0.1)))   # battery
	ToolModels.collider_box(self, Vector3(0.05, 0.055, 0.12), Vector3(0, 0.03, -0.04))
	ToolModels.collider_box(self, Vector3(0.035, 0.1, 0.042), Vector3(0, -0.03, 0.0))
	ToolModels.collider_box(self, Vector3(0.05, 0.04, 0.085), Vector3(0, -0.095, 0.02))
	_label = ToolModels.status_label(self, Vector3(0, 0.14, -0.03))

func _tip_local() -> Vector3:
	return TIP

func spin_rps() -> float:
	return IMPACT_RPS

## Its hex anvil takes the hex-headed lag screws as well as the usual screws.
func drive_problem(_spec: Dictionary) -> String:
	return ""

func _can_spin(trigger: float, dt: float) -> bool:
	if not battery.has_power():
		last_status = "Battery flat"
		return false
	battery.drain(dt, trigger)
	return true

func _motor_ok() -> bool:
	return battery.has_power()

func _motor_volume() -> float:
	return 0.6

func _motor_pitch() -> float:
	return 1.25

func _physics_process(dt: float) -> void:
	var msg := battery.update(self, PORT_LOCAL, dt)
	if msg != "":
		last_status = msg
	super._physics_process(dt)
	_label.visible = is_held()
	_label.text = "18 V  %d%%%s" % [battery.percent(), ("\n" + last_status) if last_status != "" else ""]
