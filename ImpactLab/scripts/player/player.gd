class_name PlayerController
extends CharacterBody3D
## First/third-person player: movement (keeps normal speed in slow motion),
## camera, health, and all equipment: pistol, knife, bat, medical items,
## physics tool, removal tool and rope tool.

const WALK := 4.2
const SPRINT := 6.6
const CROUCH := 2.0
const JUMP := 4.9
const STAND_H := 1.8
const CROUCH_H := 1.2

var head: Node3D
var arm: SpringArm3D
var cam: Camera3D
var viewmodel: Node3D
var body_rig: NpcRig
var _held_model: Node3D       # FP model
var _tp_model: Node3D         # TP model in hand
var _col: CollisionShape3D
var _cap: CapsuleShape3D
var _beam: MeshInstance3D

# input (set by HUD / devices)
var move_input := Vector2.ZERO
var _look_input := Vector2.ZERO
var attack_held := false
var crouching := false
var sprinting := false
var rotate_mode := false

var hp := 100.0
var knocked_out := false
var _ko_t := 0.0
var _since_hit := 99.0
var hurt_flash := 0.0
var _trauma := 0.0
var _vel := Vector3.ZERO      # real-time velocity
var _pitch := 0.0
var _step_acc := 0.0
var _bob_t := 0.0
var _air_vy := 0.0

# equipment state
var item := ""
var ammo := 15
var _cool := 0.0
var _anim := ""
var _anim_t := 0.0
var _anim_len := 0.0
var _hit_done := false
var _recoil := 0.0
var _reloading := false
var held: RigidBody3D = null
var _held_local := Vector3.ZERO
var hold_dist := 3.0
var _rope_a: Dictionary = {}
var aim_target: Node = null
var aim_point := Vector3.ZERO
var aim_dist := 999.0

func _ready() -> void:
	add_to_group("player")
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.PROP | Layers.NPC
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35
	_col = CollisionShape3D.new()
	_cap = CapsuleShape3D.new()
	_cap.radius = 0.3
	_cap.height = STAND_H
	_col.shape = _cap
	_col.position = Vector3(0, STAND_H * 0.5, 0)
	add_child(_col)
	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.62, 0)
	add_child(head)
	arm = SpringArm3D.new()
	arm.collision_mask = Layers.WORLD
	arm.margin = 0.15
	arm.add_excluded_object(get_rid())
	head.add_child(arm)
	cam = Camera3D.new()
	cam.near = 0.03
	cam.far = 220.0
	cam.current = true
	arm.add_child(cam)
	viewmodel = Node3D.new()
	viewmodel.name = "ViewModel"
	cam.add_child(viewmodel)
	body_rig = NpcRig.new()
	body_rig.name = "BodyRig"
	add_child(body_rig)
	body_rig.build({"skin": Color(0.82, 0.64, 0.5), "shirt": Color(0.12, 0.13, 0.15), "pants": Color(0.2, 0.22, 0.25), "hair": Color(0.1, 0.07, 0.05), "height": 1.0, "build": 1.0}, null)
	_beam = MeshKit.add(self, MeshKit.cyl(0.006, 0.006, 1.0, 6), null)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.4, 0.8, 1.0, 0.7)
	bm.emission_enabled = true
	bm.emission = Color(0.3, 0.75, 1.0)
	bm.emission_energy_multiplier = 3.0
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam.material_override = bm
	_beam.top_level = true
	_beam.visible = false
	Game.hotbar_changed.connect(_on_hotbar_changed)
	Settings.changed.connect(_apply_camera_settings)
	_apply_camera_settings()
	_on_hotbar_changed()

func _apply_camera_settings() -> void:
	cam.fov = float(Settings.g("fov", 75.0))
	var tp := int(Settings.g("camera_mode", 0)) == 1
	arm.spring_length = 2.7 if tp else 0.0
	arm.position = Vector3(0.45, 0.15, 0) if tp else Vector3.ZERO
	viewmodel.visible = not tp
	body_rig.visible = tp
	if _tp_model:
		_tp_model.visible = tp

func set_look(yaw: float, pitch: float) -> void:
	rotation.y = yaw
	_pitch = pitch

func toggle_camera() -> void:
	var tp := int(Settings.g("camera_mode", 0)) == 1
	Settings.set_value("camera_mode", 0 if tp else 1)

func is_third_person() -> bool:
	return int(Settings.g("camera_mode", 0)) == 1

