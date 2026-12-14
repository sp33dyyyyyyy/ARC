class_name Facility
extends Node3D
## "Concrete Works": a large brutalist concrete sandbox, built from code.
##
##   Plaza        - huge open courtyard, spawn point, ziggurat, ramps, planters
##   Block A      - 3-storey concrete block with atrium, bridges, stairs, roof
##   Hall B       - experimentation hall: physics test area, catwalks, storage
##   West terrace - open yard above the sublevel, with breakable skylights
##   Sublevel     - underground experiment room, storage rooms and tunnels
##   Range        - shooting range with artificial targets and a canopy walkway
##   Skywalk      - elevated walkway linking Block A, Hall B and the range
##
## Geometry comes from MapBuilder (batched boxes with exact collision). This
## class owns the environment (sky, sun, time of day), the fixtures (lights,
## doors, targets), the default props and the audio/ambience zones.

const SPAWN := Vector3(0, 0.15, 22)

var builder: MapBuilder
var sun: DirectionalLight3D
var env: WorldEnvironment
var lights: Array[Dictionary] = []          # {"node": OmniLight3D, "base": float}
var tube_mat: StandardMaterial3D
var _default_props: Array = []              # [id, Transform3D]
var _light_level := 1.0
var _tod := 14.0
var _zone := "outdoor"
var _zone_t := 0.0
var _ambient_mult := 1.0
var _light_timer := 0.0
var _player_ref: Node3D

func build() -> void:
	name = "Facility"
	Game.spawn_point = SPAWN
	tube_mat = Mats.emissive(Color(0.95, 0.96, 1.0), 2.4).duplicate() as StandardMaterial3D
	_environment()
	builder = MapBuilder.new()
	builder.name = "Map"
	add_child(builder)
	var t0 := Time.get_ticks_msec()
	MapPlaza.build(builder, self)
	MapSublevel.build(builder, self)
	MapBlockA.build(builder, self)
	MapHallB.build(builder, self)
	MapRange.build(builder, self)
	MapMedical.build(builder, self)
	MapStreet.build(builder, self)
	builder.finish()
	print("Facility built in %d ms (%d lights)" % [Time.get_ticks_msec() - t0, lights.size()])
	Settings.changed.connect(_apply_quality)
	_tod = float(Settings.g("time_of_day", 14.0))
	_light_level = float(Settings.g("indoor_light", 1.0))
	set_light_level(_light_level)
	set_time_of_day(_tod)
	_apply_quality()

# ------------------------------------------------------------------ environment

func _environment() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var pm := PanoramaSkyMaterial.new()
	var hdr := load("res://assets/sky/overcast_courtyard_1k.hdr") as Texture2D
	pm.panorama = hdr
	sky.sky_material = pm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.0
	e.tonemap_white = 6.0
	e.glow_enabled = true
	e.glow_intensity = 0.5
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.1
	e.fog_enabled = true
	e.fog_light_color = Color(0.55, 0.57, 0.6)
	e.fog_density = 0.004
	e.adjustment_enabled = true
	e.adjustment_saturation = 0.82
	e.adjustment_contrast = 1.06
	env.environment = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_energy = 1.2
	sun.light_color = Color(1.0, 0.97, 0.92)
	sun.directional_shadow_max_distance = 55.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	add_child(sun)

## Time of day in hours (0-24). Sun moves, light colour and sky brightness follow.
func set_time_of_day(h: float) -> void:
	_tod = h
	var t := (h - 6.0) / 12.0                       # 0 at sunrise, 1 at sunset
	var elev := sin(clampf(t, 0.0, 1.0) * PI)       # 0..1
	var day := clampf(elev * 3.0, 0.0, 1.0)         # fades in quickly after sunrise
	sun.rotation_degrees = Vector3(-lerpf(4.0, 62.0, elev) if (h >= 5.5 and h <= 18.5) else -30.0, 35.0 + (h - 12.0) * 8.0, 0.0)
	var warm := Color(1.0, 0.74, 0.5)
	var noon := Color(1.0, 0.97, 0.92)
	var night := Color(0.45, 0.55, 0.85)
	if h >= 6.0 and h <= 18.0:
		sun.light_color = warm.lerp(noon, clampf(elev * 2.0, 0.0, 1.0))
		sun.light_energy = lerpf(0.15, 1.25, day)
	else:
		sun.light_color = night
		sun.light_energy = 0.12
	var e := env.environment
	e.background_energy_multiplier = lerpf(0.05, 1.0, day)
	e.ambient_light_energy = lerpf(0.18, 0.95, day)
	e.fog_light_color = Color(0.2, 0.22, 0.28).lerp(Color(0.58, 0.6, 0.63), day)
	_ambient_base = e.ambient_light_energy

var _ambient_base := 0.9

func set_sun_level(v: float) -> void:
	sun.light_energy *= v

