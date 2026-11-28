class_name TapeMeasure
extends Grabbable
## Retractable tape. Hold the case, pull the hook with the other hand; the reading is the real distance
## from the case mouth to the hook. Trigger locks the blade; a released, unlocked hook zips back.

const MAX_LENGTH := 5.0
const MOUTH := Vector3(0, 0, -0.045)
const RETRACT_SPEED := 3.0
const DOCK_DISTANCE := 0.03

var hook: TapeHook
var locked := false
var _locked_len := 0.0
var _locked_dir := Vector3(0, 0, -1)   # in case-local space
var _blade: MeshInstance3D
var _label: Label3D
var _shown := ""
var _trigger_prev := false

func _init() -> void:
	super._init()
	mass = 0.4
	ToolModels.box(self, Vector3(0.07, 0.05, 0.07), Vector3.ZERO, ToolModels.material(Color(0.95, 0.75, 0.1), 0.0, 0.5))
	ToolModels.box(self, Vector3(0.03, 0.012, 0.02), Vector3(0, 0, -0.04), ToolModels.material(Color(0.2, 0.2, 0.2)))
	ToolModels.collider_box(self, Vector3(0.07, 0.05, 0.07), Vector3.ZERO)
	_label = ToolModels.label(self, Vector3(0, 0.0262, 0.0), Vector3(-90, 0, 0), 0.00032, 40)
	_blade = ToolModels.box(self, Vector3(0.025, 0.0008, 1.0), Vector3.ZERO, ToolModels.material(Color(0.97, 0.88, 0.2), 0.3, 0.4))
	_blade.top_level = true
	_blade.visible = false
	hook = TapeHook.new()
	hook.tape = self
	tree_exiting.connect(func():
		if is_instance_valid(hook):
			hook.queue_free())

func _enter_tree() -> void:
	_attach_hook.call_deferred()

func _attach_hook() -> void:
	if not is_inside_tree() or hook == null or hook.is_inside_tree():
		return
	get_parent().add_child(hook)
	hook.global_position = mouth_world()

func mouth_world() -> Vector3:
	return to_global(MOUTH)

func length_m() -> float:
	if hook == null or not hook.is_inside_tree():
		return 0.0
	return mouth_world().distance_to(hook.global_position)

func reading_text() -> String:
	return Measure.format(length_m(), String(Settings.get_value("units")))

func hook_grabbable() -> bool:
	return not locked

func is_docked() -> bool:
	return hook != null and hook.is_inside_tree() and not hook.is_held() and length_m() < DOCK_DISTANCE

func set_locked(on: bool) -> void:
	if on == locked or hook == null or not hook.is_inside_tree():
		return
	locked = on
	if on:
		_locked_len = length_m()
		var local := to_local(hook.global_position) - MOUTH
		_locked_dir = local.normalized() if local.length() > 0.001 else Vector3(0, 0, -1)
		hook.linear_velocity = Vector3.ZERO

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if hook == null or not hook.is_inside_tree():
		return
	if is_held():
		var h := holders[0]
		if h.has_method("trigger_value"):
			var down: bool = h.trigger_value() > 0.6
			if down and not _trigger_prev:
				set_locked(not locked)
			_trigger_prev = down
	var mouth := mouth_world()
	if locked:
		hook.global_position = mouth + global_basis * (_locked_dir * _locked_len)
		hook.linear_velocity = Vector3.ZERO
	elif hook.is_held():
		var d := hook.global_position - mouth
		if d.length() > MAX_LENGTH:
			hook.global_position = mouth + d.normalized() * MAX_LENGTH
	else:
		var to_case := mouth - hook.global_position
		if to_case.length() <= DOCK_DISTANCE:
			hook.global_position = mouth
			hook.linear_velocity = Vector3.ZERO
		else:
			hook.linear_velocity = to_case.normalized() * minf(RETRACT_SPEED, to_case.length() / maxf(dt, 0.001))
	_update_blade(mouth)
	var text := reading_text()
	if text != _shown:
		_shown = text
		_label.text = text

func _update_blade(mouth: Vector3) -> void:
	var to_hook := hook.global_position - mouth
	var len := to_hook.length()
	_blade.visible = len > 0.01
	if not _blade.visible:
		return
	var up := global_basis.y if absf(to_hook.normalized().dot(global_basis.y)) < 0.95 else global_basis.x
	_blade.global_transform = Transform3D(Basis.looking_at(to_hook.normalized(), up).scaled(Vector3(1, 1, len)), mouth + to_hook * 0.5)
