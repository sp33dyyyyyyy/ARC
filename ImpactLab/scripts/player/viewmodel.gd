class_name ViewModel
extends Node3D
## First-person arms and held item. Child of the camera.
##
## The item is posed from layered, smoothly blended offsets: rest pose, aim-down-sights,
## sprint, crouch, draw/holster, breathing, movement bob, look sway, spring-based
## recoil and a wall push-back. Two-bone IK drives the arms to grip points on the item,
## so the hands follow every animation (reload, melee swing, injection) naturally.

const SHOULDER_R := Vector3(0.26, -0.34, 0.16)
const SHOULDER_L := Vector3(-0.26, -0.34, 0.16)
const UPPER := 0.31
const FORE := 0.30

## Per item pose data. pos/rot: rest pose in camera space. ads: aimed pose (sights on the
## crosshair). r/l: grip points in item space (hand roll in degrees).
const POSES := {
	"pistol": {"pos": Vector3(0.15, -0.16, -0.34), "rot": Vector3(0, 0, 0), "ads": Vector3(0.0, -0.0685, -0.25),
		"r": Vector3(0.002, -0.036, 0.024), "r_rot": Vector3(-16, 0, 0), "l": Vector3(-0.014, -0.058, 0.004), "l_rot": Vector3(-16, 25, -30),
		"sprint_pos": Vector3(0.12, -0.24, -0.26), "sprint_rot": Vector3(-24, 32, -10)},
	"knife": {"pos": Vector3(0.2, -0.2, -0.34), "rot": Vector3(-10, 10, -15), "r": Vector3(0, 0.0, 0.07), "r_rot": Vector3(0, 0, 0),
		"sprint_pos": Vector3(0.18, -0.28, -0.26), "sprint_rot": Vector3(-20, 20, -25)},
	"bat": {"pos": Vector3(0.3, -0.28, -0.42), "rot": Vector3(55, 10, -25), "r": Vector3(0, 0.0, 0.06), "r_rot": Vector3(0, 0, 0),
		"l": Vector3(0, 0.0, -0.06), "l_rot": Vector3(0, 0, 0),
		"sprint_pos": Vector3(0.26, -0.34, -0.3), "sprint_rot": Vector3(35, 15, -35)},
	"revolver": {"pos": Vector3(0.15, -0.17, -0.36), "rot": Vector3(0, 0, 0), "ads": Vector3(0.0, -0.066, -0.26),
		"r": Vector3(0.002, -0.04, 0.026), "r_rot": Vector3(-18, 0, 0), "l": Vector3(-0.014, -0.06, 0.004), "l_rot": Vector3(-18, 25, -30),
		"sprint_pos": Vector3(0.12, -0.24, -0.26), "sprint_rot": Vector3(-24, 32, -10)},
	"smg": {"pos": Vector3(0.13, -0.19, -0.36), "rot": Vector3(0, 0, 0), "ads": Vector3(0.0, -0.09, -0.3),
		"r": Vector3(0.0, -0.04, 0.02), "r_rot": Vector3(-12, 0, 0), "l": Vector3(0.0, -0.045, -0.2), "l_rot": Vector3(-70, 0, 0),
		"sprint_pos": Vector3(0.12, -0.26, -0.26), "sprint_rot": Vector3(-24, 32, -10)},
	"shotgun": {"pos": Vector3(0.12, -0.2, -0.4), "rot": Vector3(0, 0, 0), "ads": Vector3(0.0, -0.085, -0.36),
		"r": Vector3(0.0, -0.04, 0.02), "r_rot": Vector3(-14, 0, 0), "l": Vector3(0.0, -0.03, -0.34), "l_rot": Vector3(-80, 0, 0),
		"sprint_pos": Vector3(0.12, -0.26, -0.3), "sprint_rot": Vector3(-24, 32, -10)},
	"rifle": {"pos": Vector3(0.12, -0.2, -0.4), "rot": Vector3(0, 0, 0), "ads": Vector3(0.0, -0.103, -0.34),
		"r": Vector3(0.0, -0.045, 0.02), "r_rot": Vector3(-22, 0, 0), "l": Vector3(0.0, -0.04, -0.36), "l_rot": Vector3(-80, 0, 0),
		"sprint_pos": Vector3(0.12, -0.26, -0.3), "sprint_rot": Vector3(-24, 32, -10)},
	"lever_rifle": {"pos": Vector3(0.12, -0.2, -0.4), "rot": Vector3(0, 0, 0), "ads": Vector3(0.0, -0.1, -0.33),
		"r": Vector3(0.0, -0.045, 0.02), "r_rot": Vector3(-22, 0, 0), "l": Vector3(0.0, -0.04, -0.36), "l_rot": Vector3(-80, 0, 0),
		"sprint_pos": Vector3(0.12, -0.26, -0.3), "sprint_rot": Vector3(-24, 32, -10)},
	"sniper": {"pos": Vector3(0.12, -0.2, -0.4), "rot": Vector3(0, 0, 0), "ads": Vector3(0.0, -0.111, -0.28),
		"r": Vector3(0.0, -0.045, 0.02), "r_rot": Vector3(-20, 0, 0), "l": Vector3(0.0, -0.04, -0.42), "l_rot": Vector3(-80, 0, 0),
		"sprint_pos": Vector3(0.12, -0.26, -0.3), "sprint_rot": Vector3(-24, 32, -10)},
	"hammer": {"pos": Vector3(0.22, -0.22, -0.36), "rot": Vector3(25, 10, -15), "r": Vector3(0, 0.0, 0.05), "r_rot": Vector3(0, 0, 0),
		"sprint_pos": Vector3(0.2, -0.3, -0.28), "sprint_rot": Vector3(-20, 20, -25)},
	"wrench": {"pos": Vector3(0.22, -0.22, -0.36), "rot": Vector3(25, 10, -15), "r": Vector3(0, 0.0, 0.05), "r_rot": Vector3(0, 0, 0),
		"sprint_pos": Vector3(0.2, -0.3, -0.28), "sprint_rot": Vector3(-20, 20, -25)},
	"pipe": {"pos": Vector3(0.26, -0.24, -0.4), "rot": Vector3(35, 10, -25), "r": Vector3(0, 0.0, 0.05), "r_rot": Vector3(0, 0, 0),
		"sprint_pos": Vector3(0.22, -0.32, -0.3), "sprint_rot": Vector3(30, 15, -35)},
	"crowbar": {"pos": Vector3(0.26, -0.24, -0.4), "rot": Vector3(35, 10, -25), "r": Vector3(0, 0.0, 0.05), "r_rot": Vector3(0, 0, 0),
		"sprint_pos": Vector3(0.22, -0.32, -0.3), "sprint_rot": Vector3(30, 15, -35)},
	"machete": {"pos": Vector3(0.22, -0.22, -0.38), "rot": Vector3(-5, 10, -15), "r": Vector3(0, 0.0, 0.06), "r_rot": Vector3(0, 0, 0),
		"sprint_pos": Vector3(0.2, -0.3, -0.28), "sprint_rot": Vector3(-20, 20, -25)},
	"axe": {"pos": Vector3(0.3, -0.26, -0.42), "rot": Vector3(50, 10, -25), "r": Vector3(0, 0.0, 0.06), "r_rot": Vector3(0, 0, 0),
		"l": Vector3(0, 0.0, -0.1), "l_rot": Vector3(0, 0, 0),
		"sprint_pos": Vector3(0.26, -0.34, -0.3), "sprint_rot": Vector3(35, 15, -35)},
	"sledge": {"pos": Vector3(0.3, -0.28, -0.44), "rot": Vector3(55, 10, -25), "r": Vector3(0, 0.0, 0.06), "r_rot": Vector3(0, 0, 0),
		"l": Vector3(0, 0.0, -0.12), "l_rot": Vector3(0, 0, 0),
		"sprint_pos": Vector3(0.26, -0.36, -0.3), "sprint_rot": Vector3(35, 15, -35)},
	"flashlight": {"pos": Vector3(0.17, -0.18, -0.36), "rot": Vector3(0, 0, 0), "r": Vector3(0.0, -0.01, 0.03), "r_rot": Vector3(-10, 0, 0),
		"sprint_pos": Vector3(0.15, -0.26, -0.28), "sprint_rot": Vector3(-20, 25, -10)},
	"frag_grenade": {"pos": Vector3(0.17, -0.2, -0.36), "rot": Vector3.ZERO, "r": Vector3(0.0, -0.02, 0.0), "r_rot": Vector3(-10, 0, 0),
		"sprint_pos": Vector3(0.15, -0.27, -0.28), "sprint_rot": Vector3(-20, 25, -10)},
	"smoke_grenade": {"pos": Vector3(0.17, -0.2, -0.36), "rot": Vector3.ZERO, "r": Vector3(0.0, -0.02, 0.0), "r_rot": Vector3(-10, 0, 0),
		"sprint_pos": Vector3(0.15, -0.27, -0.28), "sprint_rot": Vector3(-20, 25, -10)},
	"medkit": {"pos": Vector3(0.18, -0.24, -0.42), "rot": Vector3(0, -20, 0), "r": Vector3(0.0, 0.0, 0.0), "r_rot": Vector3(0, 0, 0)},
	"bandage": {"pos": Vector3(0.18, -0.2, -0.34), "rot": Vector3.ZERO, "r": Vector3(0.0, -0.02, 0.0), "r_rot": Vector3(0, 0, 0)},
	"syringe": {"pos": Vector3(0.16, -0.16, -0.3), "rot": Vector3(0, 0, -20), "r": Vector3(0.0, -0.03, 0.0), "r_rot": Vector3(0, 0, 0)},
	"tool": {"pos": Vector3(0.18, -0.19, -0.38), "rot": Vector3.ZERO, "r": Vector3(0.0, -0.03, 0.04), "r_rot": Vector3(-20, 0, 0), "l": Vector3(-0.01, -0.01, -0.07), "l_rot": Vector3(0, 20, 0),
		"sprint_pos": Vector3(0.16, -0.27, -0.28), "sprint_rot": Vector3(-20, 25, -10)},
}

