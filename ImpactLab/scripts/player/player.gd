class_name PlayerController
extends CharacterBody3D
## First / third person player.
##
## Movement: acceleration based walk / sprint / crouch / jump with momentum in the air,
## coyote time and a jump buffer, step-up for low ledges, smooth slopes and stairs
## (stairs have an invisible ramp collider for characters), camera-relative input and
## real-time speed under slow motion.
## Camera: yaw and pitch are applied every rendered frame (no one-tick latency); the
## camera position is interpolated between physics ticks so it is smooth at any
## frame rate. Head bob, landing dip, strafe lean, recoil, shake and FOV effects.
## Input: every source (multi-touch HUD, keyboard + mouse, controller) is combined in
## `_poll_actions`, which also releases everything the moment a menu opens, so inputs
## can never get stuck. Weapons live in PlayerCombat, tools in PlayerTools and the
## first-person arms in ViewModel.

const WALK := 4.0
const SPRINT := 6.4
const CROUCH_SPEED := 2.1
const JUMP := 4.9
const STAND_H := 1.8
const CROUCH_H := 1.2
const EYE_STAND := 1.62
const EYE_CROUCH := 1.08
const STEP_H := 0.32
const GROUND_ACCEL := 13.0
const GROUND_DECEL := 15.0
const SPRINT_ACCEL := 9.0
const AIR_ACCEL := 3.2
const COYOTE := 0.12
const JUMP_BUFFER := 0.14

const ACTIONS := ["attack", "aim", "reload", "attach", "jump", "crouch", "interact", "sprint", "next", "prev", "cam", "undo", "pause_sim",
	"grab", "tool", "reset", "step"]
const KEY_MAP := {"next": "next_item", "prev": "prev_item", "cam": "cam_toggle", "tool": "tool_select", "reset": "reset_object", "step": "frame_step"}

var rig: Node3D               # top-level camera rig (interpolated position, yaw)
var head: Node3D              # pitch pivot
var arm: SpringArm3D
var cam: Camera3D
var viewmodel: ViewModel
var body_rig: NpcRig
var combat: PlayerCombat
var tools: PlayerTools
var _tp_model: Node3D
var _col: CollisionShape3D
var _cap: CapsuleShape3D

# --- state exposed to HUD / other systems
var hp := 100.0
var knocked_out := false
var hurt_flash := 0.0
var item := ""
var crouching := false
var sprinting := false
var ads := 0.0
var move_input := Vector2.ZERO
var aim_target: Node = null
var aim_point := Vector3.ZERO
var aim_dist := 999.0
var yaw := 0.0
var hit_marker := 0.0

# --- internals
var _pitch := 0.0
var _look_accum := Vector2.ZERO
var _touch := {}
var _mouse := {}
var _state := {}
var _hvel := Vector2.ZERO       # horizontal velocity in real units (x, z)
var _vy := 0.0
var _air_vy := 0.0
var _coyote := 0.0
var _jump_buf := 0.0
var _crouch_latched := false
var _sprint_latched := false
var _aim_latched := false
var _aim_forced_off := false
var _ko_t := 0.0
var _since_hit := 99.0
var _trauma := 0.0
var _recoil := 0.0
var _recoil_yaw := 0.0
var _bob_t := 0.0
var _step_acc := 0.0
var _eye_h := EYE_STAND
var _cam_y_off := 0.0
var _land_dip := 0.0
var _land_v := 0.0
var _lean := 0.0
var _fov := 80.0
var _prev_pos := Vector3.ZERO
var _cur_pos := Vector3.ZERO
var _was_on_floor := true
var _surface_cache := "concrete"
var _wall_t := 0.0
var _stick_look := Vector2.ZERO
var _last_look_rad := Vector2.ZERO

# ------------------------------------------------------------------ properties used by HUD / NPCs

var ammo: int:
	get: return combat.ammo if combat else 0
	set(v): if combat: combat.ammo = v

var held: RigidBody3D:
	get: return tools.held if tools else null

var rotate_mode: bool:
	get: return tools.rotate_mode if tools else false

var attack_held: bool:
	get: return bool(_state.get("attack", false))
	set(v): _touch["attack"] = v

