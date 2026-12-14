class_name Npc
extends CharacterBody3D
## NPC: behaviour AI, perception, voice and subtitles, animated/ragdoll switching
## with smooth get-up blending, injuries that change movement, and medical reactions.
## Behaviour settings: passive (flees), neutral (wanders, flees when threatened),
## hostile (attacks the player), dummy (ragdoll only).

enum S { IDLE, WANDER, FLEE, COWER, SURRENDER, ATTACK, HELP, STAGGER, RAGDOLL, GETUP, CRAWL, DEAD, POSED, REST, SEEK, ASSIST, DRAG }

const NAMES := ["Alex", "Sam", "Jordan", "Casey", "Riley", "Morgan", "Jamie", "Taylor", "Chris", "Robin", "Drew", "Avery", "Quinn", "Reese", "Dana", "Lee"]
const LINES := {
	"pain_small": [["Ah!", "pain"], ["Ow!", "pain"], ["Agh!", "pain"], ["Ugh!", "pain"]],
	"pain_big": [["Aaagh!", "scream"], ["Argh, that hurts!", "pain"], ["Oh God!", "scream"]],
	"scream": [["Aaah!", "scream"], ["Help!", "scream"], ["No!", "scream"]],
	"plea": [["Please, don't shoot!", "plea"], ["Please, stop!", "plea"], ["I don't want any trouble!", "plea"], ["Don't hurt me, please!", "plea"], ["Okay, okay, I'm not moving!", "plea"]],
	"help": [["Help! Somebody help!", "plea"], ["I need a doctor!", "plea"], ["I'm bleeding...", "weak"], ["Someone, please help!", "plea"]],
	"leg": [["My leg!", "pain"], ["I can't walk...", "weak"], ["My leg's broken!", "pain"]],
	"arm": [["My arm!", "pain"], ["I can't move my arm!", "pain"]],
	"hostile": [["Hey! Back off!", "hostile"], ["You want some?", "hostile"], ["Come here!", "hostile"], ["You're done!", "hostile"]],
	"thanks": [["Thank you...", "calm"], ["Thanks, that's better.", "calm"], ["Oh, thank you.", "calm"]],
	"wake": [["Ugh... what happened?", "weak"], ["Where am I?", "weak"], ["My head...", "weak"]],
	"calm": [["Okay... okay.", "calm"], ["Alright, I'm calm.", "calm"], ["Just stay back.", "calm"]],
	"idle": [["Hm.", "calm"], ["Hello there.", "calm"], ["What is this place?", "calm"], ["Strange day.", "calm"]],
	"witness": [["Oh my God!", "scream"], ["What did you do?!", "plea"], ["Are they okay?!", "plea"]],
	"dodge": [["Whoa!", "calm"], ["Watch it!", "hostile"]],
	"weak": [["I don't feel so good...", "weak"], ["So cold...", "weak"]],
	"call_help": [["Somebody call an ambulance!", "plea"], ["He's not breathing! Help!", "plea"], ["Is anyone a medic? Please!", "plea"]],
	"cpr_count": [["Come on, stay with me!", "plea"], ["Don't you quit on me.", "calm"]],
	"helping": [["Hang in there, I've got you.", "calm"], ["Stay with me!", "plea"], ["Let me help.", "calm"]],
}

var kind := "neutral"
var rig: NpcRig
var health := NpcHealth.new()
var mind := NpcMind.new()
var inj: InjuryVisuals
var exam_hold := false              # frozen in place while the medical chart is open
var posture := "stand"             # stand, sit_floor, sit_chair, sit_up, lie
var start_pose := "stand"          # pose a mannequin / scenario patient starts in
var start_preset := ""
var mounted_on: Node3D = null      # bed, stretcher or wheelchair carrying this NPC
var assist_target: Node3D = null   # who the NPC is leaning on while walking with support
var _med_t := 0.0
var _mind_t := 0.0
var _rest_t := 0.0
var _attempt_t := 0.0
var _seek_cd := 0.0
var _comfort_cd := 0.0
var _breath_cd := 4.0
var _sim_t := 0.0
var _seek_to: Node3D = null
var _assist_side := "r"
var _posed_t := 0.0
var _lie_shape := false
var state := S.IDLE
var app: Dictionary = {}
var npc_name := ""
var voice_f0 := 120.0
var fear := 0.0
var anger := 0.0
var threat_pos := Vector3.ZERO
var has_threat := false
var drag_target: Npc = null          # the casualty this person is pulling out of the line of fire
var drag_goal := Vector3.INF
var drag_by: Npc = null              # on the casualty: who is pulling them
var _drag_phase := 0                 # 0 walking to the casualty, 1 pulling
var _drag_dir := Vector3.FORWARD
var _drag_last := Vector3.ZERO
var _drag_stuck := 0.0
var _drag_end := Vector3.ZERO
var cover_pos := Vector3.INF         # a spot out of the threat's line of sight that a fleeing NPC runs to
var _cover_cd := 0.0

var parts: Dictionary = {}          # bone -> RagdollPart
var ragdoll_root: Node3D = null
var guard: RagdollGuard = null     # joint limits, repair and sleeping of the current ragdoll
var ragdoll_since := 0              # Game tick when the ragdoll started (oldest sleeps first)
var capsule: CollisionShape3D
var _cap_shape: CapsuleShape3D

var state_t := 0.0
var anim_t := 0.0
var phase := 0.0
var move_dir := Vector3.ZERO
var move_speed := 0.0
var wander_target := Vector3.ZERO
var _cpr_clock := 0.0
var _cpr_next := 0.0
var _cpr_pause := 0.0
var _cpr_n := 0
var medic := false                 # paramedic: not frightened off, treats arrests first
var help_target: Npc = null
var _think_t := 0.0
var _say_cd := 0.0
var _voice: AudioStreamPlayer3D
var _voice_env := PackedFloat32Array()
var _voice_t := -1.0
var _subtitle: Label3D
var _sub_t := 0.0
var _bleed_acc := 0.0
var _down_t := 0.0
var _still_t := 0.0
var _blend_from: Dictionary = {}
var _getup_mode := "idle"
var _attack_cd := 0.0
var _punch_t := -1.0
var _punch_hit := false
var _fall_speed := 0.0
var _land_t := 0.0            # >0 while absorbing a landing (seconds left)
var _land_depth := 0.0
var _air_t := 0.0             # seconds spent off the ground
const LAND_TIME := 0.42
var _stuck_t := 0.0
var _blk_t := 0.0                   # seconds spent pushing against something (detour trigger)
var _detour_t := 0.0                # seconds left sidestepping around what blocked the way
var _detour_sign := 1.0
var _last_pos := Vector3.ZERO
var _treated_t := 0.0
var _step_side := 1.0
var _lod_skip := 0
var _lod := 0
var _lod_t := 0.0
var _aimed_at := false
var _pool_t := 0.0
var _helped := {}

static func create(k: String, app_override: Dictionary = {}) -> Npc:
	var n := Npc.new()
	n.kind = k
	n.name = "NPC"
	if not app_override.is_empty():
		n.app = app_override
	return n

func _ready() -> void:
	add_to_group("npc")
	collision_layer = Layers.NPC
	collision_mask = Layers.CHAR_WORLD | Layers.PROP | Layers.NPC | Layers.PLAYER
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35
	safe_margin = 0.02
	if app.is_empty():
		app = _random_appearance()
	npc_name = app.get("name", "NPC")
	medic = bool(app.get("medic", false))
	voice_f0 = float(app.get("f0", 120.0))
	var hs := float(app.get("height", 1.0))
	capsule = CollisionShape3D.new()
	_cap_shape = CapsuleShape3D.new()
	_cap_shape.radius = 0.27
	_cap_shape.height = 1.74 * hs
	capsule.shape = _cap_shape
	capsule.position = Vector3(0, 0.87 * hs, 0)
	add_child(capsule)
	rig = NpcRig.new()
	rig.name = "Rig"
	add_child(rig)
	rig.build(app, self)
	inj = InjuryVisuals.new()
	inj.setup(self, rig)
	_voice = AudioStreamPlayer3D.new()
	_voice.bus = "Voices"
	_voice.unit_size = 5.0
	_voice.max_distance = 40.0
	_voice.position = Vector3(0, 1.6 * hs, 0)
	add_child(_voice)
	_subtitle = Label3D.new()
	_subtitle.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_subtitle.font_size = 40
	_subtitle.pixel_size = 0.0045
	_subtitle.outline_size = 10
	_subtitle.outline_modulate = Color(0, 0, 0, 0.85)
	_subtitle.position = Vector3(0, 2.1 * hs, 0)
	_subtitle.no_depth_test = false
	_subtitle.visible = false
	add_child(_subtitle)
	_last_pos = global_position
	wander_target = global_position
	_think_t = randf() * 0.3
	if kind == "dummy":
		health.consciousness = 0.0
		call_deferred("go_ragdoll", Vector3.ZERO)
	elif kind == "mannequin" or start_preset != "" or start_pose != "stand":
		# scenario patients (any kind) start in their pose with their injuries
		_setup_mannequin()

## Body types: height and build multipliers plus torso girth, limb thickness and head size.
## Every NPC draws one, then small random variation on top, so a crowd has different shapes.
const BODY_TYPES := {
	"average": {"w": 4.0, "h": 1.0, "b": 1.0, "girth": 1.0, "limb": 1.0, "head": 1.0},
	"slim": {"w": 2.0, "h": 1.02, "b": 0.9, "girth": 0.84, "limb": 0.84, "head": 1.0},
	"stocky": {"w": 2.0, "h": 0.97, "b": 1.1, "girth": 1.28, "limb": 1.2, "head": 1.02},
	"heavy": {"w": 1.0, "h": 1.0, "b": 1.16, "girth": 1.5, "limb": 1.34, "head": 1.04},
	"tall": {"w": 1.5, "h": 1.09, "b": 0.97, "girth": 0.92, "limb": 0.92, "head": 0.97},
	"short": {"w": 1.5, "h": 0.9, "b": 1.0, "girth": 1.05, "limb": 1.05, "head": 1.05},
	"athletic": {"w": 1.5, "h": 1.04, "b": 1.1, "girth": 1.0, "limb": 1.15, "head": 0.97},
}
const HAIR_STYLES := ["short", "short", "buzz", "long", "bun", "bald"]

static func _pick_body_type() -> String:
	var total := 0.0
	for k in BODY_TYPES:
		total += float(BODY_TYPES[k]["w"])
	var r := randf() * total
	for k in BODY_TYPES:
		r -= float(BODY_TYPES[k]["w"])
		if r <= 0.0:
			return k
	return "average"

func _random_appearance() -> Dictionary:
	var female := randf() < 0.5
	var skins := [Color(0.96, 0.8, 0.69), Color(0.87, 0.68, 0.55), Color(0.72, 0.52, 0.38), Color(0.55, 0.38, 0.26), Color(0.38, 0.25, 0.17), Color(0.27, 0.18, 0.12)]
	var shirts := [Color(0.18, 0.28, 0.48), Color(0.55, 0.12, 0.12), Color(0.2, 0.4, 0.25), Color(0.85, 0.85, 0.82), Color(0.15, 0.15, 0.16), Color(0.45, 0.35, 0.55), Color(0.75, 0.55, 0.2)]
	var pants := [Color(0.12, 0.14, 0.22), Color(0.25, 0.22, 0.18), Color(0.1, 0.1, 0.1), Color(0.35, 0.37, 0.4)]
	var hairs := [Color(0.07, 0.05, 0.04), Color(0.25, 0.15, 0.08), Color(0.55, 0.4, 0.2), Color(0.6, 0.6, 0.6), Color(0.35, 0.1, 0.05)]
	var bt := _pick_body_type()
	var bd: Dictionary = BODY_TYPES[bt]
	var older := randf() < 0.12
	var hair_style: String = HAIR_STYLES[randi() % HAIR_STYLES.size()]
	if not female and hair_style in ["long", "bun"] and randf() < 0.7:
		hair_style = "short"
	var d := {
		"female": female,
		"skin": skins[randi() % skins.size()],
		"shirt": shirts[randi() % shirts.size()],
		"pants": pants[randi() % pants.size()],
		"hair": hairs[randi() % hairs.size()] if not older else Color(0.7, 0.7, 0.72),
		"height": randf_range(0.97, 1.03) * float(bd["h"]) * (0.95 if female else 1.0) * (0.97 if older else 1.0),
		"build": randf_range(0.96, 1.06) * float(bd["b"]) * (0.92 if female else 1.0),
		"girth": float(bd["girth"]) * randf_range(0.94, 1.06),
		"limb": float(bd["limb"]) * randf_range(0.94, 1.06),
		"head": float(bd["head"]) * randf_range(0.96, 1.04),
		"body_type": bt,
		"hair_style": hair_style,
		"glasses": randf() < (0.3 if older else 0.15),
		"beard": (not female) and randf() < 0.22,
		"hat": ["", "", "", "", "cap", "beanie"][randi() % 6],
		"name": NAMES[randi() % NAMES.size()],
		"f0": randf_range(185.0, 235.0) if female else randf_range(95.0, 140.0),
	}
	if kind == "dummy":
		d["dummy"] = true
		d["name"] = "Test dummy"
	if kind == "mannequin":
		d["dummy"] = true
		d["name"] = "Mannequin"
	if kind == "hostile":
		d["shirt"] = Color(0.12, 0.12, 0.12)
		d["name"] = "Brawler"
		d["hat"] = ""
	return d

