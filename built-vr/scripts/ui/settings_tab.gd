class_name SettingsTab
extends VBoxContainer
## In-VR settings: locomotion, comfort, handedness, weight feel, time of day, graphics preset.
## Every change is applied immediately and saved.

var quality_buttons: Dictionary = {}
var toggles: Dictionary = {}
var weight_plus: Button
var weight_minus: Button
var time_plus: Button
var time_minus: Button

var _grid: GridContainer
var _world: World
var _root: Node
var _labels: Dictionary = {}

func setup(world: World, root: Node) -> void:
	_world = world
	_root = root
	add_theme_constant_override("separation", 12)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 24)
	_grid.add_theme_constant_override("v_separation", 10)
	add_child(_grid)
	_toggle_row("smooth_locomotion", "Locomotion", "Smooth", "Teleport")
	_toggle_row("snap_turn", "Turning", "Snap", "Smooth")
	_toggle_row("seated", "Play mode", "Seated", "Standing")
	_toggle_row("left_handed", "Handedness", "Left", "Right")
	_toggle_row("units", "Units", "metric", "imperial")
	_toggle_row("inspection", "Stress view", "On", "Off")
	_toggle_row("battery_infinite", "Endless power", "On", "Off")
	_toggle_row("cut_line", "Cut line", "On", "Off")
	_toggle_row("ambience", "Wind and birds", "On", "Off")
	_toggle_row("footsteps", "Footsteps", "On", "Off")
	_toggle_row("line_assist", "Snap to pencil", "On", "Off")
	_stepper_row("move_speed", "Move speed", 0.5, 4.0, 0.5, "%.1f m/s")
	_stepper_row("volume", "Volume", 0.0, 1.0, 0.1, "%.1f")
	_stepper_row("haptics", "Haptics", 0.0, 1.0, 0.25, "%.2f")
	var w := _stepper_row("weight_feel", "Weight feel", 0.5, 2.0, 0.25, "%.2f")
	weight_minus = w[0]
	weight_plus = w[1]
	_stepper_row("cut_speed", "Cut speed", 0.5, 4.0, 0.5, "%.1fx")
	var t := _stepper_row("time_of_day", "Time of day", 0.0, 24.0, 1.0, "%.0f:00", true)
	time_minus = t[0]
	time_plus = t[1]
	var q := HBoxContainer.new()
	var ql := Label.new()
	ql.text = "Graphics"
	ql.custom_minimum_size.x = 215
	q.add_child(ql)
	for name in ["low", "balanced", "high"]:
		var b := UITheme.button(name.capitalize())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_quality.bind(name))
		quality_buttons[name] = b
		q.add_child(b)
	add_child(q)
	_add_diagnostics()
	_refresh()

func _toggle_row(key: String, title: String, on_text: String, off_text: String) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = title
	l.custom_minimum_size.x = 215
	row.add_child(l)
	var b := UITheme.button("")
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func():
		var cur = Settings.get_value(key)
		var nv = (not cur) if cur is bool else ("imperial" if cur == "metric" else "metric")
		_commit(key, nv))
	toggles[key] = b
	_labels[key] = [b, on_text, off_text]
	row.add_child(b)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_child(row)

func _stepper_row(key: String, title: String, lo: float, hi: float, step: float, fmt: String, wrap := false) -> Array:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = title
	l.custom_minimum_size.x = 215
	row.add_child(l)
	var minus := UITheme.button("-", 90)
	var value := Label.new()
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plus := UITheme.button("+", 90)
	var apply := func(delta: float):
		var v := float(Settings.get_value(key)) + delta
		v = fposmod(v, hi) if wrap else clampf(v, lo, hi)
		_commit(key, v)
	minus.pressed.connect(apply.bind(-step))
	plus.pressed.connect(apply.bind(step))
	row.add_child(minus)
	row.add_child(value)
	row.add_child(plus)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_child(row)
	_labels[key] = [value, fmt]
	return [minus, plus]

func _commit(key: String, value) -> void:
	Settings.set_value(key, value)
	Settings.save_to()
	if key == "volume":
		Sfx.apply_volume()
	if key == "time_of_day" and _world != null:
		_world.set_time_of_day(float(value))
	_refresh()

static func _is_on(v) -> bool:
	if v is bool:
		return v
	return v == "metric"

func _set_quality(name: String) -> void:
	Settings.set_value("quality", name)
	Settings.save_to()
	Quality.apply(name, _root.get_viewport(), _world)
	_refresh()

func _refresh() -> void:
	for key in _labels:
		var entry: Array = _labels[key]
		if entry.size() == 3:
			var v = Settings.get_value(key)
			entry[0].text = entry[1] if _is_on(v) else entry[2]
		else:
			entry[0].text = entry[1] % float(Settings.get_value(key))
	for name in quality_buttons:
		quality_buttons[name].button_pressed = false
		quality_buttons[name].modulate = UITheme.ORANGE if Settings.get_value("quality") == name else Color.WHITE


# ---------------------------------------------------------------- diagnostics
var stress_button: Button
var log_button: Button
var diag_label: Label
var recent_button: Button

func _add_diagnostics() -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = "Diagnostics"
	l.custom_minimum_size.x = 215
	row.add_child(l)
	stress_button = UITheme.button("Physics stress test")
	stress_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stress_button.pressed.connect(_run_stress)
	row.add_child(stress_button)
	log_button = UITheme.button("Save debug log")
	log_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_button.pressed.connect(_save_log)
	row.add_child(log_button)
	recent_button = UITheme.button("Show recent events")
	recent_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recent_button.pressed.connect(func(): diag_label.text = FlightLog.recent(9))
	row.add_child(recent_button)
	add_child(row)
	diag_label = Label.new()
	diag_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	diag_label.add_theme_font_size_override("font_size", 22)
	diag_label.modulate = Color(0.75, 0.75, 0.75)
	diag_label.text = StressTest.last_summary
	diag_label.custom_minimum_size.x = 900
	add_child(diag_label)

## Builds the stress scene three metres in front of you, runs it, and reports the numbers here.
func _run_stress() -> void:
	if StressTest.running_now:
		return
	var cam := get_viewport().get_camera_3d()
	var origin := Vector3(0, 0, -3)
	if cam != null:
		var f := -cam.global_basis.z
		f.y = 0.0
		origin = cam.global_position + f.normalized() * 3.0
		origin.y = 0.0
	var test := StressTest.new()
	var scene := get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	scene.add_child(test)
	var n := test.start(scene, origin)
	diag_label.text = "Stress test running (%d bodies, %d s): look at the pile; the result appears here." % [n, roundi(test.duration)]
	test.tree_exiting.connect(func(): diag_label.text = StressTest.last_summary)
	get_tree().create_timer(test.duration + 1.0).timeout.connect(func():
		if is_instance_valid(test):
			test.queue_free()
		diag_label.text = StressTest.last_summary)

func _save_log() -> void:
	var ok := FlightLog.save()
	diag_label.text = ("Saved the debug log (%d entries) to %s" % [FlightLog.entries.size(), ProjectSettings.globalize_path(FlightLog.PATH)]) if ok else "Could not write the debug log"