var item_id := ""
## Returns the attachment list for a gun id; set by the player's combat code.
var attach_provider: Callable = Callable()
var item_node: Node3D
var enabled := true
## In VR the item sits in the controller (gripped at its right-hand grip point) and the
## arms are not drawn; recoil and the use animations still play on top.
var vr := false

# blended inputs (set by the player each frame)
var ads := 0.0
var sprint := 0.0
var crouch := 0.0
var speed01 := 0.0
var bob_t := 0.0
var wall := 0.0                 # 0..1: how far the weapon is pushed back by a wall
var look_delta := Vector2.ZERO  # radians this frame (yaw, pitch)
var air := 0.0

# animation
var anim := ""
var anim_t := 0.0
var anim_len := 0.0
var _switch_state := ""         # "down" | "up" | ""
var _switch_t := 0.0
var _pending_item := ""
var _switch_cb: Callable

var _kp := Vector3.ZERO         # recoil spring (position)
var _kv := Vector3.ZERO
var _rp := Vector3.ZERO         # recoil spring (rotation, degrees)
var _rv := Vector3.ZERO
var _sway := Vector2.ZERO
var _draw := 1.0                # 1 = lowered
var _pose_pos := Vector3.ZERO
var _pose_rot := Vector3.ZERO
var _arm_r: Array[MeshInstance3D] = []
var _arm_l: Array[MeshInstance3D] = []
var _hand_r: MeshInstance3D
var _hand_l: MeshInstance3D
var _t := 0.0
var _sleeve_mat: StandardMaterial3D
var _glove_mat: StandardMaterial3D