# ------------------------------------------------------------------ main loop

## 0 = full animation, 1 = half rate, 2 = quarter rate and no facial animation.
func _update_lod() -> void:
	_lod = 0
	var pl := Game.player
	if pl == null:
		return
	var bias := clampf(float(Settings.g("lod_bias", 1.0)), 0.4, 2.0)
	var d := global_position.distance_to(pl.global_position)
	if d > 11.0 * bias:
		_lod = 1
	if d > 22.0 * bias:
		_lod = 2
	if d > 5.0 and (global_position - pl.cam_origin()).dot(pl.cam_forward()) < 0.0:
		_lod = 2

func _physics_process(delta: float) -> void:
	if Game.frozen:
		return
	_lod_t -= delta
	if _lod_t <= 0.0:
		_lod_t = 0.25
		_update_lod()
	state_t += delta
	anim_t += delta
	_say_cd -= delta
	_treated_t -= delta
	if guard != null:
		guard.tick(delta)
	_update_health(delta)
	_update_mind(delta)
	_update_voice(delta)
	if _sub_t > 0.0:
		_sub_t -= delta
		if _sub_t <= 0.0:
			_subtitle.visible = false
	match state:
		S.RAGDOLL:
			_ragdoll_update(delta)
		S.DEAD:
			if kind == "mannequin":
				_posed_update(delta)
			else:
				_follow_ragdoll()
		S.POSED:
			_posed_update(delta)
		S.GETUP:
			_getup_update(delta)
		_:
			if exam_hold:
				velocity = Vector3.ZERO
				_animate(delta)
			else:
				_think(delta)
				_move(delta)
				_animate(delta)
	if rig and state != S.GETUP and (_lod < 2 or _voice_t >= 0.0):
		rig.update_face(delta, _speaking_level())

func _speaking_level() -> float:
	if _voice_t < 0.0 or _voice_env.is_empty():
		return 0.0
	var i := int(_voice_t * 30.0)
	if i >= _voice_env.size():
		return 0.0
	return _voice_env[i]

func _update_voice(delta: float) -> void:
	if _voice_t >= 0.0:
		_voice_t += delta / maxf(Engine.time_scale, 0.05) * AudioServer.playback_speed_scale
		if not _voice.playing:
			_voice_t = -1.0

var _deform_t := 0.0

func _update_health(delta: float) -> void:
	if kind == "dummy":
		return
	if inj != null and (_lod < 2 or exam_hold):
		inj.update(delta, health.patient)
	if state in [S.WANDER, S.FLEE, S.ASSIST, S.SEEK, S.ATTACK, S.CRAWL]:
		health.patient.activity = maxf(health.patient.activity, clampf(velocity.length() / 4.5, 0.0, 1.0))
	_deform_t -= delta
	if _deform_t <= 0.0 and (_lod < 2 or exam_hold):
		_deform_t = 0.25
		rig.set_deform(health.patient, state == S.RAGDOLL or state == S.DEAD)
	var was_dead := health.dead
	health.update(delta)
	if health.dead and not was_dead:
		_die()
		return
	if kind == "mannequin":
		if health.dead and not was_dead:
			rig.set_expression("dead")
		_bleed_visuals(delta)
		return
	if state != S.RAGDOLL and state != S.DEAD and state != S.POSED and not health.is_conscious():
		go_ragdoll(Vector3.ZERO)
	_bleed_visuals(delta)

func _bleed_visuals(delta: float) -> void:
	# Bleeding visuals: drips while moving, pools while lying still
	var rate := health.bleed_rate()
	var amt := float(Settings.g("blood_amount", 1.0))
	if rate > 0.0 and amt > 0.0 and Game.blood:
		_bleed_acc += delta * rate * 2.2 * amt
		while _bleed_acc >= 1.0:
			_bleed_acc -= 1.0
			var src := _wound_world_pos()
			if state == S.RAGDOLL or state == S.DEAD or posture == "lie" or posture == "sit_floor":
				_pool_t += 1.0
				Game.blood.pool(src, 0.07 * amt)
			else:
				Game.blood.drip(src, velocity * 0.6)

func _wound_world_pos() -> Vector3:
	var region := "torso"
	if not health.wounds.is_empty():
		region = health.wounds[randi() % health.wounds.size()]["region"]
	var bone := "spine"
	for b in NpcRig.BONES:
		if NpcRig.REGION[b] == region:
			bone = b
			if b.begins_with("lower") or b.begins_with("shin"):
				break
	var n: Node3D = rig.vis[bone]
	return n.global_position + n.global_basis.y * (0.18 if bone == "spine" else -0.12)

# ------------------------------------------------------------------ perception and decisions

func _think(delta: float) -> void:
	if kind == "mannequin":
		return
	_think_t -= delta
	_attack_cd -= delta
	fear = move_toward(fear, 0.0, delta * (2.0 if has_threat else 5.0))
	anger = move_toward(anger, 0.0, delta * 2.0)
	if _think_t > 0.0:
		return
	_think_t = 0.2
	var p: Node3D = Game.player
	_aimed_at = false
	var sees_player := false
	var pd := 999.0
	if p and is_instance_valid(p):
		pd = global_position.distance_to(p.global_position)
		if pd < 30.0:
			sees_player = _line_of_sight(p.global_position + Vector3(0, 1.5, 0))
		if sees_player and p.has_method("is_threatening") and p.is_threatening(self):
			_aimed_at = true
			fear += 16.0 * 0.2 * (1.0 if kind != "hostile" else 0.3)
			threat_pos = p.global_position
			has_threat = true
	# Fast objects flying at us: dodge
	_check_incoming()
	# Witness downed people nearby
	if kind != "hostile":
		for o in Game.npcs_root.get_children():
			if o == self or not (o is Npc):
				continue
			var other := o as Npc
			var needs_medic := medic and other.kind != "dummy" and other.kind != "mannequin" and (not other.health.patient.wounds.is_empty() or other.health.patient.arrest or not other.health.is_conscious())
			if (other.state == S.RAGDOLL or other.state == S.DEAD or (other.kind != "mannequin" and other.health.patient.arrest) or needs_medic) and other.kind != "dummy":
				var od := global_position.distance_to(other.global_position)
				if (od < 10.0 and _line_of_sight(other.global_position + Vector3(0, 0.4, 0))) or (medic and od < 60.0):
					if fear < 40.0 and state != S.HELP and not _helped.has(other.get_instance_id()):
						fear += 6.0
						if randf() < 0.15:
							say("witness")
					_consider_helping(other, od)
	if medic:
		fear = minf(fear, 15.0)
	fear = clampf(fear, 0.0, 100.0)
	_pick_state(pd)

func _pick_state(player_dist: float) -> void:
	if state == S.STAGGER:
		if state_t < 0.45:
			return
		_set_state(S.IDLE)
	if _medical_state(player_dist):
		return
	var crawl := not health.can_stand()
	if crawl and state != S.CRAWL:
		if is_on_floor() and kind != "mannequin" and kind != "dummy" and state in [S.IDLE, S.WANDER, S.FLEE, S.ATTACK, S.SEEK, S.ASSIST, S.HELP, S.COWER, S.SURRENDER]:
			_collapse()
			return
		_set_state(S.CRAWL)
	if state == S.CRAWL:
		if health.can_stand():
			_begin_getup_from_crawl()
			return
		if fear > 30.0 and randf() < 0.05 and health.is_conscious():
			say("help")
		return
	if state == S.DRAG:
		if (fear > 60.0 and not medic) or not is_instance_valid(drag_target) or drag_target.health.dead:
			_end_drag(false)
		return
	if state == S.HELP:
		if (fear > (55.0 if _cpr_n > 0 else 35.0)) or not is_instance_valid(help_target):
			help_target = null
			_set_state(S.IDLE)
		return
	if kind == "hostile":
		if fear > 80.0 or health.blood < 40.0:
			_set_state(S.FLEE)
		elif player_dist < 25.0 and Game.player and not Game.player.get("knocked_out"):
			if state != S.ATTACK:
				say("hostile", true)
			_set_state(S.ATTACK)
		else:
			_set_state(S.WANDER)
		return
	if fear > 55.0:
		if _aimed_at and player_dist < 14.0 and (kind == "passive" or fear > 85.0 or _cornered()):
			if state != S.SURRENDER and state != S.COWER:
				_set_state(S.COWER if fear > 85.0 and player_dist < 5.0 else S.SURRENDER)
				say("plea", true)
			elif randf() < 0.08:
				say("plea")
		else:
			if state != S.FLEE:
				_set_state(S.FLEE)
				if randf() < 0.6:
					say("scream")
	elif fear > 22.0 and _aimed_at:
		if state != S.SURRENDER:
			_set_state(S.SURRENDER)
			say("plea", true)
	elif state in [S.FLEE, S.SURRENDER, S.COWER] and fear < 15.0:
		_set_state(S.IDLE)
		if randf() < 0.4:
			say("calm")
	elif state == S.IDLE and state_t > randf_range(3.0, 7.0):
		_set_state(S.WANDER)
		_pick_wander_target()
		if randf() < 0.15:
			say("idle")
	elif state == S.WANDER and (global_position.distance_to(wander_target) < 0.8 or state_t > 12.0):
		_set_state(S.IDLE)
	# Hurt and bleeding: ask for help sometimes
	if health.bleed_rate() > 0.5 and randf() < 0.03 and health.is_conscious():
		say("help")

func _consider_helping(other: Npc, dist: float) -> void:
	if state == S.DRAG:
		return
	if medic:
		_medic_consider(other, dist)
		return
	if other.health.patient.arrest and other.kind != "mannequin" and (fear > 30.0 or kind == "passive") and not _helped.has(other.get_instance_id()) and health.is_conscious() and dist < 10.0 and not other.is_being_helped():
		# too frightened to act: shout for someone who can
		if randf() < 0.05:
			say("call_help")
		return
	if kind == "hostile" or fear > 30.0 or state in [S.HELP, S.FLEE, S.CRAWL] or not health.can_stand():
		return
	if other.health.patient.arrest and other.is_being_helped():
		return
	if other.state == S.DEAD and not other.health.can_revive():
		return
	if other.health.wounds.is_empty() and other.health.is_conscious():
		return
	if _helped.has(other.get_instance_id()) or dist > 9.0:
		return
	if _consider_drag(other, dist):
		return
	help_target = other
	_set_state(S.HELP)
	say("helping", true)