# ------------------------------------------------------------------ input API (HUD)

func set_move(v: Vector2) -> void:
	move_input = v

func add_look(delta_px: Vector2) -> void:
	_look_input += delta_px

func button(nm: String, pressed: bool) -> void:
	if knocked_out:
		return
	match nm:
		"attack":
			attack_held = pressed
			if pressed:
				_on_attack_pressed()
			else:
				_on_attack_released()
		"reload":
			if pressed:
				if held:
					_release(true)
				else:
					reload()
		"jump":
			if pressed and is_on_floor():
				_vel.y = JUMP
				crouching = false
		"crouch":
			if pressed:
				crouching = not crouching
		"interact":
			if pressed:
				interact()
		"cam":
			if pressed:
				toggle_camera()
		"next":
			if pressed:
				Game.select_slot((Game.hotbar_index + 1) % Game.hotbar.size())
		"prev":
			if pressed:
				Game.select_slot((Game.hotbar_index - 1 + Game.hotbar.size()) % Game.hotbar.size())
		"rotate":
			if pressed:
				rotate_mode = not rotate_mode
		"dist_plus":
			if pressed:
				hold_dist = clampf(hold_dist + 0.75, 1.2, 14.0)
		"dist_minus":
			if pressed:
				hold_dist = clampf(hold_dist - 0.75, 1.2, 14.0)
		"freeze":
			if pressed:
				_freeze_held()

func _unhandled_input(event: InputEvent) -> void:
	# Desktop testing: mouse look when captured, keyboard and controller via actions.
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look_input += event.relative
	elif event is InputEventMouseButton and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.device != -1:
		if event.button_index == MOUSE_BUTTON_LEFT:
			button("attack", event.pressed)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			button("interact", true)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			if held: button("dist_plus", true)
			else: button("prev", true)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			if held: button("dist_minus", true)
			else: button("next", true)
	if Game.ui_blocking:
		return
	for a in ["attack", "reload", "jump", "crouch", "interact"]:
		if event.is_action_pressed(a):
			button(a, true)
		elif event.is_action_released(a):
			button(a, false)
	if event.is_action_pressed("cam_toggle"):
		toggle_camera()
	elif event.is_action_pressed("next_item"):
		button("next", true)
	elif event.is_action_pressed("prev_item"):
		button("prev", true)
	elif event.is_action_pressed("pause_sim"):
		Game.set_frozen(not Game.frozen)
	for i in range(1, 10):
		if event.is_action_pressed("slot_%d" % i):
			Game.select_slot(i - 1)

# ------------------------------------------------------------------ main loop

func _physics_process(delta: float) -> void:
	var rd := Game.real_delta(delta)
	if knocked_out:
		_ko_t -= rd
		if _ko_t <= 0.0:
			respawn()
		return
	_update_look(rd)
	_update_move(delta, rd)
	_update_aim()
	_update_item(rd)
	_update_held(rd)
	_update_health(rd)
	_update_body(rd)

func _update_look(rd: float) -> void:
	var sens := float(Settings.g("look_sensitivity", 1.0)) * 0.0032
	var look := _look_input
	_look_input = Vector2.ZERO
	# Controller right stick
	var stick := Input.get_vector("look_l", "look_r", "look_u", "look_d")
	look += stick * 900.0 * rd
	if rotate_mode and held:
		var axis_y := Vector3.UP
		var axis_x := cam.global_basis.x
		held.angular_velocity = (axis_y * look.x + axis_x * look.y) * 0.6
		return
	var inv := -1.0 if Settings.g("invert_y", false) else 1.0
	rotation.y -= look.x * sens
	_pitch = clampf(_pitch - look.y * sens * inv, deg_to_rad(-88.0), deg_to_rad(88.0))
	var shake := Vector2.ZERO
	if _trauma > 0.0 and Settings.g("screen_shake", true):
		var s := _trauma * _trauma * 0.05
		shake = Vector2(randf_range(-s, s), randf_range(-s, s))
		_trauma = maxf(0.0, _trauma - rd * 1.6)
	_recoil = move_toward(_recoil, 0.0, rd * 0.35)
	head.rotation = Vector3(_pitch + _recoil + shake.x, shake.y, 0)