func _ready() -> void:
	add_to_group("player")
	collision_layer = Layers.PLAYER
	collision_mask = Layers.CHAR_WORLD | Layers.PROP | Layers.NPC
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.4
	floor_stop_on_slope = true
	floor_constant_speed = true
	floor_block_on_wall = true
	safe_margin = 0.002
	_col = CollisionShape3D.new()
	_cap = CapsuleShape3D.new()
	_cap.radius = 0.3
	_cap.height = STAND_H
	_col.shape = _cap
	_col.position = Vector3(0, STAND_H * 0.5, 0)
	add_child(_col)
	rig = Node3D.new()
	rig.name = "Rig"
	rig.top_level = true
	add_child(rig)
	head = Node3D.new()
	head.name = "Head"
	rig.add_child(head)
	arm = SpringArm3D.new()
	arm.collision_mask = Layers.WORLD_ALL
	arm.margin = 0.2
	arm.add_excluded_object(get_rid())
	head.add_child(arm)
	cam = Camera3D.new()
	cam.near = 0.03
	cam.far = 240.0
	cam.current = true
	arm.add_child(cam)
	viewmodel = ViewModel.new()
	cam.add_child(viewmodel)
	body_rig = NpcRig.new()
	body_rig.name = "BodyRig"
	add_child(body_rig)
	body_rig.build({"skin": Color(0.82, 0.64, 0.5), "shirt": Color(0.12, 0.13, 0.15), "pants": Color(0.2, 0.22, 0.25), "hair": Color(0.1, 0.07, 0.05), "height": 1.0, "build": 1.0}, null)
	combat = PlayerCombat.new(self)
	tools = PlayerTools.new(self)
	Game.hotbar_changed.connect(_on_hotbar_changed)
	Settings.changed.connect(_apply_camera_settings)
	_apply_camera_settings()
	_prev_pos = global_position
	_cur_pos = global_position
	_fov = float(Settings.g("fov", 80.0))
	_on_hotbar_changed()
	Game.ui_state_changed.connect(_on_ui_state)

## Set by VrRig: the aim camera becomes the controller and the 2D look input is ignored.
var vr := false
## True while a two-handed weapon is steadied with the second hand (set by VrRig).
var two_handed := false
var _flash_on := false

func _apply_camera_settings() -> void:
	var tp := is_third_person()
	arm.spring_length = 2.7 if tp else 0.0
	arm.position = Vector3(0.45, 0.15, 0) if tp else Vector3.ZERO
	viewmodel.visible = not tp
	if is_instance_valid(body_rig):
		body_rig.visible = tp
	if is_instance_valid(_tp_model):
		_tp_model.visible = tp

func set_look(yaw_rad: float, pitch_rad: float) -> void:
	yaw = yaw_rad
	_pitch = pitch_rad
	_apply_view(0.0)

func toggle_camera() -> void:
	Settings.set_value("camera_mode", 0 if is_third_person() else 1)

func is_third_person() -> bool:
	return not vr and int(Settings.g("camera_mode", 0)) == 1

# ------------------------------------------------------------------ VR hooks

## Switches the player to headset play: the camera node is driven by the dominant controller.
func enter_vr() -> void:
	vr = true
	# The third-person SpringArm3D rewrites the global transform of its children every
	# physics tick, which would throw the aim camera back to the head between frames.
	if cam.get_parent() != self:
		cam.reparent(self, false)
	cam.top_level = true
	cam.current = false
	viewmodel.vr = true
	# Only the hands exist in VR: the body model is removed, not just hidden.
	if is_instance_valid(body_rig):
		body_rig.queue_free()
	body_rig = null
	_tp_model = null
	_apply_camera_settings()

## Moves the body by `d` (the player physically walked), colliding with the world. Both
## interpolation endpoints move with it so nothing judders. Returns the distance moved.
func shift_body(d: Vector3) -> Vector3:
	var before := global_position
	move_and_collide(d)
	var moved := global_position - before
	_prev_pos += moved
	_cur_pos += moved
	return moved

## Body position between the last two physics ticks (smooth at any display rate).
func visual_position() -> Vector3:
	var a := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	return _prev_pos.lerp(_cur_pos, a) + Vector3(0, _cam_y_off, 0)

## Flashlight item: the light lives on the held model (node "light").
func toggle_flashlight() -> void:
	_flash_on = not _flash_on
	_apply_flashlight()
	Sfx.play2d("ui_click", -8.0)

func _apply_flashlight() -> void:
	var n := viewmodel.item_node
	if n == null:
		return
	var l := n.get_node_or_null("light") as Light3D
	var lens := n.get_node_or_null("lens") as MeshInstance3D
	if l:
		l.visible = _flash_on
	if lens:
		lens.material_override = Mats.emissive(Color(1.0, 0.95, 0.75), 3.0) if _flash_on else Mats.m("glass_clear")

func eye_height() -> float:
	return _eye_h

# ------------------------------------------------------------------ input API (HUD / devices)

func set_move(v: Vector2) -> void:
	move_input = v

func add_look(px: Vector2) -> void:
	_look_accum += px

## Press / release a named action from the touch HUD or any other UI.
func press(action: String, down: bool) -> void:
	if knocked_out and down:
		return
	if action in ACTIONS:
		_touch[action] = down
		return
	if not down:
		return
	if tools:
		tools.context_button(action)

func button(nm: String, pressed: bool) -> void:
	press(nm, pressed)

func release_inputs() -> void:
	move_input = Vector2.ZERO
	_look_accum = Vector2.ZERO
	_touch.clear()
	_mouse.clear()
	_stick_look = Vector2.ZERO
	if not (bool(Settings.g("aim_mode", 0)) and _aim_latched):
		_aim_latched = false
	if tools:
		tools.attack_released()