## Paramedics go to the worst casualty first: an arrest, then the unconscious, then the bleeding.
func _medic_consider(other: Npc, dist: float) -> void:
	if state == S.HELP and is_instance_valid(help_target):
		# someone lying in the open under fire comes before a casualty who is already safe (never before CPR)
		if has_threat and not help_target.health.patient.arrest and help_target != other and not _exposed_to_threat(help_target.global_position) \
				and not _helped.has(other.get_instance_id()) and _consider_drag(other, dist):
			return
		if help_target.health.patient.arrest or not other.health.patient.arrest:
			return
	if _helped.has(other.get_instance_id()) or not health.is_conscious() or (other.health.dead and not other.health.can_revive()):
		return
	if other.health.patient.arrest and other.is_being_helped() and other.help_owner() != self:
		return
	var pat := other.health.patient
	if pat.wounds.is_empty() and not pat.arrest and other.health.is_conscious():
		return
	if _consider_drag(other, dist):
		return
	help_target = other
	_set_state(S.HELP)
	say("helping", true)

## Someone who can act and a casualty who cannot move, lying where the shooter can see them:
## pull the casualty to the nearest spot out of sight, then treat them there.
func _consider_drag(other: Npc, dist: float) -> bool:
	if kind in ["hostile", "mannequin", "dummy"] or not health.is_conscious() or not health.can_stand() or not has_threat:
		return false
	if other.kind in ["mannequin", "dummy"] or other.health.dead or other.drag_by != null or other.mounted_on != null or dist > 14.0:
		return false
	if other.health.is_conscious() and other.health.can_stand():
		return false
	if other.health.patient.arrest or other.state == S.DEAD:
		return false                       # CPR first; a body is not worth the risk
	var op := other.global_position
	if other.ragdoll_root != null:
		op = other.body_position() - Vector3(0, 0.3, 0)       # a ragdoll's node stays where it started; the body is where it landed
	if op.distance_to(threat_pos) > 70.0 or not _exposed_to_threat(op):
		return false
	var spot := find_cover(op, [3.0, 6.0, 9.0, 12.0])
	if spot == Vector3.INF:
		return false
	drag_target = other
	drag_goal = spot
	_drag_phase = 0
	_set_state(S.DRAG)
	say("helping", true)
	return true

func _begin_pull() -> void:
	var t := drag_target
	if t.ragdoll_root != null:
		t.settle_from_ragdoll()
	t.set_pose("lie")
	t._set_state(S.POSED)
	t.drag_by = self
	t.collision_mask = t.collision_mask & ~Layers.NPC
	_drag_phase = 1
	var along := drag_goal - t.global_position
	along.y = 0.0
	_drag_end = drag_goal + (along.normalized() if along.length() > 0.1 else Vector3.ZERO) * 0.9    # the puller ends a step beyond, the casualty on the goal
	_drag_last = global_position
	_drag_stuck = 0.0
	state_t = 0.0

func _release_drag() -> void:
	if is_instance_valid(drag_target):
		if drag_target.drag_by == self:
			drag_target.drag_by = null
		drag_target.collision_mask = Layers.CHAR_WORLD | Layers.PROP | Layers.NPC | Layers.PLAYER

func _end_drag(arrived: bool) -> void:
	var t := drag_target
	_release_drag()
	drag_target = null
	drag_goal = Vector3.INF
	if arrived and is_instance_valid(t) and health.is_conscious():
		help_target = t
		_set_state(S.HELP)
	else:
		_set_state(S.IDLE)

## Casualty side: follow the person pulling, head toward them, lying face up behind them.
func _drag_follow(delta: float) -> void:
	var h := drag_by
	if not is_instance_valid(h) or h.state != S.DRAG or h.drag_target != self:
		drag_by = null
		collision_mask = Layers.CHAR_WORLD | Layers.PROP | Layers.NPC | Layers.PLAYER
		return
	var d := h._drag_dir
	var to := (h.global_position - d * 0.85) - global_position
	to.y = 0.0
	velocity.x = clampf(to.x * 9.0, -3.0, 3.0)
	velocity.z = clampf(to.z * 9.0, -3.0, 3.0)
	if not is_on_floor():
		velocity.y -= Game.gravity * delta
	move_and_slide()
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), clampf(delta * 6.0, 0.0, 1.0))

func help_owner() -> Npc:
	for o in Game.npcs_root.get_children():
		var n := o as Npc
		if n != null and n != self and n.state == S.HELP and n.help_target == self:
			return n
	return null

func _medic_treat(pat: Patient) -> void:
	pat.pads_on = true
	if pat.rhythm == "vfib":
		var r := pat.defibrillate(200.0)
		Sfx.play3d("defib_charge", help_target.body_position(), -4.0, 1.0, "Medical")
		say("cpr_count", true)
		if bool(r.get("ok", false)):
			Game.say("%s: shock delivered, rhythm restored" % npc_name)
	elif pat.rhythm == "asystole" and pat.epi_t <= 0.0:
		pat.give_epinephrine()

func _cornered() -> bool:
	var away := (global_position - threat_pos)
	away.y = 0
	if away.length() < 0.01:
		return false
	return _clear_dist(away.normalized(), 3.0) < 1.6

func _line_of_sight(target: Vector3) -> bool:
	var from := global_position + Vector3(0, 1.55, 0)
	var q := PhysicsRayQueryParameters3D.create(from, target, Layers.WORLD_ALL)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _clear_dist(dir: Vector3, maxd: float, origin: Vector3 = Vector3.INF) -> float:
	var from := (global_position if origin == Vector3.INF else origin) + Vector3(0, 0.6, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * maxd, Layers.WORLD_ALL | Layers.PROP)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return maxd
	return from.distance_to(hit["position"])

func _check_incoming() -> void:
	for pr in Game.props_root.get_children():
		if not (pr is RigidBody3D):
			continue
		var rb := pr as RigidBody3D
		var v := rb.linear_velocity
		if v.length_squared() < 30.0:
			continue
		var to_me := global_position + Vector3(0, 1.0, 0) - rb.global_position
		var d := to_me.length()
		if d > 7.0 or d < 0.5:
			continue
		if v.normalized().dot(to_me / d) > 0.85 and health.can_stand():
			# Sidestep
			var side := v.cross(Vector3.UP).normalized()
			if randf() < 0.5:
				side = -side
			velocity += side * 4.0 + Vector3(0, 1.5, 0)
			fear += 12.0
			say("dodge")
			return

func hear(pos: Vector3, what: String, source: Node) -> void:
	if kind == "dummy" or state == S.DEAD or not health.is_conscious():
		return
	var d := global_position.distance_to(pos)
	match what:
		"explosion":
			fear += 60.0 * clampf(1.0 - d / 70.0, 0.3, 1.0)
			has_threat = true
			threat_pos = pos
		"gunshot":
			fear += 30.0 * clampf(1.0 - d / 40.0, 0.2, 1.0) * (0.4 if kind == "hostile" else 1.0)
			has_threat = true
			threat_pos = Game.player.global_position if Game.player else pos
		"scream", "crash":
			if source != self:
				fear += 9.0 * clampf(1.0 - d / 25.0, 0.0, 1.0)
				if not has_threat:
					threat_pos = pos
					has_threat = true
		"melee":
			fear += 14.0 * clampf(1.0 - d / 12.0, 0.0, 1.0)
			threat_pos = pos
			has_threat = true
	fear = clampf(fear, 0.0, 100.0)

func _set_state(s: S) -> void:
	if state == s:
		return
	if state == S.DRAG:
		_release_drag()
	state = s
	state_t = 0.0
	if s != S.FLEE:
		cover_pos = Vector3.INF
	if s != S.HELP:
		_cpr_n = 0
		_cpr_clock = 0.0
		_cpr_next = 0.0
		_cpr_pause = 0.0

func _pick_wander_target() -> void:
	for i in 6:
		var a := randf() * TAU
		var dir := Vector3(sin(a), 0, cos(a))
		var dist := randf_range(2.5, 8.0)
		var clear := _clear_dist(dir, dist)
		if clear > 2.0:
			wander_target = global_position + dir * (clear - 0.8)
			return
	wander_target = global_position

## True when nothing solid lies between the threat and a point at chest height.
## Feeds the rig how far the real ground (stair treads, kerbs) under each foot is above or below
## the flat plane the walk cycle assumes. Costs two short rays a frame, and only for
## people near the player.
var _ik_tick := 0
func _update_foot_ik() -> void:
	if not rig.ik_on or not is_on_floor() or kind == "dummy":
		rig.foot_delta = Vector2.ZERO
		return
	var pl: Node3D = Game.player
	if pl != null and pl.global_position.distance_to(global_position) > 30.0:
		rig.foot_delta = Vector2.ZERO
		return
	var space := get_world_3d().direct_space_state
	var base_y := global_position.y
	var cur := rig.foot_delta
	for i in 2:
		var side := "l" if i == 0 else "r"
		var sh: Node3D = rig.bones["shin_" + side]
		var foot: Vector3 = sh.to_global(Vector3(0, -0.44 * rig.hs, 0))
		var q := PhysicsRayQueryParameters3D.create(Vector3(foot.x, base_y + 0.5, foot.z), Vector3(foot.x, base_y - 0.5, foot.z), Layers.WORLD_ALL)
		var hit := space.intersect_ray(q)
		var d := 0.0
		if not hit.is_empty():
			d = clampf((hit["position"] as Vector3).y - base_y, -0.3, 0.3)
		cur[i] = lerpf(cur[i], d, 0.8)
	rig.foot_delta = cur

func _exposed_to_threat(pt: Vector3) -> bool:
	return _exposed_to_threat_from(threat_pos, pt)

