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
	"high": {"render_scale": 1.0, "shadows": 2, "aa": 2, "max_npcs": 16, "max_decals": 500, "physics_quality": 1,
		"target_fps": 60, "lod_bias": 1.5, "particles": 2, "occlusion": true, "texture_quality": 2,
		"ambient_particles": true, "bloom": true, "fog": true, "max_lights": 8, "max_debris": 160,
		"med_complexity": 2, "anat_quality": 2, "npc_sim_dist": 70.0, "injury_detail": 1.0},
	# Meta Quest 3 (standalone, mobile GPU): everything is sized for 72 Hz in stereo.
	"quest": {"render_scale": 0.8, "shadows": 0, "aa": 2, "max_npcs": 4, "max_decals": 60, "physics_quality": 1,
		"target_fps": 72, "lod_bias": 0.5, "particles": 0, "occlusion": true, "texture_quality": 1,
		"ambient_particles": false, "bloom": false, "fog": false, "max_lights": 2, "max_debris": 20,
		"med_complexity": 0, "anat_quality": 0, "npc_sim_dist": 18.0, "injury_detail": 0.5,
		"dynamic_resolution": false},
	"ultra": {"render_scale": 1.0, "shadows": 3, "aa": 3, "max_npcs": 24, "max_decals": 800, "physics_quality": 2,
		"target_fps": 120, "lod_bias": 2.0, "particles": 2, "occlusion": true, "texture_quality": 2,
		"ambient_particles": true, "bloom": true, "fog": true, "max_lights": 12, "max_debris": 300,
		"med_complexity": 2, "anat_quality": 2, "npc_sim_dist": 100.0, "injury_detail": 1.0,
		"max_fragments": 48, "max_ragdolls": 16, "vsync": true},
}
## Per-preset extras that the older presets did not carry.
const PRESET_EXTRA := {
	"quest": {"max_fragments": 6, "max_ragdolls": 3},
	"low": {"max_fragments": 8, "max_ragdolls": 4},
	"medium": {"max_fragments": 16, "max_ragdolls": 8},
	"high": {"max_fragments": 32, "max_ragdolls": 12},
	"ultra": {"max_fragments": 48, "max_ragdolls": 16},
}
const FPS_LIMITS := [30, 60, 120, 144, 0]   # 0 = unlimited
const WINDOW_MODES := ["Windowed", "Fullscreen", "Borderless windowed"]
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const PHYSICS_HZ := [30, 60, 90, 120]

const GRAPHICS_KEYS := ["render_scale", "shadows", "aa", "max_npcs", "max_decals", "physics_quality", "target_fps",
	"lod_bias", "particles", "occlusion", "texture_quality", "ambient_particles", "bloom", "fog", "max_lights", "max_debris",
	"med_complexity", "anat_quality", "npc_sim_dist", "injury_detail", "max_fragments", "max_ragdolls"]

## Headset options (only shown and used in VR).
const VR_TURN := ["Snap turn", "Smooth turn"]