func _update_move(delta: float, rd: float) -> void:
	var kb := Input.get_vector("move_l", "move_r", "move_f", "move_b")
	var mv := move_input if move_input.length() > kb.length() else kb
	sprinting = (mv.length() > 0.96 and not crouching and move_input.length() > 0.96) or Input.is_action_pressed("sprint")
	var speed := CROUCH if crouching else (SPRINT if sprinting else WALK)
	var wish := (global_basis.x * mv.x + global_basis.z * mv.y)
	wish.y = 0
	if wish.length() > 1.0:
		wish = wish.normalized()
	var target := wish * speed
	var accel := 14.0 if is_on_floor() else 3.0
	_vel.x = move_toward(_vel.x, target.x, accel * speed * rd)
	_vel.z = move_toward(_vel.z, target.z, accel * speed * rd)
	if is_on_floor():
		if _air_vy < -11.0:
			take_damage((-_air_vy - 11.0) * 8.0, Vector3.UP)
		_air_vy = 0.0
		if _vel.y < -0.1:
			_vel.y = -0.1
	else:
		_vel.y -= Game.gravity * rd
		_air_vy = minf(_air_vy, _vel.y)
	# Crouch collider
	var h := CROUCH_H if crouching else STAND_H
	if not crouching and _cap.height < STAND_H - 0.01 and _blocked_above():
		crouching = true
		h = CROUCH_H
	_cap.height = move_toward(_cap.height, h, rd * 4.0)
	_col.position.y = _cap.height * 0.5
	head.position.y = move_toward(head.position.y, (1.05 if crouching else 1.62), rd * 4.0)
	var ts := maxf(Engine.time_scale, 0.001)
	velocity = _vel / ts
	move_and_slide()
	_vel = velocity * ts
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var col := c.get_collider()
		if col is RigidBody3D and not (col as RigidBody3D).freeze:
			var rb := col as RigidBody3D
			var push := -c.get_normal()
			push.y = 0
			rb.apply_central_impulse(push * clampf(_vel.length() * 0.8, 0.0, 6.0) * minf(1.0, rb.mass / 10.0) * delta * 10.0)
	# Footsteps + view bob
	var hs := Vector2(_vel.x, _vel.z).length()
	if is_on_floor() and hs > 0.5:
		_step_acc += hs * rd
		_bob_t += hs * rd * 1.6
		var stride := 1.7 if sprinting else 1.35
		if _step_acc > stride:
			_step_acc = 0.0
			Sfx.play3d("step_" + _surface_below(), global_position, -16.0 if crouching else -9.0)
			if sprinting:
				Game.emit_noise(global_position, 6.0, "steps", self)

func _blocked_above() -> bool:
	var from := global_position + Vector3(0, CROUCH_H, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, STAND_H - CROUCH_H + 0.1, 0), Layers.WORLD | Layers.PROP)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _surface_below() -> String:
	var from := global_position + Vector3(0, 0.3, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -0.8, 0), Layers.WORLD | Layers.PROP)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return "concrete"
	var sf := str((hit["collider"] as Object).get_meta("surface", "concrete"))
	return sf if sf in ["concrete", "metal", "grass", "wood"] else "concrete"

# ------------------------------------------------------------------ aiming

func cam_origin() -> Vector3:
	return cam.global_position

func cam_forward() -> Vector3:
	return -cam.global_basis.z

## Ray from the camera. In third person the ray starts at the head so walls
## behind the player don't block it.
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
	var limit := 25.0 if item == "pistol" else 4.0
	if d > limit:
		return false
	return cam_forward().dot(to / d) > (0.96 if item == "pistol" else 0.7)

# ------------------------------------------------------------------ equipment

func _on_hotbar_changed() -> void:
	equip(Game.current_item())

func equip(id: String) -> void:
	if id == item and _held_model:
		return
	if held:
		_release(false)
	_rope_a = {}
	rotate_mode = false
	item = id
	_reloading = false
	_anim = "equip"
	_anim_t = 0.0
	_anim_len = 0.3
	if _held_model:
		_held_model.queue_free()
	if _tp_model:
		_tp_model.queue_free()
	_held_model = null
	_tp_model = null
	if id == "":
		return
	_held_model = Models.build(id)
	viewmodel.add_child(_held_model)
	_tp_model = Models.build(id)
	(body_rig.vis["lower_arm_r"] as Node3D).add_child(_tp_model)
	_tp_model.position = Vector3(0, -0.31, -0.02)
	_tp_model.rotation_degrees = Vector3(-90, 0, 0)
	_tp_model.visible = is_third_person()
	for n in [_held_model, _tp_model]:
		_no_shadow(n)
	if id == "pistol":
		ammo = clampi(ammo, 0, 15)
	Sfx.play2d("ui_click", -12.0)

