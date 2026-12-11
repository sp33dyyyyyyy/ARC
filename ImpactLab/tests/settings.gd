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
	# restore
	Settings.data = backup
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	print("TEST SUMMARY settings, %d failed" % fails)
	get_tree().quit(1 if fails > 0 else 0)
