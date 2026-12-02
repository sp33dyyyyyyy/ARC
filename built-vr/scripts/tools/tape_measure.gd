class_name TapeMeasure
extends Grabbable
## Retractable tape. Hold the case, pull the hook with the other hand; the reading is the real distance
## from the case mouth to the hook. Trigger locks the blade; a released, unlocked hook zips back.

const MAX_LENGTH := 7.5
const MOUTH := Vector3(0, -0.035, -0.046)
const RETRACT_SPEED := 3.0
const DOCK_DISTANCE := 0.03
const BLADE_WIDTH := 0.032

var hook: TapeHook
var locked := false
var _locked_len := 0.0
var _locked_dir := Vector3(0, 0, -1)   # in case-local space
var _blade: MeshInstance3D
var _blade_mat: StandardMaterial3D
var _label: Label3D
var _shown := ""
var _trigger_prev := false

func _init() -> void:
	super._init()
	mass = 0.4
	# CC0 "Tool Pack 1" tape measure (LonesomeDucky); its blade slot faces -X, so turn it to -Z
	var model := ToolModels.load_model("res://assets/models/tool_pack_1/tape_measure.glb",
		Vector3(0, -90, 0), Vector3(1, 1, 1), Vector3.ZERO)
	if model != null:
		add_child(model)
	else:
		ToolModels.box(self, Vector3(0.045, 0.083, 0.086), Vector3.ZERO, ToolModels.material(Color(0.95, 0.75, 0.1), 0.0, 0.5))
	ToolModels.collider_box(self, Vector3(0.045, 0.083, 0.086), Vector3.ZERO)
	_label = Label3D.new()
	_label.pixel_size = 0.0007
	_label.font_size = 44
	_label.outline_size = 12
	_label.modulate = Color(1.0, 0.85, 0.2)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position = Vector3(0, 0.085, 0)
	add_child(_label)
	_make_blade()
	hook = TapeHook.new()
	hook.tape = self
	tree_exiting.connect(func():
		if is_instance_valid(hook):
			hook.queue_free())

# A wide yellow ribbon with centimetre ticks (long every 5 cm and 10 cm), stretched mouth to hook.
func _make_blade() -> void:
	var img := Image.create(32, 100, true, Image.FORMAT_RGBA8)
	img.fill(Color(0.98, 0.84, 0.12))
	for row in 100:
		var len_px := 0
		if row % 10 == 0:
			len_px = 12
		if row % 50 == 0:
			len_px = 20
		if row == 0:
			len_px = 32
		elif row % 10 != 0:
			len_px = 4
		for col in len_px:
			img.set_pixel(col, row, Color(0.05, 0.05, 0.05))
		if row == 0:
			for col in 32:
				img.set_pixel(col, 1, Color(0.05, 0.05, 0.05))
	img.generate_mipmaps()
	_blade_mat = StandardMaterial3D.new()
	_blade_mat.albedo_texture = ImageTexture.create_from_image(img)
	_blade_mat.roughness = 0.4
	_blade_mat.metallic = 0.3
	_blade_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_blade_mat.texture_repeat = true
	var verts := PackedVector3Array([
		Vector3(-BLADE_WIDTH * 0.5, 0, 0), Vector3(BLADE_WIDTH * 0.5, 0, 0),
		Vector3(BLADE_WIDTH * 0.5, 0, -1), Vector3(-BLADE_WIDTH * 0.5, 0, -1)])
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var norms := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _blade_mat)
	_blade = MeshInstance3D.new()
	_blade.mesh = mesh
	_blade.top_level = true
	_blade.visible = false
	add_child(_blade)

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
	Sfx.play_at(&"click", global_position, 0.7, 1.15 if on else 0.9)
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
	_label.visible = length_m() > 0.05

func _update_blade(mouth: Vector3) -> void:
	var to_hook := hook.global_position - mouth
	var len := to_hook.length()
	_blade.visible = len > 0.01
	hook.show_reading(reading_text(), len > 0.05)
	if not _blade.visible:
		return
	var up := global_basis.y if absf(to_hook.normalized().dot(global_basis.y)) < 0.95 else global_basis.x
	_blade.global_transform = Transform3D(Basis.looking_at(to_hook.normalized(), up).scaled(Vector3(1, 1, len)), mouth)
	_blade_mat.uv1_scale = Vector3(1, len * 10.0, 1)
