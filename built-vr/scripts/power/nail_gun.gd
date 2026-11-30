class_name NailGun
extends Grabbable
## 18 V cordless framing nailer. Press the nose square against the wood and pull the trigger: it fires one nail,
## driven flush, and the nail joins the pieces like a hammered one. **It never runs out**: the magazine is bottomless
## (`infinite`), so there is nothing to load. **B / Y changes what it fires**: 50 or 75 mm nails, or collated screws (3.5 x 35
## drywall, 4.0 x 40 wood, 5.0 x 60 decking). With `infinite` off it holds 60 rounds of a type and loose ones can be
## touched to the magazine on its side. Local frame: the nose points toward -Z.

const NOSE_LOCAL := Vector3(0, 0.0, -0.21)
const MAG_LOCAL := Vector3(0.04, -0.05, -0.06)
const PORT_LOCAL := Vector3(0, -0.115, 0.075)
const MAG_REACH := 0.06
const MAX_ROUNDS := 60
const COOLDOWN := 0.25
const MAX_ANGLE_DEG := 35.0
const FIRE_TYPES := ["nail_50", "nail_75", "screw_35x35", "screw_4x40", "screw_5x60"]
const SCREW_COOLDOWN_SCALE := 1.8

var battery := BatteryPort.new()
var rounds := 30
var infinite := true         # a bottomless magazine: firing never uses a round and nothing needs loading
var nail_id := "nail_75"
var last_status := ""
var _stock := {}            # rounds held for the types that are not selected right now (id -> count)
var _rev_prev := false
var _bang := 0.0
var _cool := 0.0
var _trig_prev := false
var _label: Label3D

func _init() -> void:
	super._init()
	add_to_group("noisy")
	mass = 2.4
	impact_kind = &"tool"
	var yellow := ToolModels.material(Color(1.0, 0.8, 0.1), 0.1, 0.5)
	var black := ToolModels.material(Color(0.1, 0.1, 0.11), 0.1, 0.6)
	var steel := ToolModels.material(Color(0.75, 0.77, 0.8), 0.9, 0.3)
	ToolModels.box(self, Vector3(0.05, 0.06, 0.2), Vector3(0, 0.0, -0.06), black)              # barrel housing
	ToolModels.box(self, Vector3(0.03, 0.04, 0.05), Vector3(0, 0.0, -0.185), steel)             # nose
	ToolModels.box(self, Vector3(0.06, 0.07, 0.07), Vector3(0, 0.0, 0.07), yellow)              # motor housing
	ToolModels.box(self, Vector3(0.036, 0.1, 0.04), Vector3(0, -0.06, 0.05), black)             # handle
	ToolModels.box(self, Vector3(0.05, 0.04, 0.09), Vector3(0, -0.115, 0.075), yellow)          # battery
	var mag := ToolModels.box(self, Vector3(0.03, 0.032, 0.15), MAG_LOCAL, steel)               # magazine
	mag.rotation_degrees.x = 12.0
	ToolModels.collider_box(self, Vector3(0.05, 0.06, 0.2), Vector3(0, 0.0, -0.06))
	ToolModels.collider_box(self, Vector3(0.03, 0.04, 0.05), Vector3(0, 0.0, -0.185))
	ToolModels.collider_box(self, Vector3(0.06, 0.07, 0.07), Vector3(0, 0.0, 0.07))
	ToolModels.collider_box(self, Vector3(0.036, 0.1, 0.04), Vector3(0, -0.06, 0.05))
	_label = ToolModels.status_label(self, Vector3(0, 0.15, -0.03))

func nose_world() -> Vector3:
	return to_global(NOSE_LOCAL)

func status_text() -> String:
	var others := ""
	if infinite:
		return "18 V  %d%%\nFires %s: unlimited%s" % [battery.percent(), String(FastenerSpec.get_spec(nail_id).get("name", nail_id)), ("\n" + last_status) if last_status != "" else ""]
	for id in FIRE_TYPES:
		if id != nail_id and int(_stock.get(id, 0)) > 0:
			others += "\n+ %d x %s" % [int(_stock[id]), String(FastenerSpec.get_spec(id).get("name", id))]
	return "18 V  %d%%\nFires %s: %d%s%s" % [battery.percent(), String(FastenerSpec.get_spec(nail_id).get("name", nail_id)), rounds, others, ("\n" + last_status) if last_status != "" else ""]

## Rounds of `id` held, whether or not it is the selected type.
func rounds_of(id: String) -> int:
	return rounds if id == nail_id else int(_stock.get(id, 0))

