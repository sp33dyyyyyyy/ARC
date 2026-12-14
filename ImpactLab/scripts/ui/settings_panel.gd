class_name SettingsPanel
extends Control
## Settings: Graphics, Controls, Gameplay, Audio, Accessibility, Sandbox, Saves.
## Every change is applied immediately and written to user://settings.cfg.

signal closed
signal edit_layout_requested

var _open := false
var _tabs: TabContainer
var _pages: Dictionary = {}
var _listen := ""                    # action being rebound ("" when not listening)
var _bind_msg: Label
var _bind_buttons: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var frame := UIKit.panel(Color(0.045, 0.05, 0.055, 0.96))
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.anchor_left = 0.06
	frame.anchor_right = 0.94
	frame.anchor_top = 0.05
	frame.anchor_bottom = 0.95
	frame.offset_left = 0
	frame.offset_right = 0
	frame.offset_top = 0
	frame.offset_bottom = 0
	add_child(frame)
	var root := VBoxContainer.new()
	frame.add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	var t := UIKit.heading("Settings", 28)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UIKit.icon_button("close", close))
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.tabs_position = TabContainer.POSITION_TOP
	root.add_child(_tabs)

func is_open() -> bool:
	return _open

func _start_listen(action: String) -> void:
	_listen = action
	for a in _bind_buttons:
		(_bind_buttons[a] as Button).text = Settings.binding_text(a)
	(_bind_buttons[action] as Button).text = "Press a key..."

func _input(event: InputEvent) -> void:
	if _listen == "" or not _open:
		return
	var ev_ok := (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo) or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	if not ev_ok:
		return
	get_viewport().set_input_as_handled()
	var act := _listen
	_listen = ""
	if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		(_bind_buttons[act] as Button).text = Settings.binding_text(act)
		return
	var stolen := Settings.rebind(act, event)
	_bind_msg.text = "" if stolen == "" else "That key was used for \"%s\", which is now unbound." % stolen
	for a in _bind_buttons:
		(_bind_buttons[a] as Button).text = Settings.binding_text(a)

func open() -> void:
	if _open:
		return
	_open = true
	visible = true
	Game.push_ui(self)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebuild()

func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	Game.pop_ui(self)
	Settings.save_settings()
	closed.emit()

func _host() -> Control:
	return (Game.hud.get_parent() as Control) if Game.hud else self

func _rebuild() -> void:
	var keep := _tabs.current_tab
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	if Vr.active:
		_vr()
	_graphics()
	_controls()
	_gameplay()
	_audio()
	_access()
	_medical()
	_sandbox()
	_saves()
	_tabs.current_tab = clampi(keep, 0, _tabs.get_tab_count() - 1)