func _ready() -> void:
	name = "ViewModel"
	var sleeve := StandardMaterial3D.new()
	sleeve.albedo_color = Color(0.12, 0.13, 0.14)
	sleeve.roughness = 0.9
	var glove := StandardMaterial3D.new()
	glove.albedo_color = Color(0.19, 0.19, 0.2)
	glove.roughness = 0.75
	_sleeve_mat = sleeve
	_glove_mat = glove
	apply_hand_opacity()
	if not Settings.changed.is_connected(apply_hand_opacity):
		Settings.changed.connect(apply_hand_opacity)
	for side in 2:
		var arr: Array[MeshInstance3D] = _arm_r if side == 0 else _arm_l
		for i in 2:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.075, 0.075, 1.0) if i == 0 else Vector3(0.062, 0.062, 1.0)
			mi.mesh = bm
			mi.material_override = sleeve
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			arr.append(mi)
		var hand := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.07, 0.045, 0.1)
		hand.mesh = hm
		hand.material_override = glove
		hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hand)
		if side == 0:
			_hand_r = hand
		else:
			_hand_l = hand
	_set_arm_visible(false, false)

## Arms and gloves are drawn see-through by the "hand_opacity" setting (1 = solid).
func apply_hand_opacity() -> void:
	var a := clampf(float(Settings.g("hand_opacity", 0.35)), 0.0, 1.0)
	for m in [_sleeve_mat, _glove_mat]:
		if m == null:
			continue
		var c: Color = m.albedo_color
		c.a = a
		m.albedo_color = c
		m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if a >= 0.99 else BaseMaterial3D.TRANSPARENCY_ALPHA

