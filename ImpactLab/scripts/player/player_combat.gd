class_name PlayerCombat
extends RefCounted
## Weapons and medical items for the player: pistol (ammo, reload, recoil, spread, aim
## down sights), melee (knife, bat) and injections / bandages. One state machine decides
## when firing is allowed: never while switching items, reloading, in a menu or mid-swing.

var p: PlayerController
## Rounds left per gun, so every gun on the belt keeps its own magazine.
var _ammo := {}
var ammo: int:
	get:
		return int(_ammo.get(p.item, mag_size())) if p else 0
	set(v):
		if p and p.item != "":
			_ammo[p.item] = v
var state := "idle"          # idle | fire | reload | melee | use
var _cool := 0.0
var _t := 0.0
var _len := 0.0
var _hit_done := false
var _sfx_done := {}
var _fire_glow := 0.0

## Attachments per gun id (see GunAttachments). Kept for the session, so swapping guns keeps each loadout.
var loadouts: Dictionary = {}
var last_thrown: Grenade = null
var _laser_dot: MeshInstance3D
var cpr: CprController
var touch: TouchExam
var treat: HandTreat

func _init(player: PlayerController) -> void:
	p = player
	cpr = CprController.new(player)
	touch = TouchExam.new(player)
	treat = HandTreat.new(player)
	if p.viewmodel:
		p.viewmodel.attach_provider = Callable(self, "attachments")

## The attachments fitted to a gun (the held gun when no id is given).
func attachments(gun: String = "") -> Array:
	var id := gun if gun != "" else p.item
	return loadouts.get(id, [])

func has_attachment(att: String, gun: String = "") -> bool:
	return att in attachments(gun)

## Next loadout for the held gun (key T). Taking the extended magazine off trims rounds above the new limit.
func cycle_attachments() -> void:
	if not is_gun():
		Game.say("Hold a gun to change its attachments")
		return
	if state == "reload" or p.is_switching():
		return
	if GunAttachments.allowed(p.item).is_empty():
		Game.say("%s takes no attachments" % str(ItemDB.get_def(p.item).get("name", p.item)))
		return
	var nxt := GunAttachments.next_loadout(p.item, attachments())
	loadouts[p.item] = nxt
	var lim := mag_size()
	if ammo > lim:
		ammo = lim
	GunAttachments.apply_visuals(p.viewmodel.item_node, nxt)
	Sfx.play3d("slide", p.cam_origin() + p.cam_forward() * 0.4, -8.0, 1.2, "Weapons")
	_cool = maxf(_cool, 0.25)
	Game.say("%s: %s" % [str(ItemDB.get_def(p.item).get("name", p.item)), GunAttachments.label(nxt)])

# ------------------------------------------------------------------ queries

func is_weapon() -> bool:
	return ItemDB.get_def(p.item).get("kind", "") == "weapon"

func is_gun() -> bool:
	return bool(ItemDB.get_def(p.item).get("gun", false))

func is_melee() -> bool:
	return ItemDB.get_def(p.item).has("melee")

func is_auto() -> bool:
	return bool(ItemDB.get_def(p.item).get("auto", false))

func base_mag() -> int:
	return int(ItemDB.get_def(p.item).get("mag", 0))

func mag_size() -> int:
	var m := base_mag()
	if m > 0 and has_attachment("ext_mag"):
		m += GunAttachments.extra_rounds(m)
	return m

func reloading() -> bool:
	return state == "reload"

func can_reload() -> bool:
	return is_gun() and state in ["idle", "fire"] and ammo < mag_size() and not p.is_switching()

func busy() -> bool:
	return state in ["reload", "melee", "use"]

func can_aim() -> bool:
	return is_gun() and state != "reload" and not p.is_switching()

func cancel() -> void:
	state = "idle"
	_cool = 0.0
	_sfx_done.clear()

# ------------------------------------------------------------------ input