func _exposed_to_threat_from(src: Vector3, pt: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(src + Vector3(0, 1.5, 0), pt + Vector3(0, 0.5, 0), Layers.WORLD_ALL | Layers.PROP)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Looks for a nearby spot hidden from the threat: walls, barriers, cars and crates count.
## Prefers the closest one that does not run toward the threat. Returns Vector3.INF if none.
func find_cover(origin: Vector3 = Vector3.INF, dists: Array = [2.5, 5.0, 8.0]) -> Vector3:
	if not has_threat:
		return Vector3.INF
	var here := global_position if origin == Vector3.INF else origin
	var d0 := here.distance_to(threat_pos)
	var best := Vector3.INF
	var best_score := INF
	for i in 12:
		var a := TAU * i / 12.0
		var dir := Vector3(sin(a), 0, cos(a))
		for dist in dists:
			if _clear_dist(dir, dist, here) < dist:
				break                         # something solid in the way: farther points are behind it
			var pt: Vector3 = here + dir * dist
			if pt.distance_to(threat_pos) < 3.0:
				continue
			if _exposed_to_threat(pt):
				continue
			var score: float = dist + (3.0 if pt.distance_to(threat_pos) < d0 - 1.0 else 0.0)
			if score < best_score:
				best_score = score
				best = pt
			break
	return best

func _flee_direction() -> Vector3:
	var away := global_position - threat_pos
	away.y = 0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	var best := away
	var best_score := -INF
	for i in 10:
		var a := TAU * i / 10.0
		var dir := Vector3(sin(a), 0, cos(a))
		var clear := _clear_dist(dir, 6.0)
		var score := dir.dot(away) * 2.0 + clear / 3.0
		if score > best_score:
			best_score = score
			best = dir
	return best

# ------------------------------------------------------------------ movement

func _move(delta: float) -> void:
	var desired := Vector3.ZERO
	var speed := 0.0
	var face_target := Vector3.INF
	var limp := health.is_limping()
	match state:
		S.WANDER:
			var to := wander_target - global_position
			to.y = 0
			if to.length() > 0.5:
				desired = to.normalized()
				speed = 1.0 if limp else 1.35
		S.FLEE:
			_cover_cd -= delta
			if int(state_t * 3.0) != int((state_t - delta) * 3.0) or move_dir == Vector3.ZERO:
				if cover_pos == Vector3.INF and _cover_cd <= 0.0 and has_threat and kind != "hostile":
					_cover_cd = 2.5
					cover_pos = find_cover()
				var to_cover := cover_pos - global_position
				to_cover.y = 0
				if cover_pos != Vector3.INF and to_cover.length() > 0.7 and _clear_dist(to_cover.normalized(), minf(to_cover.length(), 1.5)) > 0.8:
					move_dir = to_cover.normalized()
				elif cover_pos != Vector3.INF and to_cover.length() <= 0.7:
					cover_pos = Vector3.INF
					_set_state(S.COWER)
				else:
					cover_pos = Vector3.INF
					move_dir = _flee_direction()
			desired = move_dir
			speed = 1.4 if limp else 4.3
			if _clear_dist(move_dir, 1.2) < 0.9 and state_t > 1.0:
				_set_state(S.COWER)
		S.CRAWL:
			if has_threat and fear > 20.0:
				var away := global_position - threat_pos
				away.y = 0
				desired = away.normalized()
				speed = 0.45
		S.ATTACK:
			var p: Node3D = Game.player
			if p:
				var to2 := p.global_position - global_position
				to2.y = 0
				face_target = p.global_position
				var dist := to2.length()
				if dist > 1.15:
					desired = to2.normalized()
					speed = 1.6 if limp else 3.6
				elif _attack_cd <= 0.0 and _punch_t < 0.0 and not health.fractured["arm_r"]:
					_punch_t = 0.0
					_punch_hit = false
					_attack_cd = randf_range(0.9, 1.5)
		S.HELP:
			if is_instance_valid(help_target):
				var tp := help_target.body_position()
				var to3 := tp - global_position
				to3.y = 0
				face_target = tp
				if to3.length() > 1.0:
					desired = to3.normalized()
					speed = 1.4 if limp else 3.0
				elif help_target.health.patient.arrest and help_target.kind != "mannequin":
					_bystander_cpr(delta)
				elif state_t > 3.5:
					_finish_helping()
		S.DRAG:
			if is_instance_valid(drag_target):
				if _drag_phase == 0:
					var tp3 := drag_target.body_position() if drag_target.ragdoll_root != null else drag_target.global_position
					var to6 := tp3 - global_position
					to6.y = 0
					face_target = tp3
					if to6.length() > 1.2:
						desired = to6.normalized()
						speed = 1.4 if limp else 3.2
					else:
						_begin_pull()
					if state_t > 20.0:
						_end_drag(false)
				else:
					var tg := _drag_end - global_position
					tg.y = 0
					var pd2 := drag_goal - drag_target.global_position
					pd2.y = 0
					if pd2.length() < 0.6 or tg.length() < 0.3:
						_end_drag(true)
					else:
						_drag_dir = tg.normalized()
						desired = _drag_dir
						speed = 1.1
						face_target = global_position - _drag_dir * 3.0
						_drag_stuck += delta
						if _drag_stuck > 1.0:
							if global_position.distance_to(_drag_last) < 0.3:
								_end_drag(false)
								return
							_drag_last = global_position
							_drag_stuck = 0.0
		S.SURRENDER, S.COWER:
			face_target = threat_pos
		S.SEEK:
			if is_instance_valid(_seek_to):
				var to4 := _seek_to.global_position - global_position
				to4.y = 0
				face_target = _seek_to.global_position
				if to4.length() > 1.8:
					desired = to4.normalized()
					speed = 1.0 if limp else 1.5
		S.ASSIST:
			if is_instance_valid(assist_target):
				var side := assist_target.global_basis.x * (0.62 if _assist_side == "r" else -0.62)
				var goal := assist_target.global_position + side
				var to5 := goal - global_position
				to5.y = 0
				var dd := to5.length()
				if dd > 0.12:
					desired = to5.normalized()
					speed = clampf(dd * 2.2, 0.0, 1.35)
				face_target = global_position + (-assist_target.global_basis.z) * 3.0
		S.REST:
			pass
	# Injuries slow everyone: speed follows the patient's mobility (weight bearing, balance, pain)
	if speed > 0.0 and state != S.FLEE:
		speed *= clampf(0.4 + 0.6 * health.patient.mobility(), 0.3, 1.0)
	elif speed > 0.0:
		speed *= clampf(0.55 + 0.45 * health.patient.mobility(), 0.4, 1.0)
	# Punch timing
	if _punch_t >= 0.0:
		_punch_t += delta
		if _punch_t > 0.18 and not _punch_hit:
			_punch_hit = true
			var p2: Node3D = Game.player
			if p2 and p2.global_position.distance_to(global_position) < 1.7 and p2.has_method("take_damage"):
				p2.take_damage(9.0, (p2.global_position - global_position).normalized())
				Sfx.play3d("punch", p2.global_position + Vector3(0, 1.4, 0))
		if _punch_t > 0.45:
			_punch_t = -1.0
	# Blocked head-on (a low wall, a crate, a barrel): sidestep around it instead of grinding on it.
	# Only for states that walk to a place; the wander state picks a new target by itself.
	if desired != Vector3.ZERO and speed > 0.8 and is_on_floor() and state in [S.HELP, S.SEEK, S.ATTACK, S.FLEE, S.CRAWL] and _detour_t <= 0.0:
		if move_speed < speed * 0.25:
			_blk_t += delta
			if _blk_t > 0.5:
				_blk_t = 0.0
				var left := desired.rotated(Vector3.UP, 1.3)
				var right := desired.rotated(Vector3.UP, -1.3)
				_detour_sign = 1.0 if _clear_dist(left, 3.0) >= _clear_dist(right, 3.0) else -1.0
				_detour_t = 1.1
		else:
			_blk_t = maxf(0.0, _blk_t - delta * 2.0)
	else:
		_blk_t = 0.0
	if _detour_t > 0.0:
		_detour_t -= delta
		if desired != Vector3.ZERO:
			desired = desired.rotated(Vector3.UP, 1.1 * _detour_sign).normalized()
			speed = maxf(speed, 1.2)
	# Edge avoidance: don't walk off platforms unless fleeing in panic
	if desired != Vector3.ZERO and state != S.FLEE:
		if not _ground_ahead(desired):
			desired = Vector3.ZERO
			if state == S.WANDER:
				_pick_wander_target()
	if state == S.CRAWL and health.patient.arm_function("l") < 0.15 and health.patient.arm_function("r") < 0.15:
		speed = 0.0                 # nothing left to pull with: lies where they fell
		desired = Vector3.ZERO
	var target_v := desired * speed
	var accel := 10.0 if is_on_floor() else 1.5
	velocity.x = move_toward(velocity.x, target_v.x, accel * delta * maxf(speed, 2.0))
	velocity.z = move_toward(velocity.z, target_v.z, accel * delta * maxf(speed, 2.0))
	if not is_on_floor():
		velocity.y -= Game.gravity * delta
	_fall_speed = maxf(_fall_speed, -velocity.y) if not is_on_floor() else _fall_speed
	move_and_slide()
	# Push props we walk into
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var col := c.get_collider()
		if col is RigidBody3D:
			(col as RigidBody3D).apply_central_impulse(-c.get_normal() * 0.6)
	# Landing damage
	if not is_on_floor():
		_air_t += delta
	if is_on_floor():
		if _fall_speed > 3.0 and _fall_speed <= 8.5 and _air_t > 0.15:
			_land_t = LAND_TIME
			_land_depth = clampf((_fall_speed - 3.0) / 4.5, 0.25, 1.0)
			Sfx.play3d("step_" + _surface_below(), global_position, -6.0 + _land_depth * 4.0)
		_air_t = 0.0
		if _fall_speed > 8.5:
			var dmg := (_fall_speed - 8.5) * 9.0
			var leg := "leg_l" if randf() < 0.5 else "leg_r"
			var res := health.apply(leg, dmg, "impact")
			Sfx.play3d("impact_flesh", global_position, 0.0)
			if res["fracture"]:
				say("leg", true)
			go_ragdoll(velocity * 0.2)
		_fall_speed = 0.0
	# Face direction
	var look := Vector3.ZERO
	if face_target != Vector3.INF:
		look = face_target - global_position
	elif Vector2(velocity.x, velocity.z).length() > 0.3:
		look = velocity
	look.y = 0
	if look.length() > 0.05:
		var yaw := atan2(-look.x, -look.z)
		rotation.y = lerp_angle(rotation.y, yaw, clampf(delta * 8.0, 0.0, 1.0))
	move_speed = Vector2(velocity.x, velocity.z).length()
	# Stuck detection while wandering
	if state == S.WANDER:
		if global_position.distance_to(_last_pos) < 0.02 * speed:
			_stuck_t += delta
			if _stuck_t > 1.5:
				_stuck_t = 0.0
				_pick_wander_target()
		else:
			_stuck_t = 0.0
	_last_pos = global_position

func _ground_ahead(dir: Vector3) -> bool:
	var from := global_position + dir * 0.7 + Vector3(0, 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -2.2, 0), Layers.WORLD_ALL | Layers.PROP)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _surface_below() -> String:
	var from := global_position + Vector3(0, 0.3, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -0.8, 0), Layers.WORLD_ALL | Layers.PROP)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return "concrete"
	var col: Object = hit["collider"]
	var sf := str(col.get_meta("surface", "concrete")) if col else "concrete"
	return sf if sf in ["concrete", "metal", "grass", "wood"] else "concrete"

# ------------------------------------------------------------------ animation

func _animate(delta: float) -> void:
	# Cheaper animation for distant or off-screen NPCs (every 2nd / 4th frame)
	if _lod > 0:
		var every := 2 if _lod == 1 else 4
		_lod_skip = (_lod_skip + 1) % every
		if _lod_skip != 0:
			return
		delta *= every
	var mode := "idle"
	var limp := health.is_limping()
	_med_t -= delta
	if _med_t <= 0.0:
		_med_t = 0.35
		rig.med = _rig_med()
	rig.posture = posture
	match state:
		S.CRAWL:
			mode = "crawl"
		S.REST:
			mode = "kneel" if _attempt_t > 0.0 else "idle"
		S.SEEK, S.ASSIST, S.DRAG:
			mode = ("limp" if limp else "walk") if move_speed > 0.15 else "idle"
		S.SURRENDER:
			mode = "hands_up"
		S.COWER:
			mode = "cower"
		S.STAGGER:
			mode = "stagger"
		S.HELP:
			mode = ("cpr" if _cpr_n > 0 else "kneel") if move_speed < 0.3 else ("limp" if limp else "walk")
		_:
			if _punch_t >= 0.0:
				mode = "punch"
			elif state == S.ATTACK and move_speed < 0.3:
				mode = "block"
			elif move_speed > 2.6:
				mode = "limp" if limp else "run"
			elif move_speed > 0.15:
				mode = "limp" if limp else "walk"
	if _land_t > 0.0:
		_land_t = maxf(0.0, _land_t - delta)
		if state != S.CRAWL and state != S.POSED:
			mode = "land"
	elif state in [S.IDLE, S.WANDER, S.FLEE, S.ATTACK, S.SEEK, S.ASSIST, S.HELP, S.COWER] and not is_on_floor() and _fall_speed > 2.5:
		mode = "fall"
	var stride := 1.5 if mode == "run" else 1.1
	if mode == "walk" or mode == "run" or mode == "limp":
		# half a gait cycle (one step) per `stride` metres, so a planted foot stays put on the ground
		var amp_s := 0.6 if mode == "limp" else NpcRig.amp_for_speed(move_speed, mode == "run")
		stride = maxf(0.3, NpcRig.cycle_length(mode == "run", amp_s) * rig.hs * 0.5)
	if mode == "crawl":
		stride = 0.5
	var prev := phase
	if mode == "punch":
		phase = _punch_t / 0.45 * PI
	elif mode == "land":
		phase = 1.0 - _land_t / LAND_TIME
	else:
		phase += delta * move_speed / stride * PI
		if mode in ["walk", "run", "limp"] and int(prev / PI) != int(phase / PI):
			Sfx.play3d("step_" + _surface_below(), global_position, -14.0 if mode == "walk" else -9.0)
		if mode in ["idle", "block", "hands_up", "cower", "kneel"]:
			phase += delta * 2.0
	if kind != "mannequin" and kind != "dummy" and move_speed > 0.1 and state != S.DEAD:
		health.patient.spine_stress(move_speed, delta)
	var inj := {"leg_l": health.fractured["leg_l"], "leg_r": health.fractured["leg_r"], "arm_l": health.fractured["arm_l"], "arm_r": health.fractured["arm_r"]}
	var breath := 1.7 + fear * 0.035 + (move_speed * 0.4) + health.pain * 0.02
	breath = maxf(breath, health.patient.rr / 60.0 * TAU * 0.9)
	_update_foot_ik()
	rig.animate(mode, phase, _land_depth if mode == "land" else move_speed, inj, anim_t, breath, delta)
	# Expression
	var e := "neutral"
	if _treated_t > 0.0:
		e = "relief"
	elif health.pain > 45.0:
		e = "pain"
	elif fear > 35.0:
		e = "fear"
	elif kind == "hostile" or anger > 30.0:
		e = "anger"
	elif health.blood < 55.0:
		e = "weak"
	rig.set_expression(e)

