class_name Ambience
extends Node
## The yard's own sound: wind (swelling and easing off) and, quieter, birds. Two non-positional loops from park
## recordings (CC0). Follows the master volume and the "Wind and birds" setting.

const WIND_BASE := 0.10
const WIND_SWELL := 0.07
const BIRDS_VOL := 0.07

var wind: AudioStreamPlayer
var birds: AudioStreamPlayer
var _t := 0.0

func _ready() -> void:
	wind = _make(&"wind")
	birds = _make(&"birds")

func _make(name: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = SoundBank.get_stream(name)
	p.volume_db = -80.0
	add_child(p)
	return p

## Linear loudness of the wind at time t (seconds): a slow swell with a gust on top.
static func wind_level(t: float) -> float:
	return WIND_BASE + WIND_SWELL * (0.5 + 0.5 * sin(t * 0.11)) + 0.03 * maxf(sin(t * 0.37 + 1.3), 0.0)

func _process(dt: float) -> void:
	_t += dt
	var on := bool(Settings.get_value("ambience"))
	var master := float(Settings.get_value("volume"))
	_drive(wind, on, wind_level(_t) * master)
	_drive(birds, on, BIRDS_VOL * master * (0.7 + 0.3 * sin(_t * 0.05 + 2.0)))

func _drive(p: AudioStreamPlayer, on: bool, level: float) -> void:
	if p == null or p.stream == null:
		return
	if on and level > 0.001:
		if not p.playing:
			p.play()
		p.volume_db = move_toward(p.volume_db, linear_to_db(level), 120.0 * get_process_delta_time())
	elif p.playing:
		p.volume_db = move_toward(p.volume_db, -60.0, 120.0 * get_process_delta_time())
		if p.volume_db <= -55.0:
			p.stop()