func _on_ui_state(blocking: bool) -> void:
	if blocking:
		release_inputs()
		for a in ACTIONS:
			if bool(_state.get(a, false)):
				_on_action(a, false)
			_state[a] = false
	if OS.has_feature("pc") and not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if blocking else Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if Game.ui_blocking:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look_accum += (event as InputEventMouseMotion).relative
	elif event is InputEventMouseButton and event.device != -1:
		var mb := event as InputEventMouseButton
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and mb.pressed and OS.has_feature("pc"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					if tools.held:
						tools.wheel(1)
					else:
						_cycle(-1)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					if tools.held:
						tools.wheel(-1)
					else:
						_cycle(1)
	elif event is InputEventKey or event is InputEventJoypadButton:
		for i in range(1, 10):
			if event.is_action_pressed("slot_%d" % i):
				Game.select_slot(i - 1)

func _cycle(dir: int) -> void:
	var n := Game.hotbar.size()
	if n > 0:
		Game.select_slot((Game.hotbar_index + dir + n) % n)

# ------------------------------------------------------------------ frame loop

func _process(delta: float) -> void:
	var rd := Game.real_delta(delta)
	_poll_actions()
	if knocked_out:
		_ko_t -= rd
		if _ko_t <= 0.0:
			respawn()
	_update_look(rd)
	_update_aim_blend(rd)
	_update_wall()
	combat.update(rd)
	tools.update(rd)
	_update_aim()
	_update_health(rd)
	_apply_view(rd)
	_update_viewmodel(rd)
	_update_body(rd)

func _poll_actions() -> void:
	var blocked := Game.ui_blocking
	for a in ACTIONS:
		var cur := false
		if not blocked and not knocked_out:
			cur = bool(_touch.get(a, false)) or bool(_mouse.get(a, false))
			var ia: String = KEY_MAP.get(a, a)
			if InputMap.has_action(ia) and Input.is_action_pressed(ia):
				# the click that captures the mouse must not also fire / aim
				cur = not _mouse_uncaptured() or _non_mouse_held(ia)
		var prev := bool(_state.get(a, false))
		if cur != prev:
			_state[a] = cur
			_on_action(a, cur)

func _mouse_uncaptured() -> bool:
	return OS.has_feature("pc") and not DisplayServer.is_touchscreen_available() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED

## True when a keyboard or controller event of the action is held (not just a mouse button).
func _non_mouse_held(ia: String) -> bool:
	for e in InputMap.action_get_events(ia):
		if e is InputEventKey and Input.is_physical_key_pressed((e as InputEventKey).physical_keycode):
			return true
		for pad in Input.get_connected_joypads():
			if e is InputEventJoypadButton and Input.is_joy_button_pressed(pad, (e as InputEventJoypadButton).button_index):
				return true
			if e is InputEventJoypadMotion:
				var jm := e as InputEventJoypadMotion
				if Input.get_joy_axis(pad, jm.axis) * jm.axis_value > 0.5:
					return true
	return false

## Quick tool selection: next hotbar slot holding a tool (physics, removal, rope), wrapping around.
func cycle_tool() -> void:
	var n := Game.hotbar.size()
	for i in range(1, n + 1):
		var idx := (Game.hotbar_index + i) % n
		if ItemDB.get_def(Game.hotbar[idx]).get("kind", "") == "tool":
			Game.select_slot(idx)
			Game.say("Tool: " + str(ItemDB.get_def(Game.hotbar[idx]).get("name", Game.hotbar[idx])))
			return
	for t in ["physgun", "remover", "ropetool"]:
		if t not in Game.hotbar:
			Game.add_to_hotbar(t)
			Game.say("Tool: " + str(ItemDB.get_def(t).get("name", t)))
			return

## F: grab what you are aiming at (any item equipped), or let go of it.
func toggle_grab() -> void:
	if tools.held:
		tools.release(false)
	else:
		tools.grab()

func _on_action(a: String, down: bool) -> void:
	match a:
		"grab":
			if vr:
				# VR: hold the grip to hold the object, let go to let go (it leaves at your hand's speed)
				if down:
					if not tools.held:
						tools.grab()
				elif tools.held:
					tools.release(false)
			elif down:
				toggle_grab()
		"tool":
			if down:
				cycle_tool()
		"reset":
			if down:
				Game.reset_aimed_object()
		"step":
			if down:
				Game.step_frame()
		"attack":
			if down:
				if sprinting:
					_sprint_latched = false
				combat.attack_pressed()
			else:
				combat.attack_released()
		"aim":
			if int(Settings.g("aim_mode", 0)) == 1:
				if down:
					_aim_latched = not _aim_latched
			else:
				_aim_latched = down
			_aim_forced_off = false
		"attach":
			if down:
				combat.cycle_attachments()
		"reload":
			if down:
				if tools.held:
					tools.release(true)
				else:
					combat.reload()
		"jump":
			if down:
				_jump_buf = JUMP_BUFFER
		"crouch":
			if int(Settings.g("crouch_mode", 0)) == 0:
				if down:
					_crouch_latched = not _crouch_latched
			else:
				_crouch_latched = down
		"interact":
			if down:
				interact()
		"sprint":
			if int(Settings.g("sprint_mode", 0)) == 0:
				if down:
					_sprint_latched = not _sprint_latched
			else:
				_sprint_latched = down
		"next":
			if down:
				_cycle(1)
		"prev":
			if down:
				_cycle(-1)
		"cam":
			if down:
				toggle_camera()
		"undo":
			if down:
				Game.undo()
		"pause_sim":
			if down:
				Game.set_frozen(not Game.frozen)

func _update_look(rd: float) -> void:
	if vr:
		_look_accum = Vector2.ZERO
		_last_look_rad = Vector2.ZERO
		return
	var sens := float(Settings.g("look_sensitivity", 1.0)) * 0.0030
	var look := _look_accum
	_look_accum = Vector2.ZERO
	# controller right stick with a response curve
	var dz := float(Settings.g("controller_deadzone", 0.15))
	var raw := Vector2(Input.get_axis("look_l", "look_r"), Input.get_axis("look_u", "look_d")) if not Game.ui_blocking else Vector2.ZERO
	var mag := raw.length()
	var stick := Vector2.ZERO
	if mag > dz:
		var m := (mag - dz) / (1.0 - dz)
		stick = raw / mag * (m * m) * 780.0 * rd
	look += stick
	if tools.consume_look(look):
		_last_look_rad = Vector2.ZERO
		return
	var aim_mult := lerpf(1.0, float(Settings.g("aim_sensitivity", 0.7)), ads) * (cam.fov / maxf(float(Settings.g("fov", 80.0)), 1.0))
	var inv := -1.0 if bool(Settings.g("invert_y", false)) else 1.0
	var dyaw := look.x * sens * aim_mult
	var dpitch := look.y * sens * aim_mult * inv
	yaw -= dyaw
	_pitch = clampf(_pitch - dpitch, deg_to_rad(-88.0), deg_to_rad(88.0))
	_last_look_rad = Vector2(dyaw, dpitch)

func _update_aim_blend(rd: float) -> void:
	var wants := _aim_latched and combat.can_aim() and not sprinting and not knocked_out and not _aim_forced_off
	if wants and ads < 0.0:
		ads = 0.0
	ads = move_toward(ads, 1.0 if wants else 0.0, rd * (7.5 if wants else 9.0))

func set_aim_forced_off() -> void:
	_aim_forced_off = true
	if int(Settings.g("aim_mode", 0)) == 1:
		_aim_latched = false

func _update_wall() -> void:
	if is_third_person() or viewmodel.item_node == null:
		_wall_t = 0.0
		viewmodel.wall = 0.0
		return
	var from := cam.global_position
	var to := from - cam.global_basis.z * 0.62
	var q := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD_ALL | Layers.PROP)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var target := 0.0
	if not hit.is_empty():
		target = clampf(1.0 - from.distance_to(hit["position"]) / 0.62, 0.0, 1.0)
	_wall_t = lerpf(_wall_t, target, 0.35)
	viewmodel.wall = _wall_t