func _no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadow(c)

func _on_attack_pressed() -> void:
	if Game.ui_blocking:
		return
	var def := ItemDB.get_def(item)
	match item:
		"pistol":
			_fire_pistol()
		"knife", "bat":
			if _cool <= 0.0:
				_cool = float(def["fire_delay"])
				_anim = "swing"
				_anim_t = 0.0
				_anim_len = 0.42 if item == "knife" else 0.62
				_hit_done = false
				Game.emit_noise(global_position, 6.0, "melee", self)
		"physgun":
			_grab()
		"remover":
			_remove_target()
		"ropetool":
			_rope_click()
		"rope":
			_spawn_rope()
		_:
			if def.get("kind", "") == "medical" and _cool <= 0.0:
				_use_medical()

func _on_attack_released() -> void:
	if item == "physgun" and held:
		_release(false)

func _update_item(rd: float) -> void:
	_cool -= rd
	_anim_t += rd
	if _anim == "swing" and not _hit_done and _anim_t > _anim_len * 0.42:
		_hit_done = true
		_melee_hit()
	if _anim == "reload" and _held_model:
		if _anim_t > 0.25 and not _held_model.has_meta("s1"):
			_held_model.set_meta("s1", true)
			Sfx.play3d("mag_out", cam_origin(), -6.0, 1.0, "Weapons")
		if _anim_t > 0.85 and not _held_model.has_meta("s2"):
			_held_model.set_meta("s2", true)
			Sfx.play3d("mag_in", cam_origin(), -4.0, 1.0, "Weapons")
		if _anim_t > 1.15 and not _held_model.has_meta("s3"):
			_held_model.set_meta("s3", true)
			Sfx.play3d("slide", cam_origin(), -4.0, 1.0, "Weapons")
		if _anim_t >= _anim_len:
			ammo = 15
			_reloading = false
			_anim = ""
			for k in ["s1", "s2", "s3"]:
				_held_model.remove_meta(k)
	_animate_viewmodel(rd)

func reload() -> void:
	if item != "pistol" or _reloading or ammo == 15:
		return
	_reloading = true
	_anim = "reload"
	_anim_t = 0.0
	_anim_len = 1.5

func _fire_pistol() -> void:
	if _cool > 0.0 or _reloading:
		return
	var def := ItemDB.get_def("pistol")
	if ammo <= 0:
		Sfx.play3d("dry_fire", cam_origin(), -6.0, 1.0, "Weapons")
		_cool = 0.25
		reload()
		return
	ammo -= 1
	_cool = float(def["fire_delay"])
	_anim = "fire"
	_anim_t = 0.0
	_anim_len = 0.15
	_recoil += 0.035
	_trauma = minf(1.0, _trauma + 0.18)
	var muzzle := _muzzle_pos()
	Sfx.play3d("gunshot", muzzle, 0.0, 1.0, "Weapons")
	if Game.fx:
		Game.fx.muzzle_flash(muzzle, cam_forward())
		Game.fx.eject_casing(muzzle - cam_forward() * 0.12 + cam.global_basis.x * 0.03, cam.global_basis.x, cam.global_basis.y)
	Game.emit_noise(global_position, 45.0, "gunshot", self)
	var spread := 0.004 + (0.01 if not is_on_floor() else 0.0) + (0.006 if Vector2(_vel.x, _vel.z).length() > 3.0 else 0.0)
	var dir := (cam_forward() + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
	var from := cam_origin()
	if is_third_person():
		from = head.global_position
		var aim_hit := ray(120.0, Layers.SHOT_MASK)
		var aim_to: Vector3 = aim_hit["position"] if not aim_hit.is_empty() else from + cam_forward() * 120.0
		dir = (aim_to - from).normalized()
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * float(def["range"]), Layers.SHOT_MASK)
	q.collide_with_areas = true
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_apply_hit(hit, dir, float(def["impulse"]), float(def["damage"]), "bullet")

func _muzzle_pos() -> Vector3:
	var m: Node3D = null
	if is_third_person() and _tp_model:
		m = _tp_model.get_node_or_null("muzzle") as Node3D
	elif _held_model:
		m = _held_model.get_node_or_null("muzzle") as Node3D
	return m.global_position if m else cam_origin() + cam_forward() * 0.5

