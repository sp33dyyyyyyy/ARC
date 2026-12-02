class_name XRRig
extends XROrigin3D
## Player rig: head, two controllers, locomotion (smooth or teleport), snap/smooth turn, comfort vignette.

signal hand_added(hand: XRController3D)

var camera: XRCamera3D
var left: XRController3D
var right: XRController3D
var input_blocked := false   ## set by UI panels so the stick scrolls instead of turning
var _snap_armed := true
var _vignette_mat: ShaderMaterial
var _vignette_amount := 0.0
var _marker: MeshInstance3D
var _teleport_target := Vector3.ZERO
var _teleport_valid := false

func _ready() -> void:
	camera = XRCamera3D.new()
	camera.name = "Head"
	add_child(camera)
	left = _make_hand("left_hand")
	right = _make_hand("right_hand")
	_make_vignette()
	_make_marker()
	if Settings.get_value("seated"):
		position.y = 0.5
	var lift := PlayerLift.new()
	lift.name = "PlayerLift"
	lift.setup(self, camera, 0.5 if Settings.get_value("seated") else 0.0)

func head() -> XRCamera3D:
	return camera

func get_hand(side: StringName) -> XRController3D:
	return left if side == &"left" else right

func _make_hand(tracker_name: String) -> XRController3D:
	var c := XRController3D.new()
	c.name = tracker_name.capitalize().replace(" ", "")
	c.tracker = tracker_name
	add_child(c)
	hand_added.emit(c)
	return c

func _move_stick() -> XRController3D:
	return right if Settings.get_value("left_handed") else left

func _turn_stick() -> XRController3D:
	return left if Settings.get_value("left_handed") else right

func _physics_process(dt: float) -> void:
	var move_c := _move_stick()
	var turn_c := _turn_stick()
	if not (move_c.get_is_active() and turn_c.get_is_active()):
		return
	var stick := move_c.get_vector2("primary")
	var moved := false
	if Settings.get_value("smooth_locomotion"):
		var d := Locomotion.smooth_move(stick, camera.global_rotation.y, float(Settings.get_value("move_speed")), dt)
		if d != Vector3.ZERO:
			global_position += d
			moved = true
	else:
		_update_teleport(move_c, stick)
	if not input_blocked:
		_update_turn(turn_c.get_vector2("primary").x, dt)
	_vignette_amount = move_toward(_vignette_amount, 0.6 if moved else 0.0, dt * 2.0)
	_vignette_mat.set_shader_parameter("strength", _vignette_amount)

func _update_turn(x: float, dt: float) -> void:
	if Settings.get_value("snap_turn"):
		var deg := Locomotion.snap_turn(x, _snap_armed, float(Settings.get_value("snap_degrees")))
		_snap_armed = absf(x) < 0.4
		if deg != 0.0:
			_rotate_around_head(-deg)
	elif absf(x) > Locomotion.DEADZONE:
		_rotate_around_head(-x * 90.0 * dt)

func _rotate_around_head(deg: float) -> void:
	var pivot := camera.global_position
	var offset := global_position - pivot
	offset = offset.rotated(Vector3.UP, deg_to_rad(deg))
	global_position = pivot + offset
	rotate_y(deg_to_rad(deg))

func _update_teleport(c: XRController3D, stick: Vector2) -> void:
	if stick.y > 0.7:
		var from := c.global_position
		var dir := -c.global_transform.basis.z
		if dir.y < -0.05:
			var t := -from.y / dir.y
			if t > 0.0 and t < 10.0:
				_teleport_target = from + dir * t
				_teleport_valid = true
		_marker.visible = _teleport_valid
		_marker.global_position = _teleport_target + Vector3.UP * 0.01
	elif stick.y < 0.3:
		if _marker.visible and _teleport_valid:
			var head_off := camera.global_position - global_position
			global_position = _teleport_target - Vector3(head_off.x, 0.0, head_off.z)
		_marker.visible = false
		_teleport_valid = false

func _make_vignette() -> void:
	var quad := MeshInstance3D.new()
	var m := QuadMesh.new()
	m.size = Vector2(1, 1)
	quad.mesh = m
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = load("res://shaders/vignette.gdshader")
	quad.material_override = _vignette_mat
	quad.extra_cull_margin = 16384.0
	quad.layers = 1
	camera.add_child(quad)

func _make_marker() -> void:
	_marker = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.2
	ring.outer_radius = 0.28
	_marker.mesh = ring
	_marker.visible = false
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.48, 0.1)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker.material_override = mat
	add_child(_marker)
	_marker.top_level = true