# ------------------------------------------------------------------ camera

func _apply_view(rd: float) -> void:
	var alpha := Engine.get_physics_interpolation_fraction()
	var pos := _prev_pos.lerp(_cur_pos, clampf(alpha, 0.0, 1.0))
	# eye height follows the crouch smoothly
	var target_eye := EYE_CROUCH if crouching else EYE_STAND
	if knocked_out:
		target_eye = 0.35
	_eye_h = lerpf(_eye_h, target_eye, clampf(rd * 10.0, 0.0, 1.0)) if rd > 0.0 else target_eye
	_cam_y_off = lerpf(_cam_y_off, 0.0, clampf(rd * 12.0, 0.0, 1.0))
	# landing dip (damped spring)
	_land_v += (-_land_dip * 180.0 - _land_v * 16.0) * minf(rd, 0.05)
	_land_dip += _land_v * minf(rd, 0.05)
	# bob
	var bob_scale := float(Settings.g("head_bob", 0.6)) * (1.0 - ads * 0.8)
	var hs := horizontal_speed()
	var on_ground := is_on_floor()
	var bob_amp := clampf(hs / WALK, 0.0, 1.6) if on_ground else 0.0
	var bob_off := Vector3(sin(_bob_t) * 0.018, absf(cos(_bob_t)) * 0.032 - 0.016, 0) * bob_amp * bob_scale
	rig.global_position = pos + Vector3(0, _eye_h + _cam_y_off + _land_dip, 0) + rig.global_basis * bob_off * (0.0 if is_third_person() else 1.0)
	# shake
	var shake := Vector2.ZERO
	if _trauma > 0.0 and bool(Settings.g("screen_shake", true)):
		var s := _trauma * _trauma * 0.04 * float(Settings.g("camera_shake", 0.6)) * 1.6
		shake = Vector2(randf_range(-s, s), randf_range(-s, s))
	_trauma = maxf(0.0, _trauma - rd * 1.8)
	# recoil recovers quickly (spring back)
	_recoil = lerpf(_recoil, 0.0, clampf(rd * 7.0, 0.0, 1.0))
	_recoil_yaw = lerpf(_recoil_yaw, 0.0, clampf(rd * 7.0, 0.0, 1.0))
	# strafe lean
	var strafe := 0.0
	if rd > 0.0:
		var right := Vector3(cos(yaw), 0, -sin(yaw))
		strafe = (_hvel.x * right.x + _hvel.y * right.z) / SPRINT
	_lean = lerpf(_lean, -strafe * deg_to_rad(1.3) * bob_scale, clampf(rd * 8.0, 0.0, 1.0))
	var roll := _lean
	if knocked_out:
		roll = deg_to_rad(70.0)
	rig.rotation = Vector3(0, yaw + _recoil_yaw, 0)
	head.rotation = Vector3(_pitch + _recoil + shake.x, shake.y, roll)
	# field of view
	var base := float(Settings.g("fov", 80.0))
	var zoom := float(Settings.g("ads_zoom", 0.82))
	var target_fov := lerpf(base, base * zoom, smoothstep(0.0, 1.0, ads))
	if sprinting:
		target_fov += 4.0
	_fov = lerpf(_fov, target_fov, clampf(rd * 10.0, 0.0, 1.0)) if rd > 0.0 else target_fov
	cam.fov = _fov

