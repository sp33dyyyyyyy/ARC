class_name ItemPreview
extends SubViewportContainer
## A small spinning 3D preview of the selected catalogue item. Drag on it to turn it by hand.
## Renders only while active (the tablet is open and this tab is showing).

const SIZE := Vector2i(256, 200)

var viewport: SubViewport
var _pivot: Node3D
var _model: Node3D
var _active := false
var _spin := true

func _init() -> void:
	custom_minimum_size = Vector2(SIZE)
	stretch = true
	viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.25, 1.9)
	cam.rotation_degrees = Vector3(-8, 0, 0)
	cam.fov = 35.0
	viewport.add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	viewport.add_child(light)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.75)
	env.environment = e
	viewport.add_child(env)
	_pivot = Node3D.new()
	viewport.add_child(_pivot)
	gui_input.connect(_on_gui_input)

func set_active(on: bool) -> void:
	_active = on
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED

func has_model() -> bool:
	return _model != null

func show_entry(entry: Dictionary, length_mm: float) -> void:
	if _model != null:
		_pivot.remove_child(_model)
		_model.free()
		_model = null
	_pivot.rotation = Vector3(0.25, 0.6, 0)
	match entry.get("kind", ""):
		"timber":
			var tw := ItemDB.timber_actual_mm(entry["grade"], entry["nominal"])
			_model = _box_model(Vector3(tw.x, tw.y, clampf(length_mm, 50.0, 6000.0)) / 1000.0, entry["material"])
		"sheet":
			var full := ItemDB.sheet_size_mm(entry["sheet_id"])
			_model = _box_model(Vector3(clampf(length_mm, 100.0, full.x), entry["thickness_mm"], full.y) / 1000.0, entry["material"])
		"tool":
			_model = ToolFactory.build_preview(entry["tool_id"])
		"fastener":
			_model = FastenerModel.build(FastenerSpec.get_spec(entry["fastener_id"]))
	if _model == null:
		return
	_pivot.add_child(_model)
	_fit(_model)

func _box_model(size_m: Vector3, material_id: String) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	# very thin sheets and long bars would vanish in a fixed frame: exaggerate the thin axes a little
	var s := size_m
	var longest := maxf(s.x, maxf(s.y, s.z))
	s = Vector3(maxf(s.x, longest * 0.04), maxf(s.y, longest * 0.04), maxf(s.z, longest * 0.04))
	bm.size = s
	mi.mesh = bm
	mi.material_override = TimberFactory._wood_material(material_id)
	root.add_child(mi)
	return root

func _fit(model: Node3D) -> void:
	var box := _aabb(model, Transform3D.IDENTITY)
	var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if longest <= 0.0001:
		return
	var s := 1.3 / longest
	model.scale = Vector3(s, s, s)
	model.position = -(box.position + box.size * 0.5) * s

func _aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out = xf * (n as MeshInstance3D).mesh.get_aabb()
		first = false
	for c in n.get_children():
		if c is Node3D:
			var sub := _aabb(c, xf * (c as Node3D).transform)
			if sub.size != Vector3.ZERO:
				out = sub if first else out.merge(sub)
				first = false
	return out

func _process(dt: float) -> void:
	if _active and _spin and _model != null:
		_pivot.rotate_y(dt * 0.8)

func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_spin = false
		_pivot.rotate_y(event.relative.x * 0.012)
		_pivot.rotate_x(event.relative.y * 0.012)
	elif event is InputEventMouseButton and not event.pressed:
		_spin = true
