class_name BatteryPort
extends RefCounted
## The battery a power tool carries. Drains while the trigger is pulled; touch a held pack to the tool's
## battery to swap charges (put the drained one on the charger). Setting "battery_infinite" turns draining off.

const SWAP_REACH := 0.07
const SWAP_COOLDOWN := 1.0
const FULL_RUNTIME_S := 720.0   # a 2 Ah pack lasts 12 minutes of full trigger

var charge := 1.0
var capacity_ah := 2.0
var _cool := 0.0

static func infinite() -> bool:
	return bool(Settings.get_value("battery_infinite"))

func has_power() -> bool:
	return infinite() or charge > 0.0

func percent() -> int:
	return roundi(charge * 100.0)

func drain(dt: float, load: float) -> void:
	if infinite():
		return
	charge = maxf(charge - load * dt / (FULL_RUNTIME_S * capacity_ah / 2.0), 0.0)

func swap(pack: BatteryPack) -> void:
	var c := charge
	var a := capacity_ah
	charge = pack.charge
	capacity_ah = pack.capacity_ah
	pack.set_charge(c, a)

## Call every frame. Returns a message when a swap happened.
func update(owner: Node3D, port_local: Vector3, dt: float) -> String:
	_cool = maxf(_cool - dt, 0.0)
	if _cool > 0.0:
		return ""
	var port := owner.to_global(port_local)
	for n in owner.get_tree().get_nodes_in_group("battery_packs"):
		var pack := n as BatteryPack
		if pack == null or not is_instance_valid(pack) or not pack.is_held():
			continue
		if port.distance_to(pack.global_position) <= SWAP_REACH:
			swap(pack)
			Sfx.play_at(&"clunk", port, 0.8, 1.2)
			_cool = SWAP_COOLDOWN
			return "Battery swapped: now %d%%" % percent()
	return ""
