extends Node3D
## Entry scene: builds the world, the player rig (VR or desktop fallback), hands, and a few
## temporary test pieces. The test pieces go away when the spawner lands (Plan 2).

var world: World
var overlay: PerfOverlay
var spawner := Spawner.new()
var structure: StructureManager
var panel: WristPanel
var safety: Safety
var net: NetSession
var net_world: NetWorld
var autosaver: Autosaver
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
	safety = Safety.new()
	add_child(safety)
	net = NetSession.new()
	net.name = "Net"
	net.avatar_parent = self
	net.display_name = _player_name()
	net.pose_provider = _local_pose
	add_child(net)
	net_world = NetWorld.new()
	net_world.name = "World"
	net.add_child(net_world)
	net_world.setup(self)
	autosaver = Autosaver.new()
	autosaver.name = "Autosaver"
	autosaver.root = self
	add_child(autosaver)
	add_child(BeamMonitor.new())
	add_child(Ambience.new())
	add_child(PhysicsBudget.new())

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
		panel.setup(spawner, self, world, rig, pointer, pointer_hand.grab_object, net, autosaver)
	else:
		var rig := DesktopRig.new()
		add_child(rig)
		_rig = rig
		head = rig.head()
		var h := Hand.new()
		h.attach_desktop(head, Vector3(0.15, -0.2, -0.6))
		_add_hand_model(h)

	var footsteps := Footsteps.new()
	footsteps.name = "Footsteps"
	footsteps.rig = _rig
	add_child(footsteps)
	overlay = PerfOverlay.new()
	head.add_child(overlay)
	_add_help_label()
	Quality.apply(String(Settings.get_value("quality")), get_viewport(), world)
	Sfx.apply_volume()

## The name other players see: made up once ("Builder 427") and kept.
func _player_name() -> String:
	var n := String(Settings.get_value("player_name"))
	if n == "":
		n = "Builder %d" % randi_range(100, 999)
		Settings.set_value("player_name", n)
		Settings.save_to()
	return n

## Where this player's head and hands are, for the other players' avatars.
func _local_pose() -> Dictionary:
	if _rig == null:
		return {}
	if _xr_active:
		var rig := _rig as XRRig
		return {"head": rig.head().global_transform, "left": rig.left.global_transform, "right": rig.right.global_transform}
	var hd: Node3D = (_rig as DesktopRig).head()
	var t := hd.global_transform
	return {"head": t, "left": t * Transform3D(Basis.IDENTITY, Vector3(-0.25, -0.35, -0.45)), "right": t * Transform3D(Basis.IDENTITY, Vector3(0.25, -0.35, -0.45))}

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
	mat.albedo_color = Color(1.0, 0.48, 0.1, 0.2)       # a ghost of a hand: you see where it is without it hiding the work
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.6
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)

## A big sign standing 3.6 m ahead of the spawn point: what this is, how to start, what the buttons do.
## Layout (metres, sign space): title block at the top, two columns of numbered steps / controls, then a
## two-column tips block. Every text block is top-aligned at an explicit y and wraps inside its column width, so
## blocks cannot run into each other; the board is sized so the tallest block still ends above its bottom edge.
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
	for x in [-2.2, 2.2]:   # posts stand behind the board so they never cover the writing
		_sign_box(sign_root, Vector3(0.14, 2.6, 0.14), Vector3(x, 1.3, -0.14), post_mat)
	_sign_box(sign_root, Vector3(5.36, 4.06, 0.05), Vector3(0, 2.35, -0.03), orange)
	_sign_box(sign_root, Vector3(5.2, 3.9, 0.08), Vector3(0, 2.35, 0.0), dark)
	var z := 0.05
	var col_w := 2.3
	var lx := -2.4
	var rx := 0.1
	_sign_text(sign_root, "BUILT VR", Vector3(0, 4.28, z), 120, 0.003, UITheme.ORANGE, HORIZONTAL_ALIGNMENT_CENTER)
	_sign_text(sign_root, "Standalone construction sandbox  -  early build", Vector3(0, 3.86, z), 44, 0.0028, Color(0.85, 0.85, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	_sign_box(sign_root, Vector3(4.9, 0.02, 0.01), Vector3(0, 3.66, z), orange)
	_sign_text(sign_root, "GETTING STARTED", Vector3(lx, 3.56, z), 46, 0.0028, UITheme.ORANGE, HORIZONTAL_ALIGNMENT_LEFT, col_w)
	_sign_text(sign_root, "1. Press X on your left controller to open the tablet\n2. Point the right controller at it, trigger to click\n3. Pick timber, tools, power tools\n4. Hammer: swing it face-first\n5. Saw: teeth on the wood, push", Vector3(lx, 3.38, z), 34, 0.0026, UITheme.WHITE, HORIZONTAL_ALIGNMENT_LEFT, col_w)
	_sign_text(sign_root, "CONTROLS", Vector3(rx, 3.56, z), 46, 0.0028, UITheme.ORANGE, HORIZONTAL_ALIGNMENT_LEFT, col_w)
	_sign_text(sign_root, "Grip: grab and hold\nTwo hands: carry heavy things\nLeft stick: move   Right stick: turn\nTrigger: use the tool in your hand\nB / Y: reverse driver, saw depth\nX: show or hide the tablet\nClick both sticks: FPS stats", Vector3(rx, 3.38, z), 34, 0.0026, UITheme.WHITE, HORIZONTAL_ALIGNMENT_LEFT, col_w)
	_sign_box(sign_root, Vector3(4.9, 0.02, 0.01), Vector3(0, 2.2, z), orange)
	_sign_text(sign_root, "TIPS", Vector3(lx, 2.12, z), 40, 0.0028, UITheme.ORANGE, HORIZONTAL_ALIGNMENT_LEFT, col_w)
	var tip := Color(1.0, 0.78, 0.45)
	_sign_text(sign_root, "- SAWING: teeth on the wood, push to start a groove; it then holds the line. Lift out or yank sideways to leave it.\n- JIGSAW: steer along your line by turning the saw.\n- BATTERIES: touch a held pack to a tool's battery to swap. Charge flat ones on the charger.\n- SCREWS: pick one up with the driver bit and twist in. Long LAG screws join thick timber: use the impact driver.\n- SAFETY (Safety page): hold hat, goggles, ear defenders or mask to your head to wear them; gloves to your other hand. Grip at your head to take one off. The broom clears sawdust.", Vector3(lx, 1.98, z), 27, 0.0026, tip, HORIZONTAL_ALIGNMENT_LEFT, col_w, 12.0)
	_sign_text(sign_root, "- LADDERS AND SCAFFOLD (Access page): grip a standing one to climb. Trigger + grip carries it.\n- FRAMING: let a stud, rafter or sheet go near its place and it snaps there (Settings turns it off).\n- TIMBER: mark with the pencil and tape, saw on the line, then nail, screw or bolt the pieces together.\n- CONCRETE: pour it into a mould; it sets 15 to 40 s after pouring.\n- CLAMPS and the bench VICE hold work. MITRE SAW: hand on the handle, trigger.", Vector3(rx, 1.98, z), 27, 0.0026, tip, HORIZONTAL_ALIGNMENT_LEFT, col_w, 12.0)

func _sign_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

## Top-aligned text block. `width_m` > 0 wraps the text inside that many metres.
func _sign_text(parent: Node3D, text: String, pos: Vector3, size: int, pixel: float, color: Color, align: int, width_m := 0.0, spacing := 4.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 0
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.line_spacing = spacing
	if width_m > 0.0:
		l.width = width_m / pixel
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.offset = Vector2(0.0, 0.0)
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
