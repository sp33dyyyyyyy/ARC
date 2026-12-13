extends Node
## Audio: buses, pooled 3D/2D players and a procedural sound bank.
## Every sound is synthesised at runtime (no audio files are needed), and the
## results are cached. Drop .ogg/.wav files into res://assets/audio/<name>.ogg
## to override any generated sound with a recorded one.

const RATE := 22050
const VOICE_RATE := 16000

var _bank: Dictionary = {}          # name -> Array[AudioStream] (variants)
var _voice_cache: Dictionary = {}   # key -> {stream, env, dur}
var _pool3d: Array[AudioStreamPlayer3D] = []
var _pool2d: Array[AudioStreamPlayer] = []
var _i3 := 0
var _i2 := 0
var _root3d: Node3D
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 1234
	for bus in ["SFX", "Weapons", "Voices", "Ambient", "UI", "Medical"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus)
			AudioServer.set_bus_send(idx, "Master")
	# A small reverb on SFX/Weapons makes the concrete facility sound like a room.
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.55
	rv.damping = 0.6
	rv.wet = 0.12
	rv.dry = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Weapons"), rv)
	var rv2 := AudioEffectReverb.new()
	rv2.room_size = 0.5
	rv2.damping = 0.6
	rv2.wet = 0.08
	rv2.dry = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("SFX"), rv2)
	var lim := AudioEffectLimiter.new()
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Master"), lim)
	_root3d = Node3D.new()
	_root3d.name = "Audio3D"
	add_child(_root3d)
	for i in 24:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 6.0
		p.max_distance = 70.0
		p.attenuation_filter_cutoff_hz = 6000.0
		_root3d.add_child(p)
		_pool3d.append(p)
	for i in 8:
		var p2 := AudioStreamPlayer.new()
		add_child(p2)
		_pool2d.append(p2)
	Settings.apply_audio()

# ------------------------------------------------------------------ playback

func play3d(name: String, pos: Vector3, vol_db: float = 0.0, pitch: float = 1.0, bus: String = "SFX") -> AudioStreamPlayer3D:
	var s := get_stream(name)
	if s == null:
		return null
	var p := _pool3d[_i3]
	_i3 = (_i3 + 1) % _pool3d.size()
	p.stop()
	p.stream = s
	p.bus = bus
	p.volume_db = vol_db
	p.pitch_scale = pitch * _rng.randf_range(0.94, 1.06)
	p.global_position = pos
	p.play()
	return p

func play2d(name: String, vol_db: float = 0.0, pitch: float = 1.0, bus: String = "UI") -> void:
	var s := get_stream(name)
	if s == null:
		return
	var p := _pool2d[_i2]
	_i2 = (_i2 + 1) % _pool2d.size()
	p.stream = s
	p.bus = bus
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()

func get_stream(name: String) -> AudioStream:
	if not _bank.has(name):
		var override_path := "res://assets/audio/%s.ogg" % name
		if ResourceLoader.exists(override_path):
			_bank[name] = [load(override_path)]
		else:
			_bank[name] = _generate(name)
	var arr: Array = _bank[name]
	if arr.is_empty():
		return null
	return arr[_rng.randi() % arr.size()]

## Bullet strike on a surface: a sharper, shorter sound than a dropped object, with a
## ricochet whine on metal about half of the time.
func bullet_impact(surface: String, pos: Vector3) -> void:
	var nm := ""
	match surface:
		"metal":
			nm = "bullet_metal"
		"wood":
			nm = "bullet_wood"
		"concrete":
			nm = "bullet_concrete"
		"flesh":
			nm = "bullet_flesh"
	if nm != "":
		play3d(nm, pos, -2.0, 1.0, "Weapons")

## A bone breaking: a sharp crack for a hairline or partial break, a double snap for the rest.
func bone_break(pos: Vector3, ftype: String) -> void:
	var heavy := ftype in ["complete", "spiral", "comminuted", "compression"]
	play3d("bone_snap" if heavy else "bone_crack", pos, 2.0 if heavy else -1.0, 1.0, "Voices")

## A body (or limb) landing, scaled by the speed change.
func body_impact(pos: Vector3, dv: float) -> void:
	if dv < 3.0:
		return
	var vol := clampf(linear_to_db(clampf(dv / 12.0, 0.08, 1.0)), -22.0, 3.0)
	play3d("body_flop" if dv > 9.0 else "body_thud", pos, vol, clampf(1.2 - dv * 0.03, 0.8, 1.15))

## Impact sound for a surface type, scaled by impact speed.
func impact(surface: String, pos: Vector3, speed: float) -> void:
	if speed < 0.8:
		return
	var vol := clampf(linear_to_db(clampf(speed / 9.0, 0.05, 1.0)), -26.0, 2.0)
	var nm := "impact_" + surface
	if not ["concrete", "metal", "wood", "glass", "flesh", "plastic", "grass"].has(surface):
		nm = "impact_concrete"
	play3d(nm, pos, vol, clampf(1.25 - speed * 0.03, 0.75, 1.2))

