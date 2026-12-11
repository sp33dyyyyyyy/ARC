class_name EnvPanel
extends VBoxContainer
## Environment controls: simulation speed / slow-mo / freeze, gravity, limits, cleanup,
## reset, lighting, time of day and effect settings. Destructive actions ask first.
## Everything works while the simulation is slowed or frozen (UI uses real time).

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_constant_override("separation", 8)
	_build()

func _host() -> Control:
	return (Game.hud.get_parent() as Control) if Game.hud else self

func _confirm(title: String, text: String, yes: String, cb: Callable) -> void:
	UIKit.confirm(_host(), title, text, yes, cb)

func _quick(labels: Array, values: Array, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	for i in labels.size():
		var v = values[i]
		var b := UIKit.button(str(labels[i]), func(): cb.call(v))
		b.custom_minimum_size = Vector2(70, 36)
		h.add_child(b)
	return h

func _build() -> void:
	# ---- simulation
	add_child(UIKit.section("Simulation"))
	var spd := UIKit.slider_row("Speed", 0.05, 1.0, 0.05, Game.time_scale, func(v): Game.set_time_scale(v), "%.2fx")
	add_child(spd)
	var spd_slider: HSlider = spd.get_child(1)
	add_child(_quick(["Normal", "1/2", "1/4", "1/10"], [1.0, 0.5, 0.25, 0.1], func(v):
		Game.set_time_scale(v)
		spd_slider.set_value_no_signal(v)
		(spd.get_child(2) as Label).text = "%.2fx" % v))
	var fr := UIKit.check_row("Freeze all objects and NPCs", Game.frozen, func(v): Game.set_frozen(v))
	add_child(fr)
	Game.frozen_changed.connect(func(f: bool):
		if is_instance_valid(fr):
			(fr.get_child(1) as CheckButton).set_pressed_no_signal(f))
	var stp := HBoxContainer.new()
	stp.add_theme_constant_override("separation", 8)
	stp.add_child(UIKit.button("Pause / step one frame", func(): Game.step_frame(), 240))
	var stl := UIKit.label("Press again while paused to advance one physics frame (key: %s)." % Settings.binding_text("frame_step"), 13, UIKit.DIM)
	stl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stp.add_child(stl)
	add_child(stp)
	var grav := UIKit.slider_row("Gravity", 0.0, 20.0, 0.1, Game.gravity, func(v): Game.set_gravity(v), "%.1f")
	add_child(grav)
	var g_slider: HSlider = grav.get_child(1)
	add_child(_quick(["Zero", "Moon", "Earth", "Heavy"], [0.0, 1.62, Game.DEFAULT_GRAVITY, 18.0], func(v):
		Game.set_gravity(v)
		g_slider.set_value_no_signal(v)
		(grav.get_child(2) as Label).text = "%.1f" % v))

	# ---- limits
	add_child(UIKit.section("Limits"))
	add_child(UIKit.slider_row("NPC limit", 1, 30, 1, float(Settings.g("max_npcs", 10)), func(v): Settings.set_value("max_npcs", int(v)), "%d"))
	add_child(UIKit.slider_row("Ragdoll limit", 1, 24, 1, float(Settings.g("max_ragdolls", 8)), func(v): Settings.set_value("max_ragdolls", int(v)), "%d"))
	add_child(UIKit.slider_row("Bone fragment limit", 4, 96, 4, float(Settings.g("max_fragments", 24)), func(v): Settings.set_value("max_fragments", int(v)), "%d"))
	add_child(UIKit.slider_row("Prop limit", 20, 400, 10, float(Settings.g("max_props", 160)), func(v): Settings.set_value("max_props", int(v)), "%d"))
	add_child(UIKit.slider_row("Debris limit", 10, 300, 10, float(Settings.g("max_debris", 80)), func(v): Settings.set_value("max_debris", int(v)), "%d"))

	# ---- light
	add_child(UIKit.section("Light"))
	add_child(UIKit.slider_row("Time of day", 0.0, 24.0, 0.25, float(Settings.g("time_of_day", 14.0)), func(v):
		Settings.set_value("time_of_day", v)
		if Game.facility:
			Game.facility.set_time_of_day(v), "%.1f h"))
	add_child(UIKit.slider_row("Indoor lights", 0.0, 1.6, 0.05, float(Settings.g("indoor_light", 1.0)), func(v):
		Settings.set_value("indoor_light", v)
		if Game.facility:
			Game.facility.set_light_level(v), "%.2f"))

	# ---- effects
	add_child(UIKit.section("Effects"))
	add_child(UIKit.option_row("Particles", ["Few", "Normal", "Many"], int(Settings.g("particles", 1)), func(i): Settings.set_value("particles", i)))
	add_child(UIKit.slider_row("Blood", 0.0, 1.0, 0.05, float(Settings.g("blood_amount", 1.0)), func(v): Settings.set_value("blood_amount", v), "%.2f"))
	add_child(UIKit.check_row("Ambient dust", bool(Settings.g("ambient_particles", true)), func(v): Settings.set_value("ambient_particles", v)))
	add_child(UIKit.check_row("Fog", bool(Settings.g("fog", true)), func(v): Settings.set_value("fog", v)))

	# ---- cleanup
	add_child(UIKit.section("Cleanup"))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	add_child(row)
	row.add_child(UIKit.button("Clear blood", func(): Game.clear_blood(), 130))
	row.add_child(UIKit.button("Clear debris", func():
		Game.clear_debris()
		Game.say("Debris cleared"), 130))
	row.add_child(UIKit.button("Heal and reset characters", func():
		var c := 0
		for n in Game.npcs_root.get_children():
			if n is Npc:
				(n as Npc).reset_character()
				c += 1
		Game.say("Reset %d character%s" % [c, "" if c == 1 else "s"]), 230))
	row.add_child(UIKit.button("Remove NPCs", func(): _confirm("Remove all NPCs?", "Every NPC and dummy will be removed. Undo cannot bring them back.", "Remove", func(): Game.remove_all_npcs()), 140))
	row.add_child(UIKit.button("Remove props", func(): _confirm("Remove all props?", "Every spawned prop, target and rope will be removed. Undo cannot bring them back.", "Remove", func(): Game.remove_all_props()), 140))
	row.add_child(UIKit.button("Reset environment", func(): _confirm("Reset environment?", "Removes everything you spawned, resets gravity, speed and the player position. Saves are not touched.", "Reset", func(): Game.reset_environment()), 180))
