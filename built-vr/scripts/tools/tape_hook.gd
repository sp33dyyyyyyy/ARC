class_name TapeHook
extends Grabbable
## The hook end of a tape measure. Grabbable only while it is out of the case (or the case is in a hand).

var tape: Node

func _init() -> void:
	super._init()
	mass = 0.1
	gravity_scale = 0.0
	can_sleep = false
	collision_mask = 0   # it never pushes anything around
	var steel := ToolModels.material(Color(0.75, 0.77, 0.8), 0.9, 0.35)
	ToolModels.box(self, Vector3(0.004, 0.034, 0.016), Vector3.ZERO, steel)
	ToolModels.box(self, Vector3(0.016, 0.004, 0.016), Vector3(0.0, -0.017, 0.0), steel)
	ToolModels.collider_box(self, Vector3(0.05, 0.05, 0.05), Vector3.ZERO)

func can_grab(_hand: Node3D) -> bool:
	return tape != null and is_instance_valid(tape) and tape.hook_grabbable()

# Keep the hook within the blade length even between physics steps.
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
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