func attack_pressed() -> void:
	if p.is_switching() or Game.ui_blocking:
		return
	var def := ItemDB.get_def(p.item)
	if is_gun():
		fire()
		return
	if is_melee():
		if not p.vr:      # in VR you swing your arm instead (see _vr_melee)
			melee()
		return
	if def.has("throwable"):
		if p.vr:
			# VR: hold the trigger with the grenade in your hand, throw by letting go while your arm moves
			_nade_ready = true
			p.haptic(20, 0.3)
		else:
			throw_grenade()
		return
	match p.item:
		"physgun", "remover", "ropetool", "rope":
			p.tools.attack_pressed()
		"flashlight":
			p.toggle_flashlight()
		_:
			if def.get("kind", "") == "medical":
				use_medical()

var _pending: Dictionary = {}

var _nade_ready := false

func attack_released() -> void:
	if _nade_ready:
		_nade_ready = false
		if is_instance_valid(p) and ItemDB.get_def(p.item).has("throwable"):
			throw_grenade()
	if p.item in ["physgun", "remover", "ropetool", "rope"]:
		p.tools.attack_released()

# ------------------------------------------------------------------ update

func recent_fire() -> float:
	return _fire_glow

func update(rd: float) -> void:
	cpr.update(rd)
	touch.update(rd)
	treat.update(rd)
	_update_laser()
	_cool -= rd
	_fire_glow = maxf(0.0, _fire_glow - rd * 5.0)
	if p.vr and is_melee():
		_vr_melee(rd)
	else:
		_tip_valid = false
	if is_auto() and p.attack_held and not Game.ui_blocking and _cool <= 0.0 and state in ["idle", "fire"]:
		fire()
	if state == "idle":
		return
	_t += rd
	match state:
		"fire":
			if _t >= 0.12:
				state = "idle"
		"reload":
			if _t > 0.22 * _len / 1.5 and not _sfx_done.has(1):
				_sfx_done[1] = true
				Sfx.play3d("mag_out", p.cam_origin(), -6.0, 1.0, "Weapons")
			if _t > 0.72 * _len / 1.5 and not _sfx_done.has(2):
				_sfx_done[2] = true
				Sfx.play3d("mag_in", p.cam_origin(), -4.0, 1.0, "Weapons")
			if _t > 0.95 * _len / 1.5 and not _sfx_done.has(3):
				_sfx_done[3] = true
				Sfx.play3d("slide", p.cam_origin(), -4.0, 1.0, "Weapons")
			if _t >= _len:
				ammo = mag_size()
				state = "idle"
				p.viewmodel.cancel_anim()
		"melee":
			if not _hit_done and _t > _len * 0.42:
				_hit_done = true
				_melee_hit()
			if _t >= _len:
				state = "idle"
		"use":
			if _t >= _len:
				state = "idle"
				if not _pending.is_empty():
					_finish_equipment()

# ------------------------------------------------------------------ VR melee

var _tip_prev := Vector3.ZERO
var _tip_valid := false
var _melee_cool := 0.0

## Melee weapons hit when you swing them: the tip is swept every frame and a hit lands when it
## moves fast enough. Damage and push grow with the swing speed.
func _vr_melee(rd: float) -> void:
	_melee_cool -= rd
	var node := p.viewmodel.item_node
	if node == null or rd <= 0.0 or p.is_switching():
		_tip_valid = false
		return
	var tip_n := node.get_node_or_null("tip") as Node3D
	var tip := tip_n.global_position if tip_n else node.global_position - node.global_basis.z * 0.4
	if not _tip_valid:
		_tip_prev = tip
		_tip_valid = true
		return
	var vel := (tip - _tip_prev) / rd
	var from := _tip_prev
	_tip_prev = tip
	var speed := vel.length()
	if speed < 2.2 or _melee_cool > 0.0 or Game.ui_blocking:
		return
	var def := ItemDB.get_def(p.item)
	var q := PhysicsRayQueryParameters3D.create(from - vel.normalized() * 0.05, tip + vel.normalized() * 0.03, Layers.SHOT_MASK)
	q.collide_with_areas = true
	q.exclude = [p.get_rid()]
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	_melee_cool = 0.3
	var scale := clampf(speed / 5.0, 0.45, 1.7)
	var kind := str(def.get("melee", "blunt"))
	apply_hit(hit, vel.normalized(), float(def["impulse"]) * scale, float(def["damage"]) * scale, kind)
	var blunt := kind == "blunt"
	Sfx.play3d("bat_hit" if blunt else "stab", hit["position"], 0.0 if blunt else -4.0)
	Game.emit_noise(p.global_position, 8.0, "melee", p)
	p.haptic(int(30.0 + 40.0 * scale), clampf(0.3 + 0.3 * scale, 0.0, 1.0))