# ------------------------------------------------------------------ damage

## Weapon hit on a limb (from a Hitbox or RagdollPart).
func on_hit(bone: String, point: Vector3, dir: Vector3, impulse: float, damage: float, kind_hit: String) -> void:
	wake_ragdoll()
	var region: String = NpcRig.REGION.get(bone, "torso")
	var d := dir.normalized()
	if kind == "dummy":
		Sfx.play3d("impact_plastic", point, 0.0)
		if state != S.RAGDOLL:
			go_ragdoll(d * impulse, bone, point)
		elif parts.has(bone):
			(parts[bone] as RigidBody3D).apply_impulse(d * impulse, point - (parts[bone] as Node3D).global_position)
		return
	# Raised arms protect the head from melee
	if region == "head" and kind_hit != "bullet" and (state == S.COWER or (state == S.ATTACK and _punch_t < 0.0)) and randf() < 0.6:
		region = "arm_l" if randf() < 0.5 else "arm_r"
		bone = "lower_arm_l" if region == "arm_l" else "lower_arm_r"
	var ly := 0.0
	if rig.bones.has(bone):
		ly = (rig.bones[bone] as Node3D).to_local(point).y / maxf(rig.hs, 0.1)
	if state != S.RAGDOLL and state != S.DEAD and state != S.POSED:
		rig.hit_react(bone, clampf(damage / 30.0, 0.25, 1.0))
	var res := health.apply_bone(bone, damage, kind_hit, ly)
	var amt := float(Settings.g("blood_amount", 1.0))
	if Game.blood and amt > 0.0:
		Game.blood.spray(point, d, kind_hit, damage * amt)
		if kind_hit == "bullet" or kind_hit == "slash":
			rig.add_wound_mark(bone, point)
	if kind_hit == "bullet":
		Sfx.play3d("bullet_flesh", point, 0.0, 1.0, "Weapons")
	elif kind_hit == "slash":
		Sfx.play3d("stab", point, -2.0)
	else:
		Sfx.play3d("impact_flesh", point, 0.0)
	if res["fracture"]:
		Sfx.bone_break(point, str(res.get("ftype", "complete")))
		if kind_hit == "bullet" or str(res.get("ftype", "")) == "comminuted":
			Debris.bone_chips(point, dir, 3 + randi() % 3)
	elif damage > 8.0 and kind_hit != "slash" and randf() < 0.35:
		Sfx.play3d("wound_squelch", point, -6.0)
	if Game.blood and float(res.get("bleed", 0.0)) > 1.2 and rig.bones.has(bone):
		# a cut artery spurts in time with the heart for a few seconds
		var bn: Node3D = rig.bones[bone]
		Game.blood.spurt(bn, bn.to_local(point), -d + Vector3(0, 0.4, 0), clampf(float(res["bleed"]) / 3.0, 0.5, 1.6), 4.0)
	fear = clampf(fear + damage * 1.6, 0.0, 100.0)
	anger += damage
	if Game.player:
		threat_pos = Game.player.global_position
		has_threat = true
	Game.emit_noise(point, 16.0, "scream", self)
	if health.is_conscious():
		if res["fracture"]:
			say("leg" if region.begins_with("leg") else "arm", true)
		elif damage > 22.0:
			say("pain_big", true)
		else:
			say("pain_small", true)
	if kind == "neutral" and anger > 45.0 and health.can_stand() and fear < 60.0 and randf() < 0.35:
		kind = "hostile"
	# Should they fall?
	var posed := state == S.POSED or kind == "mannequin"
	var fall := false
	if impulse >= 9.0 or not health.is_conscious() or health.dead:
		fall = true
	elif region.begins_with("leg") and (kind_hit == "bullet" or res["fracture"]):
		fall = true
	elif region == "head" and kind_hit != "slash":
		fall = true
	elif kind_hit == "bullet" and randf() < 0.25:
		fall = true
	if posed:
		rig.flinch += Vector3(0.2, 0.1, 0.1)
	elif state == S.RAGDOLL or state == S.DEAD:
		if parts.has(bone):
			var pb := parts[bone] as RigidBody3D
			pb.apply_impulse(d * impulse, point - pb.global_position)
	elif fall:
		go_ragdoll(d * impulse, bone, point)
	else:
		var local_dir := global_basis.inverse() * d
		rig.flinch += Vector3(clampf(local_dir.z, -1, 1) * 0.5, clampf(-local_dir.x, -1, 1) * 0.4, clampf(local_dir.x, -1, 1) * 0.3)
		velocity += Vector3(d.x, 0, d.z) * impulse * 0.25
		if state != S.ATTACK:
			_set_state(S.STAGGER)
	if health.dead and state != S.DEAD:
		_die()

## Animated NPC body struck by a moving prop.
func prop_hit(prop: Node, vel: Vector3, energy: float) -> void:
	var dmg := clampf(energy * 0.02, 0.0, 70.0)
	if dmg < 4.0:
		return
	var y := (prop as Node3D).global_position.y - global_position.y
	var bone := "thigh_l" if randf() < 0.5 else "thigh_r"
	if y > 1.45:
		bone = "head"
	elif y > 0.85:
		bone = "spine"
	var mass := float(prop.get("mass")) if prop.get("mass") != null else 10.0
	on_hit(bone, (prop as Node3D).global_position, vel, vel.length() * mass * 0.12, dmg, "blunt")

func on_external_hit(bone: String, vel: Vector3, energy: float, _from: Vector3) -> void:
	wake_ragdoll()
	if kind == "dummy":
		return
	var dmg := clampf(energy * 0.02, 0.0, 60.0)
	if dmg > 4.0:
		health.apply_bone(bone, dmg, "blunt")
		if health.is_conscious():
			say("pain_big" if dmg > 20.0 else "pain_small")
		if health.dead and state != S.DEAD:
			_die()

## The legs stop working while standing or walking: the body crumples and falls instead of
## switching to crawling in one frame. After it settles the NPC gets up into a crawl.
var collapses := 0

func _collapse() -> void:
	collapses += 1
	var fwd := -global_basis.z
	fwd.y = 0.0
	var push := fwd.normalized() * clampf(Vector2(velocity.x, velocity.z).length() * 0.5, 0.2, 2.5) if fwd.length() > 0.01 else Vector3.ZERO
	if health.is_conscious() and fear > 5.0:
		say("leg", true)
	go_ragdoll(push + Vector3(0, 0.0, 0), "pelvis", Vector3.INF)

## Ragdoll limb hit something hard (fall, wall, floor).
func on_ragdoll_impact(part: RagdollPart, dv: float) -> void:
	if kind == "dummy":
		Sfx.play3d("impact_plastic", part.global_position, clampf((dv - 5.0) * 2.0 - 10.0, -18.0, 0.0))
		return
	Sfx.body_impact(part.global_position, dv)
	if dv > 7.0:
		var dmg := (dv - 7.0) * 6.0
		var res := health.apply_bone(part.bone, dmg, "impact")
		if res["fracture"]:
			Sfx.bone_break(part.global_position, str(res.get("ftype", "complete")))
		if health.is_conscious() and dmg > 8.0:
			if res["fracture"]:
				say("leg" if part.region.begins_with("leg") else "arm", true)
			else:
				say("pain_small")
		if health.bleed_rate() > 0.0 and Game.blood and float(Settings.g("blood_amount", 1.0)) > 0.0:
			Game.blood.splat_down(part.global_position, 0.12)
		if health.dead and state != S.DEAD:
			_die()

func _die() -> void:
	if kind == "mannequin" or state == S.POSED:
		rig.set_expression("dead")
		_voice.stop()
		_subtitle.visible = false
		return
	if state != S.RAGDOLL and state != S.DEAD:
		go_ragdoll(Vector3.ZERO)
	_set_state(S.DEAD)
	rig.set_expression("dead")
	_voice.stop()
	_subtitle.visible = false
	Game.emit_noise(global_position, 14.0, "scream", self)

# ------------------------------------------------------------------ ragdoll

func is_ragdoll() -> bool:
	return ragdoll_root != null

func go_ragdoll(impulse: Vector3, at_bone: String = "spine", at_point: Vector3 = Vector3.INF) -> void:
	if rig:
		rig.react.clear()
	if ragdoll_root != null:
		wake_ragdoll()
		if parts.has(at_bone) and impulse != Vector3.ZERO:
			(parts[at_bone] as RigidBody3D).apply_central_impulse(impulse)
		return
	if not is_inside_tree():
		return
	if mounted_on != null:
		dismount(false)
	_punch_t = -1.0
	rig.reset_posture()
	posture = "stand"
	assist_target = null
	ragdoll_root = Node3D.new()
	ragdoll_root.name = "Ragdoll"
	ragdoll_root.top_level = true
	add_child(ragdoll_root)
	ragdoll_root.global_transform = Transform3D.IDENTITY
	var base_vel := velocity
	for b in NpcRig.BONES:
		var bone_node: Node3D = rig.bones[b]
		var part := RagdollPart.new()
		part.name = b
		part.npc = self
		part.bone = b
		part.region = NpcRig.REGION[b]
		part.mass = NpcRig.MASS[b] * _mass_scale()
		part.can_sleep = true
		part.collision_layer = Layers.RAGDOLL
		part.collision_mask = Layers.WORLD_ALL | Layers.PROP | Layers.RAGDOLL | Layers.DEBRIS
		part.linear_damp = 0.05
		part.angular_damp = 1.5
		part.continuous_cd = b == "head" or b.begins_with("lower") or b.begins_with("shin") or int(Settings.g("physics_quality", 1)) >= 2
		var pm := PhysicsMaterial.new()
		pm.friction = 0.85
		pm.bounce = 0.0
		part.physics_material_override = pm
		part.set_meta("surface", "flesh")
		part.add_to_group("sim_body")
		var cs := CollisionShape3D.new()
		cs.shape = rig.shapes[b][0]
		cs.transform = rig.shapes[b][1]
		part.add_child(cs)
		ragdoll_root.add_child(part)
		part.global_transform = Transform3D(bone_node.global_basis.orthonormalized(), bone_node.global_position)
		(rig.vis[b] as Node3D).reparent(part, false)
		(rig.vis[b] as Node3D).transform = Transform3D.IDENTITY
		part.linear_velocity = base_vel
		parts[b] = part
	for b in NpcRig.BONES:
		var pn: String = NpcRig.PARENT[b]
		if pn != "":
			_make_joint(b, pn)
	_setup_body_collisions()
	capsule.set_deferred("disabled", true)
	velocity = Vector3.ZERO
	if impulse != Vector3.ZERO and parts.has(at_bone):
		var pb := parts[at_bone] as RigidBody3D
		var off := Vector3.ZERO if at_point == Vector3.INF else at_point - pb.global_position
		pb.apply_impulse(impulse, off)
	_down_t = 0.0
	_still_t = 0.0
	if state != S.DEAD:
		_set_state(S.RAGDOLL)
	if Game.frozen:
		for p in parts.values():
			(p as RigidBody3D).set_meta("fz", true)
			(p as RigidBody3D).freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			(p as RigidBody3D).freeze = true
	guard = RagdollGuard.new(self)
	ragdoll_since = Engine.get_physics_frames()
	Game.enforce_ragdoll_limit(self)