func add_recoil(pitch_rad: float, yaw_rad: float) -> void:
	_recoil += pitch_rad
	_recoil_yaw += yaw_rad
	# a quarter of the climb is permanent: the player has to pull down
	_pitch = clampf(_pitch + pitch_rad * 0.25, deg_to_rad(-88.0), deg_to_rad(88.0))

func add_trauma(t: float) -> void:
	_trauma = minf(1.0, _trauma + t)

func haptic(ms: int, strength: float) -> void:
	if not bool(Settings.g("haptics", true)):
		return
	if vr and Vr.rig:
		Vr.rig.pulse(Vr.rig.aim_hand(), strength, ms / 1000.0)
		return
	if DisplayServer.is_touchscreen_available() and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, strength)
	if bool(Settings.g("controller_vibration", true)) and Input.get_connected_joypads().size() > 0:
		Input.start_joy_vibration(Input.get_connected_joypads()[0], strength * 0.6, strength, ms / 1000.0)

func _update_viewmodel(rd: float) -> void:
	var vm := viewmodel
	vm.ads = ads
	vm.sprint = move_toward(vm.sprint, 1.0 if sprinting else 0.0, rd * 6.0)
	vm.crouch = move_toward(vm.crouch, 1.0 if crouching else 0.0, rd * 6.0)
	vm.speed01 = clampf(horizontal_speed() / WALK, 0.0, 1.6) if is_on_floor() else 0.0
	vm.bob_t = _bob_t
	vm.air = clampf(-_vy / 8.0, -1.0, 1.0) if not is_on_floor() else 0.0
	vm.look_delta += _last_look_rad
	vm.visible = not is_third_person() and not knocked_out
	vm.update(rd)

# ------------------------------------------------------------------ movement (physics tick)

func horizontal_speed() -> float:
	return _hvel.length()

func _move_vec() -> Vector2:
	var kb := Input.get_vector("move_l", "move_r", "move_f", "move_b", float(Settings.g("controller_deadzone", 0.15))) if not Game.ui_blocking else Vector2.ZERO
	var mv := move_input if move_input.length() > kb.length() else kb
	if Game.ui_blocking:
		return Vector2.ZERO
	var len := mv.length()
	if len < 0.02:
		return Vector2.ZERO
	# move sensitivity bends the joystick response curve
	var sens := clampf(float(Settings.g("move_sensitivity", 1.0)), 0.4, 2.0)
	return mv / len * clampf(pow(len, 1.0 / sens), 0.0, 1.0)

