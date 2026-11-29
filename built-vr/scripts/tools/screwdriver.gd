class_name Screwdriver
extends Grabbable
## Phillips screwdriver with a magnetic tip. Touch a loose screw head with the tip to pick it up, press the screw
## to timber and hold the trigger: it spins the screw in by itself (half trigger = half speed) and stops flush.
## Hold B / Y to reverse and back a screw out. Local frame: handle at the origin, tip toward -Z.
## Visual: CC0 screwdriver from "Low Poly Tools" (Squareish Design).

const TIP_OFFSET := 0.195
const SPIN_RPS := 3.0          # turns per second at full trigger
const PICKUP_REACH := 0.015
const ENGAGE_REACH := 0.012
const PICKUP_MAX_DEG := 35.0

var last_status := ""
var _held: Dictionary = {}
var _held_node: Node3D
var _prev_basis := Basis.IDENTITY
var _prev_valid := false
var _snd: AudioStreamPlayer3D
var _noise := 0.0

func _init() -> void:
	super._init()
	add_to_group("noisy")
	mass = 0.2
	impact_kind = &"tool"
	_snd = Sfx.make_loop(self, &"drill")
	var model := ToolModels.load_model("res://assets/models/low_poly_tools/screwdriver01.gltf",
		Vector3(-90, 0, 0), Vector3(1.3, 1.3, 1.3), Vector3(0, 0, 0.02))
	if model != null:
		add_child(model)
	else:
		ToolModels.box(self, Vector3(0.03, 0.03, 0.1), Vector3.ZERO, ToolModels.material(Color(0.5, 0.33, 0.2)))
		ToolModels.box(self, Vector3(0.006, 0.006, 0.15), Vector3(0, 0, -0.12), ToolModels.material(Color(0.6, 0.62, 0.65), 0.9, 0.4))
	ToolModels.collider_box(self, Vector3(0.034, 0.034, 0.1), Vector3(0, 0, 0.0))
	ToolModels.collider_box(self, Vector3(0.012, 0.012, 0.15), Vector3(0, 0, -0.12))

## Where the bit tip is, in tool space. Power drills override this.
func _tip_local() -> Vector3:
	return Vector3(0, 0, -TIP_OFFSET)

func spin_rps() -> float:
	return SPIN_RPS

## Power tools refuse to turn when out of battery or fitted with the wrong bit.
func _can_spin(_trigger: float, _dt: float) -> bool:
	return true

func tip_offset() -> float:
	return -_tip_local().z

func tip_world() -> Vector3:
	return to_global(_tip_local())

func held_spec_id() -> String:
	return String(_held.get("id", ""))

## Tip of the screw held on the magnetic bit.
func screw_tip_world() -> Vector3:
	if _held.is_empty():
		return tip_world()
	return to_global(_tip_local() + Vector3(0, 0, -float(_held["length_mm"]) / 1000.0))

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if not is_held():
		Sfx.drive(_snd, false, 0.0, 1.0)
		_noise = 0.0
		return
	var hand := holders[0]
	_hand_step(hand, dt)
	var trig: float = hand.trigger_value() if hand.has_method("trigger_value") else 0.0
	_noise = _motor_volume() * 0.6 if (trig > 0.15 and _motor_ok()) else 0.0
	Sfx.drive(_snd, trig > 0.15 and _motor_ok(), _motor_volume() * (0.5 + 0.5 * trig), _motor_pitch() * (0.6 + 0.6 * trig))

## Whether the motor is turning for the sound (the powered screwdriver always is; drills need a bit and charge).
func _motor_ok() -> bool:
	return true

func _motor_volume() -> float:
	return 0.35

func _motor_pitch() -> float:
	return 1.5

## What the held tool does each frame with the hand's trigger. Power drills extend this.
func _hand_step(hand: Node3D, dt: float) -> void:
	if _held.is_empty():
		for n in get_tree().get_nodes_in_group("fasteners_loose"):
			var f := n as FastenerItem
			if f != null and is_instance_valid(f) and pickup(f):
				break
	var trigger: float = hand.trigger_value() if hand.has_method("trigger_value") else 0.0
	if trigger > 0.15:
		var reverse: bool = hand.has_method("reverse_pressed") and hand.reverse_pressed()
		var r := spin_step(trigger, reverse, dt)
		if r["hit"] and hand.has_method("pulse"):
			hand.pulse(0.1 + 0.15 * trigger, 0.02)

## Powered turning for `dt` seconds at `trigger` (0..1); `reverse` backs screws out.
func spin_step(trigger: float, reverse: bool, dt: float) -> Dictionary:
	if trigger <= 0.0 or not _can_spin(trigger, dt):
		return {"hit": false}
	var delta := TAU * spin_rps() * trigger * dt * (-1.0 if reverse else 1.0)
	var axis_dir := -global_basis.z
	var point := screw_tip_world() if (not _held.is_empty() and delta > 0.0) else tip_world()
	var r := twist_step(delta, point, axis_dir, true)
	if r["hit"] and is_instance_valid(_held_node):
		_held_node.rotate_object_local(Vector3(0, 0, 1), delta)
	return r

## Magnetic pickup of a loose screw whose head is at the tip. Returns true if it jumped onto the bit.
## Why this tool cannot drive `spec`, or "" if it can. A hand screwdriver has no torque for lag screws.
func drive_problem(spec: Dictionary) -> String:
	if spec.get("needs_power", false):
		return "Lag screws need the impact driver, or a drill with the hex socket bit"
	return ""

