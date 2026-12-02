class_name Hand
extends Node3D
## Grab logic for one hand. Attach as a child of an XRController3D (grip button) or of the
## desktop rig (left mouse button). Releases cleanly if the controller loses tracking.

const REACH := 0.12
var controller: XRController3D
var grip_fn: Callable = Callable()
var _area: Area3D
var _held: Grabbable
var _climb: Grabbable
var _was_gripping := false
var _grip_frame := -10

func _ready() -> void:
	add_to_group("hands")
	_area = Area3D.new()
	var s := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = REACH
	s.shape = sph
	_area.add_child(s)
	_area.monitoring = true
	_area.collision_mask = 3   # layer 1 = objects, layer 2 = tools
	add_child(_area)

func attach_xr(c: XRController3D) -> void:
	controller = c
	grip_fn = func() -> bool: return c.get_is_active() and c.get_float("grip") > 0.6
	c.add_child(self)

func attach_desktop(parent: Node3D, offset: Vector3) -> void:
	position = offset
	grip_fn = func() -> bool: return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	parent.add_child(self)

func _physics_process(_dt: float) -> void:
	var gripping: bool = grip_fn.is_valid() and grip_fn.call()
	if gripping and not _was_gripping:
		_grip_frame = Engine.get_physics_frames()
		_try_grab()
	elif not gripping and _was_gripping:
		_release()
	if _held != null and not is_instance_valid(_held):
		_held = null
	_was_gripping = gripping

## Used by the spawner to place a new piece straight into this hand.
func grab_object(g: Grabbable) -> void:
	_release()
	_held = g
	g.grab(self)
	_pulse(clampf(0.2 + g.mass / 40.0, 0.0, 1.0), 0.08)

func _try_grab() -> void:
	var best: Grabbable = null
	var best_d := INF
	for b in _area.get_overlapping_bodies():
		if b is Grabbable and b.can_grab(self):
			var d := global_position.distance_to(b.global_position)
			if d < best_d:
				best = b
				best_d = d
	if best == null:
		return
	if best.climbable and best.climb_ready() and trigger_value() < 0.5:
		_climb = best        # gripping a ladder or scaffold climbs it; hold the trigger as well to carry it
		best.climb_begin(self)
		Sfx.play_at(&"clang" if best.impact_kind == &"metal" else &"knock", global_position, 0.35, 1.3)
		_pulse(0.3, 0.05)
		return
	_held = best
	best.grab(self)
	_pulse(clampf(0.2 + best.mass / 40.0, 0.0, 1.0), 0.08)

func _release() -> void:
	if _held != null and is_instance_valid(_held):
		_held.release(self)
	_held = null
	if _climb != null and is_instance_valid(_climb):
		_climb.climb_end(self)
	_climb = null

## The ladder or scaffold this hand is hanging on, if any.
func climbing_on() -> Grabbable:
	return _climb if is_instance_valid(_climb) else null

## True while the grip is squeezed (so a tool can tell a hand that is turning a crank from one that is just near it).
func is_gripping() -> bool:
	return _was_gripping

## Trigger strength 0..1 (right mouse button on desktop). Tools read this for their "use" action.
func trigger_value() -> float:
	if controller != null:
		return controller.get_float("trigger") if controller.get_is_active() else 0.0
	return 1.0 if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else 0.0

## Reverse button (B / Y on the controller, R on desktop) for power tools.
func reverse_pressed() -> bool:
	if controller != null:
		return controller.get_is_active() and controller.is_button_pressed("by_button")
	return Input.is_key_pressed(KEY_R)

## True for the physics frame in which the grip was squeezed.
func gripped_this_frame() -> bool:
	return Engine.get_physics_frames() - _grip_frame <= 1

func held() -> Grabbable:
	return _held if is_instance_valid(_held) else null

## Public haptic pulse (amplitude 0..1, scaled by the haptics setting).
func pulse(amplitude: float, seconds: float) -> void:
	_pulse(amplitude, seconds)

func _pulse(amplitude: float, seconds: float) -> void:
	if controller != null and controller.get_is_active():
		controller.trigger_haptic_pulse("haptic", 0.0, amplitude * float(Settings.get_value("haptics")), seconds, 0.0)

func _exit_tree() -> void:
	_release()
