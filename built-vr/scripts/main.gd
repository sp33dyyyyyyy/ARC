extends Node3D
## Entry scene: builds the world, the player rig (VR or desktop fallback), hands, and a few
## temporary test pieces. The test pieces go away when the spawner lands (Plan 2).

var world: World
var overlay: PerfOverlay
var spawner := Spawner.new()
var panel: WristPanel
var hands := {}
var _rig: Node3D
var _xr_active := false
var _toggle_latch := false
var _panel_latch := false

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
		hands[&"left"] = _add_xr_hand(rig.left)
		hands[&"right"] = _add_xr_hand(rig.right)
		var lefty: bool = Settings.get_value("left_handed")
		var wrist: XRController3D = rig.right if lefty else rig.left
		var pointer: XRController3D = rig.left if lefty else rig.right
		var pointer_hand: Hand = hands[&"left"] if lefty else hands[&"right"]
		panel = WristPanel.new()
		wrist.add_child(panel)
		panel.position = Vector3(0.0, 0.10, -0.02)
		panel.rotation_degrees = Vector3(-60.0, 0.0, 0.0)
		panel.setup(spawner, self, world, rig, pointer, pointer_hand.grab_object)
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
	Quality.apply(String(Settings.get_value("quality")), get_viewport(), world)

func _add_xr_hand(c: XRController3D) -> Hand:
	var h := Hand.new()
	h.attach_xr(c)
	_add_hand_model(h)
	return h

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
	l.text = "BUILT VR  (early build)\nGrip: grab   Left stick: move   Right stick: turn\nX: show/hide the tablet   Right trigger: click / use a tool\nSpawn the saw, tape, pencil and level from the Tools page"
	l.font_size = 48
	l.pixel_size = 0.002
	l.modulate = Color(0.95, 0.95, 0.95)
	l.outline_size = 10
	l.position = Vector3(0.0, 1.7, -2.8)
	add_child(l)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_F3:
				overlay.visible = not overlay.visible
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7:  # desktop testing: C16 4x2, CLS 3x2, 18 mm ply, then saw, tape, pencil, level
				var id: String = {KEY_1: "timber:c16:4x2", KEY_2: "timber:cls:3x2", KEY_3: "sheet:plywood:18", KEY_4: "tool:hand_saw", KEY_5: "tool:tape", KEY_6: "tool:pencil", KEY_7: "tool:spirit_level"}[event.keycode]
				var at: Vector3 = _rig.global_position + (-_rig.global_basis.z) * 1.5 + Vector3(0, 0.6, 0)
				spawner.spawn(ItemDB.catalogue_entry(id), 2400.0, 1, self, at)

func _physics_process(_dt: float) -> void:
	if not _xr_active:
		return
	var rig := _rig as XRRig
	var wrist_hand: XRController3D = rig.right if Settings.get_value("left_handed") else rig.left
	var toggle_now: bool = wrist_hand.is_button_pressed("ax_button")
	if toggle_now and not _panel_latch and panel != null:
		panel.set_open(not panel.is_open())
	_panel_latch = toggle_now
	var both: bool = rig.left.is_button_pressed("primary_click") and rig.right.is_button_pressed("primary_click")
	if both and not _toggle_latch:
		overlay.visible = not overlay.visible
	_toggle_latch = both
