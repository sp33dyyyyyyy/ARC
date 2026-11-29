class_name BitCase
extends Grabbable
## A drill bit case with seven slots: 3, 4, 6, 8 and 10 mm twist bits, the Phillips PH2 driver and the hex socket.
## Hold the drill over it pointing down and touch the chuck to the shank of the bit you want: the bit swaps into the
## chuck and whatever was in the chuck goes back into its own slot, wear and all. A loose bit touched to its own empty
## slot stows itself. Bits stand with their shanks up and tips down in the foam.

const SLOT_IDS := ["bit_twist_3", "bit_twist_4", "bit_twist_6", "bit_twist_8", "bit_twist_10", "bit_ph2", "bit_hex"]
const SLOT_SPACING := 0.043
const SLOT_Y := 0.03                  # height the bit stands above the case floor
const SWAP_REACH := 0.04
const STOW_REACH := 0.05
const COOLDOWN := 0.9
const MAX_TILT_DEG := 40.0

var slots: Array = []                 # per slot: {id, present, wear}
var _models: Array = []
var _cool := 0.0
var last_status := ""
var _label: Label3D

func _init() -> void:
	super._init()
	mass = 0.7
	impact_kind = &"tool"
	add_to_group("bit_cases")
	var shell := ToolModels.material(Color(0.12, 0.12, 0.14), 0.1, 0.7)
	var foam := ToolModels.material(Color(0.2, 0.2, 0.22), 0.0, 1.0)
	var trim := ToolModels.material(Color(1.0, 0.48, 0.1), 0.1, 0.6)
	var w := SLOT_SPACING * SLOT_IDS.size() + 0.03
	ToolModels.box(self, Vector3(w, 0.014, 0.1), Vector3(0, 0.007, 0), shell)           # floor
	ToolModels.box(self, Vector3(w, 0.05, 0.01), Vector3(0, 0.025, -0.045), shell)      # back wall
	ToolModels.box(self, Vector3(w, 0.05, 0.01), Vector3(0, 0.025, 0.045), shell)       # front wall
	ToolModels.box(self, Vector3(0.01, 0.05, 0.1), Vector3(-w * 0.5 + 0.005, 0.025, 0), shell)
	ToolModels.box(self, Vector3(0.01, 0.05, 0.1), Vector3(w * 0.5 - 0.005, 0.025, 0), shell)
	ToolModels.box(self, Vector3(w - 0.02, 0.018, 0.08), Vector3(0, 0.023, 0), foam)    # the foam the bits stand in
	ToolModels.box(self, Vector3(w, 0.006, 0.012), Vector3(0, 0.052, 0.045), trim)      # a stripe on the front
	ToolModels.collider_box(self, Vector3(w, 0.014, 0.1), Vector3(0, 0.007, 0))
	ToolModels.collider_box(self, Vector3(w, 0.05, 0.01), Vector3(0, 0.025, -0.045))
	ToolModels.collider_box(self, Vector3(w, 0.05, 0.01), Vector3(0, 0.025, 0.045))
	ToolModels.collider_box(self, Vector3(0.01, 0.05, 0.1), Vector3(-w * 0.5 + 0.005, 0.025, 0))
	ToolModels.collider_box(self, Vector3(0.01, 0.05, 0.1), Vector3(w * 0.5 - 0.005, 0.025, 0))
	for i in SLOT_IDS.size():
		slots.append({"id": SLOT_IDS[i], "present": true, "wear": 0.0})
		_models.append(null)
	_label = ToolModels.status_label(self, Vector3(0, 0.3, 0))
	_rebuild_models()

func slot_x(i: int) -> float:
	return (float(i) - float(SLOT_IDS.size() - 1) * 0.5) * SLOT_SPACING

## Where the shank end of the bit in slot `i` is (top of the stood-up bit), in the world.
func shank_world(i: int) -> Vector3:
	var spec: Dictionary = BitItem.SPECS[SLOT_IDS[i]]
	return to_global(Vector3(slot_x(i), SLOT_Y + float(spec["length_mm"]) / 1000.0 - 0.02, 0))