# ------------------------------------------------------------------ guns

func reload() -> void:
	if not can_reload():
		return
	state = "reload"
	_t = 0.0
	_len = float(ItemDB.get_def(p.item).get("reload_time", 1.5))
	if has_attachment("ext_mag"):
		_len *= GunAttachments.EXT_MAG_RELOAD
	_sfx_done.clear()
	p.set_aim_forced_off()
	p.viewmodel.play("reload", _len)

func fire() -> void:
	if _cool > 0.0 or state in ["reload", "melee", "use"] or not is_gun():
		return
	var def := ItemDB.get_def(p.item)
	if ammo <= 0:
		Sfx.play3d("dry_fire", p.cam_origin(), -6.0, 1.0, "Weapons")
		_cool = 0.25
		if bool(Settings.g("auto_reload", true)):
			reload()
		return
	ammo -= 1
	_fire_glow = 1.0
	_cool = float(def["fire_delay"])
	state = "fire"
	_t = 0.0
	var rec := float(def.get("recoil", 1.0))
	p.viewmodel.play("fire", 0.15)
	# recoil: camera climbs (flat play), weapon kicks back, view shakes slightly
	var ads := p.ads
	var climb := deg_to_rad(randf_range(0.55, 0.85)) * lerpf(1.0, 0.7, ads) * rec
	p.add_recoil(climb, deg_to_rad(randf_range(-0.18, 0.18)) * rec)
	var steady := 0.5 if p.two_handed else 1.0
	p.viewmodel.kick(Vector3(0, 0.004, 0.022) * rec * steady * lerpf(1.0, 0.6, ads), Vector3(randf_range(4.0, 6.0), randf_range(-1.0, 1.0), randf_range(-1.5, 1.5)) * rec * steady * lerpf(1.0, 0.65, ads))
	p.add_trauma(0.12 * rec)
	var muzzle := p.muzzle_pos()
	var quiet := has_attachment("suppressor")
	Sfx.play3d("shot_suppressed" if quiet else str(def.get("sound", "gunshot")), muzzle, 0.0, 1.0, "Weapons")
	if Game.fx:
		Game.fx.muzzle_flash(muzzle, p.cam_forward(), 0.25 if quiet else 1.0)
		Game.fx.eject_casing(muzzle - p.cam_forward() * 0.12 + p.cam.global_basis.x * 0.03, p.cam.global_basis.x, p.cam.global_basis.y)
	var noise := 45.0 if def.get("sound", "gunshot") != "shot_sniper" else 70.0
	Game.emit_noise(p.global_position, noise * (GunAttachments.SUPPRESSED_NOISE if quiet else 1.0), "gunshot", p)
	p.haptic(int(35.0 * rec), clampf(0.35 * rec, 0.0, 1.0))
	var spread := _spread()
	var pellets := int(def.get("pellets", 1))
	var fwd := p.cam_forward()
	var rb := p.cam.global_basis
	var from := p.cam_origin()
	if p.vr and p.viewmodel.item_node:
		# VR: shots leave the barrel along the aim ray
		var mz := p.viewmodel.item_node.get_node_or_null("muzzle") as Node3D
		if mz:
			from = from + fwd * maxf(0.0, (mz.global_position - from).dot(fwd))
	for i in pellets:
		var dir := (fwd + rb.x * randf_range(-spread, spread) + rb.y * randf_range(-spread, spread)).normalized()
		var from_i := from
		if p.is_third_person():
			from_i = p.head.global_position
			var aim_hit := p.ray(120.0, Layers.SHOT_MASK)
			var aim_to: Vector3 = aim_hit["position"] if not aim_hit.is_empty() else from_i + fwd * 120.0
			dir = (aim_to - from_i).normalized()
		var q := PhysicsRayQueryParameters3D.create(from_i, from_i + dir * float(def["range"]), Layers.SHOT_MASK)
		q.collide_with_areas = true
		q.exclude = [p.get_rid()]
		var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			apply_hit(hit, dir, float(def["impulse"]), float(def["damage"]) * (GunAttachments.SUPPRESSED_DAMAGE if quiet else 1.0), "bullet")
	if ammo == 0 and bool(Settings.g("auto_reload", true)):
		# let the action lock back for a moment, then reload
		_cool = 0.3