var data := {
	"version": VERSION,
	"first_run": true,
	"hw_detected": false,    # the recommended preset was applied once on first start
	"preset": "medium",
	# --- graphics
	"render_scale": 0.8,
	"dynamic_resolution": true,
	"target_fps": 60,
	"shadows": 1,            # 0 off, 1 low, 2 medium, 3 high
	"aa": 1,                 # 0 off, 1 FXAA, 2 MSAA 2x, 3 MSAA 4x
	"lod_bias": 1.0,
	"max_npcs": 10,
	"max_ragdolls": 8,       # ragdolls simulated at once; the oldest settle and sleep first
	"window_mode": 0,        # 0 windowed, 1 fullscreen, 2 borderless windowed
	"window_w": 1280,
	"window_h": 720,
	"vsync": true,
	"perf_overlay": false,   # developer performance overlay (F3); in VR a small readout in view
	"perf_log": false,       # write a CSV of frame times to user://perf_log.csv (for headset measurements)
	"overlay_detail": 1,     # 0 compact, 1 full
	"visual_injuries": true, # visible bruising, swelling, dressings, casts on characters
	"gamepad_style": 0,      # 0 auto, 1 Xbox, 2 PlayStation
	"touch_ui": 0,           # 0 auto, 1 always show, 2 never show
	"bindings": {},          # action -> ["k:87", "m:1"] keyboard / mouse overrides
	"max_decals": 250,
	"max_debris": 80,
	"physics_quality": 1,    # 0 = 30 Hz, 1 = 60 Hz, 2 = 90 Hz, 3 = 120 Hz
	"particles": 1,          # 0 few, 1 normal, 2 many
	"occlusion": true,
	"texture_quality": 2,    # 0 low, 1 medium, 2 full
	"ambient_particles": true,
	"bloom": false,
	"fog": true,
	"max_lights": 4,
	"battery_saver": false,
	"show_fps": false,
	# --- VR (Meta Quest and other OpenXR headsets)
	"vr_turn": 0,            # 0 snap, 1 smooth
	"vr_snap_deg": 30.0,
	"vr_smooth_speed": 110.0,   # degrees per second
	"vr_vignette": true,     # comfort vignette while moving / turning
	"vr_move_dir": 0,        # 0 head, 1 left hand
	"vr_height": 0.0,        # metres added to your view height (sitting: about +0.45)
	"vr_lefty": false,       # swap the hands
	"vr_laser": true,        # laser sight and dot while holding an item
	"vr_refresh": 0,         # 0 = 72 Hz, 1 = 90 Hz, 2 = 120 Hz (when the headset offers it)
	"vr_foveation": 2,       # 0 off .. 3 high (fewer pixels at the edge of the view)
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
	"hand_opacity": 0.35,
	"cpr_metronome": true,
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
	if _dev_run():
		persist = false          # tests and screenshots never read hardware or write the player's settings
	elif not bool(data["hw_detected"]):
		apply_preset(detect_preset())
		data["hw_detected"] = true
		save_settings()
	apply_bindings()
	apply()

func g(key: String, fallback: Variant = null) -> Variant:
	return data.get(key, fallback)

func set_value(key: String, value: Variant, mark_custom: bool = false) -> void:
	data[key] = value
	if mark_custom or (key in GRAPHICS_KEYS and key not in ["max_npcs"]):
		data["preset"] = "custom"
	apply()
	save_settings()

## Hardware summary and a recommended preset. Heuristic: it only reads the adapter name,
## core count and RAM, so it is a suggestion, not a measurement.
func detect_hardware() -> Dictionary:
	var cores := OS.get_processor_count()
	var adapter := RenderingServer.get_video_adapter_name()
	var al := adapter.to_lower()
	var ram_gb := float(OS.get_memory_info().get("physical", 0)) / 1073741824.0
	var mobile := OS.has_feature("mobile") or OS.get_name() == "Android"
	var gpu_tier := 1          # 0 software / very weak, 1 integrated, 2 mid discrete, 3 strong discrete
	if al.contains("llvmpipe") or al.contains("swiftshader") or al.contains("software") or al.contains("basic render") or al == "":
		gpu_tier = 0
	elif mobile:
		gpu_tier = 2 if (al.contains("adreno (tm) 7") or al.contains("adreno (tm) 8") or al.contains("mali-g7") or al.contains("immortalis") or al.contains("xclipse")) else 1
	elif al.contains("rtx 40") or al.contains("rtx 50") or al.contains("rtx 30") or al.contains("rx 7") or al.contains("rx 6") or al.contains("rtx 20") or al.contains("rtx a"):
		gpu_tier = 3
	elif al.contains("geforce") or al.contains("gtx") or al.contains("rtx") or al.contains("radeon rx") or al.contains("arc a") or al.contains("arc(tm) a") or al.contains("quadro"):
		gpu_tier = 2
	elif al.contains("intel") or al.contains("uhd") or al.contains("iris") or al.contains("vega") or al.contains("radeon(tm) graphics") or al.contains("radeon graphics") or al.contains("apple"):
		gpu_tier = 1
	var preset := "medium"
	if Vr.wanted() or Vr.active:
		preset = "quest"
	elif mobile:
		if cores >= 8 and gpu_tier >= 2:
			preset = "high"
		elif cores >= 8:
			preset = "medium"
		else:
			preset = "low"
	else:
		match gpu_tier:
			0: preset = "low"
			1: preset = "low" if (cores < 4 or ram_gb < 7.0) else "medium"
			2: preset = "high" if (cores >= 6 and ram_gb >= 12.0) else "medium"
			3: preset = "ultra" if (cores >= 8 and ram_gb >= 15.0) else "high"
		if cores < 4 and preset != "low":
			preset = "medium" if preset in ["high", "ultra"] else "low"
	var note := "%s · %d CPU threads · %.0f GB RAM · tier %d of 3" % [adapter if adapter != "" else "unknown GPU", cores, ram_gb, gpu_tier]
	return {"adapter": adapter, "cores": cores, "ram_gb": ram_gb, "gpu_tier": gpu_tier, "preset": preset, "text": note}

func detect_preset() -> String:
	return str(detect_hardware()["preset"])

func apply_preset(name: String) -> void:
	if not PRESETS.has(name):
		return
	var p: Dictionary = PRESETS[name]
	for k in p:
		data[k] = p[k]
	var ex: Dictionary = PRESET_EXTRA.get(name, {})
	for k in ex:
		data[k] = ex[k]
	data["preset"] = name

func _dev_run() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot=") or a.begins_with("--test="):
			return true
	return false

func _is_desktop_window() -> bool:
	return persist and OS.has_feature("pc") and DisplayServer.get_name() != "headless" and not _dev_run()

var _applied_window := ""

## Windowed / fullscreen / borderless and the window size. Only touches the window when
## the choice actually changed, so sliders elsewhere never make the window flicker.
func _apply_window() -> void:
	var mode := clampi(int(data["window_mode"]), 0, 2)
	var sz := Vector2i(int(data["window_w"]), int(data["window_h"]))
	var key := "%d:%d:%d" % [mode, sz.x, sz.y]
	if key == _applied_window:
		return
	_applied_window = key
	match mode:
		0:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_size(sz)
			var scr := DisplayServer.screen_get_size()
			DisplayServer.window_set_position((scr - sz) / 2 if scr.x > sz.x and scr.y > sz.y else Vector2i.ZERO)
		1:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_size(DisplayServer.screen_get_size())
			DisplayServer.window_set_position(DisplayServer.screen_get_position())

## F11: windowed <-> borderless fullscreen.
func toggle_fullscreen() -> void:
	data["window_mode"] = 0 if int(data["window_mode"]) != 0 else 2
	apply()
	save_settings()

func max_refresh_hz() -> int:
	var hz := int(round(DisplayServer.screen_get_refresh_rate()))
	return hz if hz > 0 else 60

func apply() -> void:
	var vp := get_tree().root
	var saver: bool = data["battery_saver"]
	var fps := 30 if saver else int(data["target_fps"])
	Engine.max_fps = 0 if Vr.active else maxi(fps, 0)     # the headset compositor sets the pace
	if _is_desktop_window():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(data["vsync"]) else DisplayServer.VSYNC_DISABLED)
		_apply_window()
	var scale := float(data["render_scale"]) * (0.8 if saver else 1.0)
	# In VR the render size is the OpenXR render-target multiplier (Vr.configure), not 3D scaling
	vp.scaling_3d_scale = 1.0 if Vr.active else clampf(scale, 0.4, 2.0)
	var aa := int(data["aa"])
	vp.msaa_3d = Viewport.MSAA_4X if aa >= 3 else (Viewport.MSAA_2X if (aa == 2 or (Vr.active and aa == 1)) else Viewport.MSAA_DISABLED)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if (aa == 1 and not Vr.active) else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_occlusion_culling = bool(data["occlusion"]) and not Vr.active
	# Lower texture quality = blurrier mip selection = less texture memory bandwidth.
	vp.texture_mipmap_bias = [1.5, 0.75, 0.0][clampi(int(data["texture_quality"]), 0, 2)]
	var pq := clampi(int(data["physics_quality"]), 0, 3)
	Engine.physics_ticks_per_second = int(PHYSICS_HZ[pq])
	Engine.max_physics_steps_per_frame = 3 if pq == 0 else (4 if pq == 1 else 6)
	apply_audio()
	if Vr.active:
		Vr.configure()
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