func _melee_hit() -> void:
	var def := ItemDB.get_def(item)
	var rng := float(def["range"])
	var kind := "slash" if item == "knife" else "blunt"
	Sfx.play3d("swing", cam_origin() + cam_forward(), -6.0, 1.3 if item == "knife" else 0.8)
	var hit := ray(rng, Layers.SHOT_MASK)
	if hit.is_empty():
		# Forgiving sphere check in front for touch controls
		var sp := SphereShape3D.new()
		sp.radius = 0.35
		var qp := PhysicsShapeQueryParameters3D.new()
		qp.shape = sp
		qp.transform = Transform3D(Basis.IDENTITY, cam_origin() + cam_forward() * rng * 0.6)
		qp.collision_mask = Layers.HITBOX | Layers.RAGDOLL | Layers.PROP
		qp.collide_with_areas = true
		qp.exclude = [get_rid()]
		var res := get_world_3d().direct_space_state.intersect_shape(qp, 4)
		if res.is_empty():
			return
		var col: Object = res[0]["collider"]
		hit = {"collider": col, "position": (col as Node3D).global_position, "normal": -cam_forward()}
	_apply_hit(hit, cam_forward(), float(def["impulse"]), float(def["damage"]), kind)
	_trauma = minf(1.0, _trauma + (0.25 if item == "bat" else 0.08))
	if item == "bat":
		Sfx.play3d("bat_hit", hit["position"], 0.0)
	else:
		Sfx.play3d("stab", hit["position"], -4.0)

func _apply_hit(hit: Dictionary, dir: Vector3, impulse: float, damage: float, kind: String) -> void:
	var col: Object = hit["collider"]
	var pos: Vector3 = hit["position"]
	var nrm: Vector3 = hit.get("normal", -dir)
	if col == null:
		return
	if (col as Node).is_in_group("rope_segment") and (kind == "slash" or kind == "bullet"):
		var rope = (col as Node).get_meta("rope", null)
		if rope and is_instance_valid(rope):
			rope.cut_at(col)
	if col.has_method("apply_hit"):
		col.apply_hit(pos, dir, impulse, damage, kind)
	elif col is RigidBody3D:
		var rb := col as RigidBody3D
		rb.apply_impulse(dir * impulse, pos - rb.global_position)
	var surface := str((col as Object).get_meta("surface", "flesh" if (col is Hitbox or col is RagdollPart) else "concrete"))
	if col is Hitbox or col is RagdollPart:
		return
	if Game.fx:
		if surface == "metal":
			Game.fx.sparks(pos, nrm)
		elif kind != "slash":
			Game.fx.dust(pos, 0.4)
	Sfx.impact(surface, pos, 10.0 if kind == "bullet" else 6.0)
	if kind == "bullet" and Game.blood and not (col is GlassWindow) and surface != "glass":
		Game.blood.bullet_hole(pos, nrm, col)

func _use_medical() -> void:
	_cool = 0.8
	_anim = "inject"
	_anim_t = 0.0
	_anim_len = 0.7
	var npc := aimed_npc(2.8)
	if npc:
		Game.say(npc.apply_medical(item))
		return
	# Use on self
	match item:
		"heal_inj": hp = minf(100.0, hp + 50.0); Sfx.play2d("inject", -6.0, 1.0, "SFX")
		"recovery_inj", "stab_inj": hp = minf(100.0, hp + 25.0); Sfx.play2d("inject", -6.0, 1.0, "SFX")
		"medkit": hp = 100.0; Sfx.play2d("medkit", -6.0, 1.0, "SFX")
		"bandage": hp = minf(100.0, hp + 12.0); Sfx.play2d("bandage", -6.0, 1.0, "SFX")
	Game.say("Used %s on yourself (health %d)" % [ItemDB.get_def(item)["name"], int(hp)])

# ------------------------------------------------------------------ tools