func _spread() -> float:
	var base := float(ItemDB.get_def(p.item).get("spread", 0.012))
	var s := lerpf(base, base * 0.125, p.ads)
	if p.two_handed:
		s *= 0.45
	if has_attachment("laser"):
		s *= lerpf(GunAttachments.LASER_HIP_SPREAD, 1.0, p.ads)
	if has_attachment("red_dot"):
		s *= lerpf(1.0, GunAttachments.RED_DOT_ADS_SPREAD, p.ads)
	if not p.is_on_floor():
		s += 0.015
	var hs := p.horizontal_speed()
	s += clampf(hs / 6.0, 0.0, 1.0) * 0.012 * (1.0 - p.ads * 0.5)
	if p.crouching:
		s *= 0.7
	return s

# ------------------------------------------------------------------ laser and throwing

func _update_laser() -> void:
	var on := is_gun() and has_attachment("laser") and not p.is_switching() and not Game.ui_blocking
	if not on:
		if _laser_dot and is_instance_valid(_laser_dot):
			_laser_dot.visible = false
		return
	if _laser_dot == null or not is_instance_valid(_laser_dot):
		_laser_dot = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.012
		sm.height = 0.024
		sm.radial_segments = 6
		sm.rings = 3
		_laser_dot.mesh = sm
		_laser_dot.material_override = Mats.emissive(Color(1.0, 0.08, 0.08), 6.0)
		_laser_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_laser_dot.top_level = true
		_laser_dot.name = "LaserDot"
		p.add_child(_laser_dot)
	var hit := p.ray(80.0, Layers.SHOT_MASK)
	if hit.is_empty():
		_laser_dot.visible = false
		return
	_laser_dot.visible = true
	var nrm: Vector3 = hit.get("normal", Vector3.UP)
	_laser_dot.global_position = (hit["position"] as Vector3) + nrm * 0.01
	# keep the dot readable at range: it grows with distance, like a real one spreading out
	_laser_dot.scale = Vector3.ONE * clampf(p.cam_origin().distance_to(hit["position"]) * 0.25, 1.0, 12.0)

func laser_visible() -> bool:
	return _laser_dot != null and is_instance_valid(_laser_dot) and _laser_dot.visible

## Throws the held grenade. The fuse starts as it leaves the hand.
func throw_grenade() -> void:
	if _cool > 0.0 or state != "idle":
		return
	var def := ItemDB.get_def(p.item)
	var fwd := p.cam_forward()
	var g := Grenade.create(str(def.get("throwable", "frag")))
	var root: Node = Game.props_root if Game.props_root else p.get_parent()
	root.add_child(g)
	g.global_position = p.cam_origin() + fwd * 0.5 + p.cam.global_basis.y * -0.08
	g.linear_velocity = fwd * 13.0 + Vector3.UP * 2.2 + Vector3(p.velocity.x, 0.0, p.velocity.z) * 0.6
	if p.vr and Vr.rig:
		# the grenade leaves the hand: it goes where, and as fast as, the hand was moving (a still hand drops a lob)
		var hv: Vector3 = Vr.rig.hand_velocity(Vr.rig.aim_hand())
		g.global_position = p.cam_origin() + fwd * 0.08
		g.linear_velocity = hv.limit_length(22.0) if hv.length() > 1.0 else fwd * 1.5 + Vector3(p.velocity.x, 0.0, p.velocity.z)
	g.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	last_thrown = g
	_cool = 0.9
	state = "use"
	_t = 0.0
	_len = 0.45
	p.set_aim_forced_off()
	p.viewmodel.play("swing", 0.4)
	Sfx.play3d("swing", p.cam_origin() + fwd * 0.6, -4.0, 0.9)
	Game.emit_noise(p.global_position, 6.0, "melee", p)

