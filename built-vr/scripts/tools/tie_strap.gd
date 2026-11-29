class_name TieStrap
extends Grabbable
## Ratchet strap for tying things off. Touch the hook to the first thing (a ladder) and pull the trigger, then touch
## the second (a scaffold section) and pull again: they are tied together and neither slides off the other.
## With the strap idle, pull the trigger with the hook at a strap's end to cut it loose. Local frame: hook toward -Z.

const HOOK_LOCAL := Vector3(0, 0, -0.13)
const REACH := 0.06

var last_status := ""
var _a: Grabbable
var _a_point := Vector3.ZERO
var _trig_prev := false
var _label: Label3D

func _init() -> void:
	super._init()
	mass = 0.5
	impact_kind = &"tool"
	var orange := ToolModels.material(Color(1.0, 0.5, 0.1), 0.0, 0.8)
	var steel := ToolModels.material(Color(0.7, 0.72, 0.76), 0.9, 0.35)
	var black := ToolModels.material(Color(0.1, 0.1, 0.11), 0.2, 0.6)
	ToolModels.box(self, Vector3(0.06, 0.06, 0.1), Vector3(0, 0, 0.03), orange)             # coiled webbing
	ToolModels.box(self, Vector3(0.03, 0.05, 0.07), Vector3(0, 0.0, -0.04), black)           # ratchet body
	ToolModels.box(self, Vector3(0.012, 0.012, 0.09), Vector3(0, 0.045, -0.02), steel)       # ratchet handle
	ToolModels.box(self, Vector3(0.01, 0.01, 0.08), Vector3(0, -0.01, -0.095), steel)        # hook shank
	ToolModels.box(self, Vector3(0.01, 0.03, 0.01), Vector3(0, -0.02, -0.13), steel)         # hook tip
	ToolModels.collider_box(self, Vector3(0.06, 0.06, 0.2), Vector3(0, 0, -0.01))
	_label = Label3D.new()
	_label.pixel_size = 0.0006
	_label.font_size = 40
	_label.outline_size = 10
	_label.modulate = Color(1.0, 0.6, 0.15)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position = Vector3(0, 0.14, 0.0)
	_label.visible = false
	add_child(_label)

func hook_world() -> Vector3:
	return to_global(HOOK_LOCAL)

func has_first_end() -> bool:
	return _a != null and is_instance_valid(_a)

## What is under `point` (a body other than the strap itself).
func _body_at(point: Vector3) -> Grabbable:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = REACH
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, point)
	q.collision_mask = 0xFFFFF
	q.exclude = [get_rid()]
	var best: Grabbable = null
	var best_d := INF
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var g := hit["collider"] as Grabbable
		if g != null and g != self and g.is_inside_tree() and not (g is FastenerItem):
			var d := g.global_position.distance_to(point)
			if d < best_d:
				best_d = d
				best = g
	return best

## One trigger click with the hook at `point`. Returns what happened: "first", "tied", "cut", "same" or "nothing".
func click(point: Vector3) -> String:
	if not has_first_end():
		var lash := Lashing.near(get_tree(), point, REACH * 2.0)
		if lash != null:
			lash.untie()
			last_status = "Strap cut"
			Sfx.play_at(&"clunk", point, 0.8, 0.8)
			return "cut"
		var g := _body_at(point)
		if g == null:
			last_status = "Touch the hook to something first"
			return "nothing"
		_a = g
		_a_point = point
		last_status = "One end on. Touch the other thing and pull again"
		Sfx.play_at(&"ratchet", point, 0.8, 1.0)
		return "first"
	var other := _body_at(point)
	if other == null:
		last_status = "Touch the hook to the second thing"
		return "nothing"
	if other == _a:
		last_status = "That is the same thing: pick another"
		return "same"
	Lashing.create(get_tree().root, _a, _a_point, other, point)
	_a = null
	last_status = "Tied off"
	Sfx.play_at(&"ratchet", point, 1.0, 1.1)
	return "tied"

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if not is_held():
		_trig_prev = false
		_label.visible = false
		return
	var hand := holders[0]
	var pressed: bool = hand.has_method("trigger_value") and hand.trigger_value() > 0.8
	if pressed and not _trig_prev:
		click(hook_world())
		if hand.has_method("pulse"):
			hand.pulse(0.5, 0.05)
	_trig_prev = pressed
	if has_first_end() and not is_instance_valid(_a):
		_a = null
	_label.visible = last_status != ""
	_label.text = last_status