func pickup(item: FastenerItem) -> bool:
	if not _held.is_empty() or item.spec["kind"] != "screw":
		return false
	var problem := drive_problem(item.spec)
	if problem != "":
		last_status = problem
		return false
	if tip_world().distance_to(item.head_world()) > PICKUP_REACH:
		return false
	var cosang := (-global_basis.z).dot(item.axis_world())
	if rad_to_deg(acos(clampf(cosang, -1.0, 1.0))) > PICKUP_MAX_DEG:
		return false
	var spec := item.spec
	item.get_parent().remove_child(item)
	item.free()
	_hold(spec)
	return true

func _hold(spec: Dictionary) -> void:
	_held = spec
	if is_instance_valid(_held_node):
		_held_node.queue_free()
	_held_node = FastenerModel.build(spec)
	_held_node.position = _tip_local() + Vector3(0, 0, -float(spec["length_mm"]) / 2000.0)
	add_child(_held_node)

func _drop_held() -> void:
	_held = {}
	if is_instance_valid(_held_node):
		_held_node.queue_free()
	_held_node = null

## A twist of `delta_rad` (clockwise positive) with the bit pointing along `axis_dir`.
## `point_world` is the screw tip when starting a held screw, otherwise the head being turned.
## Returns {hit, depth_mm, record}.
func twist_step(delta_rad: float, point_world: Vector3, axis_dir: Vector3, stop_flush := false) -> Dictionary:
	var none := {"hit": false}
	last_status = ""
	# 1. turning a driven screw
	var rec := _nearest_embedded_screw(point_world)
	if rec != null:
		var problem := drive_problem(rec.spec)
		if problem != "":
			last_status = problem
			return none
		var misalign := rad_to_deg(acos(clampf(axis_dir.normalized().dot(rec.axis_world()), -1.0, 1.0)))
		if delta_rad > 0.0:
			var adv := Driving.screw_advance_mm(delta_rad, float(rec.spec["pitch_mm"]), FastenerDriver.resistance_of(rec.host), misalign)
			if adv <= 0.0:
				last_status = "Keep the driver in line with the screw"
				return none
			var limit := float(rec.spec["length_mm"]) + (0.0 if stop_flush else 2.0)
			if stop_flush and rec.depth_mm >= limit - 0.001:
				last_status = "Flush"
				return none   # the clutch clicks: the head is down
			rec.depth_mm = minf(rec.depth_mm + adv, limit)
			rec.spin += delta_rad
			if rec.depth_mm > float(rec.spec["length_mm"]) + 0.5 and rec.quality > 0.7:
				rec.quality = 0.6   # overdriven: head pulled below the surface, thread stripped
				last_status = "Overdriven - the hold is weaker"
		else:
			var out := Driving.screw_extract_mm(delta_rad, float(rec.spec["pitch_mm"]))
			if out <= 0.0:
				return none
			rec.depth_mm = maxf(rec.depth_mm - out, 0.0)
			rec.spin += delta_rad
			if rec.depth_mm <= 0.001:
				var spec := rec.spec
				if StructureManager.instance != null:
					StructureManager.instance.remove_fastener(rec)
				Embedded.registry.erase(rec)
				if is_instance_valid(rec.node):
					rec.node.queue_free()
				var n := int(rec.host.get_meta("fastener_count", 1)) - 1
				rec.host.set_meta("fastener_count", maxi(n, 0))
				_hold(spec)
				return {"hit": true, "depth_mm": 0.0}
		rec.update_visual()
		if StructureManager.instance != null:
			StructureManager.instance.update_fastener(rec)
		return {"hit": true, "depth_mm": rec.depth_mm, "record": rec}
	# 2. starting the screw held on the bit
	if _held.is_empty() or delta_rad <= 0.0:
		return none
	var found := FastenerDriver.find_host(point_world, axis_dir, get_tree())
	if found.is_empty():
		return none
	var host: Grabbable = found["host"]
	var axis_local := (host.global_basis.transposed() * axis_dir.normalized()).normalized()
	var off_normal := FastenerDriver.angle_to_surface(axis_local, found["normal_local"])
	var adv0 := Driving.screw_advance_mm(delta_rad, float(_held["pitch_mm"]), FastenerDriver.resistance_of(host), off_normal)
	if adv0 <= 0.0:
		last_status = "Hold the screw square to the wood"
		return none
	var started := Embedded.create(_held, host, found["entry_local"], axis_local)
	_drop_held()
	started.depth_mm = minf(adv0, float(started.spec["length_mm"]))
	started.spin = delta_rad
	started.update_visual()
	if StructureManager.instance != null:
		StructureManager.instance.update_fastener(started)
	return {"hit": true, "depth_mm": started.depth_mm, "record": started}

func _nearest_embedded_screw(p: Vector3) -> Embedded:
	var best: Embedded = null
	var best_d := ENGAGE_REACH
	for rec in Embedded.registry:
		if not is_instance_valid(rec.host) or rec.kind() != "screw":
			continue
		var d := p.distance_to(rec.head_world())
		if d < best_d:
			best_d = d
			best = rec
	return best

## How loud it is right now, 0..1 (read by the safety system for hearing muffling).
func noise_now() -> float:
	return _noise