# ------------------------------------------------------------------ synthesis helpers

func _wav(samples: PackedFloat32Array, rate: int = RATE, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w

func _buf(dur: float, rate: int = RATE) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(dur * rate))
	return b

## Filtered noise burst. lp/hp are one-pole coefficients (0..1, higher = brighter).
func _noise(b: PackedFloat32Array, start: float, dur: float, amp: float, decay: float, lp: float, hp: float, rate: int = RATE) -> void:
	var s0 := int(start * rate)
	var n := int(dur * rate)
	var l := 0.0
	var h := 0.0
	var prev := 0.0
	for i in n:
		var idx := s0 + i
		if idx >= b.size():
			break
		var t := float(i) / rate
		var x := _rng.randf_range(-1.0, 1.0)
		l += (x - l) * lp
		h = hp * (h + l - prev)
		prev = l
		var y := (h if hp > 0.0 else l)
		b[idx] += y * amp * exp(-t * decay)

## Decaying sine partials (ringing metal, wood knocks, thumps).
func _tone(b: PackedFloat32Array, start: float, freqs: Array, decays: Array, amps: Array, sweep: float = 0.0, rate: int = RATE) -> void:
	var s0 := int(start * rate)
	for k in freqs.size():
		var f: float = freqs[k]
		var d: float = decays[k]
		var a: float = amps[k]
		var ph := 0.0
		var n := mini(b.size() - s0, int(rate * 6.0 / d))
		for i in n:
			var t := float(i) / rate
			ph += TAU * f * (1.0 + sweep * exp(-t * 25.0)) / rate
			b[s0 + i] += sin(ph) * a * exp(-t * d)

func _norm(b: PackedFloat32Array, peak: float = 0.9) -> PackedFloat32Array:
	var m := 0.0001
	for v in b:
		m = maxf(m, absf(v))
	var k := peak / m
	for i in b.size():
		b[i] *= k
	# fade the last samples to avoid clicks
	var fade := mini(200, b.size())
	for i in fade:
		b[b.size() - 1 - i] *= float(i) / fade
	return b

func _variants(count: int, maker: Callable) -> Array:
	var out: Array = []
	for i in count:
		out.append(_wav(maker.call(i)))
	return out

# ------------------------------------------------------------------ sound bank

