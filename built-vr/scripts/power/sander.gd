class_name Sander
extends Grabbable
## 18 V orbital sander. Rest the pad flat on timber, hold the trigger and move it about: the wood under it gets
## smoother (paler, less rough) the more you sand. Sanding stays on a piece through cuts. Local frame: the pad's underside is Y = 0.

const PAD := Vector3(0.115, 0.012, 0.115)
const PORT_LOCAL := Vector3(0, 0.1, 0.07)
const SPIN_UP_S := 0.3
const MIN_SPIN := 0.9
const RATE := 0.25            # smoothness per second at a good sanding pace
const MIN_SPEED := 0.03

var battery := BatteryPort.new()
var spin := 0.0
var last_status := ""
var _pad: MeshInstance3D
var _label: Label3D
var _snd: AudioStreamPlayer3D
var _dust: CPUParticles3D
var _prev := Vector3.ZERO
var _prev_valid := false
var _t := 0.0

func _init() -> void:
	super._init()
	add_to_group("noisy")
	mass = 1.6
	impact_kind = &"tool"
	var orange := ToolModels.material(Color(1.0, 0.48, 0.1), 0.1, 0.5)
	var black := ToolModels.material(Color(0.1, 0.1, 0.11), 0.1, 0.6)
	_pad = ToolModels.box(self, PAD, Vector3(0, PAD.y * 0.5, 0), ToolModels.material(Color(0.25, 0.25, 0.27), 0.0, 0.9))
	ToolModels.box(self, Vector3(0.1, 0.05, 0.1), Vector3(0, 0.037, 0), orange)             # body
	ToolModels.box(self, Vector3(0.05, 0.05, 0.05), Vector3(0, 0.1, -0.005), black)          # palm grip
	ToolModels.box(self, Vector3(0.05, 0.035, 0.08), Vector3(0, 0.1, 0.07), ToolModels.material(Color(1.0, 0.8, 0.1)))   # battery
	ToolModels.base_plate(self, PAD, Vector3(0, PAD.y * 0.5, 0))
	ToolModels.collider_box(self, Vector3(0.1, 0.05, 0.1), Vector3(0, 0.037, 0))
	ToolModels.collider_box(self, Vector3(0.05, 0.05, 0.05), Vector3(0, 0.1, -0.005))
	_dust = ToolModels.particles(self, Color(0.9, 0.78, 0.55), 40, 0.6, -1.5, 0.8, 0.006)
	_dust.position = Vector3(0, 0.01, 0)
	_label = ToolModels.status_label(self, Vector3(0, 0.2, 0.0))
	_snd = Sfx.make_loop(self, &"sand")

## The piece under the pad, or null.
func piece_under() -> Grabbable:
	var p := to_global(Vector3(0, -0.003, 0))
	for n in get_tree().get_nodes_in_group("cuttable"):
		var g := n as Grabbable
		if g == null or not is_instance_valid(g) or not g.is_inside_tree() or g.global_position.distance_to(p) > 3.6:
			continue
		if Cutter.solid_of(g).contains(g.to_local(p)):
			return g
	return null

## Sands for `dt` seconds with the pad moving at `speed` m/s. Returns the piece sanded (or null).
func sand_step(speed: float, dt: float) -> Grabbable:
	if spin < MIN_SPIN:
		return null
	var g := piece_under()
	if g == null:
		return null
	if speed < MIN_SPEED:
		last_status = "Move the sander about"
		return g
	Sanding.set_smoothness(g, Sanding.smoothness(g) + RATE * dt * clampf(speed / 0.12, 0.3, 1.0))
	Sawdust.deposit(global_position, 6.0e-6 * dt)     # sanding is the dustiest job
	last_status = "Sanded %d%%" % roundi(Sanding.smoothness(g) * 100.0)
	return g

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	_t += dt
	var msg := battery.update(self, PORT_LOCAL, dt)
	var speed := 0.0
	if _prev_valid:
		speed = (global_position - _prev).length() / maxf(dt, 0.001)
	_prev = global_position
	_prev_valid = true
	var trigger := 0.0
	if is_held():
		var hand := holders[0]
		trigger = hand.trigger_value() if hand.has_method("trigger_value") else 0.0
	var want := trigger > 0.3 and battery.has_power()
	spin = move_toward(spin, 1.0 if want else 0.0, dt / SPIN_UP_S)
	if want:
		battery.drain(dt, trigger * 0.6)
	_pad.position = Vector3(sin(_t * 120.0) * 0.001 * spin, PAD.y * 0.5, cos(_t * 120.0) * 0.001 * spin)
	last_status = ""
	var g := sand_step(speed, dt)
	_dust.global_position = to_global(Vector3(0, 0.01, 0))
	_dust.emitting = g != null and speed >= MIN_SPEED and spin >= MIN_SPIN
	Sfx.drive(_snd, spin > 0.05, 0.25 + 0.4 * spin, 0.8 + 0.4 * spin)
	_label.visible = is_held()
	var shown := msg if msg != "" else last_status
	_label.text = "18 V  %d%%%s" % [battery.percent(), ("\n" + shown) if shown != "" else ""]

## How loud it is right now, 0..1 (read by the safety system for hearing muffling).
func noise_now() -> float:
	return spin * 0.5