func hand_alpha() -> float:
	return _glove_mat.albedo_color.a if _glove_mat else 1.0

func _set_arm_visible(r: bool, l: bool) -> void:
	for m in _arm_r:
		m.visible = r
	_hand_r.visible = r
	for m in _arm_l:
		m.visible = l
	_hand_l.visible = l

# ------------------------------------------------------------------ item handling

func pose_for(id: String) -> Dictionary:
	if POSES.has(id):
		return POSES[id]
	var def := ItemDB.get_def(id)
	if def.get("gun", false):
		return POSES["pistol"]
	if def.has("melee"):
		return POSES["knife"] if def.get("melee") == "slash" else POSES["bat"]
	match def.get("kind", ""):
		"tool", "rope":
			return POSES["tool"]
		"medical":
			return POSES["syringe"]
	return POSES["tool"]

## Swaps the held item with a holster (lower) then draw (raise) animation.
func switch_item(id: String, on_swapped: Callable = Callable()) -> void:
	_pending_item = id
	_switch_cb = on_swapped
	if vr:
		# Hands are the animation: the belt draw is instant.
		_do_swap()
		_switch_state = ""
		_draw = 0.0
		return
	if item_node == null:
		_do_swap()
		_switch_state = "up"
		_switch_t = 0.0
		return
	_switch_state = "down"
	_switch_t = 0.0

func switching() -> bool:
	return _switch_state != ""

func _do_swap() -> void:
	if item_node:
		item_node.queue_free()
		item_node = null
	item_id = _pending_item
	if item_id != "":
		item_node = Models.build(item_id)
		add_child(item_node)
		_no_shadow(item_node)
		item_node.position = pose_for(item_id)["pos"] + Vector3(0, -0.3, 0)
		if attach_provider.is_valid() and ItemDB.get_def(item_id).get("gun", false):
			GunAttachments.apply_visuals(item_node, attach_provider.call(item_id))
	anim = ""
	if _switch_cb.is_valid():
		_switch_cb.call()

func _no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadow(c)

func play(name_: String, length: float) -> void:
	anim = name_
	anim_t = 0.0
	anim_len = maxf(length, 0.01)
	if item_node and name_ == "reload":
		var mag := item_node.get_node_or_null("mag") as Node3D
		if mag:
			mag.visible = true

