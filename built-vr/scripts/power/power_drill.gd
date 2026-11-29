class_name PowerDrill
extends Screwdriver
## 18 V cordless drill/driver. Fit a twist bit and hold the trigger to drill holes (they stay in the wood and
## act as pilot holes for screws). Fit the Phillips driver bit and it drives screws like the screwdriver, only
## faster. Hold B / Y to reverse. Touch a held battery pack to the base to swap batteries. Grip the chuck with
## your free hand to take the bit out. Visual: CC0 "Drill 01" by Poly Haven.

const DRIVER_RPS := 8.0
const BIT_ORIGIN := Vector3(0, 0.0665, -0.110)   # centre of the chuck face (measured from the model)
const PORT_LOCAL := Vector3(0, -0.075, 0.0)      # the battery at the base
const WEAR_PER_MM := 0.0012      # bit wear per millimetre drilled in softwood
const SHANK_IN_CHUCK := 15.0                      # mm of the bit held inside the chuck
const LOAD_REACH := 0.03
const EJECT_REACH := 0.07
const DRILL_RATE := 14.0                          # mm/s of a 6 mm bit in softwood at full trigger

var battery := BatteryPort.new()
var bit: Dictionary = {}
var bit_wear := 0.0           # wear of the bit in the chuck (0 new .. 1 finished); goes with the bit
var _bit_node: Node3D
var _label: Label3D
var _spin_angle := 0.0

func _init() -> void:
	super._init()
	add_to_group("sharpenable")
	add_to_group("power_drills")
	mass = 1.4
	for c in get_children():   # replace the screwdriver's visuals and colliders (keeping its motor sound)
		if not (c is AudioStreamPlayer3D):
			c.free()
	var model := ToolModels.load_model("res://assets/models/drill_01/Drill_01.gltf",
		Vector3(0, -90, 0), Vector3(1, 1, 1), Vector3(-0.0026, -0.09, 0.01))   # x shift centres the chuck on the tool axis
	if model != null:
		add_child(model)
	else:
		ToolModels.box(self, Vector3(0.06, 0.07, 0.17), Vector3(0, 0.0665, -0.03), ToolModels.material(Color(0.8, 0.9, 0.2)))
	ToolModels.collider_box(self, Vector3(0.06, 0.08, 0.2), Vector3(0, 0.0665, -0.02))
	ToolModels.collider_box(self, Vector3(0.045, 0.1, 0.05), Vector3(0, -0.01, 0.0))
	ToolModels.collider_box(self, Vector3(0.06, 0.05, 0.095), Vector3(0, -0.075, 0.0))
	_label = Label3D.new()
	_label.pixel_size = 0.0006
	_label.font_size = 40
	_label.outline_size = 10
	_label.modulate = Color(1.0, 0.85, 0.2)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position = Vector3(0, 0.18, -0.03)
	_label.visible = false
	add_child(_label)

# ---------------------------------------------------------------- geometry hooks for the screw logic
func bit_protrusion_m() -> float:
	return 0.0 if bit.is_empty() else (float(bit["length_mm"]) - SHANK_IN_CHUCK) / 1000.0

func _tip_local() -> Vector3:
	return BIT_ORIGIN + Vector3(0, 0, -bit_protrusion_m())

func spin_rps() -> float:
	return DRIVER_RPS

## Puts `spec` (with its `wear`) in the chuck and returns what was in it as {spec, wear}, or {} if the chuck was empty.
func swap_bit(spec: Dictionary, wear: float) -> Dictionary:
	var old := {}
	if not bit.is_empty():
		old = {"spec": bit, "wear": bit_wear}
	_set_bit(spec)
	bit_wear = wear
	return old

## A stone has to touch the bit tip; only twist bits can be sharpened.
func sharpen_point() -> Vector3:
	return tip_world() if has_twist_bit() else Vector3(1.0e9, 1.0e9, 1.0e9)

func sharpen(amount: float) -> float:
	var before := bit_wear
	bit_wear = maxf(bit_wear - amount, 0.0)
	return before - bit_wear

func has_driver_bit() -> bool:
	return bit.get("kind", "") == "driver"

func has_twist_bit() -> bool:
	return bit.get("kind", "") == "twist"

func chuck_world() -> Vector3:
	return to_global(BIT_ORIGIN)

func drive_problem(spec: Dictionary) -> String:
	var want: String = spec.get("drive", "ph")
	if bit.get("drive", "ph") != want:
		return "This screw needs the %s bit" % ("hex socket" if want == "hex" else "Phillips PH2")
	return ""

func pickup(item: FastenerItem) -> bool:
	return has_driver_bit() and super.pickup(item)

func _motor_ok() -> bool:
	return not bit.is_empty() and battery.has_power()

func _motor_volume() -> float:
	return 0.7

func _motor_pitch() -> float:
	return 0.85

func _can_spin(trigger: float, dt: float) -> bool:
	if not has_driver_bit():
		last_status = "Fit a driver bit (PH2 or hex socket)"
		return false
	if not battery.has_power():
		last_status = "Battery flat"
		return false
	battery.drain(dt, trigger)
	return true

# ---------------------------------------------------------------- bits
func load_bit(item: BitItem) -> bool:
	if not bit.is_empty():
		return false
	if chuck_world().distance_to(item.shank_world()) > LOAD_REACH:
		return false
	if rad_to_deg(acos(clampf((-global_basis.z).dot(item.axis_world()), -1.0, 1.0))) > 35.0:
		return false
	_set_bit(item.spec)
	bit_wear = item.wear
	item.get_parent().remove_child(item)
	item.free()
	return true