func present_count() -> int:
	var n := 0
	for s in slots:
		if s["present"]:
			n += 1
	return n

func slot_of(id: String) -> int:
	return SLOT_IDS.find(id)

func _rebuild_models() -> void:
	for i in slots.size():
		if _models[i] != null and is_instance_valid(_models[i]):
			_models[i].queue_free()
			_models[i] = null
		if slots[i]["present"]:
			var spec: Dictionary = BitItem.SPECS[slots[i]["id"]]
			var m := BitItem.model(spec)
			var len_m := float(spec["length_mm"]) / 1000.0
			m.rotation_degrees = Vector3(-90, 0, 0)               # tip down, shank up
			m.position = Vector3(slot_x(i), SLOT_Y + len_m * 0.5 - 0.02, 0)
			add_child(m)
			_models[i] = m

## Takes the bit in slot `i`: returns {spec, wear} or {} if it is empty.
func take(i: int) -> Dictionary:
	if i < 0 or i >= slots.size() or not slots[i]["present"]:
		return {}
	slots[i]["present"] = false
	var out := {"spec": BitItem.SPECS[slots[i]["id"]], "wear": float(slots[i]["wear"])}
	_rebuild_models()
	return out

## Puts a bit back in its own slot. Returns false if that slot is taken (or there is no such slot).
func stow(spec: Dictionary, wear: float) -> bool:
	var i := slot_of(String(spec.get("id", "")))
	if i < 0 or slots[i]["present"]:
		return false
	slots[i]["present"] = true
	slots[i]["wear"] = wear
	_rebuild_models()
	return true

## A drill held with its chuck at `chuck` pointing along `axis` touches the bit shanks: swaps one in. Returns the
## slot swapped, or -1.
func try_swap(drill: PowerDrill) -> int:
	var axis := -drill.global_basis.z
	if rad_to_deg(acos(clampf(axis.dot(-global_basis.y), -1.0, 1.0))) > MAX_TILT_DEG:
		return -1
	var chuck := drill.chuck_world()
	var best := -1
	var best_d := SWAP_REACH
	for i in slots.size():
		if not slots[i]["present"]:
			continue
		var d := chuck.distance_to(shank_world(i))
		if d < best_d:
			best_d = d
			best = i
	if best < 0:
		return -1
	var new_bit := take(best)
	var old := drill.swap_bit(new_bit["spec"], float(new_bit["wear"]))
	if not old.is_empty():
		if not stow(old["spec"], float(old["wear"])):
			var loose := BitItem.build(String(old["spec"]["id"]))     # its slot is taken: it drops out beside the case
			if loose != null:
				loose.wear = float(old["wear"])
				get_parent().add_child(loose)
				loose.global_position = to_global(Vector3(0, 0.12, 0.12))
	Sfx.play_at(&"clunk", chuck, 0.6, 1.5)
	last_status = "Loaded %s" % String(new_bit["spec"]["name"])
	drill.last_status = last_status
	return best

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	_cool = maxf(_cool - dt, 0.0)
	_label.visible = is_held()
	_label.text = "Bit case: %d of %d bits" % [present_count(), slots.size()]
	if _cool > 0.0:
		return
	for n in get_tree().get_nodes_in_group("power_drills"):
		var d := n as PowerDrill
		if d == null or not is_instance_valid(d) or not d.is_held():
			continue
		if try_swap(d) >= 0:
			_cool = COOLDOWN
			return
	# loose bits stow themselves into their own empty slot
	for n in get_tree().get_nodes_in_group("bits"):
		var b := n as BitItem
		if b == null or not is_instance_valid(b) or b.get_parent() == null:
			continue
		var i := slot_of(String(b.spec["id"]))
		if i < 0 or slots[i]["present"]:
			continue
		if b.global_position.distance_to(to_global(Vector3(slot_x(i), SLOT_Y + 0.02, 0))) <= STOW_REACH and stow(b.spec, b.wear):
			for h in b.holders.duplicate():
				b.release(h)
			b.get_parent().remove_child(b)
			b.free()
			Sfx.play_at(&"click", global_position, 0.5, 1.2)
			_cool = 0.3
			return
