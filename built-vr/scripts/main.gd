extends Node3D
## Entry scene: builds the world, the player rig (VR or desktop fallback), hands, and a few
## temporary test pieces. The test pieces go away when the spawner lands (Plan 2).

var world: World
var overlay: PerfOverlay
var _rig: Node3D
var _xr_active := false
var _toggle_latch := false

func _ready() -> void:
	_xr_active = XRBootstrap.try_start(XRServer.find_interface("OpenXR"))
	print("BUILT VR starting. XR active: ", _xr_active)

	world = World.new()
	add_child(world)

	var head: Node3D
	if _xr_active:
		var rig := XRRig.new()
		add_child(rig)
		_rig = rig
		head = rig.head()
		for c in [rig.left, rig.right]:
			_add_xr_hand(c)
	else:
		var rig := DesktopRig.new()
		add_child(rig)
		_rig = rig
		head = rig.head()
		var h := Hand.new()
		h.attach_desktop(head, Vector3(0.15, -0.2, -0.6))
		_add_hand_model(h)

	overlay = PerfOverlay.new()
	head.add_child(overlay)
	_add_help_label()
	_spawn_test_pieces()
	Quality.apply(String(Settings.get_value("quality")), get_viewport(), world)

func _add_xr_hand(c: XRController3D) -> void:
	var h := Hand.new()
	h.attach_xr(c)
	_add_hand_model(h)

func _add_hand_model(parent: Node3D) -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.035
	s.height = 0.07
	m.mesh = s
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.48, 0.1)
	mat.roughness = 0.6
	m.material_override = mat
	parent.add_child(m)

func _add_help_label() -> void:
	var l := Label3D.new()
	l.text = "BUILT VR  (early build)\nGrip: grab   Left stick: move   Right stick: turn\nBoth stick clicks: stats\nGrab the timber, feel the weight, throw it."
	l.font_size = 48
	l.pixel_size = 0.002
	l.modulate = Color(0.95, 0.95, 0.95)
	l.outline_size = 10
	l.position = Vector3(0.0, 1.7, -2.8)
	add_child(l)

func _spawn_test_pieces() -> void:
	var specs := [
		[TimberFactory.build("c16", "4x2", 2400.0), Vector3(-0.8, 0.1, -1.6)],
		[TimberFactory.build("cls", "3x2", 1800.0), Vector3(-0.2, 0.1, -1.6)],
		[TimberFactory.build("c24", "4x4", 1200.0), Vector3(0.4, 0.1, -1.6)],
		[TimberFactory.sheet("plywood", 18.0), Vector3(0.0, 0.3, -2.6)],
	]
	for s in specs:
		var piece: Grabbable = s[0]
		if piece != null:
			piece.position = s[1]
			add_child(piece)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F3:
		overlay.visible = not overlay.visible

func _physics_process(_dt: float) -> void:
	if not _xr_active:
		return
	var rig := _rig as XRRig
	var both: bool = rig.left.is_button_pressed("primary_click") and rig.right.is_button_pressed("primary_click")
	if both and not _toggle_latch:
		overlay.visible = not overlay.visible
	_toggle_latch = both
