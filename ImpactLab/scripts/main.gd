extends Node3D
## Entry point. Builds the whole game from code: facility map, effects,
## player, HUD, menus, ambience and the first-run content warning.

var facility: Facility
var player: PlayerController
var hud: Hud
var menu: SandboxMenu
var ui: CanvasLayer
var _warning: Control
var _hum: AudioStreamPlayer3D
var _wind: AudioStreamPlayer

func _ready() -> void:
	var world := Node3D.new()
	world.name = "World"
	add_child(world)
	Game.register_world(self, world)

	facility = Facility.new()
	world.add_child(facility)
	facility.build()
	Game.facility = facility

	var blood := BloodSystem.new()
	blood.name = "Blood"
	world.add_child(blood)
	Game.blood = blood

	var fx := Fx.new()
	fx.name = "Fx"
	world.add_child(fx)
	Game.fx = fx

	player = PlayerController.new()
	player.name = "Player"
	world.add_child(player)
	player.global_position = Game.spawn_point
	Game.player = player

	add_child(Perf.new())

	# UI
	ui = CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	var root := Control.new()
	root.name = "UIRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIKit.theme()
	ui.add_child(root)
	hud = Hud.new()
	hud.name = "HUD"
	hud.player = player
	root.add_child(hud)
	Game.hud = hud
	menu = SandboxMenu.new()
	menu.name = "Menu"
	menu.visible = false
	root.add_child(menu)
	hud.open_menu.connect(menu.open)
	menu.edit_layout.connect(_start_layout_edit)

	_ambience()
	facility.spawn_default_props()

	if Settings.g("first_run", true):
		show_content_warning()
	else:
		Game.say("Open the menu (top right) to spawn items and NPCs")

func _start_layout_edit() -> void:
	hud.editing = true
	Game.ui_blocking = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		if _warning and is_instance_valid(_warning):
			return
		if menu.visible:
			menu.close()
		elif not hud.editing:
			menu.open()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if menu.visible:
			menu.close()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if hud:
			hud.release_all()
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Android back button opens/closes the menu instead of quitting
		if menu and menu.visible:
			menu.close()
		elif menu and not (_warning and is_instance_valid(_warning)):
			menu.open()

# ------------------------------------------------------------------ ambience

func _ambience() -> void:
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Sfx.get_stream("ambient_hum")
	_hum.bus = "Ambient"
	_hum.unit_size = 14.0
	_hum.max_distance = 45.0
	_hum.volume_db = -6.0
	add_child(_hum)
	_hum.global_position = Vector3(0, 6, 0)
	_hum.play()
	_wind = AudioStreamPlayer.new()
	_wind.stream = Sfx.get_stream("ambient_wind")
	_wind.bus = "Ambient"
	_wind.volume_db = -30.0
	add_child(_wind)
	_wind.play()

func _process(delta: float) -> void:
	if player == null or _wind == null:
		return
	# Wind gets louder outside the main hall
	var p := player.global_position
	var outside := 1.0 if (absf(p.x) > 15.5 or absf(p.z) > 15.5 or p.y > 9.0) else 0.0
	var target := lerpf(-26.0, -9.0, outside)
	_wind.volume_db = lerpf(_wind.volume_db, target, clampf(Game.real_delta(delta) * 1.5, 0.0, 1.0))

# ------------------------------------------------------------------ content warning

func show_content_warning() -> void:
	if _warning and is_instance_valid(_warning):
		return
	Game.ui_blocking = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_warning = Control.new()
	_warning.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warning.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.get_node("UIRoot").add_child(_warning)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warning.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warning.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	box.add_child(UIKit.label("CONTENT WARNING", 26))
	var t := UIKit.label("Impact Lab is a physics sandbox for adults. It contains weapons, simulated injuries, blood effects, ragdoll physics and people reacting with fear and pain.\n\nInjuries are shown without graphic anatomy. You can lower or turn off blood, reduce flashing effects and turn off screen shake below or at any time in Settings.", 18, Color(1, 1, 1, 0.85))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(660, 0)
	box.add_child(t)
	var blood_idx := 2
	var amt := float(Settings.g("blood_amount", 1.0))
	if amt <= 0.01:
		blood_idx = 0
	elif amt < 0.8:
		blood_idx = 1
	box.add_child(UIKit.option_row("Blood", ["Off", "Reduced", "Normal"], blood_idx, _on_blood_choice))
	box.add_child(UIKit.check_row("Reduce flashing effects", bool(Settings.g("reduce_flashes", false)), func(v): Settings.set_value("reduce_flashes", v)))
	box.add_child(UIKit.check_row("Screen shake", bool(Settings.g("screen_shake", true)), func(v): Settings.set_value("screen_shake", v)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(UIKit.button("Quit", func(): get_tree().quit(), 140))
	row.add_child(UIKit.button("I understand — continue", _accept_warning, 280))
	box.add_child(row)

func _on_blood_choice(i: int) -> void:
	Settings.set_value("blood_amount", [0.0, 0.5, 1.0][i])

func _accept_warning() -> void:
	Settings.set_value("first_run", false)
	if _warning and is_instance_valid(_warning):
		_warning.queue_free()
	_warning = null
	Game.ui_blocking = false
	Game.say("Open the menu (top right) to spawn items and NPCs")