## Actions shown on the key-binding page: [action, label]. Keyboard and mouse bindings can be changed.
const REBINDABLE := [
	["move_f", "Move forward"], ["move_b", "Move back"], ["move_l", "Move left"], ["move_r", "Move right"],
	["jump", "Jump"], ["sprint", "Sprint"], ["crouch", "Crouch"],
	["attack", "Primary (use / fire / grab with the physics tool)"], ["aim", "Secondary (aim / alternate use)"],
	["interact", "Interact"], ["grab", "Grab / release object"], ["tool_select", "Next tool"],
	["reset_object", "Reset selected object"], ["reload", "Reload"], ["attach", "Cycle gun attachments"], ["menu", "Sandbox spawn menu"], ["pause", "Pause menu"],
	["next_item", "Next hotbar item"], ["prev_item", "Previous hotbar item"], ["cam_toggle", "Switch camera"],
	["pause_sim", "Freeze / resume simulation"], ["frame_step", "Advance one physics frame"], ["undo", "Undo spawn / removal"],
	["place_rot_l", "Rotate placement left"], ["place_rot_r", "Rotate placement right"],
	["perf_overlay", "Performance overlay"], ["fullscreen", "Fullscreen toggle"],
]
const ALL_ACTIONS := ["move_f", "move_b", "move_l", "move_r", "look_l", "look_r", "look_u", "look_d", "attack", "aim", "reload", "jump", "crouch",
	"interact", "menu", "pause", "cam_toggle", "next_item", "prev_item", "sprint", "pause_sim", "undo", "place_rot_l", "place_rot_r",
	"grab", "tool_select", "reset_object", "frame_step", "perf_overlay", "fullscreen", "attach"]