func set_light_level(v: float) -> void:
	_light_level = v
	for l in lights:
		(l["node"] as OmniLight3D).light_energy = float(l["base"]) * v
	tube_mat.emission_energy_multiplier = 2.4 * clampf(v, 0.05, 2.0)

func get_light_level() -> float:
	return _light_level

func get_time_of_day() -> float:
	return _tod

func _apply_quality() -> void:
	var sh := int(Settings.g("shadows", 1))
	sun.shadow_enabled = sh > 0
	match sh:
		1:
			sun.directional_shadow_max_distance = 30.0
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		2:
			sun.directional_shadow_max_distance = 50.0
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		3:
			sun.directional_shadow_max_distance = 80.0
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	env.environment.glow_enabled = bool(Settings.g("bloom", false))
	env.environment.fog_enabled = bool(Settings.g("fog", true))
	if Vr.active:
		# Stereo output on the Quest: no post effects that are known to misbehave with the
		# multiview renderer (glow, colour-correction LUT) and no fog.
		env.environment.glow_enabled = false
		env.environment.fog_enabled = false
		env.environment.adjustment_enabled = false
	var ssz: int = [512, 1024, 2048, 4096][clampi(sh, 0, 3)]
	RenderingServer.directional_shadow_atlas_set_size(ssz, true)
	_refresh_lights(true)

# ------------------------------------------------------------------ fixtures

## Real point light (limited to the nearest few at runtime for mobile performance).
func add_light(pos: Vector3, range_m: float = 9.0, energy: float = 1.4, color: Color = Color(1.0, 0.96, 0.9)) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.omni_range = range_m
	l.omni_attenuation = 1.3
	l.light_energy = energy
	l.light_color = color
	l.light_specular = 0.4
	add_child(l)
	lights.append({"node": l, "base": energy})
	return l

## Ceiling fluorescent tube (emissive box) with an optional real light below it.
func tube(center: Vector3, length: float, along_x: bool = true, with_light: bool = true, range_m: float = 9.0, energy: float = 1.4) -> void:
	var size := Vector3(length, 0.07, 0.22) if along_x else Vector3(0.22, 0.07, length)
	builder.box(center, size, tube_mat, {"collide": false})
	builder.box(center + Vector3(0, 0.05, 0), size + Vector3(0.06, 0.03, 0.06), Mats.paint(Color(0.15, 0.16, 0.17), 0.5, 0.8), {"collide": false, "dirt": 0.0, "tint": 0.0})
	if with_light:
		add_light(center + Vector3(0, -0.9, 0), range_m, energy)

## Industrial cage/wall lamp from the CC0 model set, with a light.
func lamp_model(id: String, pos: Vector3, yaw_deg: float = 0.0, with_light: bool = true, range_m: float = 10.0, energy: float = 1.6, scale_f: float = 1.0) -> void:
	var m := ModelLib.make(id)
	if m:
		m.position = pos
		m.rotation_degrees = Vector3(0, yaw_deg, 0)
		m.scale = Vector3.ONE * scale_f
		add_child(m)
	if with_light:
		add_light(pos + Vector3(0, -0.4, 0), range_m, energy, Color(1.0, 0.93, 0.8))

func door(pos: Vector3, size: Vector3, kind: String = "slide", yaw_deg: float = 0.0) -> IndustrialDoor:
	var d := IndustrialDoor.create(size, kind, yaw_deg)
	d.position = pos
	add_child(d)
	return d

func target(kind: String, pos: Vector3, yaw_deg: float = 0.0) -> RangeTarget:
	var t := RangeTarget.create(kind)
	t.position = pos
	t.rotation_degrees = Vector3(0, yaw_deg, 0)
	add_child(t)
	return t

func sign_text(text: String, pos: Vector3, yaw_deg: float, size: int = 64, color: Color = Color(0.9, 0.9, 0.88)) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.008
	l.modulate = color
	l.outline_size = 0
	l.position = pos
	l.rotation_degrees = Vector3(0, yaw_deg, 0)
	l.double_sided = false
	l.shaded = false
	l.font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	add_child(l)

## Breakable skylight pane lying flat.
func skylight(center: Vector3, size_xz: Vector2) -> void:
	var win := GlassWindow.create(Vector3(size_xz.x, 0.04, size_xz.y))
	win.position = center
	add_child(win)
	var kerb := Mats.paint(Color(0.2, 0.21, 0.22), 0.5, 0.8)
	var h := 0.25
	builder.box(center + Vector3(0, h * 0.5, size_xz.y * 0.5 + 0.1), Vector3(size_xz.x + 0.4, h, 0.2), kerb, {"collide": false})
	builder.box(center + Vector3(0, h * 0.5, -size_xz.y * 0.5 - 0.1), Vector3(size_xz.x + 0.4, h, 0.2), kerb, {"collide": false})
	builder.box(center + Vector3(size_xz.x * 0.5 + 0.1, h * 0.5, 0), Vector3(0.2, h, size_xz.y), kerb, {"collide": false})
	builder.box(center + Vector3(-size_xz.x * 0.5 - 0.1, h * 0.5, 0), Vector3(0.2, h, size_xz.y), kerb, {"collide": false})