# ------------------------------------------------------------------ melee

func melee() -> void:
	if _cool > 0.0 or state != "idle":
		return
	var def := ItemDB.get_def(p.item)
	_cool = float(def["fire_delay"])
	state = "melee"
	_t = 0.0
	_len = 0.42 if str(def.get("melee", "")) == "slash" else 0.62
	_hit_done = false
	p.set_aim_forced_off()
	p.viewmodel.play("swing", _len)
	Game.emit_noise(p.global_position, 6.0, "melee", p)

func _melee_hit() -> void:
	var def := ItemDB.get_def(p.item)
	var rng := float(def["range"])
	var kind := str(def.get("melee", "blunt"))
	Sfx.play3d("swing", p.cam_origin() + p.cam_forward(), -6.0, 1.3 if kind == "slash" else 0.8)
	var hit := p.ray(rng, Layers.SHOT_MASK)
	if hit.is_empty():
		# forgiving sphere sweep so touch players still connect
		var sp := SphereShape3D.new()
		sp.radius = 0.35
		var qp := PhysicsShapeQueryParameters3D.new()
		qp.shape = sp
		qp.transform = Transform3D(Basis.IDENTITY, p.cam_origin() + p.cam_forward() * rng * 0.6)
		qp.collision_mask = Layers.HITBOX | Layers.RAGDOLL | Layers.PROP
		qp.collide_with_areas = true
		qp.exclude = [p.get_rid()]
		var res := p.get_world_3d().direct_space_state.intersect_shape(qp, 4)
		if res.is_empty():
			return
		var col: Object = res[0]["collider"]
		hit = {"collider": col, "position": (col as Node3D).global_position, "normal": -p.cam_forward()}
	apply_hit(hit, p.cam_forward(), float(def["impulse"]), float(def["damage"]), kind)
	p.add_trauma(0.25 if p.item == "bat" else 0.08)
	p.haptic(45 if p.item == "bat" else 25, 0.5)
	if p.item == "bat":
		Sfx.play3d("bat_hit", hit["position"], 0.0)
	else:
		Sfx.play3d("stab", hit["position"], -4.0)

# ------------------------------------------------------------------ shared hit handling

func apply_hit(hit: Dictionary, dir: Vector3, impulse: float, damage: float, kind: String) -> void:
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
		match surface:
			"metal":
				Game.fx.sparks(pos, nrm)
			"wood", "gravel", "grass":
				if kind != "slash":
					Game.fx.dust(pos, 0.3)
			"glass":
				pass
			_:
				if kind != "slash":
					Game.fx.dust(pos, 0.45)
					if kind == "bullet":
						Game.fx.sparks(pos, nrm)
	if kind == "bullet":
		Sfx.bullet_impact(surface, pos)
	Sfx.impact(surface, pos, 5.0 if kind == "bullet" else 6.0)
	if kind == "bullet" and Game.blood and not (col is GlassWindow) and surface != "glass" and not (col is RangeTarget and (col as RangeTarget).kind != "paper"):
		Game.blood.bullet_hole(pos, nrm, col)

# ------------------------------------------------------------------ medical

