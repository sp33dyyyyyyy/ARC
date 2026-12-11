extends Node
## Persistent settings (graphics, controls, gameplay, audio, accessibility,
## sandbox) plus the input map for keyboard, mouse and Bluetooth controllers.
## Every value in `data` is saved to user://settings.cfg and restored on start.
## Older settings files are migrated by `_migrate`.

signal changed

const PATH := "user://settings.cfg"

## Dev tools switch this off so screenshots / tests never overwrite the player's settings.
var persist := true
const VERSION := 3

## Graphics presets. Anything not listed keeps its current value.
const PRESETS := {
	"low": {"render_scale": 0.6, "shadows": 0, "aa": 0, "max_npcs": 6, "max_decals": 120, "physics_quality": 0,
		"target_fps": 30, "lod_bias": 0.6, "particles": 0, "occlusion": true, "texture_quality": 1,
		"ambient_particles": false, "bloom": false, "fog": false, "max_lights": 2, "max_debris": 40,
		"med_complexity": 0, "anat_quality": 0, "npc_sim_dist": 25.0, "injury_detail": 0.6},
	"medium": {"render_scale": 0.8, "shadows": 1, "aa": 1, "max_npcs": 10, "max_decals": 250, "physics_quality": 1,
		"target_fps": 60, "lod_bias": 1.0, "particles": 1, "occlusion": true, "texture_quality": 2,
		"ambient_particles": true, "bloom": false, "fog": true, "max_lights": 4, "max_debris": 80,
		"med_complexity": 1, "anat_quality": 1, "npc_sim_dist": 40.0, "injury_detail": 1.0},
	"high": {"render_scale": 1.0, "shadows": 2, "aa": 2, "max_npcs": 16, "max_decals": 500, "physics_quality": 2,
		"target_fps": 60, "lod_bias": 1.5, "particles": 2, "occlusion": true, "texture_quality": 2,
		"ambient_particles": true, "bloom": true, "fog": true, "max_lights": 8, "max_debris": 160,
		"med_complexity": 2, "anat_quality": 2, "npc_sim_dist": 70.0, "injury_detail": 1.0},
}

const GRAPHICS_KEYS := ["render_scale", "shadows", "aa", "max_npcs", "max_decals", "physics_quality", "target_fps",
	"lod_bias", "particles", "occlusion", "texture_quality", "ambient_particles", "bloom", "fog", "max_lights", "max_debris",
	"med_complexity", "anat_quality", "npc_sim_dist", "injury_detail"]

var data := {
	"version": VERSION,
	"first_run": true,
	"preset": "medium",
	# --- graphics
	"render_scale": 0.8,
	"dynamic_resolution": true,
	"target_fps": 60,
	"shadows": 1,            # 0 off, 1 low, 2 medium, 3 high
	"aa": 1,                 # 0 off, 1 FXAA, 2 MSAA 2x
	"lod_bias": 1.0,
	"max_npcs": 10,
	"max_decals": 250,
	"max_debris": 80,
	"physics_quality": 1,
	"particles": 1,          # 0 few, 1 normal, 2 many
	"occlusion": true,
	"texture_quality": 2,    # 0 low, 1 medium, 2 full
	"ambient_particles": true,
	"bloom": false,
	"fog": true,
	"max_lights": 4,
	"battery_saver": false,
	"show_fps": false,
	# --- controls
	"look_sensitivity": 1.0,
	"aim_sensitivity": 0.7,
	"move_sensitivity": 1.0,
	"invert_y": false,
	"joystick_size": 1.0,
	"joystick_mode": 0,      # 0 floating, 1 fixed
	"auto_sprint": true,
	"sprint_mode": 0,        # 0 toggle, 1 hold
	"crouch_mode": 0,        # 0 toggle, 1 hold
	"aim_mode": 0,           # 0 hold, 1 toggle
	"button_scale": 1.0,
	"button_opacity": 0.75,
	"hud_layout": {},        # id -> [x, y, scale]
	"haptics": true,
	"controller_vibration": true,
	"controller_deadzone": 0.15,
	# --- gameplay
	"fov": 80.0,
	"ads_zoom": 0.82,
	"head_bob": 0.6,
	"camera_shake": 0.6,
	"camera_mode": 0,
	"show_crosshair": true,
	"auto_reload": true,
	"weapon_sway": 0.7,
	# --- accessibility
	"blood_amount": 1.0,
	"reduce_flashes": false,
	"screen_shake": true,
	"subtitles": true,
	"ui_scale": 1.0,
	"high_contrast": false,
	# --- audio
	"vol_master": 1.0,
	"vol_sfx": 1.0,
	"vol_weapons": 0.9,
	"vol_voices": 1.0,
	"vol_ambient": 0.5,
	"vol_ui": 0.7,
	"vol_medical": 0.9,
	"reverb": true,
	# --- medical simulation
	"med_complexity": 1,     # 0 simple (slow patient ticks), 1 normal, 2 full
	"anat_quality": 1,       # inspection mesh detail: 0 low, 1 medium, 2 high
	"npc_sim_dist": 40.0,    # patients further than this get a slow simulation tick
	"injury_detail": 1.0,    # visual intensity of bruising, swelling and dressings
	"show_wounds": true,     # surface wounds; blood amount is a separate setting
	"recovery_speed": 1.0,   # multiplier on healing time
	"pause_progression": false,
	"med_disclaimer": true,
	# --- fracture simulation
	"fx_enabled": true,      # hits can break bones
	"fx_sensitivity": 1.0,   # 0.3 sturdy .. 2.0 fragile
	"fx_displacement": 1.0,  # how far fragments move (0 = aligned fractures only)
	"fx_fragments": 5,       # most loose fragments of a comminuted fracture
	"fx_open": true,         # open (compound) fractures allowed
	"fx_deform": true,       # visible limb deformity on the character
	"max_fragments": 24,     # budget of fragments drawn at once across patients
	"xray_highlight": true,  # highlight fractures in the X-ray view
	# --- sandbox (remembered between sessions)
	"time_of_day": 14.0,
	"indoor_light": 1.0,
	"npc_limit_on": true,
	"max_props": 160,
	"favourites": [],
	"recent": [],
}