func _grab() -> void:
	var hit := ray(16.0, Layers.GRAB_MASK | Layers.WORLD)
	if hit.is_empty():
		return
	var col: Object = hit["collider"]
	var body: RigidBody3D = null
	if col is Hitbox:
		var hb := col as Hitbox
		var npc := hb.npc as Npc
		if npc:
			npc.go_ragdoll(Vector3.ZERO)
			body = npc.get_part(hb.bone)
	elif col is RigidBody3D:
		body = col as RigidBody3D
	if body == null:
		return
	if body.freeze:
		body.freeze = false
		body.remove_meta("fz")
	held = body
	_held_local = body.to_local(hit["position"])
	hold_dist = clampf((hit["from"] as Vector3).distance_to(hit["position"]), 1.2, 14.0)
	body.set_meta("grabbed", true)
	body.sleeping = false
	Game.selected = Game.owner_root(body) as Node3D
	Sfx.play3d("spawn", hit["position"], -14.0, 1.6)

func _release(throw: bool) -> void:
	if held and is_instance_valid(held):
		held.remove_meta("grabbed")
		if throw:
			var power := clampf(held.mass * 14.0, 5.0, 650.0)
			held.apply_central_impulse(cam_forward() * power)
			Sfx.play3d("swing", held.global_position, -4.0, 0.7)
		if Game.frozen:
			held.set_meta("fz", true)
			held.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			held.freeze = true
	held = null
	rotate_mode = false
	_beam.visible = false

func _freeze_held() -> void:
	if held and is_instance_valid(held):
		var b := held
		_release(false)
		b.remove_meta("fz")
		b.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		b.freeze = true
		Game.say("Object frozen in place. Grab it again to unfreeze.")

func _update_held(_rd: float) -> void:
	if held == null:
		_beam.visible = false
		return
	if not is_instance_valid(held):
		held = null
		_beam.visible = false
		return
	var target := cam_origin() + cam_forward() * hold_dist
	var current := held.to_global(_held_local)
	var err := target - current
	var heavy := clampf(80.0 / maxf(held.mass, 1.0), 0.3, 1.0)
	var desired := err * 14.0 * heavy
	if desired.length() > 30.0:
		desired = desired.normalized() * 30.0
	var ts := maxf(Engine.time_scale, 0.05)
	held.linear_velocity = held.linear_velocity.lerp(desired / ts, 0.5)
	if not rotate_mode:
		held.angular_velocity *= 0.85
	held.sleeping = false
	# Beam from tool muzzle to grab point
	var from := _muzzle_pos()
	var d := current - from
	var ln := d.length()
	if ln > 0.05:
		_beam.visible = true
		var y := d / ln
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		var z := x.cross(y)
		_beam.global_transform = Transform3D(Basis(x, y * ln, z), from + d * 0.5)

func _remove_target() -> void:
	var hit := ray(30.0, Layers.GRAB_MASK)
	if hit.is_empty():
		return
	var root := Game.owner_root(hit["collider"])
	if root:
		Game.remove_object(root)

func _spawn_rope() -> void:
	var hit := ray(12.0, Layers.WORLD | Layers.PROP)
	var p: Vector3 = hit["position"] if not hit.is_empty() else cam_origin() + cam_forward() * 3.0
	var r := Game.spawn("rope", Transform3D(Basis.IDENTITY, p))
	if r:
		Game.say("Rope hung from the ceiling above the point you aimed at")

func _rope_click() -> void:
	var hit := ray(14.0, Layers.WORLD | Layers.PROP | Layers.RAGDOLL | Layers.HITBOX | Layers.DEBRIS)
	if hit.is_empty():
		Game.say("Aim at a surface or object")
		return
	var col: Object = hit["collider"]
	var body: Node3D = null
	if col is Hitbox:
		var npc := (col as Hitbox).npc as Npc
		npc.go_ragdoll(Vector3.ZERO)
		body = npc.get_part((col as Hitbox).bone)
	elif col is RigidBody3D:
		body = col as Node3D
	if _rope_a.is_empty():
		_rope_a = {"body": body, "point": hit["position"]}
		Game.say("Rope start set. Tap the second point.")
		Sfx.play2d("ui_click")
		return
	var a_body = _rope_a["body"]
	if a_body != null and not is_instance_valid(a_body):
		a_body = null
	if a_body == null and body == null:
		# Both ends on the world: still allowed (a taut line)
		pass
	var rope := Rope.create_between(a_body, _rope_a["point"], body, hit["position"])
	Game.props_root.add_child(rope)
	Game.spawn_stack.append(rope)
	_rope_a = {}
	Game.say("Rope tied")