func _generate(name: String) -> Array:
	match name:
		"gunshot":
			return _variants(3, func(_i):
				var b := _buf(0.9)
				_noise(b, 0.0, 0.9, 1.0, 9.0, 0.9, 0.0)
				_noise(b, 0.0, 0.08, 1.4, 40.0, 1.0, 0.6)
				_tone(b, 0.0, [62.0, 110.0], [14.0, 22.0], [1.2, 0.6], 1.5)
				_noise(b, 0.05, 0.85, 0.25, 4.0, 0.15, 0.0)
				return _norm(b, 0.98))
		"shot_suppressed":
			# a muffled cough: the gas is trapped, so only a dull thump and the mechanical clack remain
			return _variants(3, func(_i):
				var b := _buf(0.4)
				_noise(b, 0.0, 0.3, 0.6, 22.0, 0.25, 0.0)
				_tone(b, 0.0, [70.0], [30.0], [0.8], 0.8)
				_noise(b, 0.01, 0.05, 0.25, 70.0, 0.9, 0.5)
				return _norm(b, 0.55))
		"explosion":
			return _variants(2, func(_i):
				var b := _buf(2.6)
				_noise(b, 0.0, 2.6, 1.0, 2.6, 0.18, 0.0)
				_noise(b, 0.0, 0.12, 1.6, 30.0, 0.9, 0.3)
				_tone(b, 0.0, [38.0, 62.0, 95.0], [3.2, 4.5, 7.0], [1.6, 1.0, 0.6], 1.8)
				_noise(b, 0.3, 1.8, 0.3, 3.0, 0.05, 0.0)
				return _norm(b, 1.0))
		"grenade_pin":
			return _variants(2, func(_i):
				var b := _buf(0.25)
				_tone(b, 0.0, [2400.0, 3300.0], [40.0, 55.0], [0.5, 0.3])
				_noise(b, 0.0, 0.04, 0.6, 90.0, 0.8, 0.6)
				return _norm(b, 0.7))
		"smoke_hiss":
			return _variants(2, func(_i):
				var b := _buf(2.2)
				_noise(b, 0.0, 2.2, 0.6, 1.4, 0.55, 0.0)
				_noise(b, 0.0, 0.2, 0.8, 12.0, 0.9, 0.4)
				return _norm(b, 0.6))
		"shot_revolver":
			return _variants(3, func(_i):
				var b := _buf(1.1)
				_noise(b, 0.0, 1.1, 1.0, 7.0, 0.8, 0.0)
				_noise(b, 0.0, 0.1, 1.5, 32.0, 1.0, 0.5)
				_tone(b, 0.0, [48.0, 90.0], [11.0, 18.0], [1.4, 0.7], 1.6)
				_noise(b, 0.06, 1.0, 0.3, 3.0, 0.12, 0.0)
				return _norm(b, 1.0))
		"shot_smg":
			return _variants(4, func(_i):
				var b := _buf(0.45)
				_noise(b, 0.0, 0.45, 0.9, 14.0, 0.95, 0.1)
				_noise(b, 0.0, 0.05, 1.3, 60.0, 1.0, 0.7)
				_tone(b, 0.0, [95.0, 160.0], [26.0, 34.0], [1.0, 0.5], 1.2)
				return _norm(b, 0.9))
		"shot_shotgun":
			return _variants(3, func(_i):
				var b := _buf(1.3)
				_noise(b, 0.0, 1.3, 1.1, 6.0, 0.7, 0.0)
				_noise(b, 0.0, 0.14, 1.5, 24.0, 1.0, 0.3)
				_tone(b, 0.0, [38.0, 70.0, 110.0], [9.0, 14.0, 20.0], [1.6, 0.9, 0.5], 1.8)
				_noise(b, 0.08, 1.1, 0.35, 2.6, 0.1, 0.0)
				return _norm(b, 1.0))
		"shot_rifle":
			return _variants(3, func(_i):
				var b := _buf(1.0)
				_noise(b, 0.0, 1.0, 1.0, 8.0, 0.95, 0.15)
				_noise(b, 0.0, 0.06, 1.5, 55.0, 1.0, 0.75)
				_tone(b, 0.0, [70.0, 130.0], [16.0, 24.0], [1.2, 0.5], 1.4)
				_noise(b, 0.04, 0.9, 0.28, 3.6, 0.18, 0.0)
				return _norm(b, 1.0))
		"shot_sniper":
			return _variants(2, func(_i):
				var b := _buf(2.0)
				_noise(b, 0.0, 2.0, 1.1, 4.5, 0.85, 0.05)
				_noise(b, 0.0, 0.08, 1.6, 30.0, 1.0, 0.6)
				_tone(b, 0.0, [34.0, 60.0, 95.0], [7.0, 10.0, 16.0], [1.7, 1.0, 0.5], 2.0)
				_noise(b, 0.1, 1.8, 0.4, 2.0, 0.08, 0.0)
				return _norm(b, 1.0))
		"bone_crack":
			return _variants(3, func(i):
				var b := _buf(0.3)
				_noise(b, 0.0, 0.02, 1.4, 260.0, 1.0, 0.8)
				_tone(b, 0.0, [1700.0 + i * 260.0, 3100.0 + i * 180.0], [150.0, 190.0], [0.5, 0.3])
				_tone(b, 0.0, [95.0 + i * 8.0], [30.0], [0.8])
				_noise(b, 0.01, 0.2, 0.25, 22.0, 0.15, 0.0)
				return _norm(b, 0.85))
		"bone_snap":
			return _variants(3, func(i):
				var b := _buf(0.5)
				_noise(b, 0.0, 0.025, 1.5, 220.0, 1.0, 0.8)
				_noise(b, 0.028 + i * 0.004, 0.02, 1.1, 260.0, 1.0, 0.85)
				_tone(b, 0.0, [1300.0 + i * 200.0, 2500.0, 4100.0], [110.0, 150.0, 200.0], [0.5, 0.4, 0.25])
				_tone(b, 0.0, [70.0 + i * 6.0, 140.0], [16.0, 28.0], [1.0, 0.5])
				_noise(b, 0.02, 0.35, 0.3, 12.0, 0.12, 0.0)
				return _norm(b, 0.95))
		"body_thud":
			return _variants(4, func(i):
				var b := _buf(0.45)
				_tone(b, 0.0, [52.0 + i * 5.0, 105.0 + i * 8.0], [16.0, 26.0], [1.0, 0.5], 0.8)
				_noise(b, 0.0, 0.18, 0.55, 22.0, 0.1, 0.0)
				_noise(b, 0.03, 0.25, 0.14, 14.0, 0.5, 0.25)
				return _norm(b, 0.9))
		"body_flop":
			return _variants(3, func(i):
				var b := _buf(0.7)
				_tone(b, 0.0, [48.0 + i * 4.0, 95.0], [14.0, 22.0], [1.0, 0.45], 0.8)
				_noise(b, 0.0, 0.2, 0.6, 20.0, 0.1, 0.0)
				_tone(b, 0.16, [58.0 + i * 4.0], [18.0], [0.55])
				_noise(b, 0.16, 0.14, 0.35, 24.0, 0.1, 0.0)
				_noise(b, 0.05, 0.5, 0.1, 7.0, 0.5, 0.25)
				return _norm(b, 0.9))
		"bullet_flesh":
			return _variants(4, func(i):
				var b := _buf(0.25)
				_noise(b, 0.0, 0.015, 1.0, 200.0, 0.9, 0.5)
				_tone(b, 0.0, [80.0 + i * 7.0, 170.0], [30.0, 50.0], [1.0, 0.4], 0.9)
				_noise(b, 0.005, 0.2, 0.55, 30.0, 0.13, 0.0)
				return _norm(b, 0.8))
		"bullet_metal":
			return _variants(3, func(i):
				var b := _buf(1.0)
				var f: float = 1500.0 + i * 220.0
				_noise(b, 0.0, 0.012, 1.3, 260.0, 1.0, 0.7)
				_tone(b, 0.0, [f, f * 1.51, f * 2.4], [30.0, 40.0, 55.0], [0.5, 0.35, 0.2])
				_tone(b, 0.01, [2200.0 + i * 300.0], [7.0], [0.25], -0.5)
				_tone(b, 0.0, [240.0], [30.0], [0.5])
				return _norm(b, 0.85))
		"bullet_concrete":
			return _variants(3, func(i):
				var b := _buf(0.4)
				_noise(b, 0.0, 0.02, 1.3, 200.0, 1.0, 0.6)
				_tone(b, 0.0, [130.0 + i * 14.0], [28.0], [0.7])
				for k in 5:
					_noise(b, _rng.randf_range(0.02, 0.2), 0.02, _rng.randf_range(0.15, 0.4), 150.0, 0.9, 0.5)
				return _norm(b, 0.85))
		"bullet_wood":
			return _variants(3, func(i):
				var b := _buf(0.35)
				_noise(b, 0.0, 0.015, 1.0, 180.0, 0.9, 0.4)
				_tone(b, 0.0, [320.0 + i * 30.0, 740.0 + i * 40.0], [34.0, 50.0], [0.8, 0.4])
				for k in 4:
					_noise(b, _rng.randf_range(0.01, 0.15), 0.015, _rng.randf_range(0.1, 0.3), 160.0, 0.8, 0.3)
				return _norm(b, 0.8))
		"wound_squelch":
			return _variants(3, func(i):
				var b := _buf(0.3)
				_tone(b, 0.0, [170.0 + i * 25.0, 260.0], [16.0, 24.0], [0.5, 0.3], 1.4)
				_noise(b, 0.0, 0.25, 0.6, 14.0, 0.12 + i * 0.03, 0.0)
				return _norm(b, 0.5))
		"dry_fire":
			return _variants(1, func(_i):
				var b := _buf(0.12)
				_noise(b, 0.0, 0.05, 0.8, 120.0, 1.0, 0.7)
				_tone(b, 0.0, [2400.0, 3700.0], [90.0, 110.0], [0.4, 0.3])
				return _norm(b, 0.5))
		"mag_out":
			return _variants(1, func(_i):
				var b := _buf(0.35)
				_noise(b, 0.0, 0.06, 0.8, 80.0, 0.9, 0.5)
				_tone(b, 0.0, [1700.0, 2600.0], [40.0, 60.0], [0.3, 0.2])
				_noise(b, 0.18, 0.1, 0.4, 60.0, 0.5, 0.2)
				return _norm(b, 0.6))
		"mag_in":
			return _variants(1, func(_i):
				var b := _buf(0.3)
				_noise(b, 0.0, 0.05, 1.0, 90.0, 0.95, 0.5)
				_tone(b, 0.0, [1300.0, 2100.0, 3300.0], [50.0, 60.0, 80.0], [0.4, 0.3, 0.2])
				return _norm(b, 0.7))
		"slide":
			return _variants(1, func(_i):
				var b := _buf(0.4)
				_noise(b, 0.0, 0.12, 0.5, 20.0, 0.7, 0.4)
				_noise(b, 0.16, 0.05, 1.0, 90.0, 1.0, 0.6)
				_tone(b, 0.16, [1900.0, 3100.0], [45.0, 60.0], [0.4, 0.3])
				return _norm(b, 0.7))
		"casing":
			return _variants(3, func(i):
				var b := _buf(0.35)
				_tone(b, 0.0, [4200.0 + i * 300.0, 6100.0 + i * 200.0], [18.0, 24.0], [0.5, 0.3])
				_tone(b, 0.09, [4300.0 + i * 250.0], [30.0], [0.2])
				return _norm(b, 0.35))
		"door_slide":
			return _variants(2, func(i):
				var b := _buf(0.7)
				_noise(b, 0.0, 0.7, 0.5, 2.5, 0.12, 0.0)
				_tone(b, 0.0, [55.0 + i * 6.0, 110.0], [3.0, 4.0], [0.5, 0.25])
				_noise(b, 0.0, 0.06, 0.6, 40.0, 0.6, 0.2)
				return _norm(b, 0.6))
		"swing":
			return _variants(3, func(i):
				var b := _buf(0.35)
				var n := b.size()
				var l := 0.0
				for k in n:
					var t := float(k) / n
					var env := sin(PI * t)
					var cut: float = 0.05 + 0.3 * env + i * 0.03
					l += (_rng.randf_range(-1.0, 1.0) - l) * cut
					b[k] = l * env
				return _norm(b, 0.55))
		"stab":
			return _variants(3, func(_i):
				var b := _buf(0.3)
				_noise(b, 0.0, 0.3, 1.0, 22.0, 0.25, 0.0)
				_tone(b, 0.0, [140.0], [30.0], [0.6])
				return _norm(b, 0.7))
		"bat_hit":
			return _variants(3, func(i):
				var b := _buf(0.5)
				_tone(b, 0.0, [180.0 + i * 12.0, 420.0, 900.0], [16.0, 26.0, 40.0], [1.0, 0.5, 0.25])
				_noise(b, 0.0, 0.1, 0.9, 50.0, 0.6, 0.1)
				return _norm(b, 0.9))
		"impact_concrete":
			return _variants(4, func(i):
				var b := _buf(0.4)
				_noise(b, 0.0, 0.4, 1.0, 24.0 + i * 3.0, 0.35, 0.0)
				_tone(b, 0.0, [90.0 + i * 10.0], [28.0], [0.7])
				return _norm(b, 0.8))
		"impact_metal":
			return _variants(4, func(i):
				var b := _buf(1.4)
				var f: float = 380.0 + i * 70.0
				_tone(b, 0.0, [f, f * 2.76, f * 5.4, f * 8.9], [3.0, 4.5, 7.0, 10.0], [0.6, 0.4, 0.25, 0.15])
				_noise(b, 0.0, 0.05, 0.6, 70.0, 0.9, 0.3)
				return _norm(b, 0.8))
		"impact_wood":
			return _variants(4, func(i):
				var b := _buf(0.35)
				_tone(b, 0.0, [220.0 + i * 25.0, 610.0 + i * 30.0], [22.0, 35.0], [0.8, 0.4])
				_noise(b, 0.0, 0.08, 0.6, 60.0, 0.5, 0.1)
				return _norm(b, 0.8))
		"impact_plastic":
			return _variants(3, func(i):
				var b := _buf(0.25)
				_tone(b, 0.0, [700.0 + i * 60.0, 1500.0], [40.0, 55.0], [0.6, 0.3])
				_noise(b, 0.0, 0.05, 0.6, 80.0, 0.8, 0.2)
				return _norm(b, 0.6))
		"impact_glass":
			return _variants(3, func(i):
				var b := _buf(0.5)
				_tone(b, 0.0, [2300.0 + i * 200.0, 3900.0, 5600.0], [12.0, 16.0, 20.0], [0.5, 0.35, 0.25])
				_noise(b, 0.0, 0.04, 0.5, 90.0, 1.0, 0.5)
				return _norm(b, 0.6))
		"impact_flesh":
			return _variants(4, func(i):
				var b := _buf(0.3)
				_tone(b, 0.0, [70.0 + i * 8.0, 140.0], [22.0, 30.0], [1.0, 0.4])
				_noise(b, 0.0, 0.25, 0.5, 24.0, 0.12, 0.0)
				return _norm(b, 0.8))
		"impact_grass":
			return _variants(2, func(_i):
				var b := _buf(0.3)
				_noise(b, 0.0, 0.3, 1.0, 20.0, 0.2, 0.0)
				return _norm(b, 0.5))
		"glass_break":
			return _variants(2, func(_i):
				var b := _buf(1.6)
				_noise(b, 0.0, 0.25, 0.8, 14.0, 1.0, 0.5)
				for k in 26:
					var st := _rng.randf_range(0.0, 1.1)
					var f := _rng.randf_range(2200.0, 7200.0)
					_tone(b, st, [f, f * 1.6], [_rng.randf_range(14.0, 30.0), 30.0], [_rng.randf_range(0.1, 0.35), 0.1])
				return _norm(b, 0.85))
		"crate_break":
			return _variants(2, func(_i):
				var b := _buf(0.9)
				_noise(b, 0.0, 0.3, 1.0, 12.0, 0.4, 0.05)
				for k in 8:
					var st := _rng.randf_range(0.0, 0.5)
					_tone(b, st, [_rng.randf_range(180.0, 520.0)], [_rng.randf_range(18.0, 35.0)], [0.4])
				return _norm(b, 0.85))
		"step_concrete", "step_metal", "step_grass", "step_wood", "step_gravel":
			return _variants(4, func(i):
				var b := _buf(0.2)
				if name == "step_metal":
					_tone(b, 0.0, [520.0 + i * 40.0, 1340.0], [30.0, 45.0], [0.4, 0.2])
					_noise(b, 0.0, 0.08, 0.6, 50.0, 0.6, 0.2)
				elif name == "step_grass":
					_noise(b, 0.0, 0.2, 1.0, 25.0, 0.45, 0.2)
				elif name == "step_gravel":
					for k in 4:
						_noise(b, k * 0.03, 0.05, 0.8, 30.0, 0.7, 0.5)
				elif name == "step_wood":
					_tone(b, 0.0, [260.0 + i * 20.0], [40.0], [0.6])
					_noise(b, 0.0, 0.07, 0.5, 60.0, 0.4, 0.1)
				else:
					_noise(b, 0.0, 0.12, 1.0, 45.0 + i * 4.0, 0.3, 0.05)
					_tone(b, 0.0, [95.0], [45.0], [0.4])
				return _norm(b, 0.45))
		"inject":
			return _variants(1, func(_i):
				var b := _buf(0.6)
				_noise(b, 0.0, 0.05, 0.6, 80.0, 1.0, 0.6)
				_noise(b, 0.08, 0.45, 0.4, 4.0, 0.9, 0.7)
				return _norm(b, 0.5))
		"monitor_beep":
			return _variants(1, func(_i):
				var b := _buf(0.14)
				_tone(b, 0.0, [1000.0, 2000.0], [18.0, 30.0], [0.8, 0.12])
				return _norm(b, 0.5))
		"monitor_alarm":
			return _variants(1, func(_i):
				var b := _buf(0.7)
				for k in 3:
					_tone(b, k * 0.2, [880.0, 1760.0], [12.0, 20.0], [0.8, 0.15])
				return _norm(b, 0.55))
		"flatline":
			return _variants(1, func(_i):
				var b := _buf(1.6)
				_tone(b, 0.0, [1000.0], [0.4], [0.8])
				return _norm(b, 0.45))
		"defib_charge":
			return _variants(1, func(_i):
				var b := _buf(1.4)
				var ph := 0.0
				for i in b.size():
					var t := float(i) / RATE
					ph += TAU * (300.0 + 1300.0 * t / 1.4) / RATE
					b[i] = sin(ph) * 0.5 * minf(t * 20.0, 1.0)
				return _norm(b, 0.5))
		"defib_shock":
			return _variants(1, func(_i):
				var b := _buf(0.5)
				_noise(b, 0.0, 0.08, 1.0, 40.0, 1.0, 0.5)
				_tone(b, 0.0, [70.0, 140.0], [14.0, 20.0], [1.0, 0.5], 1.2)
				_noise(b, 0.04, 0.3, 0.3, 12.0, 0.3, 0.0)
				return _norm(b, 0.8))
		"xray_click":
			return _variants(1, func(_i):
				var b := _buf(0.7)
				_tone(b, 0.0, [120.0, 2400.0], [20.0, 80.0], [0.6, 0.3])
				_tone(b, 0.15, [3200.0], [8.0], [0.12])
				_noise(b, 0.1, 0.45, 0.25, 6.0, 0.5, 0.2)
				return _norm(b, 0.55))
		"velcro":
			return _variants(2, func(_i):
				var b := _buf(0.5)
				_noise(b, 0.0, 0.45, 0.8, 4.0, 0.6, 0.6)
				for k in 14:
					_noise(b, k * 0.03, 0.012, 0.8, 90.0, 0.9, 0.7)
				return _norm(b, 0.5))
		"cuff_pump":
			return _variants(1, func(_i):
				var b := _buf(1.8)
				for k in 6:
					_noise(b, k * 0.18, 0.1, 0.6, 20.0, 0.25, 0.0)
				_noise(b, 1.1, 0.7, 0.4, 3.0, 0.5, 0.4)
				return _norm(b, 0.5))
		"cloth":
			return _variants(3, func(_i):
				var b := _buf(0.35)
				_noise(b, 0.0, 0.3, 0.5, 9.0, 0.18, 0.0)
				return _norm(b, 0.28))
		"stethoscope":
			return _variants(1, func(_i):
				var b := _buf(1.2)
				for k in 2:
					_tone(b, k * 0.6, [55.0, 80.0], [14.0, 18.0], [0.7, 0.4])
					_tone(b, k * 0.6 + 0.22, [45.0, 70.0], [18.0, 22.0], [0.5, 0.25])
				return _norm(b, 0.5))
		"spray_hiss":
			return _variants(1, func(_i):
				var b := _buf(0.6)
				_noise(b, 0.0, 0.55, 0.5, 4.0, 0.7, 0.6)
				return _norm(b, 0.4))
		"bandage":
			return _variants(2, func(_i):
				var b := _buf(0.7)
				for k in 10:
					_noise(b, k * 0.06, 0.05, 0.7, 40.0, 0.7, 0.3)
				return _norm(b, 0.5))
		"medkit":
			return _variants(1, func(_i):
				var b := _buf(0.5)
				_tone(b, 0.0, [900.0, 1500.0], [40.0, 50.0], [0.5, 0.3])
				_tone(b, 0.18, [1100.0, 1800.0], [40.0, 50.0], [0.4, 0.2])
				_noise(b, 0.25, 0.25, 0.3, 10.0, 0.6, 0.3)
				return _norm(b, 0.5))
		"drip":
			return _variants(3, func(i):
				var b := _buf(0.12)
				_tone(b, 0.0, [600.0 + i * 120.0], [55.0], [0.5], 1.2)
				_noise(b, 0.0, 0.04, 0.3, 90.0, 0.3, 0.0)
				return _norm(b, 0.3))
		"splat":
			return _variants(3, func(_i):
				var b := _buf(0.25)
				_noise(b, 0.0, 0.25, 1.0, 26.0, 0.22, 0.02)
				return _norm(b, 0.45))
		"spawn":
			return _variants(1, func(_i):
				var b := _buf(0.25)
				_tone(b, 0.0, [440.0, 880.0], [18.0, 25.0], [0.4, 0.2], -0.3)
				return _norm(b, 0.4))
		"remove":
			return _variants(1, func(_i):
				var b := _buf(0.3)
				_noise(b, 0.0, 0.3, 0.8, 14.0, 0.5, 0.3)
				_tone(b, 0.0, [700.0], [20.0], [0.3], -0.5)
				return _norm(b, 0.45))
		"cpr_thump":
			return _variants(3, func(i):
				var b := _buf(0.22)
				_tone(b, 0.0, [62.0 + i * 6.0, 120.0], [18.0, 26.0], [1.0, 0.4])
				_noise(b, 0.0, 0.05, 0.7, 60.0, 0.8, 0.4)
				_noise(b, 0.0, 0.2, 0.15, 14.0, 0.5, 0.1)
				return _norm(b, 0.6))
		"ui_click":
			return _variants(1, func(_i):
				var b := _buf(0.06)
				_tone(b, 0.0, [1800.0], [80.0], [0.6])
				return _norm(b, 0.35))
		"punch":
			return _variants(3, func(i):
				var b := _buf(0.25)
				_tone(b, 0.0, [85.0 + i * 10.0], [28.0], [1.0])
				_noise(b, 0.0, 0.08, 0.8, 60.0, 0.5, 0.1)
				return _norm(b, 0.8))
		"ambient_hum":
			var b := _buf(4.0)
			_tone(b, 0.0, [50.0, 100.0, 150.0], [0.0001, 0.0001, 0.0001], [0.5, 0.25, 0.1])
			_noise(b, 0.0, 4.0, 0.15, 0.0, 0.05, 0.0)
			return [_wav(_norm(b, 0.25), RATE, true)]
		"ambient_wind":
			var b2 := _buf(5.0)
			var l := 0.0
			for k in b2.size():
				var t := float(k) / RATE
				l += (_rng.randf_range(-1.0, 1.0) - l) * (0.02 + 0.015 * sin(t * 1.3))
				b2[k] = l * (0.6 + 0.4 * sin(t * TAU / 5.0))
			return [_wav(_norm(b2, 0.3), RATE, true)]
		"breath_heavy":
			var b3 := _buf(1.6)
			_noise(b3, 0.0, 0.55, 0.9, 3.0, 0.3, 0.2)
			_noise(b3, 0.75, 0.7, 0.7, 3.5, 0.2, 0.2)
			return [_wav(_norm(b3, 0.35), RATE, true)]
	push_warning("Sfx: unknown sound " + name)
	return []