func _ready() -> void:
	_setup_input()
	load_settings()
	if data["first_run"]:
		apply_preset(detect_preset())
	apply()

func g(key: String, fallback: Variant = null) -> Variant:
	return data.get(key, fallback)

func set_value(key: String, value: Variant, mark_custom: bool = false) -> void:
	data[key] = value
	if mark_custom or (key in GRAPHICS_KEYS and key not in ["max_npcs"]):
		data["preset"] = "custom"
	apply()
	save_settings()

func detect_preset() -> String:
	var cores := OS.get_processor_count()
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	if OS.has_feature("mobile") or OS.get_name() == "Android":
		var strong_gpu := adapter.contains("adreno (tm) 7") or adapter.contains("adreno (tm) 8") or adapter.contains("mali-g7") or adapter.contains("immortalis") or adapter.contains("xclipse")
		if cores >= 8 and strong_gpu:
			return "high"
		if cores >= 8:
			return "medium"
		return "low"
	if adapter.contains("intel") and not adapter.contains("arc"):
		return "medium"
	return "high"

func apply_preset(name: String) -> void:
	if not PRESETS.has(name):
		return
	var p: Dictionary = PRESETS[name]
	for k in p:
		data[k] = p[k]
	data["preset"] = name

func max_refresh_hz() -> int:
	var hz := int(round(DisplayServer.screen_get_refresh_rate()))
	return hz if hz > 0 else 60

func apply() -> void:
	var vp := get_tree().root
	var saver: bool = data["battery_saver"]
	var fps := 30 if saver else int(data["target_fps"])
	Engine.max_fps = fps
	var scale := float(data["render_scale"]) * (0.8 if saver else 1.0)
	vp.scaling_3d_scale = clampf(scale, 0.4, 1.0)
	var aa := int(data["aa"])
	vp.msaa_3d = Viewport.MSAA_2X if aa >= 2 else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_occlusion_culling = bool(data["occlusion"])
	# Lower texture quality = blurrier mip selection = less texture memory bandwidth.
	vp.texture_mipmap_bias = [1.5, 0.75, 0.0][clampi(int(data["texture_quality"]), 0, 2)]
	var pq := int(data["physics_quality"])
	Engine.physics_ticks_per_second = 30 if pq == 0 else 60
	Engine.max_physics_steps_per_frame = 3 if pq == 0 else 4
	apply_audio()
	Patient.paused = bool(data.get("pause_progression", false))
	Patient.heal_scale = 4000.0 * float(data.get("recovery_speed", 1.0))
	changed.emit()

func apply_audio() -> void:
	var map := {"Master": "vol_master", "SFX": "vol_sfx", "Weapons": "vol_weapons", "Voices": "vol_voices", "Ambient": "vol_ambient", "UI": "vol_ui", "Medical": "vol_medical"}
	for bus in map:
		var idx := AudioServer.get_bus_index(bus)
		if idx >= 0:
			var v: float = float(data[map[bus]])
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
			AudioServer.set_bus_mute(idx, v <= 0.001)

func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	var old_version := int(cf.get_value("s", "version", 1))
	for k in data.keys():
		if cf.has_section_key("s", k):
			var v = cf.get_value("s", k)
			# Ignore values whose type changed between versions
			if typeof(v) == typeof(data[k]) or (typeof(v) in [TYPE_INT, TYPE_FLOAT] and typeof(data[k]) in [TYPE_INT, TYPE_FLOAT]):
				data[k] = v
	_migrate(old_version, cf)
	data["version"] = VERSION

func _migrate(old: int, cf: ConfigFile) -> void:
	if old < 2:
		# v1 used "msaa" (0/1) and a 0-2 shadow scale
		if cf.has_section_key("s", "msaa"):
			data["aa"] = 2 if int(cf.get_value("s", "msaa")) > 0 else 1
		data["fov"] = clampf(float(data["fov"]), 60.0, 110.0)
		# old button layouts used [x, y] only; they no longer match the new layout
		data["hud_layout"] = {}
	if old < 3:
		# hud_layout entries gain a scale component
		var fixed := {}
		for id in data["hud_layout"]:
			var a = data["hud_layout"][id]
			if typeof(a) == TYPE_ARRAY and a.size() == 2:
				fixed[id] = [a[0], a[1], 1.0]
			elif typeof(a) == TYPE_ARRAY:
				fixed[id] = a
		data["hud_layout"] = fixed
		if int(data["shadows"]) > 3:
			data["shadows"] = 3