## Limbs collide with each other and the torso, so an arm cannot pass through the body or a
## knee through the other leg. Pairs that overlap in the starting pose, and joint neighbours,
## are excluded: they would otherwise push each other apart at the moment the ragdoll starts.
func _setup_body_collisions() -> void:
	var names: Array = parts.keys()
	var segs := {}
	for b in names:
		var part := parts[b] as RigidBody3D
		var sh: Shape3D = rig.shapes[b][0]
		var off: Transform3D = rig.shapes[b][1]
		var xf := part.global_transform * off
		var a := xf.origin
		var c := xf.origin
		var r := 0.1
		if sh is CapsuleShape3D:
			var cs := sh as CapsuleShape3D
			var half := maxf(cs.height * 0.5 - cs.radius, 0.0)
			a = xf * Vector3(0, half, 0)
			c = xf * Vector3(0, -half, 0)
			r = cs.radius
		elif sh is SphereShape3D:
			r = (sh as SphereShape3D).radius
		elif sh is BoxShape3D:
			var bs := (sh as BoxShape3D).size
			var half2 := maxf(bs.y * 0.5 - minf(bs.x, bs.z) * 0.5, 0.0)
			a = xf * Vector3(0, half2, 0)
			c = xf * Vector3(0, -half2, 0)
			r = minf(bs.x, bs.z) * 0.5
		segs[b] = [a, c, r]
	for i in names.size():
		for j in range(i + 1, names.size()):
			var bi: String = names[i]
			var bj: String = names[j]
			var excluded: bool = NpcRig.PARENT[bi] == bj or NpcRig.PARENT[bj] == bi
			if not excluded:
				var si: Array = segs[bi]
				var sj: Array = segs[bj]
				var pts := Geometry3D.get_closest_points_between_segments(si[0], si[1], sj[0], sj[1])
				excluded = pts[0].distance_to(pts[1]) < float(si[2]) + float(sj[2]) + 0.03
			if excluded:
				(parts[bi] as RigidBody3D).add_collision_exception_with(parts[bj])

## Body mass follows the patient's weight (the rig's masses add up to about 66 kg).
func _mass_scale() -> float:
	return clampf(health.patient.weight_kg / 66.4, 0.6, 2.4)

func wake_ragdoll() -> void:
	if guard != null:
		guard.wake()

func is_ragdoll_asleep() -> bool:
	return guard != null and guard.asleep

func _make_joint(b: String, p: String) -> void:
	var bone_node: Node3D = rig.bones[b]
	var gpos := bone_node.global_position
	var bb := bone_node.global_basis.orthonormalized()
	var limb_dir: Vector3 = bb.y if (b == "spine" or b == "head") else -bb.y
	var j: Joint3D
	if b.begins_with("lower") or b.begins_with("shin"):
		var h := HingeJoint3D.new()
		var z := bb.x.normalized()
		var x := limb_dir.cross(z).normalized()
		var y := z.cross(x).normalized()
		ragdoll_root.add_child(h)
		h.global_transform = Transform3D(Basis(x, y, z), gpos)
		h.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
		# The joint's zero is the pose at creation, so the anatomical range is shifted by the
		# flexion the limb already has (a ragdoll can start mid-stride with a bent knee).
		var lim_x: Vector2 = RagdollGuard.soften(AnatomyDB.BONE_LIMITS[b][0], RagdollGuard.softness(health.patient, b))
		var th0 := RagdollGuard.joint_angles((rig.bones[p] as Node3D).global_basis, bb, false, true).x
		var lo := minf(lim_x.x - th0, -0.02)
		var hi := maxf(lim_x.y - th0, 0.02)
		h.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -hi)
		h.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, -lo)
		j = h
	else:
		var c := ConeTwistJoint3D.new()
		var x2 := limb_dir.normalized()
		var z2 := bb.z.normalized()
		var y2 := z2.cross(x2).normalized()
		z2 = x2.cross(y2).normalized()
		ragdoll_root.add_child(c)
		c.global_transform = Transform3D(Basis(x2, y2, z2), gpos)
		var swing := 30.0
		var twist := 20.0
		match b:
			"spine": swing = 32.0; twist = 24.0
			"head": swing = 48.0; twist = 60.0
			"upper_arm_l", "upper_arm_r": swing = 100.0; twist = 60.0
			"thigh_l", "thigh_r": swing = 75.0; twist = 28.0
		c.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(swing))
		c.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(twist))
		j = c
	j.node_a = j.get_path_to(parts[p])
	j.node_b = j.get_path_to(parts[b])

func get_part(bone: String) -> RigidBody3D:
	return parts.get(bone, null)

func body_position() -> Vector3:
	if ragdoll_root and parts.has("pelvis"):
		return (parts["pelvis"] as Node3D).global_position
	return global_position + Vector3(0, 1.0, 0)

func _follow_ragdoll() -> void:
	if not parts.has("pelvis"):
		return
	var pp := (parts["pelvis"] as Node3D).global_position
	global_position = Vector3(pp.x, pp.y - 0.9, pp.z)

func _ragdoll_update(delta: float) -> void:
	_down_t += delta
	_follow_ragdoll()
	if kind == "dummy" or health.dead:
		return
	var pelvis := parts["pelvis"] as RigidBody3D
	var grabbed := false
	for p in parts.values():
		if (p as Node).has_meta("grabbed"):
			grabbed = true
	if pelvis.linear_velocity.length() < 0.35 and not grabbed:
		_still_t += delta
	else:
		_still_t = 0.0
	if health.is_conscious():
		if _down_t > 1.0 and randf() < 0.004:
			if health.bleed_rate() > 0.3:
				say("help")
			elif health.blood < 50.0:
				say("weak")
		if _still_t > 1.3 and _down_t > 1.6:
			start_getup()

func start_getup() -> void:
	if ragdoll_root == null:
		return
	var pelvis_pos := (parts["pelvis"] as Node3D).global_position
	var head_pos := (parts["head"] as Node3D).global_position
	var q := PhysicsRayQueryParameters3D.create(pelvis_pos + Vector3.UP * 0.3, pelvis_pos + Vector3.DOWN * 2.5, Layers.WORLD_ALL | Layers.PROP)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var ground_y: float = hit["position"].y if not hit.is_empty() else pelvis_pos.y - 0.2
	var hd := head_pos - pelvis_pos
	hd.y = 0
	var yaw := rotation.y
	if hd.length() > 0.1:
		hd = hd.normalized()
		yaw = atan2(-hd.x, -hd.z)
	for b in NpcRig.BONES:
		_blend_from[b] = (parts[b] as Node3D).global_transform
	for b in NpcRig.BONES:
		var v: Node3D = rig.vis[b]
		v.reparent(rig.bones[b], false)
		v.transform = Transform3D.IDENTITY
	ragdoll_root.queue_free()
	ragdoll_root = null
	guard = null
	parts.clear()
	global_position = Vector3(pelvis_pos.x, ground_y + 0.02, pelvis_pos.z)
	rotation = Vector3(0, yaw, 0)
	velocity = Vector3.ZERO
	_getup_mode = "idle" if health.can_stand() else "crawl"
	_apply_capsule(_getup_mode == "crawl")
	capsule.set_deferred("disabled", false)
	_set_state(S.GETUP)
	if _down_t > 3.0 or health.consciousness < 70.0:
		say("wake", true)

func _begin_getup_from_crawl() -> void:
	for b in NpcRig.BONES:
		_blend_from[b] = (rig.bones[b] as Node3D).global_transform
	_getup_mode = "idle"
	_apply_capsule(false)
	_set_state(S.GETUP)

func _apply_capsule(crawl: bool) -> void:
	var hs := float(app.get("height", 1.0))
	if crawl:
		_cap_shape.height = 0.6
		_cap_shape.radius = 0.28
		capsule.position = Vector3(0, 0.3, 0)
	else:
		_cap_shape.height = 1.74 * hs
		_cap_shape.radius = 0.27
		capsule.position = Vector3(0, 0.87 * hs, 0)

func _getup_update(delta: float) -> void:
	var dur := 1.4
	var t := state_t / dur
	var mode := _getup_mode
	if mode == "idle" and t < 0.45:
		mode = "kneel"
	var inj := {"leg_l": health.fractured["leg_l"], "leg_r": health.fractured["leg_r"], "arm_l": health.fractured["arm_l"], "arm_r": health.fractured["arm_r"]}
	rig.animate(mode, phase, 0.0, inj, anim_t, 2.0, 1.0)
	var w := 1.0 - smoothstep(0.0, 0.75, t)
	if w > 0.0:
		var anim_xf := {}
		for b in NpcRig.BONES:
			anim_xf[b] = (rig.bones[b] as Node3D).global_transform
		for b in NpcRig.BONES:
			var n: Node3D = rig.bones[b]
			n.global_transform = (_blend_from[b] as Transform3D).interpolate_with(anim_xf[b], 1.0 - w)
	rig.update_face(delta, _speaking_level())
	if not is_on_floor():
		velocity.y -= Game.gravity * delta
		move_and_slide()
	if t >= 1.0:
		_set_state(S.CRAWL if _getup_mode == "crawl" else (S.FLEE if fear > 50.0 else S.IDLE))

# ------------------------------------------------------------------ voice

func say(category: String, force: bool = false) -> void:
	if kind == "dummy" or kind == "mannequin" or health.dead or not LINES.has(category):
		return
	if not health.is_conscious():
		return
	if _say_cd > 0.0 and not force:
		return
	if force and _voice.playing and _voice_t >= 0.0 and _voice_t < 0.35:
		return
	# Recorded grunts and gasps for pain and shock; spoken lines stay synthesised with subtitles
	if (category == "pain_small" or category == "pain_big") and randf() < 0.65 and NpcVoice.pain(self, category == "pain_big"):
		_say_cd = randf_range(1.8, 3.5)
		_show_caption("(groans in pain)")
		return
	if (category == "witness" or category == "dodge") and randf() < 0.5 and NpcVoice.startle(self):
		_say_cd = randf_range(2.0, 4.0)
		_show_caption("(gasps)")
		return
	if randf() < 0.85 and NpcVoice.speak(self, category):
		return
	var options: Array = LINES[category]
	var pick: Array = options[randi() % options.size()]
	var text: String = pick[0]
	var style: String = pick[1]
	var res := Sfx.voice(text, voice_f0, style, get_instance_id())
	_voice.stream = res["stream"]
	_voice.pitch_scale = 1.0
	_voice.volume_db = 2.0 if style == "scream" else -2.0
	_voice.play()
	_voice_env = res["env"]
	_voice_t = 0.0
	_say_cd = float(res["dur"]) + randf_range(1.2, 3.0)
	if Settings.g("subtitles", true):
		_subtitle.text = text
		_subtitle.modulate = Color(1, 1, 1) if kind != "hostile" else Color(1.0, 0.75, 0.7)
		_subtitle.visible = true
		_sub_t = float(res["dur"]) + 1.4

## Plays a recorded line on this NPC's voice player: mouth movement from the clip's envelope,
## subtitle with its words (empty text = no subtitle line, e.g. a scream gets "(screams)").
func play_recorded(stream: AudioStream, env: PackedFloat32Array, dur: float, text: String, vol_db: float) -> void:
	_voice.stream = stream
	_voice.pitch_scale = 1.0
	_voice.volume_db = vol_db
	_voice.play()
	_voice_env = env
	_voice_t = 0.0
	_say_cd = dur + randf_range(1.2, 3.0)
	if text != "" and Settings.g("subtitles", true):
		_subtitle.text = text
		_subtitle.modulate = Color(1, 1, 1) if kind != "hostile" else Color(1.0, 0.75, 0.7)
		_subtitle.visible = true
		_sub_t = dur + 1.4

func _show_caption(text: String) -> void:
	if Settings.g("subtitles", true):
		_subtitle.text = text
		_subtitle.modulate = Color(0.85, 0.85, 0.85)
		_subtitle.visible = true
		_sub_t = 1.6

# ------------------------------------------------------------------ player interactions

func status_text() -> String:
	var lines := health.condition_lines()
	var role := str({"passive": "Passive", "neutral": "Neutral", "hostile": "Hostile", "dummy": "Dummy"}.get(kind, ""))
	if kind == "dummy":
		return "Test dummy"
	return "%s  ·  %s\n%s" % [npc_name, role if kind != "mannequin" else "Mannequin", ", ".join(lines)]

