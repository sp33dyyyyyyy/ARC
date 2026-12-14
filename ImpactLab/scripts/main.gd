extends Node3D
## Entry point. Builds the whole game from code: facility map, effects,
## player, HUD, menus, ambience and the first-run content warning.

var facility: Facility
var player: PlayerController
var hud: Hud
var menu: SandboxMenu
var settings_panel: SettingsPanel
var med_panel: MedPanel
var pause_menu: PauseMenu
var ui: CanvasLayer
var ui_root: Control        # parent of menus (screen overlay, or the VR menu panel)
var overlay: PerfOverlay
var _warning: Control
var _hum: AudioStreamPlayer3D
var _ward_hum: AudioStreamPlayer3D
var _ward_beep: AudioStreamPlayer3D
var _beep_t := 0.0
var _xr_was_focused := false
var _wind: AudioStreamPlayer

func _ready() -> void:
	# headset session first: the XR viewport must exist before anything renders
	if not Vr.simulated and Vr.wanted():
		Vr.start(get_tree().root)
	if Vr.active:
		Settings.apply()      # the settings were first applied before the headset session existed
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

	world.add_child(AmbientDust.new())

	var placement := Placement.new()
	world.add_child(placement)
	Game.placement = placement

	add_child(Perf.new())

	# UI: a screen overlay on flat builds, floating panels in VR
	var root: Control
	var hud_parent: Control
	if Vr.active:
		Vr.rig = VrRig.new()
		add_child(Vr.rig)
		Vr.rig.setup(player)
		Vr.ui = VrUi.new()
		Vr.rig.add_child(Vr.ui)
		Vr.ui.build(Vr.rig)
		Vr.belt = VrBelt.new()
		Vr.rig.add_child(Vr.belt)
		Vr.belt.build(Vr.rig)
		root = Vr.ui.menu_root
		hud_parent = Vr.ui.hud_root
		Vr.rig.menu_requested.connect(toggle_menu)
		Vr.rig.pause_requested.connect(toggle_pause)
		Vr.rig.back_requested.connect(_close_top)
		if Vr.interface != null:
			_connect_xr_signals()
		# VR loadout: the belt carries the hotbar; nothing is drawn until you reach for it
		if Game.hotbar == Game.DEFAULT_HOTBAR:
			Game.hotbar.assign(Vr.LOADOUT)
		Game.holster()
		Vr.belt._rebuild()
	else:
		ui = CanvasLayer.new()
		ui.name = "UI"
		ui.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(ui)
		root = Control.new()
		root.name = "UIRoot"
		root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.theme = UIKit.theme()
		ui.add_child(root)
		hud_parent = root
	ui_root = root
	var thumbs := Thumbs.new()
	thumbs.name = "Thumbs"
	add_child(thumbs)
	Game.thumbs = thumbs
	hud = Hud.new()
	hud.name = "HUD"
	hud.player = player
	hud_parent.add_child(hud)
	Game.hud = hud
	menu = SandboxMenu.new()
	menu.name = "Menu"
	root.add_child(menu)
	settings_panel = SettingsPanel.new()
	settings_panel.name = "Settings"
	root.add_child(settings_panel)
	med_panel = MedPanel.new()
	med_panel.name = "Medical"
	root.add_child(med_panel)
	Game.med_ui = med_panel
	pause_menu = PauseMenu.new()
	pause_menu.name = "Pause"
	root.add_child(pause_menu)
	overlay = PerfOverlay.new()
	overlay.name = "PerfOverlay"
	root.add_child(overlay)
	hud.open_menu.connect(menu.open)
	hud.open_pause.connect(pause_menu.open)
	menu.settings_requested.connect(settings_panel.open)
	pause_menu.menu_requested.connect(menu.open)
	pause_menu.settings_requested.connect(settings_panel.open)
	pause_menu.layout_requested.connect(hud.start_editing)
	settings_panel.edit_layout_requested.connect(func():
		menu.close()
		hud.start_editing())

	_ambience()
	facility.spawn_default_props()
	Debris.prewarm.call_deferred(40)

	if Settings.g("first_run", true):
		show_content_warning()
	elif Vr.active:
		get_tree().create_timer(1.5).timeout.connect(func():
			Game.say("Reach to your hip and squeeze the grip to draw. Y opens the spawn menu."))
	else:
		Game.say("Open the menu (top right) to spawn items and NPCs")

# ------------------------------------------------------------------ input

## Closes the topmost overlay. Returns true if something was closed.
func _close_top() -> bool:
	if _warning and is_instance_valid(_warning):
		return true
	if hud.editing:
		return true
	if settings_panel.is_open():
		settings_panel.close()
		return true
	if med_panel.is_open():
		med_panel.close()
		return true
	if menu.is_open():
		menu.close()
		return true
	if pause_menu.is_open():
		pause_menu.close()
		return true
	if Game.placement and Game.placement.active:
		Game.placement.cancel()
		return true
	return false

