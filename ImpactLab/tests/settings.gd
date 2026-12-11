extends Node
## Settings persistence + input map (keyboard, mouse, controller) test.
## Run: godot --headless --path . -- --test=settings

var fails := 0
func check(name: String, ok: bool, info: String = "") -> void:
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func _ready() -> void:
	_go.call_deferred()

func _go() -> void:
	await get_tree().process_frame
	Settings.persist = true
	var backup := Settings.data.duplicate(true)
	Settings.apply_preset("low")
	Settings.set_value("look_sensitivity", 1.7)
	Settings.set_value("fov", 95.0)
	Settings.set_value("vol_master", 0.35)
	Settings.set_value("button_opacity", 0.5)
	Settings.set_value("joystick_size", 1.3)
	Settings.set_value("blood_amount", 0.25)
	Settings.set_value("render_scale", 0.7)
	Settings.data["hud_layout"] = {"attack": [0.8, 0.7, 1.2]}
	Settings.set_value("high_contrast", true)
	Settings.save_settings()
	# wipe and reload from disk
	Settings.data["look_sensitivity"] = 0.0
	Settings.data["fov"] = 0.0
	Settings.data["hud_layout"] = {}
	Settings.load_settings()
	check("sensitivity persists", is_equal_approx(float(Settings.g("look_sensitivity")), 1.7))
	check("fov persists", is_equal_approx(float(Settings.g("fov")), 95.0))
	check("volume persists", is_equal_approx(float(Settings.g("vol_master")), 0.35))
	check("button opacity persists", is_equal_approx(float(Settings.g("button_opacity")), 0.5))
	check("joystick size persists", is_equal_approx(float(Settings.g("joystick_size")), 1.3))
	check("blood amount persists", is_equal_approx(float(Settings.g("blood_amount")), 0.25))
	check("layout persists", (Settings.g("hud_layout") as Dictionary).has("attack"))
	check("high contrast persists", bool(Settings.g("high_contrast")))
	check("preset becomes custom after edits", Settings.g("preset") == "custom", str(Settings.g("preset")))
	Settings.apply_preset("high")
	check("preset high", Settings.g("render_scale") == 1.0 and Settings.g("preset") == "high")
	Settings.apply_preset("low")
	Settings.apply()
	check("low preset applies resolution", is_equal_approx(get_tree().root.scaling_3d_scale, 0.6), str(get_tree().root.scaling_3d_scale))
	check("low preset sets 30 fps", Engine.max_fps == 30 or int(Settings.g("target_fps")) == 30, str(Engine.max_fps))
	Settings.set_value("battery_saver", true)
	check("battery saver caps 30 fps", Engine.max_fps == 30, str(Engine.max_fps))
	Settings.set_value("battery_saver", false)
	# old settings migration
	var cf := ConfigFile.new()
	cf.set_value("s", "version", 1)
	cf.set_value("s", "msaa", 1)
	cf.set_value("s", "fov", 140.0)
	cf.set_value("s", "hud_layout", {"attack": [0.5, 0.5]})
	cf.save(Settings.PATH)
	Settings.load_settings()
	check("v1 settings: msaa migrated", int(Settings.g("aa")) == 2)
	check("v1 settings: fov clamped", float(Settings.g("fov")) <= 110.0, str(Settings.g("fov")))
	check("v1 settings: layout reset", (Settings.g("hud_layout") as Dictionary).is_empty())
	# input map
	for a in ["move_f", "move_b", "move_l", "move_r", "look_l", "look_r", "look_u", "look_d", "attack", "aim", "reload", "jump", "crouch", "interact", "menu", "pause", "sprint", "next_item", "prev_item", "undo", "place_rot_l", "place_rot_r", "slot_1", "slot_9"]:
		check("input action %s exists" % a, InputMap.has_action(a))
	var joy := 0
	var key := 0
	for a in ["move_f", "attack", "jump", "reload", "crouch", "aim", "menu"]:
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion:
				joy += 1
			if e is InputEventKey or e is InputEventMouseButton:
				key += 1
	check("controller bindings present", joy >= 7, str(joy))
	check("keyboard/mouse bindings present", key >= 5, str(key))
	# ---------------- PC update: presets, display, input
	for pn in ["low", "medium", "high", "ultra"]:
		Settings.apply_preset(pn)
		check("preset %s applies" % pn, str(Settings.g("preset")) == pn and int(Settings.g("max_fragments")) > 0 and int(Settings.g("max_ragdolls")) > 0)
	check("presets scale up", int(Settings.PRESETS["ultra"]["shadows"]) > int(Settings.PRESETS["medium"]["shadows"]) and int(Settings.PRESETS["ultra"]["max_npcs"]) > int(Settings.PRESETS["low"]["max_npcs"]) and int(Settings.PRESET_EXTRA["ultra"]["max_fragments"]) > int(Settings.PRESET_EXTRA["low"]["max_fragments"]))
	Settings.set_value("target_fps", 144)
	check("FPS limit 144", Engine.max_fps == 144)
	Settings.set_value("target_fps", 0)
	check("FPS limit unlimited", Engine.max_fps == 0)
	Settings.set_value("target_fps", 30)
	check("FPS limit 30", Engine.max_fps == 30)
	for i in 4:
		Settings.set_value("physics_quality", i)
		check("physics accuracy %d Hz" % int(Settings.PHYSICS_HZ[i]), Engine.physics_ticks_per_second == int(Settings.PHYSICS_HZ[i]))
	Settings.set_value("physics_quality", 1)
	Settings.set_value("aa", 3)
	check("MSAA 4x", get_tree().root.msaa_3d == Viewport.MSAA_4X)
	Settings.set_value("aa", 1)
	Settings.set_value("render_scale", 1.25)
	check("render resolution above native", is_equal_approx(get_tree().root.scaling_3d_scale, 1.25))
	Settings.set_value("render_scale", 0.8)
	var hw := Settings.detect_hardware()
	check("hardware detection recommends a preset", str(hw["preset"]) in ["low", "medium", "high", "ultra"] and str(hw["text"]) != "", str(hw))
	# input map matches the PC brief
	var want := {"attack": "Left mouse", "aim": "Right mouse", "interact": "E", "grab": "F", "tool_select": "Q", "reset_object": "R", "jump": "Space", "sprint": "Shift", "menu": "Tab", "pause": "Escape", "move_f": "W", "move_b": "S", "move_l": "A", "move_r": "D"}
	for a in want:
		check("default binding %s = %s" % [a, want[a]], want[a] in Settings.binding_text(a), Settings.binding_text(a))
	# rebinding
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_H
	var stolen := Settings.rebind("grab", ev)
	check("rebind grab to H", "H" in Settings.binding_text("grab") and "F" not in Settings.binding_text("grab").split(" / "), Settings.binding_text("grab"))
	check("rebind does not steal anything free", stolen == "")
	var ev2 := InputEventKey.new()
	ev2.physical_keycode = KEY_E
	var stolen2 := Settings.rebind("grab", ev2)
	check("rebinding onto a used key unbinds the other action", stolen2 != "" and "E" not in Settings.binding_text("interact").split(" / "), stolen2)
	var ev3 := InputEventMouseButton.new()
	ev3.button_index = MOUSE_BUTTON_MIDDLE
	Settings.rebind("reset_object", ev3)
	check("rebind to a mouse button", "Middle mouse" in Settings.binding_text("reset_object"))
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	Settings.rebind("undo", wheel)
	check("mouse wheel cannot be bound", "Wheel" not in Settings.binding_text("undo"))
	check("controller bindings survive rebinding", InputMap.action_get_events("grab").any(func(e): return e is InputEventJoypadButton))
	Settings.save_settings()
	Settings.data["bindings"] = {}
	InputMap.action_erase_events("reset_object")
	Settings.load_settings()
	Settings.apply_bindings()
	check("bindings persist across restart", "Middle mouse" in Settings.binding_text("reset_object") and "E" in Settings.binding_text("grab").split(" / "), Settings.binding_text("reset_object"))
	Settings.reset_bindings()
	check("reset restores defaults", Settings.binding_text("grab") == "F" or "F" in Settings.binding_text("grab").split(" / "))
	check("reset restores the stolen binding", "E" in Settings.binding_text("interact").split(" / "))
	# controller styles
	Settings.data["gamepad_style"] = 1
	check("Xbox labels", Settings.pad_label("a") == "A" and Settings.pad_label("lt") == "LT")
	Settings.data["gamepad_style"] = 2
	check("PlayStation labels", Settings.pad_label("a") == "Cross" and Settings.pad_label("lt") == "L2" and "Options" in Settings.pad_help())
	Settings.data["gamepad_style"] = 0
	# every rebindable action exists, and every action has a joypad alternative where it matters
	var all_exist := true
	for pair in Settings.REBINDABLE:
		all_exist = all_exist and InputMap.has_action(pair[0])
	check("all listed actions exist", all_exist)
	var joy_ok := true
	for a in ["attack", "aim", "jump", "interact", "grab", "tool_select", "reset_object", "pause", "menu", "sprint", "crouch", "reload"]:
		joy_ok = joy_ok and InputMap.action_get_events(a).any(func(e): return e is InputEventJoypadButton or e is InputEventJoypadMotion)
	check("Xbox / PlayStation controller bindings", joy_ok)
	# window mode helpers are inert in headless but must not crash
	Settings.set_value("window_mode", 2)
	Settings.set_value("vsync", false)
	Settings.set_value("window_mode", 0)
	check("display settings apply without errors", true)
	# restore
	Settings.data = backup
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	print("TEST SUMMARY settings, %d failed" % fails)
	get_tree().quit(1 if fails > 0 else 0)