## Context action from the player (interact button).
func interact() -> String:
	if kind == "dummy":
		return ""
	var pl := Game.player
	var has_equipment := pl != null and ItemDB.get_def(str(pl.get("item"))).has("med")
	if kind == "mannequin" or state == S.POSED or health.dead or state == S.REST or has_equipment:
		Game.open_patient(self)
		return ""
	if state == S.ASSIST:
		end_assist()
		return "%s walks on alone" % npc_name
	if state == S.RAGDOLL and health.is_conscious():
		_still_t = 99.0
		_down_t = 99.0
		start_getup()
		return "Helped %s up" % npc_name
	if state == S.RAGDOLL:
		Game.open_patient(self)
		return ""
	if kind == "hostile":
		return ""
	if health.severity() > 0.12 or mind.get_v("distress") > 30.0:
		Game.open_patient(self)
		return ""
	fear = maxf(0.0, fear - 45.0)
	has_threat = false
	mind.reassure(40.0)
	if state in [S.FLEE, S.SURRENDER, S.COWER]:
		_set_state(S.IDLE)
	say("calm", true)
	return "Reassured %s" % npc_name

## Short label for the interact button when aiming at this NPC.
func interact_hint() -> String:
	if kind == "dummy":
		return ""
	if kind == "mannequin" or state == S.POSED or health.dead:
		return "Examine"
	if state == S.ASSIST:
		return "Let go"
	if state == S.RAGDOLL:
		return "Help up" if health.is_conscious() else "Examine"
	if state == S.REST:
		return "Examine"
	if kind == "hostile":
		return ""
	if health.severity() > 0.12 or mind.get_v("distress") > 30.0:
		return "Examine"
	return "Reassure"

## Medical item used on this NPC by the player. Returns a message.
func apply_medical(id: String) -> String:
	if kind == "dummy":
		return "Dummies don't need treatment"
	var msg := ""
	var helped := false
	match id:
		"bandage":
			helped = health.bandage()
			msg = "Bandaged %s" % npc_name if helped else "%s has no bleeding wounds" % npc_name
			Sfx.play3d("bandage", body_position())
		"heal_inj":
			if health.dead:
				return "Healing won't help now. Try a recovery injection."
			health.heal(45.0)
			helped = true
			msg = "Healing injection given"
			Sfx.play3d("inject", body_position())
		"stab_inj":
			if health.dead:
				return "Too late to stabilise. Try a recovery injection."
			health.stabilise()
			helped = true
			msg = "%s stabilised: bleeding stopped" % npc_name
			Sfx.play3d("inject", body_position())
		"recovery_inj":
			Sfx.play3d("inject", body_position())
			if health.dead:
				if health.revive():
					_set_state(S.RAGDOLL)
					_down_t = 0.0
					rig.set_expression("unconscious")
					msg = "%s is breathing again" % npc_name
					helped = true
				else:
					return "It's been too long. The recovery injection had no effect."
			else:
				health.wake()
				helped = true
				msg = "%s is coming round" % npc_name
		"medkit":
			if health.dead:
				return "Use a recovery injection first"
			health.full_treat()
			helped = true
			msg = "Treated %s with the medical kit" % npc_name
			Sfx.play3d("medkit", body_position())
	if helped:
		_treated_t = 4.0
		fear = maxf(0.0, fear - 35.0)
		if kind == "hostile" and id == "medkit":
			kind = "neutral"
		if health.is_conscious() and randf() < 0.85:
			say("thanks", true)
	return msg

## True when another NPC is already doing CPR on this one.
func is_being_helped() -> bool:
	for o in Game.npcs_root.get_children():
		var n := o as Npc
		if n != null and n != self and n.state == S.HELP and n.help_target == self:
			return true
	return false

## A bystander kneels by an arrested patient and gives compressions at a human, slightly uneven
## rate (100 to 125 a minute, 4.5 to 6 cm), two rescue breaths after every 30, for up to two
## minutes, stopping when the heart restarts or they are hurt or frightened.
func _bystander_cpr(delta: float) -> void:
	var pat := help_target.health.patient
	_cpr_clock += delta
	if _cpr_pause > 0.0:
		_cpr_pause -= delta
		return
	if _cpr_clock < _cpr_next:
		return
	_cpr_next = _cpr_clock + 60.0 / randf_range(100.0, 125.0)
	pat.compress(randf_range(4.5, 6.0), _cpr_clock)
	_cpr_n += 1
	if medic and (_cpr_n == 2 or _cpr_n % 30 == 0):
		_medic_treat(pat)
	Sfx.play3d("cpr_thump", help_target.body_position(), -8.0, randf_range(0.9, 1.1), "Medical")
	if _cpr_n % 30 == 0:
		pat.rescue_breath()
		pat.rescue_breath()
		_cpr_pause = 3.0
		say("cpr_count", true)
	if _cpr_clock > (300.0 if medic else 120.0) or (fear > 55.0 and not medic) or not health.is_conscious():
		_cpr_stop()

func _cpr_stop() -> void:
	_cpr_n = 0
	_cpr_clock = 0.0
	_cpr_next = 0.0
	_cpr_pause = 0.0
	if is_instance_valid(help_target):
		_helped[help_target.get_instance_id()] = true
	help_target = null
	_set_state(S.IDLE)

func _finish_helping() -> void:
	_cpr_n = 0
	if is_instance_valid(help_target):
		var t := help_target
		_helped[t.get_instance_id()] = true
		if t.health.dead and t.health.can_revive():
			pass
		elif t.health.bandage():
			Sfx.play3d("bandage", t.body_position())
			t.say("thanks", true)
		if medic:
			var tp2 := t.health.patient
			if tp2.volume_fraction() < 0.7 and not tp2.iv_active:
				tp2.start_iv(500.0)
			if tp2.oxygen_flow <= 0.0 and tp2.spo2 < 92.0:
				tp2.give_oxygen(10.0)
		if t.health.blood < 45.0:
			t.health.stabilise()
	help_target = null
	_set_state(S.IDLE)

func clear_wound_marks() -> void:
	if rig:
		rig.clear_wound_marks()

func rescue_if_fallen(kill_y: float, to: Vector3) -> void:
	var y := global_position.y
	if ragdoll_root and parts.has("pelvis"):
		y = (parts["pelvis"] as Node3D).global_position.y
	if y >= kill_y:
		return
	if ragdoll_root:
		var off := to - (parts["pelvis"] as Node3D).global_position
		for p in parts.values():
			var rb := p as RigidBody3D
			rb.global_position += off
			rb.linear_velocity = Vector3.ZERO
			rb.angular_velocity = Vector3.ZERO
	else:
		global_position = to
		velocity = Vector3.ZERO

# ------------------------------------------------------------------ save

func serialize() -> Dictionary:
	var a := app.duplicate()
	for k in ["skin", "shirt", "pants", "hair", "shoes"]:
		if a.has(k) and a[k] is Color:
			a[k] = (a[k] as Color).to_html(false)
	var pos := body_position() - Vector3(0, 0.95, 0) if ragdoll_root else global_position
	return {"kind": kind, "app": a, "pos": SaveSystem.a3(pos), "yaw": rotation.y, "health": health.serialize(), "down": ragdoll_root != null,
		"posture": posture, "posed": state == S.POSED, "mind": mind.serialize(), "pose0": start_pose}

static func app_from_json(a: Dictionary) -> Dictionary:
	var out := a.duplicate()
	for k in ["skin", "shirt", "pants", "hair", "shoes"]:
		if out.has(k) and out[k] is String:
			out[k] = Color.html(out[k])
	return out

func deserialize(d: Dictionary) -> void:
	global_position = SaveSystem.v3(d.get("pos"), global_position) + Vector3(0, 0.05, 0)
	rotation.y = float(d.get("yaw", 0.0))
	health.deserialize(d.get("health", {}))
	mind.deserialize(d.get("mind", {}))
	start_pose = str(d.get("pose0", "stand"))
	var saved_posture := str(d.get("posture", "stand"))
	if kind == "mannequin" or (bool(d.get("posed", false)) and saved_posture != "stand"):
		call_deferred("_restore_posed", saved_posture)
		return
	if health.dead:
		call_deferred("_die")
	elif d.get("down", false) or not health.is_conscious():
		call_deferred("go_ragdoll", Vector3.ZERO)

# ------------------------------------------------------------------ medical behaviour

func _setup_mannequin() -> void:
	health.patient.randomise_identity(app)
	if start_preset != "":
		MedScenario.apply_preset(health.patient, start_preset)
		health.sync()
	set_pose(start_pose if start_pose != "" else "stand")
	_set_state(S.POSED)

## Smooth, distance-aware simulation rate and the emotion model. Cheap: runs a few times a second.
func _update_mind(delta: float) -> void:
	if kind == "dummy":
		return
	_seek_cd -= delta
	_comfort_cd -= delta
	_breath_cd -= delta
	# Simulation level of detail: far-away or asleep patients tick slowly
	var pl := Game.player
	var near := float(Settings.g("npc_sim_dist", 40.0))
	var cx := int(Settings.g("med_complexity", 1))
	var base: float = [0.25, 0.1, 0.05][clampi(cx, 0, 2)]
	var iv: float = base
	if pl:
		var d := global_position.distance_to(pl.global_position)
		if d > near:
			iv = maxf(base, 0.5) * 3.0
		elif d > near * 0.5:
			iv = maxf(base, 0.2)
	health.tick_interval = iv
	_mind_t -= delta
	if _mind_t > 0.0:
		return
	var dt := 0.3
	_mind_t = dt
	mind.update(dt, fear, health.patient, _treated_t > 0.0)
	# distress sounds are rationed: occasional breaths, coughs and groans, never continuous
	if _breath_cd <= 0.0 and health.is_conscious() and state != S.DEAD:
		_breath_cd = randf_range(6.0, 12.0)
		if mind.get_v("distress") > 40.0 or health.patient.spo2 < 92.0:
			NpcVoice.breath(self)
	# comfort a distressed neighbour
	if _comfort_cd <= 0.0 and kind != "hostile" and health.is_conscious() and mind.get_v("calm") > 55.0 and not has_threat:
		_comfort_cd = randf_range(6.0, 12.0)
		for o in Game.npcs_root.get_children():
			if o == self or not (o is Npc):
				continue
			var other := o as Npc
			if other.kind == "dummy" or other.kind == "mannequin" or other.health.dead:
				continue
			if global_position.distance_to(other.global_position) < 4.5 and other.mind.get_v("distress") > 40.0 and other.health.is_conscious():
				other.mind.reassure(30.0)
				other.fear = maxf(0.0, other.fear - 12.0)
				say("helping", true)
				break

## Medical states: rest after exertion or injury, seek help when hurt, walk with support.
func _medical_state(player_dist: float) -> bool:
	match state:
		S.ASSIST:
			if not is_instance_valid(assist_target) or not health.can_stand() or fear > 55.0 or not health.is_conscious():
				end_assist()
			return true
		S.REST:
			return _rest_logic()
		S.SEEK:
			return _seek_logic(player_dist)
	if kind == "hostile" or kind == "mannequin" or not health.is_conscious() or (has_threat and fear > 30.0):
		return false
	if state != S.IDLE and state != S.WANDER:
		return false
	if not health.can_stand():
		return false
	var dist_v := mind.get_v("distress")
	var fat := mind.get_v("fatigue")
	if _seek_cd <= 0.0 and dist_v > 42.0 and mind.get_v("recovery") < 60.0:
		_seek_cd = 25.0
		var tgt := _find_aid()
		if tgt:
			_seek_to = tgt
			_set_state(S.SEEK)
			say("help", true)
			return true
	if fat > 62.0 or (dist_v > 38.0 and health.patient.mobility() < 0.5) or (dist_v > 60.0):
		_start_rest()
		return true
	return false

func _find_aid() -> Node3D:
	var best: Node3D = null
	var bd := 22.0
	var pl := Game.player
	if pl:
		var d := global_position.distance_to(pl.global_position)
		if d < bd:
			bd = d
			best = pl
	for o in Game.npcs_root.get_children():
		if o == self or not (o is Npc):
			continue
		var other := o as Npc
		if other.kind in ["dummy", "mannequin", "hostile"] or other.health.dead or not other.health.is_conscious():
			continue
		var d2 := global_position.distance_to(other.global_position)
		if d2 < bd * 0.7:
			bd = d2
			best = other
	return best