## Place a spawned object in front of the player, on whatever surface is aimed at.
func spawn_in_front(id: String) -> Node3D:
	var hit := ray(10.0, Layers.WORLD | Layers.PROP, false)
	var yaw := rotation.y + PI
	var pos: Vector3
	if hit.is_empty():
		pos = cam_origin() + cam_forward() * 3.0
	else:
		var n: Vector3 = hit["normal"]
		pos = hit["position"] + n * 0.6
		if n.y > 0.6:
			pos = hit["position"] + Vector3(0, 0.05, 0)
	var def := ItemDB.get_def(id)
	if def.get("kind", "") == "prop":
		pos.y += 0.6
	return Game.spawn(id, Transform3D(Basis(Vector3.UP, yaw), pos))

# ------------------------------------------------------------------ interact

func interact_label() -> String:
	if held:
		return "Drop"
	if aim_target == null or aim_dist > 3.0:
		return ""
	var npc := aimed_npc(3.0)
	if npc:
		if npc.kind == "dummy":
			return ""
		if npc.health.dead:
			return "Check"
		if npc.is_ragdoll():
			return "Help up" if npc.health.is_conscious() else "Check"
		return "Reassure" if npc.kind != "hostile" else ""
	if aim_target is Prop and (aim_target as Prop).mass <= 60.0:
		return "Carry"
	return ""

func interact() -> void:
	if held:
		_release(false)
		return
	var npc := aimed_npc(3.0)
	if npc:
		var msg := npc.interact()
		if msg != "":
			Game.say(msg)
		return
	if aim_target is Prop and aim_dist <= 3.0 and (aim_target as Prop).mass <= 60.0:
		var p := aim_target as Prop
		if p.freeze:
			p.freeze = false
		held = p
		_held_local = Vector3.ZERO
		hold_dist = 1.7
		p.set_meta("grabbed", true)

# ------------------------------------------------------------------ health

func take_damage(amount: float, _from_dir: Vector3) -> void:
	if knocked_out:
		return
	hp -= amount
	_since_hit = 0.0
	hurt_flash = minf(1.0, hurt_flash + amount / 30.0)
	_trauma = minf(1.0, _trauma + amount / 40.0)
	Sfx.play2d("impact_flesh", -4.0, 1.0, "SFX")
	if hp <= 0.0:
		hp = 0.0
		knocked_out = true
		_ko_t = 3.0
		if held:
			_release(false)
		Game.say("You were knocked out")

func _update_health(rd: float) -> void:
	_since_hit += rd
	hurt_flash = maxf(0.0, hurt_flash - rd * 1.5)
	if _since_hit > 5.0 and hp < 100.0:
		hp = minf(100.0, hp + 4.0 * rd)

func respawn() -> void:
	if held:
		_release(false)
	knocked_out = false
	hp = 100.0
	_vel = Vector3.ZERO
	global_position = Game.spawn_point
	rotation = Vector3(0, 0, 0)
	_pitch = 0.0

# ------------------------------------------------------------------ viewmodel and body animation