# ------------------------------------------------------------------ voices
## Formant-synthesised vocal lines. Produces speech-like rhythm and intonation
## from the text (one syllable per vowel group) with an amplitude envelope that
## drives the lip-sync. Subtitles carry the actual words.

const FORMANTS := {
	"a": [800.0, 1200.0, 2600.0], "e": [450.0, 1900.0, 2600.0], "i": [300.0, 2200.0, 3000.0],
	"o": [500.0, 900.0, 2500.0], "u": [350.0, 800.0, 2300.0], "y": [300.0, 2000.0, 2800.0],
}

func voice(text: String, base_f0: float, style: String, seed_v: int) -> Dictionary:
	var key := "%s|%d|%s|%d" % [text, int(base_f0), style, seed_v % 4]
	if _voice_cache.has(key):
		return _voice_cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	# Build syllables: [vowel, has_fricative, gap_after]
	var syl: Array = []
	var lower := text.to_lower()
	var i := 0
	var pending_fric := false
	while i < lower.length():
		var ch := lower[i]
		if FORMANTS.has(ch):
			var j := i
			while j < lower.length() and FORMANTS.has(lower[j]):
				j += 1
			var gap := 0.0
			if j < lower.length() and [" ", ",", ".", "!", "?"].has(lower[j]):
				gap = 0.05
				if [",", ".", "!", "?"].has(lower[j]):
					gap = 0.16
			syl.append([ch, pending_fric, gap])
			pending_fric = false
			i = j
		else:
			if "sfhzc".contains(ch):
				pending_fric = true
			i += 1
	if syl.is_empty():
		syl.append(["a", false, 0.0])
	var is_scream := style == "scream"
	var is_pain := style == "pain"
	var syl_len := 0.2 if is_pain else 0.13
	if is_scream:
		syl_len = 0.32
	var total := 0.0
	for s in syl:
		total += syl_len + (0.06 if s[1] else 0.0) + float(s[2])
	total += 0.15
	var n := int(total * VOICE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var env := PackedFloat32Array()
	env.resize(int(total * 30.0) + 2)
	var t0 := 0.0
	var phase := 0.0
	for si in syl.size():
		var s: Array = syl[si]
		var fr: Array = FORMANTS[s[0]]
		if s[1]:
			var fn := int(0.06 * VOICE_RATE)
			var hp := 0.0
			var prevx := 0.0
			for k in fn:
				var idx := int(t0 * VOICE_RATE) + k
				if idx >= n:
					break
				var x := rng.randf_range(-1.0, 1.0)
				hp = 0.6 * (hp + x - prevx)
				prevx = x
				out[idx] += hp * 0.12 * sin(PI * float(k) / fn)
			t0 += 0.06
		var syl_dur := syl_len * rng.randf_range(0.8, 1.25)
		var sn := int(syl_dur * VOICE_RATE)
		var progress := float(si) / maxf(1.0, float(syl.size() - 1))
		var f0 := base_f0
		match style:
			"plea":
				f0 *= 1.12 + 0.25 * progress
			"scream":
				f0 *= 2.1
			"pain":
				f0 *= 1.05
			"hostile":
				f0 *= 0.95
			"weak":
				f0 *= 0.88
		f0 *= rng.randf_range(0.95, 1.06)
		var co := []
		for k in 3:
			co.append(_bp_coefs(float(fr[k]) * (1.25 if base_f0 > 170.0 else 1.0), 6.0 + k * 3.0, VOICE_RATE))
		var st := [[0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0]]
		for k in sn:
			var idx2 := int(t0 * VOICE_RATE) + k
			if idx2 >= n:
				break
			var tt := float(k) / sn
			var pitch := f0
			if is_pain:
				pitch = f0 * (1.15 - 0.35 * tt)
			if is_scream or style == "plea":
				pitch *= 1.0 + 0.04 * sin(TAU * 6.0 * float(k) / VOICE_RATE)
			phase += pitch / VOICE_RATE
			if phase >= 1.0:
				phase -= 1.0
			var src := (2.0 * phase - 1.0) + rng.randf_range(-0.15, 0.15) * (0.6 if style == "weak" else 0.2)
			var y := 0.0
			for f in 3:
				var c: Array = co[f]
				var z: Array = st[f]
				var o: float = (c[0] * src + c[2] * z[1] - c[3] * z[2] - c[4] * z[3]) / c[5]
				z[1] = z[0]; z[0] = src
				z[3] = z[2]; z[2] = o
				y += o * (1.0 if f == 0 else 0.6 / f)
			var a := sin(PI * tt)
			a = pow(a, 0.6)
			out[idx2] += y * a
		t0 += syl_dur + float(s[2])
	_norm(out, 0.85 if not is_scream else 0.95)
	# envelope at 30 Hz for lip sync
	for e in env.size():
		var a0 := int(float(e) / 30.0 * VOICE_RATE)
		var a1 := mini(n, a0 + VOICE_RATE / 30)
		var m := 0.0
		for k in range(a0, a1, 8):
			m = maxf(m, absf(out[k]))
		env[e] = clampf(m * 1.6, 0.0, 1.0)
	var res := {"stream": _wav(out, VOICE_RATE), "env": env, "dur": total}
	_voice_cache[key] = res
	return res

## Biquad band-pass coefficients: [b0, b1(unused 0), b2, a1, a2, a0]
func _bp_coefs(f: float, q: float, rate: int) -> Array:
	var w0 := TAU * f / rate
	var alpha := sin(w0) / (2.0 * q)
	return [alpha, 0.0, -alpha, -2.0 * cos(w0), 1.0 - alpha, 1.0 + alpha]
