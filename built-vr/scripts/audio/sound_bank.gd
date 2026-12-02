class_name SoundBank
extends RefCounted
## Every sound in the game is synthesised here at first use (no audio files to ship or license).
## One-shots are short decaying tones/noise; loops are built from whole cycles so they join cleanly.

const RATE := 22050
const ONE_SHOTS := [&"thud", &"knock", &"clack", &"tink", &"clang", &"click", &"pop", &"snap", &"beep", &"clunk", &"thwack", &"ratchet", &"brick", &"squish", &"scrape", &"creak", &"woodfall", &"woodhit", &"crack", &"step_earth", &"step_wood", &"step_stone"]
const LOOPS := [&"saw", &"drill", &"circ", &"jig", &"grind", &"sand", &"router", &"wind", &"birds"]

## Recorded sounds (CC0, assets/audio/README.md): how many variations of each one-shot there is (files name_01.ogg ...);
## loops are loop_name.ogg. Anything without a recording falls back to the synthesised version below.
const RECORDED := {&"knock": 9, &"thud": 4, &"clack": 6, &"tink": 3, &"clang": 5, &"clunk": 2, &"click": 4, &"snap": 4,
	&"thwack": 4, &"ratchet": 1, &"brick": 2, &"squish": 4, &"scrape": 3,
	&"woodfall": 6, &"woodhit": 12, &"crack": 10, &"creak": 2, &"step_earth": 7, &"step_wood": 3, &"step_stone": 7}
const RECORDED_LOOPS := [&"drill", &"saw", &"circ", &"jig", &"grind", &"sand", &"router", &"wind", &"birds"]
const AUDIO_DIR := "res://assets/audio/"

static var _cache: Dictionary = {}
static var _rec: Dictionary = {}

static func names() -> Array:
	return ONE_SHOTS + LOOPS

static func is_loop(name: StringName) -> bool:
	return LOOPS.has(name)

## A stream to play for `name`: a recording (one of its variations, picked at random) if there is one, else the synthesised sound.
static func get_stream(name: StringName) -> AudioStream:
	var variants := recordings(name)
	if not variants.is_empty():
		return variants[randi() % variants.size()]
	if _cache.has(name):
		return _cache[name]
	var s := _build(name)
	if s != null:
		_cache[name] = s
	return s

## The recorded variations of a sound (empty if it has none or the files are missing).
static func recordings(name: StringName) -> Array:
	if _rec.has(name):
		return _rec[name]
	var out: Array = []
	if RECORDED.has(name):
		for i in int(RECORDED[name]):
			var st = load(AUDIO_DIR + "%s_%02d.ogg" % [name, i + 1])
			if st != null:
				out.append(st)
	elif RECORDED_LOOPS.has(name):
		var lp = load(AUDIO_DIR + "loop_%s.ogg" % name)
		if lp != null:
			lp.loop = true
			out.append(lp)
	_rec[name] = out
	return out

static func is_recorded(name: StringName) -> bool:
	return not recordings(name).is_empty()

static func clear_cache() -> void:
	_cache.clear()
	_rec.clear()