func _setup_input() -> void:
	for a in ALL_ACTIONS:
		_add(a, 0.15 if a.begins_with("move_") or a.begins_with("look_") else 0.3)
	for i in range(1, 10):
		_add("slot_%d" % i)
	_default_bindings()

## Default keyboard / mouse / controller bindings (also used by "reset bindings").
func _default_bindings() -> void:
	for a in ALL_ACTIONS:
		InputMap.action_erase_events(a)
	for i in range(1, 10):
		InputMap.action_erase_events("slot_%d" % i)
	_key("move_f", KEY_W); _key("move_b", KEY_S); _key("move_l", KEY_A); _key("move_r", KEY_D)
	_joy_axis("move_f", JOY_AXIS_LEFT_Y, -1.0); _joy_axis("move_b", JOY_AXIS_LEFT_Y, 1.0)
	_joy_axis("move_l", JOY_AXIS_LEFT_X, -1.0); _joy_axis("move_r", JOY_AXIS_LEFT_X, 1.0)
	_joy_axis("look_l", JOY_AXIS_RIGHT_X, -1.0); _joy_axis("look_r", JOY_AXIS_RIGHT_X, 1.0)
	_joy_axis("look_u", JOY_AXIS_RIGHT_Y, -1.0); _joy_axis("look_d", JOY_AXIS_RIGHT_Y, 1.0)
	_mouse("attack", MOUSE_BUTTON_LEFT); _joy_axis("attack", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_mouse("aim", MOUSE_BUTTON_RIGHT); _joy_axis("aim", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_key("interact", KEY_E); _joy_btn("interact", JOY_BUTTON_Y)
	_key("grab", KEY_F); _joy_btn("grab", JOY_BUTTON_RIGHT_STICK)
	_key("tool_select", KEY_Q); _joy_btn("tool_select", JOY_BUTTON_DPAD_RIGHT)
	_key("reset_object", KEY_R); _joy_btn("reset_object", JOY_BUTTON_DPAD_LEFT)
	_key("reload", KEY_B); _joy_btn("reload", JOY_BUTTON_X)
	_key("attach", KEY_T)
	_key("jump", KEY_SPACE); _joy_btn("jump", JOY_BUTTON_A)
	_key("crouch", KEY_C); _key("crouch", KEY_CTRL); _joy_btn("crouch", JOY_BUTTON_B)
	_key("sprint", KEY_SHIFT); _joy_btn("sprint", JOY_BUTTON_LEFT_STICK)
	_key("menu", KEY_TAB); _joy_btn("menu", JOY_BUTTON_BACK)
	_key("pause", KEY_ESCAPE); _joy_btn("pause", JOY_BUTTON_START)
	_key("cam_toggle", KEY_V); _joy_btn("cam_toggle", JOY_BUTTON_GUIDE)
	_key("next_item", KEY_X); _joy_btn("next_item", JOY_BUTTON_RIGHT_SHOULDER)
	_key("prev_item", KEY_Z); _joy_btn("prev_item", JOY_BUTTON_LEFT_SHOULDER)
	_key("pause_sim", KEY_P); _joy_btn("pause_sim", JOY_BUTTON_DPAD_UP)
	_key("frame_step", KEY_N); _joy_btn("frame_step", JOY_BUTTON_MISC1)
	_key("undo", KEY_U); _joy_btn("undo", JOY_BUTTON_DPAD_DOWN)
	_key("place_rot_l", KEY_COMMA); _key("place_rot_r", KEY_PERIOD)
	_key("perf_overlay", KEY_F3); _key("fullscreen", KEY_F11)
	for i in range(1, 10):
		_key("slot_%d" % i, (KEY_0 + i) as Key)

# ---------------------------------------------------------------- rebinding

func _is_user_event(e: InputEvent) -> bool:
	return e is InputEventKey or e is InputEventMouseButton

func _ev_code(e: InputEvent) -> String:
	if e is InputEventKey:
		return "k:%d" % int((e as InputEventKey).physical_keycode)
	if e is InputEventMouseButton:
		return "m:%d" % int((e as InputEventMouseButton).button_index)
	return ""

func _code_ev(c: String) -> InputEvent:
	var parts := c.split(":")
	if parts.size() != 2:
		return null
	if parts[0] == "k":
		var k := InputEventKey.new()
		k.physical_keycode = int(parts[1]) as Key
		return k
	if parts[0] == "m":
		var m := InputEventMouseButton.new()
		m.button_index = int(parts[1]) as MouseButton
		return m
	return null

## Applies saved keyboard / mouse overrides on top of the defaults.
func apply_bindings() -> void:
	var b: Dictionary = data["bindings"]
	for a in b:
		if not InputMap.has_action(a) or typeof(b[a]) != TYPE_ARRAY:
			continue
		for e in InputMap.action_get_events(a):
			if _is_user_event(e):
				InputMap.action_erase_event(a, e)
		for c in b[a]:
			var ev := _code_ev(str(c))
			if ev:
				InputMap.action_add_event(a, ev)

func _store_binding(action: String) -> void:
	var codes: Array = []
	for e in InputMap.action_get_events(action):
		if _is_user_event(e):
			codes.append(_ev_code(e))
	(data["bindings"] as Dictionary)[action] = codes

## Replaces the keyboard / mouse binding of an action. Another action using the same key or
## button loses it (returned so the UI can say so). Wheel buttons are not bindable.
func rebind(action: String, ev: InputEvent) -> String:
	if not InputMap.has_action(action) or not _is_user_event(ev):
		return ""
	if ev is InputEventMouseButton and int((ev as InputEventMouseButton).button_index) in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		return ""
	var code := _ev_code(ev)
	var stolen := ""
	for pair in REBINDABLE:
		var other: String = pair[0]
		if other == action:
			continue
		for e in InputMap.action_get_events(other):
			if _is_user_event(e) and _ev_code(e) == code:
				InputMap.action_erase_event(other, e)
				_store_binding(other)
				stolen = str(pair[1])
	for e in InputMap.action_get_events(action):
		if _is_user_event(e):
			InputMap.action_erase_event(action, e)
	var clean: InputEvent = _code_ev(code)
	InputMap.action_add_event(action, clean)
	_store_binding(action)
	save_settings()
	changed.emit()
	return stolen

func reset_bindings() -> void:
	data["bindings"] = {}
	_default_bindings()
	save_settings()
	changed.emit()

## "W", "Left mouse" ... for the keyboard / mouse bindings of an action.
func binding_text(action: String) -> String:
	var out: Array = []
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			out.append((e as InputEventKey).as_text_physical_keycode())
		elif e is InputEventMouseButton:
			out.append(["", "Left mouse", "Right mouse", "Middle mouse", "Wheel up", "Wheel down", "Wheel left", "Wheel right", "Mouse 4", "Mouse 5"][clampi(int((e as InputEventMouseButton).button_index), 0, 9)])
	return " / ".join(PackedStringArray(out)) if not out.is_empty() else "Unbound"

## "xbox", "playstation" or "generic": from the setting, else the first connected controller's name.
func controller_style() -> String:
	var forced := int(data["gamepad_style"])
	if forced == 1:
		return "xbox"
	if forced == 2:
		return "playstation"
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return "xbox"
	var n := Input.get_joy_name(pads[0]).to_lower()
	if n.contains("playstation") or n.contains("dualsense") or n.contains("dualshock") or n.contains("ps4") or n.contains("ps5") or n.contains("sony"):
		return "playstation"
	return "xbox"

const _PAD_XBOX := {"a": "A", "b": "B", "x": "X", "y": "Y", "lb": "LB", "rb": "RB", "lt": "LT", "rt": "RT", "back": "View", "start": "Menu", "l3": "LS click", "r3": "RS click", "guide": "Xbox"}
const _PAD_PS := {"a": "Cross", "b": "Circle", "x": "Square", "y": "Triangle", "lb": "L1", "rb": "R1", "lt": "L2", "rt": "R2", "back": "Create", "start": "Options", "l3": "L3", "r3": "R3", "guide": "PS"}

func pad_label(key: String) -> String:
	return str((_PAD_PS if controller_style() == "playstation" else _PAD_XBOX).get(key, key))

## Controller button names for the active style, e.g. for the help text.
func pad_help() -> String:
	return "Left stick move · Right stick look · %s primary · %s secondary · %s jump · %s crouch · %s reload · %s interact · %s / %s next / previous item · %s sprint · %s grab · D-pad right next tool · D-pad left reset object · D-pad up freeze · D-pad down undo · %s pause · %s spawn menu" % [
		pad_label("rt"), pad_label("lt"), pad_label("a"), pad_label("b"), pad_label("x"), pad_label("y"), pad_label("rb"), pad_label("lb"), pad_label("l3"), pad_label("r3"), pad_label("start"), pad_label("back")]
