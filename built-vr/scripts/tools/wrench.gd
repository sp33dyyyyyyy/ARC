class_name Wrench
extends Grabbable
## Ratchet with sockets, or a combination spanner: hold the trigger with the business end over a nut and it turns
## (ratchet 3 turns a second, spanner 1.2). B / Y turns it the other way: it loosens a nut, and with the socket over
## the head of a bolt that has no nut it draws the bolt out. Local frame: the head is at -Z (Z = -0.2 for the
## ratchet), the handle runs back along +Z. Turning too far strips the thread: stop at "Tight".

const REACH := 0.04
const MAX_MISALIGN_DEG := 28.0

var kind := "ratchet"
var rps := 3.0
var last_status := ""
var _label: Label3D
var _click_cool := 0.0
var _head := Vector3(0, 0, -0.2)

func setup(wrench_kind: String) -> void:
	kind = wrench_kind
	mass = 0.7 if kind == "ratchet" else 0.35
	impact_kind = &"metal"
	rps = 3.0 if kind == "ratchet" else 1.2
	var chrome := ToolModels.material(Color(0.78, 0.8, 0.84), 0.95, 0.25)
	var black := ToolModels.material(Color(0.12, 0.12, 0.14), 0.2, 0.6)
	if kind == "ratchet":
		_head = Vector3(0, 0, -0.2)
		# Poly Haven "Ratchet Wrench" (CC0): its handle runs along +Y with the head at the top and the drive square along
		# Z; turned so the handle runs back along +Z, the head is at -Z and the drive points up/down.
		var rm := ToolModels.load_model("res://assets/models/ratchet_wrench/ratchet_wrench.gltf", Vector3(-90, 0, 0), Vector3.ONE, Vector3(0, 0, -0.10))
		if rm != null:
			add_child(rm)
		else:
			ToolModels.box(self, Vector3(0.016, 0.014, 0.18), Vector3(0, 0, -0.09), chrome)           # handle
			ToolModels.box(self, Vector3(0.034, 0.03, 0.04), Vector3(0, 0, -0.19), chrome)           # ratchet head
			ToolModels.box(self, Vector3(0.020, 0.020, 0.025), Vector3(0, 0, -0.215), black)         # socket
			ToolModels.box(self, Vector3(0.022, 0.018, 0.06), Vector3(0, 0, 0.0), black)             # grip
		ToolModels.collider_box(self, Vector3(0.03, 0.03, 0.26), Vector3(0, 0, -0.1))
	else:
		_head = Vector3(0, 0, -0.17)
		# Poly Haven "Combination Wrench" (CC0), scaled to 27 cm; one end open, one ring.
		var sm := ToolModels.load_model("res://assets/models/combination_wrench/combination_wrench.gltf", Vector3.ZERO, Vector3.ONE * 0.8, Vector3(0, 0, -0.03))
		if sm != null:
			add_child(sm)
		else:
			ToolModels.box(self, Vector3(0.016, 0.006, 0.20), Vector3(0, 0, -0.08), chrome)
			ToolModels.box(self, Vector3(0.036, 0.008, 0.04), Vector3(0, 0, -0.18), chrome)
			ToolModels.box(self, Vector3(0.026, 0.008, 0.03), Vector3(0, 0, 0.03), chrome)
		ToolModels.collider_box(self, Vector3(0.03, 0.012, 0.26), Vector3(0, 0, -0.08))
	_label = ToolModels.status_label(self, Vector3(0, 0.07, -0.1))
	add_to_group("wrenches")

func head_world() -> Vector3:
	return to_global(_head)

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	_click_cool = maxf(_click_cool - dt, 0.0)
	if not is_held():
		_label.visible = false
		return
	var hand := holders[0]
	var trigger: float = hand.trigger_value() if hand.has_method("trigger_value") else 0.0
	var reverse: bool = hand.has_method("reverse_pressed") and hand.reverse_pressed()
	if trigger > 0.3:
		var msg := turn_step(trigger * dt * rps, reverse, get_tree().root)
		if msg != "":
			last_status = msg
			if _click_cool <= 0.0:
				Sfx.play_at(&"ratchet", head_world(), 0.5, 1.0 if kind == "ratchet" else 0.8)
				_click_cool = 0.3
				if hand.has_method("pulse"):
					hand.pulse(0.35, 0.03)
	else:
		last_status = ""
	_label.text = last_status
	_label.visible = last_status != ""

func _aligned(axis: Vector3) -> bool:
	var a := (-global_basis.z).normalized()
	var ang := rad_to_deg(acos(clampf(absf(a.dot(axis.normalized())), 0.0, 1.0)))
	return ang <= MAX_MISALIGN_DEG

## Turns for `turns` (a positive amount) at the nut or bolt head under the head of the wrench. `reverse` loosens.
## Returns a short status, or "" when there is nothing to turn.
func turn_step(turns: float, reverse: bool, parent: Node) -> String:
	var head := head_world()
	var nut := Bolts.nearest_nut(head, REACH)
	if nut != null and _aligned(nut.axis_world()):
		return Bolts.turn_nut(nut, -turns if reverse else turns, parent)
	if reverse:
		var bolt := Bolts.nearest_head(head, REACH)
		if bolt != null and _aligned(bolt.axis_world()):
			if Bolts.remove_washer(bolt, parent):
				return "Washer off"
			var item := bolt.pull_out(parent)
			return "Bolt out" if item != null else ""
	return ""
