class_name VrRig
extends Node3D
## The player's body in VR: tracked head and controllers, room-scale movement, turning,
## comfort vignette and the mapping from controller input to the game's actions.
##
## The existing first-person player keeps doing the gameplay. This rig
##  * moves the XR origin so the tracked head stays above the player's collision capsule,
##    and pushes the capsule when you physically walk (walls stop it),
##  * makes the player's aim camera follow the dominant controller, so every ray (shots,
##    grab, interact, tools, placement) comes out of your hand,
##  * turns the stick, trigger, grip and buttons into the same actions the keyboard
##    and touch screen use.
##
## `button()`, `analog()` and `stick()` are what the OpenXR signals call; the automated
## tests call them directly, so the mapping is verified without a headset.

signal menu_requested
signal pause_requested
signal back_requested

const TRIGGER_ON := 0.65
const TRIGGER_OFF := 0.35
const DEADZONE := 0.18

var player: PlayerController
var origin: XROrigin3D
var head: XRCamera3D
var hands := {}          # "left" / "right" -> XRController3D (grip pose)
var aims := {}           # "left" / "right" -> XRNode3D (aim pose, points where the hand points)
var turn_yaw := 0.0      # accumulated snap / smooth turning
var comfort := 0.0       # current vignette strength 0..1
var fade := 0.0          # full-screen black (knocked out)
var chord := false       # free-hand grip held: second layer of buttons
var item_hand := ""      # the hand the drawn item is in (set when it is drawn from the belt)
var pointer_hand := "right"
var debug_comfort := -1.0   # screenshots: force a vignette strength

var _stick := {"left": Vector2.ZERO, "right": Vector2.ZERO}
var _trig := {"left": false, "right": false}
var _grip := {"left": false, "right": false}
var press_any := Callable()   # while set, the next controller press calls it (first-run warning)
var _raw := {"left": [0.0, 0.0], "right": [0.0, 0.0]}   # last trigger / grip values reported by each controller
var _grip_mode := {}     # hand -> "belt" | "grab" | "chord" | "steady" while its grip is squeezed
var _down := {}          # "role_button" -> action that was pressed (so release matches)
var _snap_ready := true
var _flick_ready := true
var _last_head := Vector3.ZERO
var _has_last := false
var _blocked := 0.0
var _wheel_t := 0.0
var _laser := {}
var _dot: MeshInstance3D
var _vig: MeshInstance3D
var _vig_mat: ShaderMaterial
var _visual := {}
var _mat_laser: StandardMaterial3D

