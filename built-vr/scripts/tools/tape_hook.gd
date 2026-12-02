class_name TapeHook
extends Grabbable
## The hook end of a tape measure. Grabbable only while it is out of the case (or the case is in a hand).
## Shows the current reading next to it so you can read a measurement where you take it.

var tape: Node
var _label: Label3D

func _init() -> void:
	super._init()
	mass = 0.1
	gravity_scale = 0.0
	can_sleep = false
	collision_mask = 0   # it never pushes anything around
	collision_layer = 2  # and sits on the tools layer, which the case (mask 1) does not see: they used to push each other about
	var steel := ToolModels.material(Color(0.78, 0.8, 0.83), 0.9, 0.3)
	ToolModels.box(self, Vector3(0.004, 0.05, 0.034), Vector3.ZERO, steel)                   # the plate
	ToolModels.box(self, Vector3(0.022, 0.006, 0.034), Vector3(0.0, -0.025, 0.0), steel)    # the hook lip
	ToolModels.box(self, Vector3(0.012, 0.012, 0.034), Vector3(0.0, 0.02, 0.0), ToolModels.material(Color(0.12, 0.12, 0.12)))
	ToolModels.collider_box(self, Vector3(0.06, 0.07, 0.06), Vector3.ZERO)
	_label = Label3D.new()
	_label.pixel_size = 0.0007
	_label.font_size = 44
	_label.outline_size = 12
	_label.modulate = Color(1.0, 0.85, 0.2)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position = Vector3(0, 0.08, 0)
	_label.visible = false
	add_child(_label)

func show_reading(text: String, on: bool) -> void:
	_label.visible = on
	if on and _label.text != text:
		_label.text = text

func can_grab(_hand: Node3D) -> bool:
	return tape != null and is_instance_valid(tape) and tape.hook_grabbable()

# Keep the hook within the blade length even between physics steps.
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	super._integrate_forces(state)
	if tape == null or not is_instance_valid(tape) or not tape.is_inside_tree() or tape.locked:
		return
	var mouth: Vector3 = tape.mouth_world()
	var d := state.transform.origin - mouth
	if d.length() > TapeMeasure.MAX_LENGTH:
		var dir := d.normalized()
		var t := state.transform
		t.origin = mouth + dir * TapeMeasure.MAX_LENGTH
		state.transform = t
		state.linear_velocity -= dir * maxf(0.0, state.linear_velocity.dot(dir))