func _page(title: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	sc.add_child(v)
	_tabs.add_child(sc)
	return v

func _s(key: String, v: Variant) -> void:
	Settings.set_value(key, v)

func _slider(page: Control, text: String, key: String, lo: float, hi: float, step: float, fmt: String = "%.2f") -> void:
	page.add_child(UIKit.slider_row(text, lo, hi, step, float(Settings.g(key, lo)), func(v): _s(key, v), fmt))

func _check(page: Control, text: String, key: String) -> void:
	page.add_child(UIKit.check_row(text, bool(Settings.g(key, false)), func(v): _s(key, v)))

func _opt(page: Control, text: String, key: String, options: Array) -> void:
	page.add_child(UIKit.option_row(text, options, clampi(int(Settings.g(key, 0)), 0, options.size() - 1), func(i): _s(key, i)))

# ------------------------------------------------------------------ pages

func _is_pc() -> bool:
	return OS.has_feature("pc") and not OS.has_feature("mobile")

func _graphics() -> void:
	var p := _page("Graphics")
	var presets := ["low", "medium", "high", "ultra", "custom"]
	var preset_names := ["Low", "Medium", "High", "Ultra", "Custom"]
	var n_real := 4
	if Vr.active:
		presets = ["quest", "low", "medium", "custom"]
		preset_names = ["Quest (recommended)", "Low", "Medium", "Custom"]
		n_real = 3
	p.add_child(UIKit.option_row("Quality preset", preset_names, maxi(presets.find(str(Settings.g("preset", "medium"))), 0), func(i):
		if i < n_real:
			Settings.apply_preset(presets[i])
			Settings.apply()
			Settings.save_settings()
			_rebuild()))
	var hw := Settings.detect_hardware()
	var hwl := UIKit.label("Detected: %s\nRecommended preset: %s (a suggestion from the graphics adapter, CPU threads and RAM, not a benchmark)" % [hw["text"], str(hw["preset"]).capitalize()], 14, UIKit.DIM)
	hwl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(hwl)
	p.add_child(UIKit.button("Apply recommended settings", func():
		Settings.apply_preset(str(hw["preset"]))
		Settings.apply()
		Settings.save_settings()
		_rebuild(), 280))
	if _is_pc():
		p.add_child(UIKit.section("Display"))
		p.add_child(UIKit.option_row("Window mode", Settings.WINDOW_MODES, clampi(int(Settings.g("window_mode", 0)), 0, 2), func(i): _s("window_mode", i)))
		var res_names: Array = []
		var cur := 0
		for i in Settings.RESOLUTIONS.size():
			var r: Vector2i = Settings.RESOLUTIONS[i]
			res_names.append("%d x %d" % [r.x, r.y])
			if r.x == int(Settings.g("window_w", 1280)) and r.y == int(Settings.g("window_h", 720)):
				cur = i
		p.add_child(UIKit.option_row("Resolution (windowed)", res_names, cur, func(i):
			var r2: Vector2i = Settings.RESOLUTIONS[i]
			Settings.data["window_w"] = r2.x
			Settings.data["window_h"] = r2.y
			_s("window_mode", int(Settings.g("window_mode", 0)))))
		_check(p, "VSync", "vsync")
	p.add_child(UIKit.section("Frame rate and resolution"))
	var fps_names := ["30", "60", "120", "144", "Unlimited"]
	var fps_cur := maxi(Settings.FPS_LIMITS.find(int(Settings.g("target_fps", 60))), 1)
	p.add_child(UIKit.option_row("FPS limit", fps_names, fps_cur, func(i): _s("target_fps", Settings.FPS_LIMITS[i])))
	_slider(p, "Render resolution", "render_scale", 0.4, 1.5, 0.05)
	_check(p, "Dynamic resolution scaling (holds the FPS limit)", "dynamic_resolution")
	_check(p, "Battery saver (30 FPS, lower resolution)", "battery_saver")
	_check(p, "Show FPS", "show_fps")
	_check(p, "Developer performance overlay (F3, in VR: readout in view)", "perf_overlay")
	_check(p, "Write performance log (user://perf_log.csv)", "perf_log")
	p.add_child(UIKit.section("Quality"))
	_opt(p, "Shadow quality", "shadows", ["Off", "Low", "Medium", "High"])
	_opt(p, "Anti-aliasing", "aa", ["Off", "FXAA", "MSAA 2x", "MSAA 4x"])
	_opt(p, "Texture quality", "texture_quality", ["Low", "Medium", "Full"])
	_slider(p, "Detail distance (LOD)", "lod_bias", 0.4, 2.0, 0.1)
	_opt(p, "Particle density", "particles", ["Few", "Normal", "Many"])
	_opt(p, "Physics accuracy", "physics_quality", ["Low (30 Hz)", "Standard (60 Hz)", "High (90 Hz)", "Precise (120 Hz)"])
	_check(p, "Visual injury effects (bruises, swelling, dressings, casts)", "visual_injuries")
	_check(p, "Occlusion culling", "occlusion")
	_check(p, "Bloom", "bloom")
	_check(p, "Fog", "fog")
	_check(p, "Ambient dust", "ambient_particles")
	p.add_child(UIKit.section("Limits"))
	_slider(p, "Max active characters", "max_npcs", 1, 40, 1, "%d")
	_slider(p, "Max active ragdolls (the oldest casualties sleep)", "max_ragdolls", 1, 24, 1, "%d")
	_slider(p, "Max active bone fragments", "max_fragments", 4, 96, 4, "%d")
	_slider(p, "Max real-time lights", "max_lights", 1, 12, 1, "%d")
	_slider(p, "Max bullet decals", "max_decals", 20, 800, 20, "%d")
	_slider(p, "Max debris", "max_debris", 10, 300, 10, "%d")

func _vr() -> void:
	var p := _page("VR")
	p.add_child(UIKit.section("Comfort"))
	_opt(p, "Turning", "vr_turn", Settings.VR_TURN)
	_slider(p, "Snap turn angle", "vr_snap_deg", 15.0, 90.0, 5.0, "%d°")
	_slider(p, "Smooth turn speed", "vr_smooth_speed", 40.0, 200.0, 10.0, "%d°/s")
	_check(p, "Comfort vignette while moving and turning", "vr_vignette")
	_opt(p, "Walk direction follows", "vr_move_dir", ["Head", "Left hand"])
	_opt(p, "Foveated rendering (fewer pixels at the edge)", "vr_foveation", ["Off", "Low", "Medium", "High"])
	_opt(p, "Refresh rate (if the headset offers it)", "vr_refresh", ["72 Hz", "90 Hz", "120 Hz"])
	p.add_child(UIKit.section("Hands"))
	_slider(p, "View height offset (sitting: about +0.45 m)", "vr_height", -0.5, 1.0, 0.05, "%.2f m")
	_check(p, "Left-handed (swap the controllers)", "vr_lefty")
	_check(p, "Laser sight and dot while holding an item", "vr_laser")
	p.add_child(UIKit.button("Recenter view", func(): Vr.rig.recentre(), 220))
	p.add_child(UIKit.section("Controller layout"))
	for c in Vr.CONTROLS:
		var row := HBoxContainer.new()
		var a := UIKit.label(str(c[0]), 15, UIKit.DIM)
		a.custom_minimum_size = Vector2(330, 0)
		row.add_child(a)
		row.add_child(UIKit.label(str(c[1]), 15))
		p.add_child(row)
	var note := UIKit.label("Grip the left grip to open the second layer (hold it while pressing the other buttons). While a menu is open: point with a controller and pull the trigger, move a stick up or down to scroll, press the left grip to bring the panel in front of you.", 14, UIKit.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(note)

func _controls() -> void:
	var p := _page("Controls")
	p.add_child(UIKit.section("Sensitivity"))
	_slider(p, "Look sensitivity", "look_sensitivity", 0.2, 3.0, 0.05)
	_slider(p, "Aim sensitivity (while aiming)", "aim_sensitivity", 0.2, 2.0, 0.05)
	_slider(p, "Movement sensitivity", "move_sensitivity", 0.5, 1.5, 0.05)
	_check(p, "Invert vertical look", "invert_y")
	p.add_child(UIKit.section("Touch controls"))
	_opt(p, "Touch controls", "touch_ui", ["Automatic (touch screens only)", "Always show", "Never show"])
	_slider(p, "Button size", "button_scale", 0.6, 1.6, 0.05)
	_slider(p, "Button opacity", "button_opacity", 0.2, 1.0, 0.05)
	_slider(p, "Joystick size", "joystick_size", 0.6, 1.6, 0.05)
	_opt(p, "Joystick", "joystick_mode", ["Floating", "Fixed"])
	_check(p, "Auto-sprint at joystick edge", "auto_sprint")
	_opt(p, "Sprint button", "sprint_mode", ["Toggle", "Hold"])
	_opt(p, "Crouch button", "crouch_mode", ["Toggle", "Hold"])
	_opt(p, "Aim button", "aim_mode", ["Hold", "Toggle"])
	var row := HBoxContainer.new()
	p.add_child(row)
	row.add_child(UIKit.button("Edit button layout", func():
		close()
		edit_layout_requested.emit(), 200))
	row.add_child(UIKit.button("Reset layout", func():
		Settings.reset_layout()
		Game.say("Layout reset"), 150))
	row.add_child(UIKit.button("Reset all controls", func():
		UIKit.confirm(_host(), "Reset controls?", "Sensitivity, button layout and control options go back to their defaults.", "Reset", func():
			Settings.reset_controls()
			_rebuild()), 190))
	p.add_child(UIKit.section("Vibration and controller"))
	_check(p, "Touch haptics", "haptics")
	_check(p, "Controller vibration", "controller_vibration")
	_slider(p, "Controller deadzone", "controller_deadzone", 0.05, 0.5, 0.01)
	p.add_child(UIKit.section("Controller"))
	p.add_child(UIKit.option_row("Button labels", ["Automatic", "Xbox", "PlayStation"], clampi(int(Settings.g("gamepad_style", 0)), 0, 2), func(i):
		_s("gamepad_style", i)
		_rebuild()))
	var help := UIKit.label(Settings.pad_help(), 15, UIKit.DIM)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(help)
	p.add_child(UIKit.section("Keyboard and mouse bindings"))
	var hint := UIKit.label("Click a binding, then press the new key or mouse button. Escape cancels. Mouse wheel: hotbar, or carry distance while holding an object.", 14, UIKit.DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(hint)
	_bind_msg = UIKit.label("", 14, Color(1.0, 0.8, 0.4))
	_bind_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(_bind_msg)
	_bind_buttons.clear()
	for pair in Settings.REBINDABLE:
		var act: String = pair[0]
		var row2 := HBoxContainer.new()
		var lb := UIKit.label(str(pair[1]), 16)
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row2.add_child(lb)
		var bt := UIKit.button(Settings.binding_text(act), func(): _start_listen(act), 230)
		_bind_buttons[act] = bt
		row2.add_child(bt)
		p.add_child(row2)
	p.add_child(UIKit.button("Reset key bindings", func():
		Settings.reset_bindings()
		_rebuild(), 240))

func _gameplay() -> void:
	var p := _page("Gameplay")
	p.add_child(UIKit.section("Camera"))
	_slider(p, "Field of view", "fov", 60.0, 110.0, 1.0, "%d")
	_slider(p, "Aim zoom", "ads_zoom", 0.5, 1.0, 0.01)
	_opt(p, "Camera", "camera_mode", ["First person", "Third person"])
	_slider(p, "Head bob", "head_bob", 0.0, 1.0, 0.05)
	_slider(p, "Camera shake", "camera_shake", 0.0, 1.0, 0.05)
	_slider(p, "Weapon sway", "weapon_sway", 0.0, 1.0, 0.05)
	_slider(p, "Hand opacity (1 = solid, 0 = invisible)", "hand_opacity", 0.0, 1.0, 0.05)
	_check(p, "CPR metronome (110 per minute)", "cpr_metronome")
	p.add_child(UIKit.section("Weapons"))
	_check(p, "Crosshair", "show_crosshair")
	_check(p, "Auto-reload when empty", "auto_reload")

func _audio() -> void:
	var p := _page("Audio")
	_slider(p, "Master", "vol_master", 0.0, 1.0, 0.05)
	_slider(p, "Effects", "vol_sfx", 0.0, 1.0, 0.05)
	_slider(p, "Weapons", "vol_weapons", 0.0, 1.0, 0.05)
	_slider(p, "Voices", "vol_voices", 0.0, 1.0, 0.05)
	_slider(p, "Medical sounds", "vol_medical", 0.0, 1.0, 0.05)
	_slider(p, "Ambience", "vol_ambient", 0.0, 1.0, 0.05)
	_slider(p, "Interface", "vol_ui", 0.0, 1.0, 0.05)
	_check(p, "Indoor reverb", "reverb")

func _access() -> void:
	var p := _page("Accessibility")
	p.add_child(UIKit.section("Content"))
	_slider(p, "Blood amount (0 = off)", "blood_amount", 0.0, 1.0, 0.05)
	_check(p, "Reduce flashing effects", "reduce_flashes")
	_check(p, "Screen shake", "screen_shake")
	_check(p, "Subtitles", "subtitles")
	p.add_child(UIKit.section("Interface"))
	p.add_child(UIKit.slider_row("Interface scale", 0.8, 1.5, 0.05, float(Settings.g("ui_scale", 1.0)), func(v):
		Settings.set_value("ui_scale", v)
		_refresh_theme(), "%.2f"))
	p.add_child(UIKit.check_row("High contrast", bool(Settings.g("high_contrast", false)), func(v):
		Settings.set_value("high_contrast", v)
		_refresh_theme()))

func _medical() -> void:
	var p := _page("Medical")
	var note := UIKit.label(MedActions.DISCLAIMER + " Injuries, vitals and treatments are game mechanics.", 15, UIKit.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(note)
	p.add_child(UIKit.section("Simulation"))
	_opt(p, "Simulation complexity", "med_complexity", ["Simple (fast, fewer updates)", "Normal", "Full"])
	_slider(p, "Full-detail distance (m)", "npc_sim_dist", 10.0, 100.0, 5.0, "%d")
	_slider(p, "Recovery speed", "recovery_speed", 0.25, 4.0, 0.25, "%.2fx")
	p.add_child(UIKit.check_row("Pause medical progression", bool(Settings.g("pause_progression", false)), func(v): _s("pause_progression", v)))
	p.add_child(UIKit.section("Visualisation"))
	_opt(p, "Anatomy / diagnostic render quality", "anat_quality", ["Low", "Medium", "High"])
	_slider(p, "Injury visual intensity", "injury_detail", 0.0, 1.0, 0.05)
	_check(p, "Show surface wounds", "show_wounds")
	p.add_child(UIKit.section("Fractures and bone physics"))
	p.add_child(UIKit.check_row("Bones can fracture", bool(Settings.g("fx_enabled", true)), func(v): _s("fx_enabled", v)))
	_slider(p, "Bone fragility (low = sturdy, high = brittle)", "fx_sensitivity", 0.3, 2.0, 0.05)
	_slider(p, "Fragment displacement", "fx_displacement", 0.0, 2.0, 0.1)
	_slider(p, "Fragments in a comminuted fracture", "fx_fragments", 2, 8, 1, "%d")
	_check(p, "Open (compound) fractures", "fx_open")
	_check(p, "Visible limb deformity on characters", "fx_deform")
	_check(p, "Highlight fractures in the X-ray view", "xray_highlight")
	_slider(p, "Max active bone fragments (all patients)", "max_fragments", 4, 96, 4, "%d")
	var bl := UIKit.label("Blood amount is under Accessibility (0 turns blood off).", 14, UIKit.DIM)
	p.add_child(bl)
	_check(p, "Show the simulation notice in the patient panel", "med_disclaimer")

func _refresh_theme() -> void:
	var r := _host()
	if r:
		r.theme = UIKit.theme()

func _sandbox() -> void:
	var p := _page("Sandbox")
	p.add_child(UIKit.section("Limits"))
	_slider(p, "NPC limit", "max_npcs", 1, 30, 1, "%d")
	_slider(p, "Prop limit", "max_props", 20, 400, 10, "%d")
	p.add_child(UIKit.section("Environment"))
	p.add_child(UIKit.slider_row("Time of day", 0.0, 24.0, 0.25, float(Settings.g("time_of_day", 14.0)), func(v):
		Settings.set_value("time_of_day", v)
		if Game.facility:
			Game.facility.set_time_of_day(v), "%.1f h"))
	p.add_child(UIKit.slider_row("Indoor lights", 0.0, 1.6, 0.05, float(Settings.g("indoor_light", 1.0)), func(v):
		Settings.set_value("indoor_light", v)
		if Game.facility:
			Game.facility.set_light_level(v)))
	var row := HBoxContainer.new()
	p.add_child(row)
	row.add_child(UIKit.button("Reset environment", func():
		UIKit.confirm(_host(), "Reset environment?", "Removes everything you spawned and resets gravity, speed and your position. Saves are not touched.", "Reset", func(): Game.reset_environment()), 200))

func _saves() -> void:
	var p := _page("Saves")
	var sp := SavesPanel.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.loaded.connect(func():
		close())
	p.add_child(sp)