func use_medical() -> void:
	if _cool > 0.0 or state != "idle":
		return
	var def := ItemDB.get_def(p.item)
	if def.has("med"):
		_use_equipment(def)
		return
	_cool = 0.8
	state = "use"
	_t = 0.0
	_len = 0.8
	var anim := "inject" if p.item.ends_with("_inj") else "use"
	p.viewmodel.play(anim, 0.75)
	var npc := p.aimed_npc(2.8)
	if npc:
		Game.say(npc.apply_medical(p.item))
		return
	match p.item:
		"heal_inj": p.hp = minf(100.0, p.hp + 50.0); Sfx.play2d("inject", -6.0, 1.0, "SFX")
		"recovery_inj", "stab_inj": p.hp = minf(100.0, p.hp + 25.0); Sfx.play2d("inject", -6.0, 1.0, "SFX")
		"medkit": p.hp = 100.0; Sfx.play2d("medkit", -6.0, 1.0, "SFX")
		"bandage": p.hp = minf(100.0, p.hp + 12.0); Sfx.play2d("bandage", -6.0, 1.0, "SFX")
	Game.say("Used %s on yourself (health %d)" % [ItemDB.get_def(p.item)["name"], int(p.hp)])

const MED_SOUND := {"stethoscope": "stethoscope", "bp": "cuff_pump", "xray": "xray_click", "gauze": "cloth", "dressing": "cloth", "bandage": "bandage",
	"splint": "velcro", "cast": "cloth", "examine": "cloth", "collar": "velcro", "board": "velcro", "oxygen": "spray_hiss", "analgesic": "inject", "iv": "inject", "reduce": "cloth",
	"oximeter": "monitor_beep", "thermometer": "monitor_beep", "ecg": "monitor_beep", "ultrasound": "xray_click", "torch": "ui_click", "neuro": "cloth",
	"aed": "defib_charge", "rehab": "cloth", "cprpump": "cpr_thump", "breath": "spray_hiss", "epi": "inject",
	"tourniquet": "velcro", "needle": "inject", "blood": "inject", "bvm": "spray_hiss", "pads": "velcro", "radio": "ui_click"}

## Medical equipment: the action runs when the use animation finishes, on the region under the crosshair.
func _use_equipment(def: Dictionary) -> void:
	if str(def.get("med", "")) == "radio":
		Ambulance.call_for_help(p.global_position)
		Sfx.play3d("ui_click", p.cam_origin() + p.cam_forward() * 0.3, -3.0, 0.6, "Medical")
		_cool = 1.0
		return
	var npc := p.aimed_npc(2.8)
	if npc == null or npc.kind == "dummy":
		Game.say("Aim at a patient to use the %s" % str(def["name"]).to_lower())
		_cool = 0.3
		return
	var action := str(def["med"])
	if action == "cprpump":
		cpr.click(npc)
		p.viewmodel.play("use", 0.25)
		_len = 0.25
		_cool = 0.12
		return
	var region := MedActions.region_at(npc, p.aim_target, p.aim_point)
	_pending = {"npc": npc, "action": action, "region": region, "point": p.aim_point}
	_len = maxf(0.6, float(def.get("time", 1.5)))
	_cool = _len + 0.1
	state = "use"
	_t = 0.0
	p.viewmodel.play("use", _len)
	Sfx.play3d(str(MED_SOUND.get(action, "cloth")), p.cam_origin() + p.cam_forward() * 0.5, -4.0, 1.0, "Medical")

func _finish_equipment() -> void:
	var d := _pending
	_pending = {}
	var npc = d.get("npc")
	if npc == null or not is_instance_valid(npc):
		return
	if p.global_position.distance_to((npc as Node3D).global_position) > 4.0:
		Game.say("Patient moved away")
		return
	var opts := {"dt": 3.0, "need_pads": true}
	if str(d["action"]) == "needle" and d.has("point"):
		var sa := ChestSite.assess(npc as Npc, d["point"] as Vector3)
		if bool(sa["ok"]):
			opts["site"] = sa["site"]
			opts["side"] = sa["side"]
	var res := MedActions.perform(str(d["action"]), (npc as Npc).health.patient, str(d["region"]), opts)
	(npc as Npc).after_med_action(res)
	Game.show_reading(res)
	if bool(res.get("open_xray", false)) and Game.med_ui and Game.med_ui.has_method("open_patient"):
		Game.med_ui.call("open_patient", npc, "xray")
