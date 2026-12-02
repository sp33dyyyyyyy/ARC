class_name Sfx
extends RefCounted
## Plays sounds in 3D from a small pool of voices (Quest budget: MAX_VOICES at once), plus helpers for
## tool motors that run while a trigger is held. Everything goes through the master "volume" setting.

const MAX_VOICES := 12
const MAX_DISTANCE := 30.0

static var _pool: Node
static var _voices: Array = []
static var _ui: AudioStreamPlayer
static var played := 0       # one-shots started (tests, stats)
static var stolen := 0       # voices taken over from a quieter/older sound

static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

static func _ensure_pool() -> bool:
	if is_instance_valid(_pool) and _pool.is_inside_tree():
		return true
	var tree := _tree()
	if tree == null or tree.root == null:
		return false
	_pool = Node.new()
	_pool.name = "SfxPool"
	tree.root.add_child(_pool)
	_voices.clear()
	for i in MAX_VOICES:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = MAX_DISTANCE
		p.unit_size = 4.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		_pool.add_child(p)
		_voices.append(p)
	_ui = AudioStreamPlayer.new()
	_pool.add_child(_ui)
	return true

## Plays `name` once at a world position. `volume` 0..1 (linear), `pitch` multiplies the playback speed.
static func play_at(name: StringName, pos: Vector3, volume := 1.0, pitch := 1.0) -> void:
	if volume <= 0.01 or not _ensure_pool():
		return
	var stream := SoundBank.get_stream(name)
	if stream == null:
		return
	var v := _free_voice()
	v.stream = stream
	v.global_position = pos
	v.volume_db = linear_to_db(clampf(volume, 0.0, 1.0))
	v.pitch_scale = clampf(pitch, 0.4, 2.5)
	v.play()
	played += 1

static func _free_voice() -> AudioStreamPlayer3D:
	var oldest: AudioStreamPlayer3D = _voices[0]
	var oldest_pos := -1.0
	for p in _voices:
		if not p.playing:
			return p
		var pos: float = p.get_playback_position()
		if pos > oldest_pos:
			oldest_pos = pos
			oldest = p
	stolen += 1
	oldest.stop()
	return oldest

## Non-positional interface sound.
static func ui(name: StringName, volume := 0.6) -> void:
	if not _ensure_pool():
		return
	var s := SoundBank.get_stream(name)
	if s == null:
		return
	_ui.stream = s
	_ui.volume_db = linear_to_db(volume)
	_ui.play()
	played += 1

## Collision sound for a body hitting something at `speed` m/s. `kind` is what the body is made of and `surface` what it
## landed on: "earth" (the ground: dull, nothing rings), "wood" (another timber), "metal", or "hard" (anything else).
## Timber: a light piece clicks and knocks, a heavy one drops with a slap and a low thud; on earth it just thuds.
static func impact(pos: Vector3, speed: float, mass: float, kind: StringName = &"wood", surface: StringName = &"") -> void:
	var loud := clampf(speed / 7.0, 0.0, 1.0)
	if loud < 0.08:
		return
	var heavy := clampf(mass / 40.0, 0.0, 1.0)
	var name: StringName = &"knock"
	var pitch := lerpf(1.25, 0.8, heavy)
	var vol := 0.25 + 0.75 * loud
	match kind:
		&"metal":
			name = &"clang"
			if surface == &"earth":
				name = &"clunk" if mass > 2.0 else &"clang"
				vol *= 0.8
		&"tool":
			name = &"clunk"
		&"brick":
			name = &"brick"
		&"soft":
			name = &"thud"
			vol *= 0.4
		_:
			if surface == &"earth":
				name = &"woodfall" if mass > 4.0 else &"thud"        # on the ground nothing rings: a slap and a thump
				pitch *= 0.9
				vol *= 0.85
			elif mass > 6.0:
				name = &"woodfall"
			elif mass > 2.5:
				name = &"thud" if randf() < 0.4 else &"woodhit"
			else:
				name = &"woodhit" if randf() < 0.65 else &"knock"
	play_at(name, pos, vol, pitch + randf_range(-0.05, 0.05))

## Something dragged or sliding along a surface: a scrape whose loudness and pitch follow its speed.
static func slide(pos: Vector3, speed: float, mass: float, kind: StringName = &"wood") -> void:
	var v := clampf(speed / 2.0, 0.0, 1.0)
	if v < 0.1:
		return
	var vol := (0.12 + 0.35 * v) * (0.6 + 0.4 * clampf(mass / 20.0, 0.0, 1.0))
	var pitch := lerpf(0.6, 1.1, v) * (0.85 if mass > 8.0 else 1.0)
	play_at(&"clang" if kind == &"metal" and v > 0.6 else &"scrape", pos, vol, pitch)

## A footstep on `surface` ("earth", "wood" or "stone").
static func step(pos: Vector3, surface: StringName = &"earth", volume := 0.35) -> void:
	var name: StringName = &"step_earth"
	match surface:
		&"wood":
			name = &"step_wood"
		&"stone":
			name = &"step_stone"
	play_at(name, pos, volume, randf_range(0.92, 1.08))


# ------------------------------------------------------------------ looping motors
## A looping player attached to `parent` (a tool). Silent until `drive` is called.
static func make_loop(parent: Node3D, name: StringName) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = SoundBank.get_stream(name)
	p.max_distance = MAX_DISTANCE
	p.unit_size = 4.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.volume_db = -80.0
	parent.add_child(p)
	return p

## Call every frame. Starts/stops the loop and follows `volume` (0..1) and `pitch`.
static func drive(p: AudioStreamPlayer3D, on: bool, volume: float, pitch: float) -> void:
	if p == null or not is_instance_valid(p):
		return
	if on:
		if not p.playing:
			p.play()
		p.volume_db = linear_to_db(clampf(volume, 0.02, 1.0))
		p.pitch_scale = clampf(pitch, 0.3, 3.0)
	elif p.playing:
		p.volume_db = move_toward(p.volume_db, -60.0, 2.0)
		if p.volume_db <= -55.0:
			p.stop()

static func apply_volume() -> void:
	var v := clampf(float(Settings.get_value("volume")), 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))