func save_settings() -> void:
	if not persist:
		return
	var cf := ConfigFile.new()
	for k in data.keys():
		cf.set_value("s", k, data[k])
	cf.save(PATH)

func reset_controls() -> void:
	var d := {"hud_layout": {}, "button_scale": 1.0, "button_opacity": 0.75, "look_sensitivity": 1.0, "aim_sensitivity": 0.7,
		"move_sensitivity": 1.0, "invert_y": false, "joystick_size": 1.0, "joystick_mode": 0, "auto_sprint": true,
		"sprint_mode": 0, "crouch_mode": 0, "aim_mode": 0}
	for k in d:
		data[k] = d[k]
	apply()
	save_settings()

func reset_layout() -> void:
	data["hud_layout"] = {}
	save_settings()
	changed.emit()

# ---------------------------------------------------------------- favourites / recent

func is_favourite(id: String) -> bool:
	return id in (data["favourites"] as Array)

func toggle_favourite(id: String) -> void:
	var f: Array = data["favourites"]
	if id in f:
		f.erase(id)
	else:
		f.append(id)
	save_settings()

func push_recent(id: String) -> void:
	var r: Array = data["recent"]
	r.erase(id)
	r.push_front(id)
	while r.size() > 12:
		r.pop_back()
	save_settings()

# ---------------------------------------------------------------- input map

func _key(action: String, keycode: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = keycode
	InputMap.action_add_event(action, e)

func _mouse(action: String, button: MouseButton) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	InputMap.action_add_event(action, e)

func _joy_btn(action: String, btn: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = btn
	InputMap.action_add_event(action, e)

func _joy_axis(action: String, axis: JoyAxis, dir: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = dir
	InputMap.action_add_event(action, e)

func _add(action: String, deadzone: float = 0.3) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)

func _setup_input() -> void:
	for a in ["move_f", "move_b", "move_l", "move_r", "look_l", "look_r", "look_u", "look_d"]:
		_add(a, 0.15)
	for a in ["attack", "aim", "reload", "jump", "crouch", "interact", "menu", "pause", "cam_toggle", "next_item", "prev_item", "sprint", "pause_sim", "undo", "place_rot_l", "place_rot_r"]:
		_add(a)
	_key("move_f", KEY_W); _key("move_b", KEY_S); _key("move_l", KEY_A); _key("move_r", KEY_D)
	_joy_axis("move_f", JOY_AXIS_LEFT_Y, -1.0); _joy_axis("move_b", JOY_AXIS_LEFT_Y, 1.0)
	_joy_axis("move_l", JOY_AXIS_LEFT_X, -1.0); _joy_axis("move_r", JOY_AXIS_LEFT_X, 1.0)
	_joy_axis("look_l", JOY_AXIS_RIGHT_X, -1.0); _joy_axis("look_r", JOY_AXIS_RIGHT_X, 1.0)
	_joy_axis("look_u", JOY_AXIS_RIGHT_Y, -1.0); _joy_axis("look_d", JOY_AXIS_RIGHT_Y, 1.0)
	_key("attack", KEY_F); _joy_axis("attack", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_key("aim", KEY_G); _joy_axis("aim", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_key("reload", KEY_R); _joy_btn("reload", JOY_BUTTON_X)
	_key("jump", KEY_SPACE); _joy_btn("jump", JOY_BUTTON_A)
	_key("crouch", KEY_C); _key("crouch", KEY_CTRL); _joy_btn("crouch", JOY_BUTTON_B)
	_key("interact", KEY_E); _joy_btn("interact", JOY_BUTTON_Y)
	_key("menu", KEY_TAB); _joy_btn("menu", JOY_BUTTON_START)
	_key("pause", KEY_ESCAPE); _joy_btn("pause", JOY_BUTTON_GUIDE)
	_key("cam_toggle", KEY_V); _joy_btn("cam_toggle", JOY_BUTTON_BACK)
	_key("next_item", KEY_X); _joy_btn("next_item", JOY_BUTTON_RIGHT_SHOULDER)
	_key("prev_item", KEY_Z); _joy_btn("prev_item", JOY_BUTTON_LEFT_SHOULDER)
	_key("sprint", KEY_SHIFT); _joy_btn("sprint", JOY_BUTTON_LEFT_STICK)
	_key("pause_sim", KEY_P); _joy_btn("pause_sim", JOY_BUTTON_DPAD_UP)
	_key("undo", KEY_U); _joy_btn("undo", JOY_BUTTON_DPAD_DOWN)
	_key("place_rot_l", KEY_Q); _key("place_rot_r", KEY_T)
	for i in range(1, 10):
		var a := "slot_%d" % i
		_add(a)
		_key(a, (KEY_0 + i) as Key)