func cancel_anim() -> void:
	anim = ""
	if item_node:
		var mag := item_node.get_node_or_null("mag") as Node3D
		if mag:
			mag.visible = true
			mag.position = Vector3(0, -0.044, 0.012)
		var slide := item_node.get_node_or_null("slide") as Node3D
		if slide:
			slide.position.z = 0.0

## Adds a recoil kick (position metres, rotation degrees).
func kick(pos: Vector3, rot: Vector3) -> void:
	_kv += pos
	_rv += rot

func muzzle_pos() -> Vector3:
	var m := item_node.get_node_or_null("muzzle") as Node3D if item_node else null
	return m.global_position if m else global_position + -global_basis.z * 0.5

func progress() -> float:
	return clampf(anim_t / maxf(anim_len, 0.001), 0.0, 1.0)

# ------------------------------------------------------------------ per-frame

func update(rd: float) -> void:
	_t += rd
	var dt := minf(rd, 0.05)
	if anim != "":
		anim_t += dt
		if anim_t >= anim_len and anim != "reload":
			anim = ""
	# switch animation
	match _switch_state:
		"down":
			_switch_t += dt
			_draw = clampf(_switch_t / 0.14, 0.0, 1.0)
			if _draw >= 1.0:
				_do_swap()
				_switch_state = "up"
				_switch_t = 0.0
		"up":
			_switch_t += dt
			_draw = 1.0 - clampf(_switch_t / 0.26, 0.0, 1.0)
			if _draw <= 0.0:
				_switch_state = ""
	if item_node == null:
		_set_arm_visible(false, false)
		return
	var pd := pose_for(item_id)
	if vr:
		_update_vr(pd, dt)
		return
	var pos: Vector3 = pd["pos"]
	var rot: Vector3 = pd["rot"]
	# aim down sights
	if pd.has("ads") and ads > 0.001:
		var a := smoothstep(0.0, 1.0, ads)
		pos = pos.lerp(pd["ads"], a)
		rot = rot.lerp(Vector3.ZERO, a)
	# sprint pose
	if pd.has("sprint_pos") and sprint > 0.001:
		var s := smoothstep(0.0, 1.0, sprint) * (1.0 - ads)
		pos = pos.lerp(pd["sprint_pos"], s)
		rot = rot.lerp(pd["sprint_rot"], s)
	# crouch: slightly lower and tilted
	pos += Vector3(-0.01, 0.015, 0.0) * crouch
	# draw / holster
	var dsm := smoothstep(0.0, 1.0, _draw)
	pos += Vector3(0.03, -0.3, 0.05) * dsm
	rot += Vector3(-45.0, 15.0, 0.0) * dsm
	# animation layers
	var layer := _anim_layer(pd)
	pos += layer[0]
	rot += layer[1]
	# idle breathing (less when aimed)
	var br := 1.0 - ads * 0.7
	pos += Vector3(sin(_t * 0.9) * 0.0012, sin(_t * 1.7) * 0.0022, 0) * br
	rot += Vector3(sin(_t * 1.7) * 0.12, sin(_t * 0.9) * 0.1, 0) * br
	# walking bob
	var bob := float(Settings.g("head_bob", 0.6))
	var bm := speed01 * bob * (1.0 - ads * 0.85)
	pos += Vector3(sin(bob_t) * 0.0055, -absf(cos(bob_t)) * 0.0075 * (1.5 if sprint > 0.5 else 1.0), 0) * bm
	rot += Vector3(0, 0, sin(bob_t) * 0.5) * bm
	# look sway
	var sway_scale := float(Settings.g("weapon_sway", 0.7)) * (1.0 - ads * 0.6)
	_sway = _sway.lerp(Vector2(look_delta.x, look_delta.y), clampf(dt * 14.0, 0.0, 1.0))
	pos += Vector3(-_sway.x * 0.09, _sway.y * 0.07, 0) * sway_scale
	rot += Vector3(_sway.y * 14.0, _sway.x * 18.0, _sway.x * 8.0) * sway_scale
	look_delta = Vector2.ZERO
	# air drift
	pos.y -= air * 0.012
	# springs (recoil)
	_kv += (-_kp * 260.0 - _kv * 22.0) * dt
	_kp += _kv * dt
	_rv += (-_rp * 220.0 - _rv * 20.0) * dt
	_rp += _rv * dt
	pos += _kp
	rot += _rp
	# wall push-back: pull the weapon in and tilt it up
	if wall > 0.001:
		pos += Vector3(0.02, -0.03, 0.18) * wall
		rot += Vector3(28.0, 8.0, -6.0) * wall
	_pose_pos = _pose_pos.lerp(pos, clampf(dt * 22.0, 0.0, 1.0)) if not (_switch_state != "" or anim != "") else pos
	_pose_rot = _pose_rot.lerp(rot, clampf(dt * 22.0, 0.0, 1.0)) if not (_switch_state != "" or anim != "") else rot
	item_node.position = _pose_pos
	item_node.rotation_degrees = _pose_rot
	_update_arms(pd)