const VIGNETTE := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 0.0;
varying vec2 uvp;
void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	uvp = VERTEX.xy;
}
void fragment() {
	float r = length(uvp * vec2(0.8, 1.0));
	float v = smoothstep(1.0 - strength * 0.8, 1.15, r) * clamp(strength * 1.4, 0.0, 1.0);
	ALBEDO = vec3(0.0);
	ALPHA = clamp(max(v, fade), 0.0, 1.0);
}
"""

# ------------------------------------------------------------------ setup

func setup(p: PlayerController) -> void:
	player = p
	name = "VrRig"
	process_priority = -100
	origin = XROrigin3D.new()
	origin.name = "XROrigin"
	add_child(origin)
	head = XRCamera3D.new()
	head.name = "Head"
	head.near = 0.05
	head.far = 240.0
	head.position = Vector3(0, 1.62, 0)
	origin.add_child(head)
	head.current = true
	for h in ["left", "right"]:
		var c := XRController3D.new()
		c.name = "Hand_" + h
		c.tracker = "%s_hand" % h
		c.pose = "grip"
		origin.add_child(c)
		hands[h] = c
		c.button_pressed.connect(_on_button.bind(h, true))
		c.button_released.connect(_on_button.bind(h, false))
		c.input_float_changed.connect(_on_float.bind(h))
		c.input_vector2_changed.connect(_on_vec2.bind(h))
		var a := XRNode3D.new()
		a.name = "Aim_" + h
		a.tracker = "%s_hand" % h
		a.pose = "aim"
		origin.add_child(a)
		aims[h] = a
		_visual[h] = _make_controller()
		c.add_child(_visual[h])
	apply_hand_opacity()
	if not Settings.changed.is_connected(apply_hand_opacity):
		Settings.changed.connect(apply_hand_opacity)
	_build_laser()
	_build_vignette()
	if Vr.simulated:
		# no tracking in the simulation: put the hands where a standing player holds them
		for h in ["left", "right"]:
			var sx := -0.22 if h == "left" else 0.22
			(hands[h] as Node3D).transform = Transform3D(Basis.IDENTITY, Vector3(sx, 1.15, -0.3))
			(aims[h] as Node3D).transform = Transform3D(Basis.IDENTITY, Vector3(sx, 1.15, -0.3))
	item_hand = dom()
	player.enter_vr()
	Game.ui_state_changed.connect(_on_ui_state)
	_place_origin()
	_update_cam()

func dom() -> String:
	return "left" if bool(Settings.g("vr_lefty", false)) else "right"

func off() -> String:
	return "right" if bool(Settings.g("vr_lefty", false)) else "left"

## The hand that holds (and aims) the drawn item; the dominant hand when nothing is drawn.
func aim_hand() -> String:
	if Game.holstered or item_hand == "":
		return dom()
	return item_hand

func other_hand() -> String:
	return "left" if aim_hand() == "right" else "right"

func hand_pos(hand: String) -> Vector3:
	return (hands[hand] as Node3D).global_position

## True while a two-handed weapon is held with the free hand steadying it.
func two_hand_aiming() -> bool:
	if Game.holstered or Game.ui_blocking:
		return false
	if not bool(ItemDB.get_def(Game.current_item()).get("two_handed", false)):
		return false
	var oh := other_hand()
	if str(_grip_mode.get(oh, "")) != "steady":
		return false
	var d := hand_pos(oh).distance_to((aims[aim_hand()] as Node3D).global_position)
	return d > 0.08 and d < 0.8

func _role(hand: String) -> String:
	return "dom" if hand == dom() else "off"

# ------------------------------------------------------------------ input from the controllers

func _on_button(name_: String, hand: String, down: bool) -> void:
	button(hand, name_, down)

func _on_float(name_: String, value: float, hand: String) -> void:
	analog(hand, name_, value)

func _on_vec2(name_: String, value: Vector2, hand: String) -> void:
	if name_ == "primary":
		stick(hand, value)

## Analog trigger and grip with hysteresis.
func analog(hand: String, name_: String, v: float) -> void:
	if name_ == "trigger":
		_raw[hand][0] = v
	elif name_ == "grip":
		_raw[hand][1] = v
	if name_ == "trigger":
		var was: bool = _trig[hand]
		var now := v > (TRIGGER_OFF if was else TRIGGER_ON)
		if now != was:
			_trig[hand] = now
			_on_trigger(hand, now)
	elif name_ == "grip":
		var was2: bool = _grip[hand]
		var now2 := v > (TRIGGER_OFF if was2 else TRIGGER_ON)
		if now2 != was2:
			_grip[hand] = now2
			_on_grip(hand, now2)

## One line for the start-up status readout in the headset.
func status_text() -> String:
	var tr := {}
	for h in ["left", "right"]:
		tr[h] = "ok" if (hands.has(h) and (hands[h] as XRController3D).get_has_tracking_data()) else "none"
	return "Impact Lab %s  %d fps\n%s\nhands L:%s R:%s  trig %.1f/%.1f  grip %.1f/%.1f" % [
		str(ProjectSettings.get_setting("application/config/version", "?")), Engine.get_frames_per_second(),
		"MENU OPEN: press A or X to continue" if Game.ui_blocking else "playing: squeeze grip at your hip to draw",
		tr["left"], tr["right"], _raw["left"][0], _raw["right"][0], _raw["left"][1], _raw["right"][1]]

func _pressed_any() -> bool:
	if press_any.is_valid():
		press_any.call()
		return true
	return false

func _on_trigger(hand: String, down: bool) -> void:
	if down and _pressed_any():
		return
	if Game.ui_blocking:
		if down:
			pointer_hand = hand
		return
	if hand == aim_hand():
		player.press("attack", down)

## Grip: near a holster it draws / holsters; with the item hand it grabs objects; with the
## free hand it steadies a two-handed weapon, otherwise it holds the button-chord layer.
func _on_grip(hand: String, down: bool) -> void:
	if down and _pressed_any():
		return
	if Game.ui_blocking:
		if down and _role(hand) == "off" and Vr.ui:
			Vr.ui.recentre_menu()
		return
	if down:
		if Vr.belt and Vr.belt.try_grip(hand):
			_grip_mode[hand] = "belt"
			return
		if hand == aim_hand():
			_grip_mode[hand] = "grab"
			player.press("grab", true)
		elif not Game.holstered and bool(ItemDB.get_def(Game.current_item()).get("two_handed", false)):
			_grip_mode[hand] = "steady"
		else:
			_grip_mode[hand] = "chord"
			chord = true
	else:
		var mode := str(_grip_mode.get(hand, ""))
		_grip_mode.erase(hand)
		if mode == "grab":
			player.press("grab", false)
		elif mode == "chord":
			chord = false

const PLAIN := {"dom_ax_button": "jump", "dom_by_button": "interact", "dom_primary_click": "crouch",
	"off_ax_button": "reload", "off_primary_click": "sprint"}
const CHORD := {"dom_ax_button": "reset", "dom_by_button": "undo", "off_ax_button": "tool",
	"off_by_button": "pause_sim", "dom_primary_click": "step", "off_primary_click": "attach"}

func button(hand: String, name_: String, down: bool) -> void:
	if down and name_ != "menu_button" and _pressed_any():
		return
	var role := _role(hand)
	var key := role + "_" + name_
	if Game.ui_blocking:
		if down:
			if key == "dom_by_button":
				back_requested.emit()
			elif key == "off_by_button":
				menu_requested.emit()
			elif name_ == "menu_button":
				pause_requested.emit()
		return
	if name_ == "menu_button":
		if down:
			pause_requested.emit()
		return
	if key == "off_by_button" and not chord:
		if down:
			menu_requested.emit()
		return
	if down:
		var action: String = CHORD.get(key, "") if chord else PLAIN.get(key, "")
		if action == "":
			return
		_down[key] = action
		player.press(action, true)
	else:
		if _down.has(key):
			player.press(str(_down[key]), false)
			_down.erase(key)

## Thumbstick of one hand.
func stick(hand: String, v: Vector2) -> void:
	_stick[hand] = v
	if Game.ui_blocking:
		return
	if _role(hand) == "dom":
		# up / down flicks change the item (or the distance of a held object)
		if absf(v.y) < 0.4:
			_flick_ready = true
		elif _flick_ready and absf(v.y) > 0.75:
			_flick_ready = false
			var up := v.y > 0.0
			if player.tools and player.tools.held:
				player.tools.wheel(1 if up else -1)
			else:
				var n := Game.hotbar.size()
				if n > 0:
					Game.select_slot((Game.hotbar_index + (1 if up else -1) + n) % n)

func _on_ui_state(blocking: bool) -> void:
	_down.clear()
	_grip_mode.clear()
	chord = false
	_snap_ready = true
	if blocking:
		_trig = {"left": false, "right": false}
		pointer_hand = dom()
	else:
		# a trigger still held when the menu closes must not start firing
		for h in ["left", "right"]:
			_trig[h] = false
			_grip[h] = false

# ------------------------------------------------------------------ per frame

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var rd := Game.real_delta(delta)
	_sample_hands(rd)
	_follow_body(rd)
	_update_turn(rd)
	_place_origin()
	_update_cam()
	_update_yaw()
	_update_move()
	_update_comfort(rd)
	_update_pointer(rd)

## --- hand motion, for throwing: world-space positions of each hand over the last fraction of a second.
const SAMPLE_WINDOW := 0.12
var _clock := 0.0
var _samples := {"left": [], "right": []}

func _sample_hands(rd: float) -> void:
	_clock += rd
	for h in _samples:
		if not hands.has(h):
			continue
		var arr: Array = _samples[h]
		arr.append([_clock, (hands[h] as Node3D).global_position])
		while arr.size() > 2 and _clock - float(arr[0][0]) > SAMPLE_WINDOW:
			arr.pop_front()

## Speed and direction of a hand in m/s (world space), over the last ~0.12 s. Slow motion is
## undone so a throw feels the same whatever the time scale.
func hand_velocity(hand: String) -> Vector3:
	var arr: Array = _samples.get(hand, [])
	if arr.size() < 2:
		return Vector3.ZERO
	var dt := float(arr[arr.size() - 1][0]) - float(arr[0][0])
	if dt < 0.02:
		return Vector3.ZERO
	var v: Vector3 = ((arr[arr.size() - 1][1] as Vector3) - (arr[0][1] as Vector3)) / dt
	return v / maxf(Engine.time_scale, 0.05)

## Physical walking: the head's movement in the play space pushes the player's capsule.
func _follow_body(rd: float) -> void:
	var hl := head.position
	var hxz := Vector3(hl.x, 0.0, hl.z)
	if _has_last and not player.knocked_out:
		var d := origin.global_basis * (hxz - _last_head)
		d.y = 0.0
		if d.length() > 0.0005:
			var moved := player.shift_body(d)
			_blocked = maxf((d - Vector3(moved.x, 0.0, moved.z)).length(), _blocked)
	_blocked = maxf(0.0, _blocked - maxf(_blocked, 0.2) * clampf(rd * 3.0, 0.0, 1.0))
	_last_head = hxz
	_has_last = true

func _update_turn(rd: float) -> void:
	if Game.ui_blocking:
		return
	var x: float = (_stick[dom()] as Vector2).x
	if int(Settings.g("vr_turn", 0)) == 0:
		if absf(x) < 0.4:
			_snap_ready = true
		elif _snap_ready and absf(x) > 0.75:
			_snap_ready = false
			turn(-signf(x) * float(Settings.g("vr_snap_deg", 30.0)))
	else:
		if absf(x) > DEADZONE:
			turn(-x * float(Settings.g("vr_smooth_speed", 110.0)) * rd)

## Turns the view about the head (degrees, positive = counter-clockwise from above).
func turn(deg: float) -> void:
	turn_yaw = wrapf(turn_yaw + deg_to_rad(deg), -PI, PI)

## Keeps the tracked head above the player's capsule.
func _place_origin() -> void:
	origin.global_basis = Basis(Vector3.UP, turn_yaw)
	var hl := head.position
	var feet := player.visual_position()
	var drop := clampf(PlayerController.EYE_STAND - player.eye_height(), 0.0, 1.4)
	var pos := feet - origin.global_basis * Vector3(hl.x, 0.0, hl.z)
	pos.y = feet.y - drop + clampf(float(Settings.g("vr_height", 0.0)), -0.5, 1.0)
	origin.global_position = pos

## The player's aim camera is the hand holding the item: all rays start there. With a
## two-handed weapon steadied by the other hand the aim runs along both hands.
func _update_cam() -> void:
	var xf: Transform3D = (aims[aim_hand()] as Node3D).global_transform
	var b := xf.basis.orthonormalized()
	var two := two_hand_aiming()
	if two:
		var dir := hand_pos(other_hand()) - xf.origin
		if dir.length() > 0.05:
			b = Basis.looking_at(dir.normalized(), b.y)
	player.two_handed = two
	player.cam.global_transform = Transform3D(b, xf.origin)

func _update_yaw() -> void:
	var src: Basis = head.global_basis
	if int(Settings.g("vr_move_dir", 0)) == 1:
		src = (aims[off()] as Node3D).global_basis
	var f := -src.z
	f.y = 0.0
	if f.length() < 0.25:
		f = src.y
		f.y = 0.0
		if f.length() < 0.05:
			return
	f = f.normalized()
	player.yaw = atan2(-f.x, -f.z)

func _update_move() -> void:
	if Game.ui_blocking:
		player.set_move(Vector2.ZERO)
		return
	var v: Vector2 = _stick[off()]
	var m := v.length()
	if m < DEADZONE:
		player.set_move(Vector2.ZERO)
		return
	var s := (m - DEADZONE) / (1.0 - DEADZONE)
	# OpenXR stick up is +y; the player's forward is -y
	player.set_move(Vector2(v.x / m * s, -v.y / m * s))

# ------------------------------------------------------------------ comfort

func _update_comfort(rd: float) -> void:
	var target := 0.0
	if bool(Settings.g("vr_vignette", true)):
		var speed := player.horizontal_speed()
		target = clampf(speed / 5.0, 0.0, 1.0) * 0.6
		if int(Settings.g("vr_turn", 0)) == 1:
			target = maxf(target, clampf(absf((_stick[dom()] as Vector2).x) - DEADZONE, 0.0, 1.0) * 0.5)
		target = maxf(target, clampf(_blocked * 6.0, 0.0, 0.85))
	if debug_comfort >= 0.0:
		target = debug_comfort
	comfort = lerpf(comfort, target, clampf(rd * 6.0, 0.0, 1.0))
	var f_target := 1.0 if player.knocked_out else 0.0
	fade = lerpf(fade, f_target, clampf(rd * 4.0, 0.0, 1.0))
	_vig_mat.set_shader_parameter("strength", comfort)
	_vig_mat.set_shader_parameter("fade", fade)
	_vig.visible = comfort > 0.01 or fade > 0.01

# ------------------------------------------------------------------ pointer / laser

func _update_pointer(rd: float) -> void:
	var ui_mode := Game.ui_blocking
	var ph := pointer_hand
	var dh := aim_hand()
	var from: Transform3D = (aims[ph] as Node3D).global_transform if ui_mode else (aims[dh] as Node3D).global_transform
	var dist := 3.0
	var hit_pos := Vector3.ZERO
	var has_hit := false
	if ui_mode and Vr.ui:
		var scroll := -(((_stick["left"] as Vector2).y) if absf((_stick["left"] as Vector2).y) > absf((_stick["right"] as Vector2).y) else (_stick["right"] as Vector2).y)
		_wheel_t -= rd
		var wheel := 0.0
		if absf(scroll) > 0.55 and _wheel_t <= 0.0:
			_wheel_t = 0.09
			wheel = signf(scroll)
		var info := Vr.ui.update_pointer(from, bool(_trig[ph]), wheel)
		if not info.is_empty():
			dist = float(info["dist"])
			hit_pos = info["point"]
			has_hit = true
	elif not ui_mode:
		if player.aim_target != null:
			dist = minf(player.aim_dist, 12.0)
			hit_pos = player.aim_point
			has_hit = true
		else:
			dist = 8.0
	for h in ["left", "right"]:
		var l: MeshInstance3D = _laser[h]
		var show: bool = (ui_mode and h == ph) or (not ui_mode and h == dh and bool(Settings.g("vr_laser", true)) and player.viewmodel.item_node != null and not player.two_handed)
		l.visible = show
		if show:
			l.scale = Vector3(1, 1, dist)
			l.position = Vector3(0, 0, -dist * 0.5)
	_dot.visible = has_hit and (ui_mode or bool(Settings.g("vr_laser", true)))
	if _dot.visible:
		_dot.global_position = hit_pos
		var sc := clampf(from.origin.distance_to(hit_pos) * 0.5, 0.4, 3.0)
		_dot.scale = Vector3.ONE * sc
	# the dominant controller is hidden while it holds an item
	for h in ["left", "right"]:
		(_visual[h] as Node3D).visible = not (h == dh and not ui_mode and player.viewmodel.item_node != null and not player.knocked_out)

func _build_laser() -> void:
	_mat_laser = StandardMaterial3D.new()
	_mat_laser.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_laser.albedo_color = Color(0.45, 0.85, 1.0, 0.55)
	_mat_laser.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for h in ["left", "right"]:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.0035, 0.0035, 1.0)
		m.mesh = bm
		m.material_override = _mat_laser
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		(aims[h] as Node3D).add_child(m)
		_laser[h] = m
	_dot = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.01
	sm.height = 0.02
	sm.radial_segments = 8
	sm.rings = 4
	_dot.mesh = sm
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(1.0, 0.35, 0.3)
	dm.no_depth_test = false
	_dot.material_override = dm
	_dot.top_level = true
	_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dot.visible = false
	add_child(_dot)

func _build_vignette() -> void:
	_vig = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_vig.mesh = q
	_vig.extra_cull_margin = 16384.0
	var sh := Shader.new()
	sh.code = VIGNETTE
	_vig_mat = ShaderMaterial.new()
	_vig_mat.shader = sh
	_vig_mat.render_priority = 127
	_vig.material_override = _vig_mat
	_vig.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vig.visible = false
	head.add_child(_vig)

## Materials of the drawn controllers; their opacity follows the "hand_opacity" setting.
var _ctrl_mats: Array[StandardMaterial3D] = []

func apply_hand_opacity() -> void:
	var a := clampf(float(Settings.g("hand_opacity", 0.35)), 0.0, 1.0)
	for m in _ctrl_mats:
		var c: Color = m.albedo_color
		c.a = a
		m.albedo_color = c
		m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if a >= 0.99 else BaseMaterial3D.TRANSPARENCY_ALPHA

## A simple Touch-style controller made of primitives.
func _make_controller() -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	_ctrl_mats.append(mat)
	mat.albedo_color = Color(0.1, 0.1, 0.11)
	mat.roughness = 0.45
	var grip := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.019
	cm.height = 0.125
	cm.radial_segments = 10
	cm.rings = 3
	grip.mesh = cm
	grip.material_override = mat
	grip.rotation_degrees = Vector3(90, 0, 0)
	grip.position = Vector3(0, 0, 0.02)
	root.add_child(grip)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.04
	tm.outer_radius = 0.05
	tm.rings = 18
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = mat
	ring.rotation_degrees = Vector3(70, 0, 0)
	ring.position = Vector3(0, 0.025, -0.06)
	root.add_child(ring)
	var top := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.011
	sm.height = 0.016
	sm.radial_segments = 8
	sm.rings = 4
	top.mesh = sm
	var tmat := StandardMaterial3D.new()
	_ctrl_mats.append(tmat)
	tmat.albedo_color = Color(0.3, 0.3, 0.33)
	top.material_override = tmat
	top.position = Vector3(0, 0.02, -0.025)
	root.add_child(top)
	for n in root.get_children():
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

# ------------------------------------------------------------------ misc

## Short buzz in a controller.
func pulse(hand: String, amp: float, secs: float) -> void:
	if Vr.interface == null or not bool(Settings.g("haptics", true)):
		return
	(hands[hand] as XRController3D).trigger_haptic_pulse("haptic", 0.0, clampf(amp, 0.0, 1.0), secs, 0.0)

func recentre() -> void:
	if Vr.interface != null:
		XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, true)
	turn_yaw = 0.0

## Head position in the world (for the UI placement).
func head_pos() -> Vector3:
	return head.global_position

func head_forward() -> Vector3:
	var f := -head.global_basis.z
	f.y = 0.0
	if f.length() < 0.2:
		f = Vector3(-sin(player.yaw), 0, -cos(player.yaw))
	return f.normalized()