# ------------------------------------------------------------------ recipes
static func _build(name: StringName) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(name))
	match name:
		&"thud":
			return _wav(_one_shot(0.22, func(t: float, n: float) -> float:
				return n * exp(-t * 30.0) * 0.7 + sin(TAU * 92.0 * t) * exp(-t * 20.0) * 0.8, rng, 0.07), false)
		&"knock":
			return _wav(_one_shot(0.14, func(t: float, n: float) -> float:
				return sin(TAU * 520.0 * t) * exp(-t * 42.0) * 0.55 + sin(TAU * 910.0 * t) * exp(-t * 60.0) * 0.3 + n * exp(-t * 110.0) * 0.5, rng, 0.4), false)
		&"clack":
			return _wav(_one_shot(0.2, func(t: float, n: float) -> float:
				return n * exp(-t * 150.0) * 0.7 + sin(TAU * 1800.0 * t) * exp(-t * 32.0) * 0.45 + sin(TAU * 430.0 * t) * exp(-t * 40.0) * 0.5, rng, 0.9), false)
		&"tink":
			return _wav(_one_shot(0.28, func(t: float, _n: float) -> float:
				return sin(TAU * 3100.0 * t) * exp(-t * 26.0) * 0.6 + sin(TAU * 4700.0 * t) * exp(-t * 38.0) * 0.35 + sin(TAU * 1250.0 * t) * exp(-t * 18.0) * 0.3, rng, 0.0), false)
		&"clang":
			return _wav(_one_shot(0.6, func(t: float, n: float) -> float:
				return (sin(TAU * 410.0 * t) * exp(-t * 8.0) + sin(TAU * 1130.0 * t) * exp(-t * 11.0) * 0.7 \
					+ sin(TAU * 1820.0 * t) * exp(-t * 15.0) * 0.5 + sin(TAU * 2630.0 * t) * exp(-t * 19.0) * 0.4) * 0.45 + n * exp(-t * 90.0) * 0.4, rng, 0.8), false)
		&"click":
			return _wav(_one_shot(0.045, func(t: float, n: float) -> float:
				return sin(TAU * 1400.0 * t) * exp(-t * 120.0) * 0.6 + n * exp(-t * 200.0) * 0.3, rng, 0.9), false)
		&"pop":
			return _wav(_one_shot(0.16, func(t: float, _n: float) -> float:
				return sin(TAU * (300.0 * t + 1200.0 * t * t)) * exp(-t * 16.0) * 0.8, rng, 0.0), false)
		&"snap":
			return _wav(_one_shot(0.18, func(t: float, n: float) -> float:
				return n * exp(-t * 55.0) * 0.8 + sin(TAU * 230.0 * t) * exp(-t * 28.0) * 0.6, rng, 0.85), false)
		&"beep":
			return _wav(_one_shot(0.14, func(t: float, _n: float) -> float:
				return sin(TAU * 880.0 * t) * minf(t * 400.0, 1.0) * minf((0.14 - t) * 200.0, 1.0) * 0.7, rng, 0.0), false)
		&"creak":   # stressed timber and nails: stick-slip groaning, a low tone that wobbles
			return _wav(_one_shot(0.55, func(t: float, n: float) -> float:
				var slip := pow(maxf(sin(TAU * 21.0 * t + 1.7 * sin(TAU * 3.0 * t)), 0.0), 2.0)
				return (sin(TAU * (118.0 + 40.0 * sin(TAU * 5.0 * t)) * t) * 0.45 + n * 0.5) * slip * exp(-t * 3.5) * 0.9, rng, 0.35), false)
		&"clunk":
			return _wav(_one_shot(0.24, func(t: float, n: float) -> float:
				return sin(TAU * 260.0 * t) * exp(-t * 24.0) * 0.7 + sin(TAU * 130.0 * t) * exp(-t * 20.0) * 0.5 + n * exp(-t * 90.0) * 0.35, rng, 0.6), false)
		&"thwack":   # nail gun: a sharp crack over a low thump
			return _wav(_one_shot(0.2, func(t: float, n: float) -> float:
				return n * exp(-t * 70.0) * 0.9 + sin(TAU * 140.0 * t) * exp(-t * 35.0) * 0.8 + sin(TAU * 1500.0 * t) * exp(-t * 60.0) * 0.3, rng, 0.8), false)
		&"grind":   # angle grinder: 1200 Hz whine over bright noise
			return _wav(_loop(11025, rng, func(t: float, n: float) -> float:
				var v := 0.0
				for h in range(1, 4):
					v += sin(TAU * 1200.0 * h * t) / float(h)
				return v * 0.25 + n * 0.5, 0.8), true)
		&"sand":   # orbital sander: 90 Hz buzz and soft hiss
			return _wav(_loop(11025, rng, func(t: float, n: float) -> float:
				return sin(TAU * 90.0 * t) * 0.3 + sin(TAU * 180.0 * t) * 0.12 + n * 0.45, 0.25), true)
		&"router":   # router: 500 Hz whine
			return _wav(_loop(11025, rng, func(t: float, n: float) -> float:
				var v := 0.0
				for h in range(1, 5):
					v += sin(TAU * 500.0 * h * t) / float(h)
				return v * 0.3 + n * 0.2, 0.5), true)
		&"saw":   # 0.4 s of rasp with a 5 Hz stroke rhythm
			return _wav(_loop(8800, rng, func(t: float, n: float) -> float:
				return n * (0.55 + 0.45 * sin(TAU * 5.0 * t)) * 0.9, 0.55), true)
		&"drill":   # 220 Hz buzzing motor, 110 whole cycles in 0.5 s
			return _wav(_loop(11025, rng, func(t: float, n: float) -> float:
				var v := 0.0
				for h in range(1, 9):
					v += sin(TAU * 220.0 * h * t) / float(h)
				return v * 0.35 + n * 0.12, 0.2), true)
		&"circ":   # 300 Hz whine plus blade noise
			return _wav(_loop(11025, rng, func(t: float, n: float) -> float:
				var v := 0.0
				for h in range(1, 6):
					v += sin(TAU * 300.0 * h * t) / float(h)
				return v * 0.3 + n * 0.45, 0.6), true)
		&"jig":   # 100 Hz reciprocating buzz
			return _wav(_loop(11025, rng, func(t: float, n: float) -> float:
				var v := 0.0
				for h in range(1, 12):
					v += sin(TAU * 100.0 * h * t) / float(h)
				return v * 0.32 + n * 0.2, 0.45), true)
	return null

# ------------------------------------------------------------------ synthesis helpers
## Samples of `seconds`, f(t, noise) per sample; noise is low-passed by `brightness` (0 = none ... 1 = white).
static func _one_shot(seconds: float, f: Callable, rng: RandomNumberGenerator, brightness: float) -> PackedFloat32Array:
	var count := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var lp := 0.0
	var alpha := clampf(brightness, 0.02, 1.0)
	for i in count:
		var white := rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * alpha
		out[i] = f.call(float(i) / RATE, lp)
	return _normalise(out, 0.8)

## A loop of exactly `count` samples (whole cycles of the tones inside f), noise coloured by `brightness`.
## The first samples are cross-faded with the `xf` samples that would follow the end, so the join is inaudible.
static func _loop(count: int, rng: RandomNumberGenerator, f: Callable, brightness: float) -> PackedFloat32Array:
	var xf := 400
	var raw := PackedFloat32Array()
	raw.resize(count + xf)
	var lp := 0.0
	var alpha := clampf(brightness, 0.02, 1.0)
	for i in count + xf:
		var white := rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * alpha
		raw[i] = f.call(float(i) / RATE, lp)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		out[i] = raw[i]
	for i in xf:
		out[i] = lerpf(raw[count + i], raw[i], float(i) / xf)
	return _normalise(out, 0.7)

static func _normalise(a: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var m := 0.0001
	for v in a:
		m = maxf(m, absf(v))
	var g := peak / m
	for i in a.size():
		a[i] = clampf(a[i] * g, -1.0, 1.0)
	return a

static func _wav(samples: PackedFloat32Array, looped: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if looped:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w