func _physics_process(delta: float) -> void:
	var rd := Game.real_delta(delta)
	_prev_pos = _cur_pos
	if knocked_out:
		_hvel = _hvel.move_toward(Vector2.ZERO, 12.0 * rd)
		_step_move(delta, rd, Vector2.ZERO, 0.0)
		_cur_pos = global_position
		return
	var mv := _move_vec()
	var has_input := mv.length() > 0.05
	var floor_now := is_on_floor()
	# sprint state: latched button, or the stick pushed to its edge (auto sprint)
	var forward := -mv.y
	var stick_edge := move_input.length() > 0.96 and bool(Settings.g("auto_sprint", true))
	var want_sprint := (_sprint_latched or stick_edge or Input.is_action_pressed("sprint")) and forward > 0.35
	sprinting = want_sprint and not crouching and ads < 0.3 and not combat.reloading() and has_input and (floor_now or sprinting)
	if not has_input and int(Settings.g("sprint_mode", 0)) == 0:
		_sprint_latched = false
	# crouch: hold or toggle; stand only when there is headroom
	var want_crouch := _crouch_latched
	if want_crouch:
		if not crouching:
			crouching = true
	elif crouching and _can_stand():
		crouching = false
	var h := CROUCH_H if crouching else STAND_H
	_cap.height = move_toward(_cap.height, h, rd * 5.5)
	_col.position.y = _cap.height * 0.5
	# wish velocity (camera relative)
	var speed := CROUCH_SPEED if crouching else (SPRINT if sprinting else WALK)
	speed *= lerpf(1.0, 0.68, ads)
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var wish := (right * mv.x + fwd * -mv.y) * speed
	var accel := AIR_ACCEL
	if floor_now:
		accel = (SPRINT_ACCEL if sprinting else GROUND_ACCEL) if has_input else GROUND_DECEL
	_hvel = _hvel.move_toward(wish, accel * rd * (speed / WALK if has_input else 1.0))
	# jump with coyote time and buffering
	_coyote = COYOTE if floor_now else maxf(0.0, _coyote - rd)
	_jump_buf = maxf(0.0, _jump_buf - rd)
	if _jump_buf > 0.0 and _coyote > 0.0 and (not crouching or _can_stand()):
		_vy = JUMP
		_coyote = 0.0
		_jump_buf = 0.0
		crouching = false
		_crouch_latched = false
		floor_snap_length = 0.0
		Sfx.play3d("step_" + _surface_cache, global_position, -10.0, 0.8)
	if floor_now and _vy <= 0.0:
		if _air_vy < -3.0:
			_on_land(-_air_vy)
		_air_vy = 0.0
		_vy = 0.0
		floor_snap_length = 0.4
	else:
		_vy -= Game.gravity * rd
		_air_vy = minf(_air_vy, _vy)
		if _vy <= 0.0:
			floor_snap_length = 0.4
	_step_move(delta, rd, mv, speed)
	_cur_pos = global_position
	# footsteps and bob phase
	var hs := horizontal_speed()
	if is_on_floor() and hs > 0.4:
		_step_acc += hs * rd
		_bob_t += hs * rd * (1.55 if sprinting else 1.9)
		var stride := 2.0 if sprinting else (1.0 if crouching else 1.45)
		if _step_acc > stride:
			_step_acc = 0.0
			_surface_cache = _surface_below()
			var vol := -17.0 if crouching else (-6.0 if sprinting else -10.0)
			Sfx.play3d("step_" + _surface_cache, global_position, vol)
			if sprinting:
				Game.emit_noise(global_position, 6.0, "steps", self)
	elif hs < 0.1:
		_bob_t = lerpf(_bob_t, roundf(_bob_t / PI) * PI, clampf(rd * 6.0, 0.0, 1.0))

func _step_move(delta: float, rd: float, mv: Vector2, _speed: float) -> void:
	var ts := maxf(Engine.time_scale, 0.001)
	velocity = Vector3(_hvel.x, _vy, _hvel.y) / ts
	var before := global_position
	move_and_slide()
	var after_v := velocity * ts
	# step up low ledges that block the way
	if is_on_floor() and mv.length() > 0.2 and get_slide_collision_count() > 0:
		_try_step_up(_hvel, ts)
	_hvel = Vector2(after_v.x, after_v.z)
	_vy = after_v.y
	if is_on_floor() and _vy < 0.0:
		_vy = 0.0
	# push dynamic bodies
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var col := c.get_collider()
		if col is RigidBody3D and not (col as RigidBody3D).freeze:
			var rb := col as RigidBody3D
			var push := -c.get_normal()
			push.y = 0
			rb.apply_central_impulse(push * clampf(_hvel.length() * 0.8, 0.0, 6.0) * minf(1.0, rb.mass / 10.0) * delta * 10.0)
	# tiny drift protection when standing still on the floor
	if _hvel.length() < 0.02:
		_hvel = Vector2.ZERO
	if global_position.distance_to(before) > 3.0 and rd > 0.0:
		_prev_pos = global_position

func _try_step_up(hv: Vector2, ts: float) -> void:
	if hv.length() < 0.5:
		return
	var dir := Vector3(hv.x, 0, hv.y).normalized()
	# only when a near-vertical surface is directly in front
	var wall_hit := false
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		if n.y < 0.25 and n.dot(dir) < -0.3:
			wall_hit = true
			break
	if not wall_hit:
		return
	var xf := global_transform
	if test_move(xf, Vector3.UP * STEP_H):
		return
	var up := xf.translated(Vector3.UP * STEP_H)
	var fwd := dir * 0.16
	if test_move(up, fwd):
		return
	var fwd_xf := up.translated(fwd)
	var res := KinematicCollision3D.new()
	if not test_move(fwd_xf, Vector3.DOWN * (STEP_H + 0.02), res):
		return
	if res.get_normal().y < 0.7:
		return
	var new_pos := fwd_xf.origin + res.get_travel()
	var dy := new_pos.y - global_position.y
	if dy < 0.03:
		return
	global_position = new_pos
	_cam_y_off -= dy
	_prev_pos.y = new_pos.y

func _can_stand() -> bool:
	var extra := STAND_H - _cap.height
	if extra <= 0.01:
		return true
	return not test_move(global_transform, Vector3.UP * (extra + 0.04))

func _on_land(speed: float) -> void:
	_land_v += -clampf(speed, 0.0, 14.0) * 0.55
	var surf := _surface_below()
	_surface_cache = surf
	Sfx.play3d("step_" + surf, global_position, clampf(-14.0 + speed, -12.0, -2.0), 0.85)
	add_trauma(clampf((speed - 5.0) / 20.0, 0.0, 0.4))
	viewmodel.kick(Vector3(0, -0.012, 0.0) * clampf(speed / 6.0, 0.0, 1.5), Vector3(-2.5, 0, 0))
	if speed > 11.0:
		take_damage((speed - 11.0) * 8.0, Vector3.UP)
		haptic(40, 0.6)
	elif speed > 6.0:
		haptic(15, 0.25)

