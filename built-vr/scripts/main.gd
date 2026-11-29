extends Node3D
## Entry scene: builds the world, the player rig (VR or desktop fallback), hands, and a few
## temporary test pieces. The test pieces go away when the spawner lands (Plan 2).

var world: World
var overlay: PerfOverlay
var spawner := Spawner.new()
var structure: StructureManager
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
	structure = StructureManager.new()
	add_child(structure)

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
	Sfx.apply_volume()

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

## A big sign standing 3.5 m ahead of the spawn point: what this is, how to start, what the buttons do.
func _add_help_label() -> void:
	var sign_root := Node3D.new()
	sign_root.name = "WelcomeSign"
	sign_root.position = Vector3(0, 0, -3.6)
	add_child(sign_root)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = UITheme.BLACK
	dark.roughness = 0.8
	var orange := StandardMaterial3D.new()
	orange.albedo_color = UITheme.ORANGE
	orange.roughness = 0.7
	var post_mat := TimberFactory._wood_material("c16")
	for x in [-1.7, 1.7]:
		_sign_box(sign_root, Vector3(0.12, 2.0, 0.12), Vector3(x, 1.0, 0.0), post_mat)
	_sign_box(sign_root, Vector3(4.16, 2.56, 0.05), Vector3(0, 1.95, -0.03), orange)
	_sign_box(sign_root, Vector3(4.0, 2.4, 0.08), Vector3(0, 1.95, 0.0), dark)
	var z := 0.05
	_sign_text(sign_root, "BUILT VR", Vector3(0, 2.82, z), 130, 0.0034, UITheme.ORANGE, HORIZONTAL_ALIGNMENT_CENTER)
	_sign_text(sign_root, "Standalone construction sandbox  -  early build", Vector3(0, 2.42, z), 44, 0.0028, Color(0.85, 0.85, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	_sign_text(sign_root, "GETTING STARTED", Vector3(-1.0, 2.1, z), 48, 0.0028, UITheme.ORANGE, HORIZONTAL_ALIGNMENT_LEFT)
	_sign_text(sign_root, "1. Press X on your left controller\n    to open the tablet\n2. Point the right controller at it,\n    trigger to click\n3. Pick timber, tools, power tools\n4. Hammer: swing it face-first\n5. Saw: teeth on the wood, push", Vector3(-1.0, 1.52, z), 36, 0.0026, UITheme.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_sign_text(sign_root, "CONTROLS", Vector3(1.0, 2.1, z), 48, 0.0028, UITheme.ORANGE, HORIZONTAL_ALIGNMENT_LEFT)
	_sign_text(sign_root, "Grip: grab and hold\nTwo hands: carry heavy things\nLeft stick: move   Right stick: turn\nTrigger: use the tool in your hand\nB / Y: reverse drill, saw depth\nX: show or hide the tablet\nClick both sticks: FPS stats", Vector3(1.0, 1.52, z), 36, 0.0026, UITheme.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_sign_text(sign_root, "SAWING: rest the teeth on the wood and push to start a groove; it then holds the line.\nPull it out by lifting it, or yank it sideways hard.\nBATTERIES: touch a held pack to a tool's battery to swap. Charge flat ones on the charger.\nJIGSAW: steer along your line by turning the saw, edge to edge or all the way round.\nLADDERS AND SCAFFOLD (Access page): grip a standing one to climb. Trigger + grip carries it.\nFRAMING: let a stud, rafter or sheet go near its place and it snaps there (Settings turns it off).\nBRICKS: trowel a mortar bed on a brick (Masonry page), set the next brick on it.\nCONCRETE: pour it into a mould before it sets (15 to 40 s). CHAINSAW: fells the Trees.\nCLAMPS and the bench VICE hold work. MITRE SAW: hand on the handle, trigger.", Vector3(0, 0.95, z), 26, 0.0026, Color(1.0, 0.78, 0.45), HORIZONTAL_ALIGNMENT_CENTER)

func _sign_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

func _sign_text(parent: Node3D, text: String, pos: Vector3, size: int, pixel: float, color: Color, align: int) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 0
	l.horizontal_alignment = align
	l.position = pos
	parent.add_child(l)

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
