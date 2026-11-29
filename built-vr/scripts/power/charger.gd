class_name Charger
extends Grabbable
## Plug-in charger: a pack sitting near the slot on top charges at 1% a second.

const SLOT_LOCAL := Vector3(0, 0.05, 0)
const SLOT_REACH := 0.07
const RATE := 0.01

var _label: Label3D

func _init() -> void:
	super._init()
	mass = 1.2
	smooth_hold = true
	ToolModels.box(self, Vector3(0.16, 0.05, 0.2), Vector3.ZERO, ToolModels.material(Color(0.12, 0.12, 0.13), 0.1, 0.6))
	ToolModels.box(self, Vector3(0.08, 0.012, 0.11), Vector3(0, 0.03, 0), ToolModels.material(Color(0.05, 0.05, 0.05)))
	ToolModels.box(self, Vector3(0.162, 0.008, 0.202), Vector3(0, -0.012, 0), ToolModels.material(Color(1.0, 0.8, 0.1)))
	ToolModels.collider_box(self, Vector3(0.16, 0.055, 0.2), Vector3.ZERO)
	_label = ToolModels.label(self, Vector3(0, 0.0262, 0.085), Vector3(-90, 0, 0), 0.0004, 40)
	_label.modulate = Color(1, 1, 1)
	_label.outline_modulate = Color(0.1, 0.1, 0.1)
	_label.text = "CHARGER"

## Charges every pack near the slot for `dt` seconds; returns how many were charging.
func charge_step(dt: float) -> int:
	var n := 0
	var slot := to_global(SLOT_LOCAL)
	for node in get_tree().get_nodes_in_group("battery_packs"):
		var pack := node as BatteryPack
		if pack == null or not is_instance_valid(pack):
			continue
		if slot.distance_to(pack.global_position) <= SLOT_REACH and pack.charge < 1.0:
			var before: float = pack.charge
			pack.set_charge(pack.charge + RATE * dt, pack.capacity_ah)
			if before < 1.0 and pack.charge >= 1.0:
				Sfx.play_at(&"beep", slot, 0.7, 1.0)      # fully charged
			n += 1
	_label.text = "CHARGING" if n > 0 else "CHARGER"
	return n

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	charge_step(dt)
