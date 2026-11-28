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
	_toggle_row("battery_infinite", "Infinite batteries", "On", "Off")
	_toggle_row("frame_snap", "Framing snap", "On", "Off")
	_stepper_row("move_speed", "Move speed", 0.5, 4.0, 0.5, "%.1f m/s")
	_stepper_row("volume", "Volume", 0.0, 1.0, 0.1, "%.1f")
	_stepper_row("frame_spacing_mm", "Stud spacing", 300.0, 600.0, 100.0, "%.0f mm")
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
	ql.custom_minimum_size.x = 200
	q.add_child(ql)
	for name in ["low", "balanced", "high"]:
		var b := UITheme.button(name.capitalize())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_quality.bind(name))
		quality_buttons[name] = b
		q.add_child(b)
	add_child(q)
	_refresh()

func _toggle_row(key: String, title: String, on_text: String, off_text: String) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = title
	l.custom_minimum_size.x = 200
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
	l.custom_minimum_size.x = 200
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