## Default furniture/props (re-created by "Reset environment").
func dp(id: String, x: float, y: float, z: float, yaw: float = 0.0) -> void:
	_default_props.append([id, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, y, z))])

# ------------------------------------------------------------------ zones / runtime

func zone_at(p: Vector3) -> String:
	var k := builder.interior_kind_at(p)
	return k if k != "" else "outdoor"

func _process(delta: float) -> void:
	var rd := Game.real_delta(delta)
	if Game.player == null:
		return
	_player_ref = Game.player
	_zone_t -= rd
	if _zone_t <= 0.0:
		_zone_t = 0.2
		_zone = zone_at(_player_ref.global_position + Vector3(0, 1.0, 0))
	# Ambient light dims indoors (no GI on mobile, so we fake the sky not reaching inside)
	var target := 1.0
	match _zone:
		"indoor": target = 0.38
		"hall": target = 0.5
		"tunnel": target = 0.2
	_ambient_mult = lerpf(_ambient_mult, target, clampf(rd * 3.0, 0.0, 1.0))
	env.environment.ambient_light_energy = _ambient_base * _ambient_mult
	env.environment.background_energy_multiplier = env.environment.background_energy_multiplier
	_light_timer -= rd
	if _light_timer <= 0.0:
		_light_timer = 0.3
		_refresh_lights(false)
	_update_reverb(rd)

var _reverb_wet := 0.1

func _update_reverb(rd: float) -> void:
	if not bool(Settings.g("reverb", true)):
		_set_reverb(0.0, 0.3)
		return
	var wet := 0.08
	var room := 0.45
	match _zone:
		"indoor": wet = 0.22; room = 0.5
		"hall": wet = 0.3; room = 0.8
		"tunnel": wet = 0.38; room = 0.9
	_reverb_wet = lerpf(_reverb_wet, wet, clampf(rd * 2.0, 0.0, 1.0))
	_set_reverb(_reverb_wet, room)

func _set_reverb(wet: float, room: float) -> void:
	for bus in ["Weapons", "SFX", "Voices"]:
		var idx := AudioServer.get_bus_index(bus)
		if idx < 0:
			continue
		for i in AudioServer.get_bus_effect_count(idx):
			var fx := AudioServer.get_bus_effect(idx, i)
			if fx is AudioEffectReverb:
				fx.wet = wet
				fx.room_size = room

var _lights_at := Vector3(1e9, 0, 0)
var _lights_max := -1

func _refresh_lights(force: bool) -> void:
	var maxn := int(Settings.g("max_lights", 4))
	var p := Game.player.global_position if Game.player else SPAWN
	# the nearest-lights choice only changes when the player has moved or the limit did
	if not force and maxn == _lights_max and p.distance_squared_to(_lights_at) < 0.64:
		return
	_lights_at = p
	_lights_max = maxn
	var sh3 := int(Settings.g("shadows", 1)) >= 3
	var arr: Array = []
	for l in lights:
		var n := l["node"] as OmniLight3D
		arr.append([n.global_position.distance_squared_to(p), n])
	arr.sort_custom(func(a, b): return a[0] < b[0])
	for i in arr.size():
		var n: OmniLight3D = arr[i][1]
		var on: bool = i < maxn and arr[i][0] < 40.0 * 40.0
		if n.visible != on:
			n.visible = on
		var want_shadow: bool = on and i < 1 and sh3
		if n.shadow_enabled != want_shadow:
			n.shadow_enabled = want_shadow

# ------------------------------------------------------------------ default furniture

func spawn_default_props() -> void:
	for d in _default_props:
		Game.spawn(d[0], d[1], false)
	# A few default NPCs so the world isn't empty on first launch
	Game.spawn("npc_neutral", Transform3D(Basis(Vector3.UP, PI), Vector3(-6.0, 0.05, 8.0)), false)
	Game.spawn("npc_passive", Transform3D(Basis(Vector3.UP, 0.4), Vector3(8.0, 0.05, 4.0)), false)
	Game.spawn("dummy", Transform3D(Basis(Vector3.UP, 0.0), Vector3(-10.0, 0.05, 40.0)), false)
	MapMedical.populate(self)

func reset_fixtures(respawn_defaults: bool = true) -> void:
	for w in get_tree().get_nodes_in_group("glass_window"):
		w.restore()
	for p in get_tree().get_nodes_in_group("pendulum"):
		var rb := p as RigidBody3D
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
		rb.global_position = rb.get_meta("home") + global_position
	set_light_level(1.0)
	if respawn_defaults:
		_respawn_defaults.call_deferred()

func _respawn_defaults() -> void:
	await get_tree().physics_frame
	for d in _default_props:
		Game.spawn(d[0], d[1], false)