## Held item pose in VR: the grip point of the item is at the controller, barrel along the aim ray.
func _update_vr(pd: Dictionary, dt: float) -> void:
	_set_arm_visible(false, false)
	var grip: Vector3 = ItemDB.get_def(item_id).get("grip", pd["r"])
	var pos: Vector3 = -grip
	var rot := Vector3.ZERO
	var dsm := smoothstep(0.0, 1.0, _draw)
	pos += Vector3(0.0, -0.18, 0.06) * dsm
	rot += Vector3(-40.0, 0.0, 0.0) * dsm
	var layer := _anim_layer(pd)
	pos += layer[0] * 0.5
	rot += layer[1] * 0.6
	_kv += (-_kp * 260.0 - _kv * 22.0) * dt
	_kp += _kv * dt
	_rv += (-_rp * 220.0 - _rv * 20.0) * dt
	_rp += _rv * dt
	pos += _kp * 0.6
	rot += _rp * 0.6
	look_delta = Vector2.ZERO
	item_node.position = pos
	item_node.rotation_degrees = rot

## Returns [pos_offset, rot_offset_deg] for the current animation.
func _anim_layer(pd: Dictionary) -> Array:
	var pos := Vector3.ZERO
	var rot := Vector3.ZERO
	if anim == "":
		return [pos, rot]
	var t := progress()
	match anim:
		"fire":
			var slide := item_node.get_node_or_null("slide") as Node3D
			if slide:
				slide.position.z = 0.03 * sin(clampf(t, 0.0, 1.0) * PI)
		"reload":
			var r := sin(clampf(t, 0.0, 1.0) * PI)
			pos += Vector3(-0.03 * r, -0.05 * r, 0.03 * r)
			rot += Vector3(-22.0 * r, 0, 40.0 * r)
			var mag := item_node.get_node_or_null("mag") as Node3D
			if mag:
				# out 0.15..0.40, gone, new one in 0.55..0.75
				var out := 0.0
				if t > 0.15 and t < 0.6:
					out = clampf((t - 0.15) / 0.2, 0.0, 1.0)
				elif t >= 0.6:
					out = clampf(1.0 - (t - 0.6) / 0.15, 0.0, 1.0)
				mag.position = Vector3(0, -0.044 - 0.2 * out, 0.012 + 0.04 * out)
				mag.visible = out < 0.97
			var sl := item_node.get_node_or_null("slide") as Node3D
			if sl:
				sl.position.z = 0.035 * clampf(1.0 - absf(t - 0.85) * 12.0, 0.0, 1.0)
		"swing":
			var s := clampf(t, 0.0, 1.0)
			if item_id == "knife":
				var a := sin(s * PI)
				pos += Vector3(-0.15 * a, 0.03 * a, -0.15 * a)
				rot += Vector3(-10.0 * a, 50.0 * a, -40.0 * a)
			else:
				var wind := clampf(s / 0.35, 0.0, 1.0)
				var sw := clampf((s - 0.35) / 0.3, 0.0, 1.0)
				var rec := clampf((s - 0.65) / 0.35, 0.0, 1.0)
				var arc := wind * (1.0 - sw) * 1.0 + sw * (1.0 - rec) * -1.0
				pos += Vector3(0.1 * arc - 0.2 * sw * (1.0 - rec), 0.05 * wind * (1.0 - sw), -0.1 * sw * (1.0 - rec))
				rot += Vector3(20.0 * arc, -70.0 * arc, -60.0 * sw * (1.0 - rec))
		"inject":
			var i2 := sin(clampf(t, 0.0, 1.0) * PI)
			pos += Vector3(-0.06 * i2, 0.02 * i2, -0.12 * i2)
			var pl := item_node.find_child("plunger", true, false) as Node3D
			if pl:
				pl.position.y = -0.03 * clampf(t * 2.0, 0.0, 1.0) * (1.0 - clampf((t - 0.8) * 5.0, 0.0, 1.0))
		"use":
			var u := sin(clampf(t, 0.0, 1.0) * PI)
			pos += Vector3(-0.04 * u, 0.02 * u, -0.06 * u)
			rot += Vector3(8.0 * u, 0, 0)
	return [pos, rot]

