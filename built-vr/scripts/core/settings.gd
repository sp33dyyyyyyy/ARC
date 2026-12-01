extends Node
## Player preferences (autoload "Settings"). Persisted to user://settings.cfg.
## Anything missing, corrupt or of the wrong type falls back to the default.

const PATH := "user://settings.cfg"
const SECTION := "settings"

const DEFAULTS := {
	"units": "metric",
	"smooth_locomotion": true,
	"snap_turn": true,
	"snap_degrees": 30.0,
	"move_speed": 2.0,
	"left_handed": false,
	"seated": false,
	"haptics": 1.0,
	"snapping": false,
	"max_objects": 300,
	"quality": "balanced",
	"time_of_day": 12.0,
	"weight_feel": 1.0,
	"cut_speed": 2.5,
	"inspection": false,
	"battery_infinite": false,
	"volume": 0.8,
	"frame_snap": true,
	"frame_spacing_mm": 400.0,
	"cut_line": true,
	"line_assist": true,
	"player_name": "",
}

var _values: Dictionary = DEFAULTS.duplicate()

func _ready() -> void:
	load_from(PATH)

func get_value(key: String):
	return _values.get(key, DEFAULTS.get(key))

func set_value(key: String, v) -> void:
	if DEFAULTS.has(key) and _compatible(DEFAULTS[key], v):
		_values[key] = v

func save_to(path: String = PATH) -> bool:
	var cfg := ConfigFile.new()
	for k in _values:
		cfg.set_value(SECTION, k, _values[k])
	return cfg.save(path) == OK

func load_from(path: String = PATH) -> void:
	_values = DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for k in DEFAULTS:
		if cfg.has_section_key(SECTION, k):
			set_value(k, cfg.get_value(SECTION, k))

static func _compatible(default, v) -> bool:
	match typeof(default):
		TYPE_FLOAT:
			return typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT
		TYPE_INT:
			return typeof(v) == TYPE_INT
		_:
			return typeof(v) == typeof(default)