func _seek_logic(player_dist: float) -> bool:
	if not health.is_conscious() or not health.can_stand() or fear > 55.0 or not is_instance_valid(_seek_to):
		_set_state(S.IDLE)
		return true
	var d := global_position.distance_to(_seek_to.global_position)
	if d < 2.2 and randf() < 0.04:
		say("help")
	if _treated_t > 0.0 or mind.get_v("distress") < 25.0:
		_set_state(S.IDLE)
	elif state_t > 22.0 or mind.get_v("fatigue") > 70.0:
		_start_rest()
	return true

func _start_rest() -> void:
	set_pose("sit_floor")
	_rest_t = randf_range(12.0, 24.0)
	_attempt_t = 0.0
	_set_state(S.REST)
	if randf() < 0.5:
		say("weak")

func _rest_logic() -> bool:
	_rest_t -= get_physics_process_delta_time()
	if _attempt_t > 0.0:
		_attempt_t -= get_physics_process_delta_time()
		if _attempt_t <= 0.0:
			if health.can_stand() and health.patient.mobility() > 0.3:
				_stand_from_rest()
			else:
				set_pose("sit_floor")
				_rest_t = randf_range(10.0, 18.0)
				say("weak")
		return true
	if fear > 55.0 or has_threat and fear > 35.0:
		_stand_from_rest()
		return true
	if not health.can_stand():
		_stand_from_rest()
		return true
	var calm_enough := mind.get_v("distress") < 28.0 and mind.get_v("fatigue") < 40.0
	if _rest_t <= 0.0 and (calm_enough or state_t > 40.0):
		# attempt to stand: kneel up first, then either stand or sit back down
		set_pose("stand")
		_attempt_t = 1.4
	return true

func _stand_from_rest() -> void:
	for b in NpcRig.BONES:
		_blend_from[b] = (rig.bones[b] as Node3D).global_transform
	set_pose("stand")
	rig.reset_posture()
	_getup_mode = "idle"
	_set_state(S.GETUP)

func start_assist(who: Node3D) -> bool:
	if not health.can_stand() or not health.is_conscious() or kind == "hostile" or kind == "mannequin":
		return false
	assist_target = who
	_assist_side = "r" if randf() < 0.5 else "l"
	if state == S.REST:
		_stand_from_rest()
	_set_state(S.ASSIST)
	return true

func end_assist() -> void:
	assist_target = null
	if state == S.ASSIST:
		_set_state(S.IDLE)

## Pose the body: stand, sit_floor, sit_chair, sit_up or lie.
func set_pose(p: String) -> void:
	posture = p
	rig.posture = p
	var lying := p == "lie" or p == "sit_up"
	_apply_capsule(p != "stand")
	if lying:
		_apply_lying_shape()
	elif _lie_shape:
		capsule.rotation = Vector3.ZERO
		_lie_shape = false
		_apply_capsule(p != "stand")

func _apply_lying_shape() -> void:
	var hs := float(app.get("height", 1.0))
	_cap_shape.radius = 0.2
	_cap_shape.height = 1.7 * hs
	capsule.rotation = Vector3(PI * 0.5, 0, 0)
	capsule.position = Vector3(0, 0.2, 0.0)
	_lie_shape = true

func _posed_update(delta: float) -> void:
	_posed_t += delta
	var mode := "idle"
	if mounted_on == null:
		if drag_by != null:
			_drag_follow(delta)
		else:
			if not is_on_floor():
				velocity.y -= Game.gravity * delta
			velocity.x = 0.0
			velocity.z = 0.0
			move_and_slide()
	_med_t -= delta
	if _med_t <= 0.0:
		_med_t = 0.35
		rig.med = _rig_med()
	rig.posture = posture
	var breath := maxf(1.2, health.patient.rr / 60.0 * TAU * 0.9)
	if health.patient.arrest:
		breath = 0.0
	rig.animate(mode, phase, 0.0, {"leg_l": false, "leg_r": false, "arm_l": false, "arm_r": false}, anim_t, breath, delta)
	var e := "neutral"
	if health.dead or health.patient.arrest:
		e = "dead"
	elif not health.is_conscious():
		e = "unconscious"
	elif health.pain > 45.0:
		e = "pain"
	elif health.blood < 55.0:
		e = "weak"
	elif _treated_t > 0.0:
		e = "relief"
	rig.set_expression(e)
	# occasional complaints from awake patients
	if kind != "mannequin" and health.is_conscious() and _say_cd <= 0.0 and randf() < 0.01:
		if health.pain > 40.0:
			say("pain_small")
		elif health.blood < 60.0:
			say("weak")
	# a recovered patient gets up on their own (never a mannequin, never while strapped on a bed)
	if kind != "mannequin" and mounted_on == null and posture != "stand" and health.is_conscious() and _posed_t > 6.0:
		if health.can_stand() and health.patient.mobility() > 0.45 and mind.get_v("distress") < 30.0:
			_stand_from_rest()
	if rig and _lod < 2:
		rig.update_face(delta, _speaking_level())

## Lay the NPC on, or seat them in, a bed / stretcher / wheelchair / chair. `offset` is the node
## origin in the prop's local space (the pelvis rests there).
func mount(prop: Node3D, offset: Vector3, new_posture: String) -> void:
	if ragdoll_root != null:
		return
	if mounted_on != null:
		dismount(false)
	mounted_on = prop
	assist_target = null
	reparent(prop, false)
	transform = Transform3D(Basis.IDENTITY, offset)
	velocity = Vector3.ZERO
	capsule.set_deferred("disabled", true)
	collision_layer = 0
	collision_mask = 0
	set_pose(new_posture)
	_posed_t = 0.0
	_set_state(S.POSED)

## Help the NPC off. `stand` puts them back on their feet if they can; otherwise they sit.
func dismount(place: bool = true) -> void:
	if mounted_on == null:
		return
	var prop := mounted_on
	mounted_on = null
	var xf := global_transform
	reparent(Game.npcs_root, false)
	global_transform = xf
	collision_layer = Layers.NPC
	collision_mask = Layers.CHAR_WORLD | Layers.PROP | Layers.NPC | Layers.PLAYER
	capsule.set_deferred("disabled", false)
	if place and is_instance_valid(prop):
		var side: Vector3 = prop.global_basis.x * 0.95
		var from := prop.global_position + side + Vector3(0, 1.5, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -4.0, 0), Layers.WORLD_ALL)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		global_position = hit["position"] + Vector3(0, 0.03, 0) if not hit.is_empty() else prop.global_position + side
		rig.reset_posture()
		posture = "stand"
		rig.posture = "stand"
		if health.can_stand() and health.is_conscious():
			set_pose("stand")
			_set_state(S.IDLE)
		else:
			set_pose("sit_floor")
			_rest_t = 20.0
			_set_state(S.REST)
	else:
		rig.reset_posture()
		set_pose("stand")

## Medical pose modifiers for the rig, derived from the Patient.
func _rig_med() -> Dictionary:
	var p := health.patient
	var d := {}
	d["func"] = {"arm_l": p.arm_function("l"), "arm_r": p.arm_function("r"), "leg_l": p.weight_bearing("l"), "leg_r": p.weight_bearing("r")}
	d["paralysed"] = {"arm_l": p.arm_function("l") < 0.15, "arm_r": p.arm_function("r") < 0.15,
		"leg_l": (p.motor("leg_l_u") + p.motor("leg_l_l")) * 0.5 < 0.15, "leg_r": (p.motor("leg_r_u") + p.motor("leg_r_l")) * 0.5 < 0.15}
	d["rom"] = {"head": p.joint_rom("neck"), "spine": p.joint_rom("lumbar"), "upper_arm_l": p.joint_rom("shoulder_l"), "upper_arm_r": p.joint_rom("shoulder_r"),
		"lower_arm_l": p.joint_rom("elbow_l"), "lower_arm_r": p.joint_rom("elbow_r"), "thigh_l": p.joint_rom("hip_l"), "thigh_r": p.joint_rom("hip_r"),
		"shin_l": p.joint_rom("knee_l"), "shin_r": p.joint_rom("knee_r")}
	d["splint"] = {"arm_l": p.immob("arm_l_u") or p.immob("arm_l_f"), "arm_r": p.immob("arm_r_u") or p.immob("arm_r_f"),
		"leg_l": p.immob("leg_l_u") or p.immob("leg_l_l"), "leg_r": p.immob("leg_r_u") or p.immob("leg_r_l")}
	d["collar"] = p.collar
	d["sway"] = clampf((1.0 - p.balance()) * 1.4, 0.0, 1.0)
	var guard := 0.0
	for r in ["thorax", "abdomen", "pelvis"]:
		guard = maxf(guard, 1.0 - p.region_condition(r))
	d["hunch"] = clampf(guard * 1.2 + p.pain / 200.0, 0.0, 1.0) * (1.0 - p.analgesia * 0.6)
	d["support"] = _assist_side if state == S.ASSIST else ""
	return d

func _restore_posed(p: String) -> void:
	set_pose(p)
	_set_state(S.POSED)
	mounted_on = null
	# if a bed / stretcher / chair is right underneath, climb back on it
	var best: Node3D = null
	var bd := 0.8
	for n in get_tree().get_nodes_in_group("med_seat"):
		var d := (n as Node3D).global_position.distance_to(global_position + Vector3(0, 0.3, 0))
		if d < bd and n.has_method("mount_patient") and n.get("occupant") == null:
			bd = d
			best = n
	if best:
		best.call("mount_patient", self)

## Back to where and how it was spawned, fully healed (R key / reset tool).
func reset_character() -> void:
	if ragdoll_root != null:
		settle_from_ragdoll()
	if mounted_on != null:
		dismount(false)
	var xf: Transform3D = get_meta("spawn_xf", global_transform)
	global_transform = xf
	velocity = Vector3.ZERO
	health.patient.fully_heal()
	health.sync()
	rig.set_deform(health.patient, false)
	if kind == "mannequin" or start_pose != "stand":
		_restore_posed(start_pose if start_pose != "" else "stand")
	else:
		set_pose("stand")
		rig.reset_posture()
		_set_state(S.IDLE)
	fear = 0.0
	rig.snap_to_targets()
	rig.set_expression("neutral")

## Leave the ragdoll in place (no get-up animation) so the NPC can be laid on a bed or chair.
func settle_from_ragdoll() -> void:
	if ragdoll_root == null:
		return
	var pelvis_pos := (parts["pelvis"] as Node3D).global_position
	for b in NpcRig.BONES:
		var v: Node3D = rig.vis[b]
		v.reparent(rig.bones[b], false)
		v.transform = Transform3D.IDENTITY
	ragdoll_root.queue_free()
	ragdoll_root = null
	guard = null
	parts.clear()
	global_position = Vector3(pelvis_pos.x, pelvis_pos.y - 0.9, pelvis_pos.z)
	# a body lying on the ground has its pelvis only ~0.15 m up: the standing offset above would
	# bury the capsule in the floor (and the fall check would then throw it back to the spawn point)
	var fq := PhysicsRayQueryParameters3D.create(pelvis_pos + Vector3(0, 0.4, 0), pelvis_pos - Vector3(0, 2.0, 0), Layers.CHAR_WORLD)
	var fh := get_world_3d().direct_space_state.intersect_ray(fq)
	if not fh.is_empty() and pelvis_pos.y - (fh["position"] as Vector3).y < 0.55:
		global_position = Vector3(pelvis_pos.x, (fh["position"] as Vector3).y + 0.03, pelvis_pos.z)
	velocity = Vector3.ZERO
	capsule.set_deferred("disabled", false)
	rig.reset_posture()
	rig.snap_to_targets()

## Call after a diagnostic or treatment changed the patient (revival, wake-up, relief).
func after_med_action(result: Dictionary) -> void:
	health.sync()
	if not result.get("ok", false):
		return
	_treated_t = 4.0
	mind.reassure(15.0)
	fear = maxf(0.0, fear - 8.0)
	if state == S.DEAD and not health.dead:
		_set_state(S.POSED if (mounted_on != null or posture != "stand") else S.RAGDOLL)
		rig.set_expression("unconscious")
		_down_t = 0.0
	if health.is_conscious() and randf() < 0.3:
		say("thanks", true)
