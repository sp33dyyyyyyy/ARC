class_name DesktopRig
extends Node3D
## Keyboard/mouse fallback used when no OpenXR runtime is available (also used for desktop testing).
## WASD move, mouse look, Esc releases the mouse. Hands are added in the grabbing task.

const EYE_HEIGHT := 1.6
var camera: Camera3D
var _pitch := 0.0

func _ready() -> void:
	camera = Camera3D.new()
	camera.position.y = EYE_HEIGHT
	add_child(camera)
	var lift := PlayerLift.new()
	lift.name = "PlayerLift"
	lift.setup(self, camera, 0.0)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func head() -> Camera3D:
	return camera

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * 0.003)
		_pitch = clampf(_pitch - event.relative.y * 0.003, -1.4, 1.4)
		camera.rotation.x = _pitch
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _physics_process(dt: float) -> void:
	var v := Vector2(
		Input.get_axis(&"ui_left", &"ui_right") + float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S)) + Input.get_axis(&"ui_down", &"ui_up"))
	global_position += Locomotion.smooth_move(v, global_rotation.y, float(Settings.get_value("move_speed")), dt)