# ------------------------------------------------------------------ arms (two bone IK)

func _update_arms(pd: Dictionary) -> void:
	var has_l: bool = pd.has("l")
	_set_arm_visible(true, has_l)
	# right hand
	var tr := _hand_target(pd["r"], pd.get("r_rot", Vector3.ZERO))
	_place_arm(_arm_r, _hand_r, SHOULDER_R, tr, Vector3(0.7, -0.9, 0.3))
	if has_l:
		var lp: Vector3 = pd["l"]
		var lrot: Vector3 = pd.get("l_rot", Vector3.ZERO)
		# during a pistol reload the support hand reaches for the magazine well and back
		if anim == "reload":
			var t := progress()
			var reach := clampf((t - 0.05) / 0.12, 0.0, 1.0) * (1.0 - clampf((t - 0.82) / 0.12, 0.0, 1.0))
			var well := Vector3(0, -0.13, 0.02)
			lp = lp.lerp(well, reach)
		var tl := _hand_target(lp, lrot)
		_place_arm(_arm_l, _hand_l, SHOULDER_L, tl, Vector3(-0.7, -0.9, 0.3))

func _hand_target(local_pos: Vector3, rot_deg: Vector3) -> Transform3D:
	var xf := Transform3D(Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z))), local_pos)
	return item_node.transform * xf

func _place_arm(segs: Array[MeshInstance3D], hand: MeshInstance3D, shoulder: Vector3, tgt: Transform3D, pole: Vector3) -> void:
	var t := tgt.origin
	var d := t - shoulder
	var dist := clampf(d.length(), 0.12, UPPER + FORE - 0.005)
	var dir := d.normalized()
	t = shoulder + dir * dist
	var a := (UPPER * UPPER - FORE * FORE + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(UPPER * UPPER - a * a, 0.0))
	var pole_perp := (pole - dir * pole.dot(dir)).normalized()
	var elbow := shoulder + dir * a + pole_perp * h
	_segment(segs[0], shoulder, elbow, pole_perp)
	_segment(segs[1], elbow, t, pole_perp)
	hand.transform = Transform3D(tgt.basis, t)

func _segment(mi: MeshInstance3D, a: Vector3, b: Vector3, up: Vector3) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 0.001:
		return
	var up_v := up if absf(d.normalized().dot(up.normalized())) < 0.97 else Vector3.UP
	var basis := Basis.looking_at(d / ln, up_v)
	mi.transform = Transform3D(basis * Basis.from_scale(Vector3(1, 1, ln)), (a + b) * 0.5)