func _animate_viewmodel(rd: float) -> void:
	if _held_model == null:
		return
	var base_pos := Vector3(0.17, -0.17, -0.36)
	var base_rot := Vector3.ZERO
	match item:
		"knife": base_pos = Vector3(0.2, -0.2, -0.34); base_rot = Vector3(-10, 10, -15)
		"bat": base_pos = Vector3(0.3, -0.28, -0.42); base_rot = Vector3(55, 10, -25)
		"medkit": base_pos = Vector3(0.18, -0.24, -0.42); base_rot = Vector3(0, -20, 0)
		"bandage": base_pos = Vector3(0.18, -0.2, -0.34)
		"heal_inj", "recovery_inj", "stab_inj": base_pos = Vector3(0.16, -0.16, -0.3); base_rot = Vector3(0, 0, -20)
		"physgun", "remover", "ropetool", "rope": base_pos = Vector3(0.18, -0.19, -0.38)
	var pos := base_pos
	var rot := base_rot
	var t := _anim_t / maxf(_anim_len, 0.001)
	match _anim:
		"equip":
			var e := 1.0 - clampf(t, 0.0, 1.0)
			pos += Vector3(0, -0.25 * e, 0)
			rot += Vector3(-40.0 * e, 0, 0)
		"fire":
			var k := 1.0 - clampf(t, 0.0, 1.0)
			pos += Vector3(0, 0.012 * k, 0.05 * k)
			rot += Vector3(10.0 * k, 0, 0)
			var slide := _held_model.get_node_or_null("slide") as Node3D
			if slide:
				slide.position.z = 0.03 * sin(clampf(t, 0.0, 1.0) * PI)
		"reload":
			var r := sin(clampf(t, 0.0, 1.0) * PI)
			pos += Vector3(-0.04 * r, -0.06 * r, 0.04 * r)
			rot += Vector3(-25.0 * r, 0, 35.0 * r)
			var mag := _held_model.get_node_or_null("mag") as Node3D
			if mag:
				var out := 0.0
				if t > 0.15 and t < 0.6:
					out = clampf((t - 0.15) / 0.12, 0.0, 1.0)
				elif t >= 0.6:
					out = clampf(1.0 - (t - 0.6) / 0.12, 0.0, 1.0)
				mag.position = Vector3(0, -0.044 - 0.18 * out, 0.012 + 0.05 * out)
				mag.visible = out < 0.95
			var slide2 := _held_model.get_node_or_null("slide") as Node3D
			if slide2:
				slide2.position.z = 0.035 * clampf(1.0 - absf(t - 0.8) * 10.0, 0.0, 1.0)
		"swing":
			var s := clampf(t, 0.0, 1.0)
			if item == "knife":
				var a := sin(s * PI)
				pos += Vector3(-0.15 * a, 0.03 * a, -0.15 * a)
				rot += Vector3(-10.0 * a, 50.0 * a, -40.0 * a)
			else:
				var wind := clampf(s / 0.35, 0.0, 1.0)
				var sw := clampf((s - 0.35) / 0.3, 0.0, 1.0)
				var rec := clampf((s - 0.65) / 0.35, 0.0, 1.0)
				var arc := wind * (1.0 - sw) * 1.0 + sw * (1.0 - rec) * -1.0
				pos += Vector3(0.1 * arc - 0.2 * sw * (1.0 - rec), 0.05 * wind * (1.0 - sw), -0.1 * sw * (1.0 - rec))
				rot += Vector3(20.0 * arc, 70.0 * arc * -1.0 + 0.0, -60.0 * sw * (1.0 - rec))
		"inject":
			var i2 := sin(clampf(t, 0.0, 1.0) * PI)
			pos += Vector3(-0.06 * i2, 0.02 * i2, -0.12 * i2)
			var pl := _held_model.find_child("plunger", true, false) as Node3D
			if pl:
				pl.position.y = -0.03 * clampf(t * 2.0, 0.0, 1.0) * (1.0 - clampf((t - 0.8) * 5.0, 0.0, 1.0))
	if _anim != "" and _anim != "reload" and t >= 1.0:
		_anim = ""
	# Sway and bob
	var hs := Vector2(_vel.x, _vel.z).length()
	pos += Vector3(sin(_bob_t * 1.0) * 0.008, -absf(cos(_bob_t * 1.0)) * 0.01, 0) * clampf(hs / 4.0, 0.0, 1.5)
	pos += Vector3(0, sin(Time.get_ticks_msec() * 0.0018) * 0.003, 0)
	if crouching:
		pos += Vector3(-0.01, 0.01, 0)
	var k2 := clampf(rd * 18.0, 0.0, 1.0)
	_held_model.position = _held_model.position.lerp(pos, k2)
	_held_model.rotation_degrees = _held_model.rotation_degrees.lerp(rot, k2)

func _update_body(rd: float) -> void:
	if not is_third_person():
		return
	var hs := Vector2(_vel.x, _vel.z).length()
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
	# Arm pose for held items
	var ua: Node3D = body_rig.bones["upper_arm_r"]
	var la: Node3D = body_rig.bones["lower_arm_r"]
	var def := ItemDB.get_def(item)
	var kind: String = def.get("kind", "")
	if kind == "weapon" or kind == "tool":
		var aim_pitch := _pitch + PI / 2.0
		if item == "knife" or item == "bat":
			var t := clampf(_anim_t / maxf(_anim_len, 0.01), 0.0, 1.0) if _anim == "swing" else 0.0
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
	return {"pos": SaveSystem.a3(global_position), "yaw": rotation.y, "pitch": _pitch, "hp": hp}

func deserialize(d: Dictionary) -> void:
	if d.is_empty():
		return
	global_position = SaveSystem.v3(d.get("pos"), Game.spawn_point)
	rotation.y = float(d.get("yaw", 0.0))
	_pitch = float(d.get("pitch", 0.0))
	hp = float(d.get("hp", 100.0))