## Switches what the gun fires; the rounds of the type you leave stay in its own magazine. Returns true if it changed.
func select(id: String) -> bool:
	if id == nail_id or not (id in FIRE_TYPES):
		return false
	_stock[nail_id] = rounds
	rounds = int(_stock.get(id, 0))
	_stock.erase(id)
	nail_id = id
	last_status = "Now firing %s" % String(FastenerSpec.get_spec(id).get("name", id)) if infinite else "Now firing %s (%d loaded)" % [String(FastenerSpec.get_spec(id).get("name", id)), rounds]
	Sfx.play_at(&"click", to_global(MAG_LOCAL), 0.6, 1.3)
	return true

## B / Y: the next fastener type in the list.
func cycle_type() -> void:
	var i := FIRE_TYPES.find(nail_id)
	select(FIRE_TYPES[(i + 1) % FIRE_TYPES.size()])

## Loads a loose nail or screw of the type being fired (or any listed type into an empty magazine). Returns true if
## it went in. Lags, bolts and big screws are not for the gun.
func load_nail(item: FastenerItem) -> bool:
	if infinite or not (String(item.spec["id"]) in FIRE_TYPES) or rounds >= MAX_ROUNDS:
		return false
	if rounds > 0 and item.spec["id"] != nail_id:
		last_status = "Different fasteners in there: B / Y to switch"
		return false
	nail_id = item.spec["id"]
	rounds += 1
	item.get_parent().remove_child(item)
	item.free()
	return true

## Pulls the trigger with the nose at the current pose. Returns {fired, record}.
func fire() -> Dictionary:
	var none := {"fired": false}
	last_status = ""
	if _cool > 0.0:
		return none
	if not battery.has_power():
		last_status = "Battery flat"
		return none
	if rounds <= 0 and not infinite:
		last_status = "Out of %s - touch loose ones to the magazine, or B / Y for another type" % ("screws" if FastenerSpec.get_spec(nail_id)["kind"] == "screw" else "nails")
		return none
	var axis := -global_basis.z
	var found := FastenerDriver.find_host(nose_world(), axis, get_tree())
	if found.is_empty():
		last_status = "Press the nose against the wood"
		return none
	var host: Grabbable = found["host"]
	var axis_local := (host.global_basis.transposed() * axis).normalized()
	if FastenerDriver.angle_to_surface(axis_local, found["normal_local"]) > MAX_ANGLE_DEG:
		last_status = "Hold the nailer square to the wood"
		return none
	var spec := FastenerSpec.get_spec(nail_id)
	var rec := Embedded.create(spec, host, found["entry_local"], axis_local)
	rec.depth_mm = float(spec["length_mm"])        # driven flush
	if spec["kind"] == "screw":
		rec.spin = rec.depth_mm / maxf(float(spec["pitch_mm"]), 0.5) * TAU     # (the slot shows the turns it made)
	rec.update_visual()
	if StructureManager.instance != null:
		StructureManager.instance.update_fastener(rec)
	if not infinite:
		rounds -= 1
	var is_screw: bool = spec["kind"] == "screw"
	_cool = COOLDOWN * (SCREW_COOLDOWN_SCALE if is_screw else 1.0)
	battery.drain(0.5 if is_screw else 0.4, 1.0)
	apply_central_impulse(-axis * (0.3 if is_screw else 0.5) * mass)       # recoil
	_bang = 1.0
	Sfx.play_at(&"thwack", nose_world(), 0.8 if is_screw else 1.0, (randf_range(0.7, 0.8) if is_screw else randf_range(0.95, 1.1)))
	return {"fired": true, "record": rec}

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	_cool = maxf(_cool - dt, 0.0)
	_bang = maxf(_bang - 2.0 * dt, 0.0)
	var msg := battery.update(self, PORT_LOCAL, dt)
	if msg != "":
		last_status = msg
	for n in get_tree().get_nodes_in_group("fasteners_loose"):
		var f := n as FastenerItem
		if f != null and is_instance_valid(f) and f.global_position.distance_to(to_global(MAG_LOCAL)) <= MAG_REACH and load_nail(f):
			break
	if not is_held():
		_trig_prev = false
		_label.visible = false
		return
	var hand := holders[0]
	var pressed: bool = hand.has_method("trigger_value") and hand.trigger_value() > 0.8
	var rev: bool = hand.has_method("reverse_pressed") and hand.reverse_pressed()
	if rev and not _rev_prev and not pressed:
		cycle_type()
	_rev_prev = rev
	if pressed and not _trig_prev:
		var r := fire()
		if r["fired"] and hand.has_method("pulse"):
			hand.pulse(1.0, 0.08)
	_trig_prev = pressed
	_label.visible = true
	_label.text = status_text()

## How loud it is right now, 0..1 (read by the safety system for hearing muffling).
func noise_now() -> float:
	return _bang