func _surface_below() -> String:
	var from := global_position + Vector3(0, 0.4, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -1.1, 0), Layers.FLOOR_RAY | Layers.PROP)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return "concrete"
	var sf := str((hit["collider"] as Object).get_meta("surface", "concrete"))
	if sf == "asphalt":
		sf = "gravel"
	return sf if sf in ["concrete", "metal", "grass", "wood", "gravel"] else "concrete"

# ------------------------------------------------------------------ aiming

func cam_origin() -> Vector3:
	return cam.global_position

func cam_forward() -> Vector3:
	return -cam.global_basis.z

func muzzle_pos() -> Vector3:
	if is_third_person() and is_instance_valid(_tp_model):
		var m := _tp_model.get_node_or_null("muzzle") as Node3D
		if m:
			return m.global_position
	elif viewmodel.item_node:
		return viewmodel.muzzle_pos()
	return cam_origin() + cam_forward() * 0.5

## Ray from the camera. In third person it starts at the head so walls behind the
## player do not block it.
func ray(dist: float, mask: int, areas: bool = true) -> Dictionary:
	var from := cam_origin()
	var dir := cam_forward()
	if is_third_person():
		var head_pos := head.global_position
		from = head_pos + dir * maxf(0.0, (head_pos - from).dot(dir))
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * dist, mask)
	q.collide_with_areas = areas
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		hit["from"] = from
	return hit

func _update_aim() -> void:
	var hit := ray(40.0, Layers.SHOT_MASK)
	aim_target = null
	aim_dist = 999.0
	if hit.is_empty():
		return
	aim_target = hit["collider"]
	aim_point = hit["position"]
	aim_dist = (hit["from"] as Vector3).distance_to(aim_point)
	var root := Game.owner_root(aim_target)
	if root and (root.is_in_group("spawnable") or root.is_in_group("npc")) and aim_dist < 15.0:
		Game.selected = root

func aimed_npc(max_dist: float) -> Npc:
	if aim_target == null or aim_dist > max_dist:
		return null
	var r := Game.owner_root(aim_target)
	return r as Npc if r is Npc else null

## True when the player is pointing a weapon at this NPC (used by NPC fear).
func is_threatening(npc: Node3D) -> bool:
	var def := ItemDB.get_def(item)
	if def.get("kind", "") != "weapon" or knocked_out:
		return false
	var to := npc.global_position + Vector3(0, 1.2, 0) - cam_origin()
	var d := to.length()
	var gun := bool(def.get("gun", false))
	var limit := 25.0 if gun else 4.0
	if d > limit:
		return false
	return cam_forward().dot(to / d) > (0.96 if gun else 0.7)

# ------------------------------------------------------------------ equipment

func _on_hotbar_changed() -> void:
	equip(Game.current_item())

func is_switching() -> bool:
	return viewmodel != null and viewmodel.switching()

func equip(id: String) -> void:
	if id == item and viewmodel.item_node != null:
		return
	combat.cancel()
	tools.on_equip(id)
	_aim_latched = false
	_aim_forced_off = false
	item = id
	viewmodel.switch_item(id, _on_swapped)
	Sfx.play2d("ui_click", -14.0)

func _on_swapped() -> void:
	_apply_flashlight()
	if _tp_model:
		_tp_model.queue_free()
		_tp_model = null
	if item == "" or not is_instance_valid(body_rig):
		return                  # no body model in VR: the hands hold the item
	_tp_model = Models.build(item)
	(body_rig.vis["lower_arm_r"] as Node3D).add_child(_tp_model)
	_tp_model.position = Vector3(0, -0.31, -0.02)
	_tp_model.rotation_degrees = Vector3(-90, 0, 0)
	_tp_model.visible = is_third_person()
	_no_shadow(_tp_model)

func _no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadow(c)

func reload() -> void:
	combat.reload()

## Context buttons the HUD should show right now.
func context_actions() -> Array:
	var out: Array = []
	if combat.is_gun() and combat.can_reload():
		out.append({"id": "reload", "label": "Reload"})
	out.append_array(tools.context_actions())
	return out

# ------------------------------------------------------------------ placing spawned objects (fallback)

func spawn_in_front(id: String) -> Node3D:
	var hit := ray(10.0, Layers.WORLD_ALL | Layers.PROP, false)
	var pos: Vector3
	if hit.is_empty():
		pos = cam_origin() + cam_forward() * 3.0
	else:
		var n: Vector3 = hit["normal"]
		pos = hit["position"] + n * 0.6
		if n.y > 0.6:
			pos = hit["position"] + Vector3(0, 0.05, 0)
	if ItemDB.get_def(id).get("kind", "") == "prop":
		pos.y += 0.6
	return Game.spawn(id, Transform3D(Basis(Vector3.UP, yaw + PI), pos))

# ------------------------------------------------------------------ interact