## The spawn-menu key / VR button: open it, or close it when it is already open.
func toggle_menu() -> void:
	if _warning and is_instance_valid(_warning):
		return
	if menu.is_open():
		menu.close()
	elif not hud.editing and not pause_menu.is_open() and not settings_panel.is_open() and not med_panel.is_open():
		menu.open()

## The pause key / VR menu button: close the top overlay, otherwise pause.
func toggle_pause() -> void:
	if _warning and is_instance_valid(_warning):
		return
	if not _close_top():
		pause_menu.open()

func _unhandled_input(event: InputEvent) -> void:
	if _warning and is_instance_valid(_warning):
		return
	if event.is_action_pressed("menu"):
		toggle_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("fullscreen") and not (event is InputEventKey and (event as InputEventKey).echo):
		Settings.toggle_fullscreen()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if hud:
			hud.release_all()
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if pause_menu and what == NOTIFICATION_APPLICATION_PAUSED and not (_warning and is_instance_valid(_warning)):
			pause_menu.open()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Android back button closes the top overlay, otherwise pauses
		if pause_menu and not _close_top():
			pause_menu.open()

# ------------------------------------------------------------------ headset session

func _connect_xr_signals() -> void:
	Vr.interface.connect("session_visible", _on_xr_visible)
	Vr.interface.connect("session_focussed", _on_xr_focus)
	Vr.interface.connect("pose_recentered", func(): Vr.rig.recentre())

## The headset system menu (or another app) is in front: pause the game.
func _on_xr_visible() -> void:
	if not _xr_was_focused:
		return      # the normal start-up sequence passes through "visible" on its way to "focused"
	if hud:
		hud.release_all()
	if pause_menu and not pause_menu.is_open() and not (_warning and is_instance_valid(_warning)):
		pause_menu.open()

func _on_xr_focus() -> void:
	_xr_was_focused = true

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
	# Medical Wing: higher, quieter ventilation hum and a slow monitor beep in the ward
	_ward_hum = AudioStreamPlayer3D.new()
	_ward_hum.stream = Sfx.get_stream("ambient_hum")
	_ward_hum.bus = "Ambient"
	_ward_hum.pitch_scale = 1.35
	_ward_hum.unit_size = 12.0
	_ward_hum.max_distance = 40.0
	_ward_hum.volume_db = -11.0
	add_child(_ward_hum)
	_ward_hum.global_position = Vector3(55, 3.0, 50)
	_ward_hum.play()
	_ward_beep = AudioStreamPlayer3D.new()
	_ward_beep.stream = Sfx.get_stream("monitor_beep")
	_ward_beep.bus = "Medical"
	_ward_beep.unit_size = 4.0
	_ward_beep.max_distance = 22.0
	_ward_beep.volume_db = -10.0
	add_child(_ward_beep)
	_ward_beep.global_position = Vector3(55, 1.4, 63)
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
	_beep_t -= Game.real_delta(delta)
	if _beep_t <= 0.0 and _ward_beep and p.x > 30.0 and p.z > 30.0:
		_beep_t = 1.6
		_ward_beep.pitch_scale = 1.0
		_ward_beep.play()

# ------------------------------------------------------------------ content warning

func show_content_warning() -> void:
	if _warning and is_instance_valid(_warning):
		return
	Game.push_ui(self)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_warning = Control.new()
	_warning.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_warning.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(_warning)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.92)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_warning.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_warning.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	box.add_child(UIKit.label("CONTENT WARNING", 26))
	var t := UIKit.label("Impact Lab is a physics sandbox for adults. It contains weapons, simulated injuries, blood effects, ragdoll physics and people reacting with fear and pain.\n\nInjuries are simulated. An optional anatomy and X-ray view shows bones and organs in schematic form; surface wounds are stylised. You can lower or turn off blood, reduce flashing effects and turn off screen shake below or at any time in Settings.", 18, Color(1, 1, 1, 0.85))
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
	if Vr.active and Vr.rig != null:
		box.add_child(UIKit.label("In the headset: press A or X (or squeeze a trigger) to continue.", 18, Color(0.8, 1, 0.8)))
		# not instantly, so a press made while putting the headset on does not skip the notice
		get_tree().create_timer(1.5).timeout.connect(func():
			if _warning and is_instance_valid(_warning) and Vr.rig != null:
				Vr.rig.press_any = _accept_warning)

func _on_blood_choice(i: int) -> void:
	Settings.set_value("blood_amount", [0.0, 0.5, 1.0][i])

func _accept_warning() -> void:
	if Vr.rig != null:
		Vr.rig.press_any = Callable()
	Settings.set_value("first_run", false)
	if _warning and is_instance_valid(_warning):
		_warning.queue_free()
	_warning = null
	Game.pop_ui(self)
	Game.say("Open the menu (top right) to spawn items and NPCs")
