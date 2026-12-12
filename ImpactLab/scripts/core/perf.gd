class_name Perf
extends Node
## Keeps frame rate on target: dynamic resolution scaling, LOD threshold,
## NPC animation LOD distance and decal limits follow Settings.

var _acc := 0.0
var _frames := 0
var _dyn_scale := 1.0
var _cool := 0.0

func _ready() -> void:
	Settings.changed.connect(_apply)
	_apply()

func _apply() -> void:
	var vp := get_tree().root
	vp.mesh_lod_threshold = 1.0 / maxf(float(Settings.g("lod_bias", 1.0)), 0.1)
	if not Settings.g("dynamic_resolution", true):
		_dyn_scale = 1.0
	_set_scale()

func _base_scale() -> float:
	var s := float(Settings.g("render_scale", 0.8))
	if Settings.g("battery_saver", false):
		s *= 0.8
	return s

func _set_scale() -> void:
	if Vr.active:
		return      # headset render size is fixed per session (OpenXR render target multiplier)
	get_tree().root.scaling_3d_scale = clampf(_base_scale() * _dyn_scale, 0.4, 2.0)

func _process(delta: float) -> void:
	# Real time regardless of slow motion
	var rd := Game.real_delta(delta)
	_acc += rd
	_frames += 1
	_cool -= rd
	if _acc < 1.0:
		return
	var fps := _frames / _acc
	_acc = 0.0
	_frames = 0
	if Vr.active or not Settings.g("dynamic_resolution", true) or _cool > 0.0:
		return
	var target := 30.0 if Settings.g("battery_saver", false) else float(Settings.g("target_fps", 60))
	if target <= 0.0:
		target = clampf(float(Settings.max_refresh_hz()), 60.0, 144.0)     # unlimited: aim for the display refresh
	if fps < target * 0.88 and _dyn_scale > 0.55:
		_dyn_scale = maxf(0.55, _dyn_scale - 0.08)
		_set_scale()
		_cool = 1.5
	elif fps > target * 0.97 and _dyn_scale < 1.0:
		_dyn_scale = minf(1.0, _dyn_scale + 0.04)
		_set_scale()
		_cool = 3.0