func _interactable() -> Node:
	if aim_target == null or aim_dist > 3.2:
		return null
	var cur: Node = aim_target
	for i in 3:
		if cur == null:
			break
		if cur.has_method("interact_label") and cur.has_method("interact") and not cur is Npc and str(cur.call("interact_label")) != "":
			return cur
		cur = cur.get_parent()
	return null

func interact_label() -> String:
	if tools.held:
		return "Drop"
	var it := _interactable()
	if it:
		return str(it.call("interact_label"))
	if aim_target == null or aim_dist > 3.0:
		return ""
	var npc := aimed_npc(3.0)
	if npc:
		return npc.interact_hint()
	if aim_target is Prop and (aim_target as Prop).mass <= 60.0:
		return "Carry"
	return ""

func interact() -> void:
	if tools.held:
		tools.release(false)
		return
	var it := _interactable()
	if it:
		it.call("interact")
		return
	var npc := aimed_npc(3.0)
	if npc:
		var msg := npc.interact()
		if msg != "":
			Game.say(msg)
		return
	if aim_target is Prop and aim_dist <= 3.0 and (aim_target as Prop).mass <= 60.0:
		var pr := aim_target as Prop
		if pr.freeze:
			pr.freeze = false
		tools.held = pr
		tools._held_local = Vector3.ZERO
		tools.hold_dist = 1.7
		pr.set_meta("grabbed", true)

# ------------------------------------------------------------------ health

func take_damage(amount: float, _from_dir: Vector3) -> void:
	if knocked_out:
		return
	hp -= amount
	_since_hit = 0.0
	hurt_flash = minf(1.0, hurt_flash + amount / 30.0)
	add_trauma(amount / 40.0)
	haptic(40, clampf(amount / 40.0, 0.2, 1.0))
	Sfx.play2d("impact_flesh", -4.0, 1.0, "SFX")
	if hp <= 0.0:
		hp = 0.0
		knocked_out = true
		_ko_t = 3.0
		tools.release(false)
		combat.cancel()
		Game.say("You were knocked out")

func _update_health(rd: float) -> void:
	_since_hit += rd
	hurt_flash = maxf(0.0, hurt_flash - rd * 1.5)
	if _since_hit > 5.0 and hp < 100.0 and not knocked_out:
		hp = minf(100.0, hp + 4.0 * rd)

func respawn() -> void:
	tools.release(false)
	combat.cancel()
	knocked_out = false
	hp = 100.0
	_hvel = Vector2.ZERO
	_vy = 0.0
	global_position = Game.spawn_point
	_prev_pos = global_position
	_cur_pos = global_position
	yaw = 0.0
	_pitch = 0.0
	crouching = false
	_crouch_latched = false

# ------------------------------------------------------------------ third-person body

func _update_body(rd: float) -> void:
	if not is_third_person() or not is_instance_valid(body_rig):
		return
	body_rig.rotation.y = yaw
	var hs := horizontal_speed()
	var mode := "idle"
	if not is_on_floor():
		mode = "stagger"
	elif crouching:
		mode = "crouch"
	elif hs > 4.5:
		mode = "run"
	elif hs > 0.3:
		mode = "walk"
	body_rig.animate(mode, _bob_t * 2.0, hs, {}, Time.get_ticks_msec() / 1000.0, 2.0, rd)
	var ua: Node3D = body_rig.bones["upper_arm_r"]
	var la: Node3D = body_rig.bones["lower_arm_r"]
	var kind: String = ItemDB.get_def(item).get("kind", "")
	if kind == "weapon" or kind == "tool":
		var aim_pitch := _pitch + PI / 2.0
		if ItemDB.get_def(item).has("melee"):
			var t := viewmodel.progress() if viewmodel.anim == "swing" else 0.0
			ua.rotation = Vector3(1.0 + sin(t * PI) * 1.2, 0, 0.2 - sin(t * PI) * 0.6)
			la.rotation = Vector3(0.8, 0, 0)
		else:
			ua.rotation = Vector3(aim_pitch, 0, 0.1)
			la.rotation = Vector3(0.05, 0, 0)
			var ul: Node3D = body_rig.bones["upper_arm_l"]
			ul.rotation = Vector3(aim_pitch, 0, -0.45)
			(body_rig.bones["lower_arm_l"] as Node3D).rotation = Vector3(0.4, 0, 0)
	elif kind == "medical":
		ua.rotation = Vector3(0.9, 0, 0)
		la.rotation = Vector3(0.9, 0, 0)
	(body_rig.bones["head"] as Node3D).rotation.x = -_pitch * 0.6

# ------------------------------------------------------------------ save

func serialize() -> Dictionary:
	return {"pos": SaveSystem.a3(global_position), "yaw": yaw, "pitch": _pitch, "hp": hp, "ammo": combat.ammo}

func deserialize(d: Dictionary) -> void:
	if d.is_empty():
		return
	global_position = SaveSystem.v3(d.get("pos"), Game.spawn_point)
	_prev_pos = global_position
	_cur_pos = global_position
	yaw = float(d.get("yaw", 0.0))
	_pitch = float(d.get("pitch", 0.0))
	hp = float(d.get("hp", 100.0))
	combat.ammo = int(d.get("ammo", combat.ammo))
	_hvel = Vector2.ZERO
	_vy = 0.0