func _set_bit(spec: Dictionary) -> void:
	bit = spec
	if is_instance_valid(_bit_node):
		_bit_node.queue_free()
	_bit_node = null
	if spec.is_empty():
		return
	_bit_node = BitItem.model(spec)
	_bit_node.position = BIT_ORIGIN + Vector3(0, 0, -(float(spec["length_mm"]) / 2000.0 - SHANK_IN_CHUCK / 1000.0))
	add_child(_bit_node)
	# a screw held on the old tip no longer fits: drop it back (it just vanishes from the bit)
	if not has_driver_bit() and not _held.is_empty():
		_drop_held()

## Takes the bit out of the chuck and puts it into the world on the drill axis. Returns the new item.
func eject_bit(parent: Node) -> BitItem:
	if bit.is_empty():
		return null
	var item := BitItem.build(bit["id"])
	var spec := bit
	var worn := bit_wear
	_set_bit({})
	bit_wear = 0.0
	if item == null:
		return null
	item.wear = worn
	parent.add_child(item)
	var centre := BIT_ORIGIN + Vector3(0, 0, -(float(spec["length_mm"]) / 2000.0 - SHANK_IN_CHUCK / 1000.0))
	item.global_transform = Transform3D(global_basis, to_global(centre))
	return item

# ---------------------------------------------------------------- frame update
func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	var msg := battery.update(self, PORT_LOCAL, dt)
	if msg != "":
		last_status = msg
		if is_held() and holders[0].has_method("pulse"):
			holders[0].pulse(0.5, 0.06)
	if bit.is_empty():
		for n in get_tree().get_nodes_in_group("bits"):
			var b := n as BitItem
			if b != null and is_instance_valid(b) and load_bit(b):
				break
	else:
		for n in get_tree().get_nodes_in_group("hands"):
			var h := n as Node3D
			if h != null and not (h in holders) and h.has_method("gripped_this_frame") and h.gripped_this_frame() \
					and h.global_position.distance_to(chuck_world()) <= EJECT_REACH:
				var item := eject_bit(get_tree().root)
				if item != null and h.has_method("grab_object"):
					h.grab_object(item)
				break
	_label.visible = is_held()
	_label.text = _status_text()

func _status_text() -> String:
	var bit_text := "no bit"
	if not bit.is_empty():
		bit_text = String(bit["name"])
	var s := "18 V  %d%%\n%s" % [battery.percent(), bit_text]
	if last_status != "":
		s += "\n" + last_status
	return s

func _hand_step(hand: Node3D, dt: float) -> void:
	var trigger: float = hand.trigger_value() if hand.has_method("trigger_value") else 0.0
	last_status = "" if trigger < 0.15 else last_status
	if has_twist_bit():
		if trigger > 0.15:
			var r := drill_step(trigger, dt)
			if r["hit"] and hand.has_method("pulse"):
				hand.pulse(0.15 + 0.25 * trigger, 0.02)
	else:
		super._hand_step(hand, dt)
	if trigger > 0.15 and not bit.is_empty():
		_spin_angle += TAU * DRIVER_RPS * trigger * dt
		if is_instance_valid(_bit_node):
			_bit_node.rotation.z = _spin_angle

## Drills for `dt` seconds at `trigger` strength with the bit tip where it is. Returns {hit, depth_mm, hole}.
func drill_step(trigger: float, dt: float) -> Dictionary:
	var none := {"hit": false}
	if not has_twist_bit():
		return none
	if not battery.has_power():
		last_status = "Battery flat"
		return none
	var axis := -global_basis.z
	var found := FastenerDriver.find_host(tip_world(), axis, get_tree())
	if found.is_empty():
		return none
	var host: Grabbable = found["host"]
	var axis_local := (host.global_basis.transposed() * axis).normalized()
	if FastenerDriver.angle_to_surface(axis_local, found["normal_local"]) > 35.0:
		last_status = "Hold the drill square to the wood"
		return none
	var d_mm := float(bit["diameter_mm"])
	var hole := Holes.find(host, found["entry_local"], axis_local, d_mm)
	if hole.is_empty():
		hole = Holes.create(host, found["entry_local"], axis_local, d_mm)
	var solid := Cutter.solid_of(host)
	var wood_mm := solid.ray_exit(hole["entry"], hole["axis"]) * 1000.0
	var reach_mm := float(bit["length_mm"]) - SHANK_IN_CHUCK
	var res := FastenerDriver.resistance_of(host)
	var rate := DRILL_RATE * trigger * sqrt(6.0 / d_mm) / (res / 0.45) * BladeWear.sharpness_of(bit_wear)   # a blunt bit is slow
	battery.drain(dt, trigger)
	var limit := minf(wood_mm, reach_mm)
	var depth_before: float = hole["depth_mm"]
	hole["depth_mm"] = minf(hole["depth_mm"] + rate * dt, limit)
	bit_wear = clampf(bit_wear + (hole["depth_mm"] - depth_before) * WEAR_PER_MM * (res / 0.45), 0.0, 1.0)
	hole["through"] = wood_mm <= reach_mm and hole["depth_mm"] >= wood_mm - 0.01
	Holes.update_visual(host, hole)
	last_status = "Hole %d mm%s" % [roundi(hole["depth_mm"]), "  (blunt bit)" if bit_wear >= BladeWear.DULL_AT else ""]
	return {"hit": true, "depth_mm": hole["depth_mm"], "hole": hole}
