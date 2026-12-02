class_name Grabbable
extends RigidBody3D
## A physics object that can be held by one or two hands. Held bodies are driven by velocity
## toward the hand pose, so mass shows up as lag and inertia and collisions stay physical.

const MAX_THROW_SPEED := 12.0
const WALK_LAYER := 8   # collision layer bit that the player's feet probe looks for

var holders: Array[Node3D] = []
var support_bodies: Array = []   # bodies under this one (contact normal pointing up); filled when contact_monitor is on
var support_points: Array = []   # world positions where the supports touch it (same time as support_bodies)
var load_bodies: Array = []      # bodies resting on this one
var smooth_hold := false        # materials glide to the hand; tools keep the stiff grip so swings stay accurate
var kerfs: Array = []   # CutProgress records for saw kerfs in this piece (cuttable pieces only)
var _grip_offsets: Dictionary = {}
var _saved_gravity_scale := 1.0
var walkable := false         # the player can stand on its flat tops (decks, boards, sheets, ladders)
var climbable := false        # grip it to climb (ladders, scaffold) instead of picking it up; trigger + grip carries it
var anchored := false         # a ladder or scaffold left standing is frozen in place until someone picks it up
var snap_kind := ""           # "section" / "deck": locks onto scaffold when let go close by
var _climbers: Array = []
var _calm_time := 0.0
var impact_kind: StringName = &"wood"   # wood / metal / tool: picks the collision sound
var _last_v := Vector3.ZERO
var _prev_lin := Vector3.ZERO
var _impact_ms := 0
var _slide_clock := 0.0
var _cmd_v := Vector3.ZERO      # the velocity the hold last gave it: what the world changed since is a knock or a push
var _resist := 0.0              # smoothed size of that change (pushing against something while the hand carries on)
var _knock_prev := 0.0
var _hap_cool := 0.0

const IMPACT_DV := 1.8     # a sudden speed change this big is a collision worth hearing
const IMPACT_GAP_MS := 120
const SLIDE_MIN := 0.25       # m/s along a surface before it scrapes
const SET_DOWN_SPEED := 1.0   # a piece let go slower than this (m/s) on something solid is simply put down
const SET_DOWN_REACH := 0.025
const FLEX_KICK_DV := 3.5     # a knock harder than this sets a board ringing (a gentle set-down does not)
const KNOCK_DV := 1.4      # a held piece suddenly slowed by this much (m/s) hit something: the controller thumps
const PUSH_DV := 0.35      # smoothed shortfall that counts as pushing against something

static func clamp_throw_velocity(v: Vector3) -> Vector3:
	return v.limit_length(MAX_THROW_SPEED)

func _init() -> void:
	continuous_cd = true
	can_sleep = true

func _ready() -> void:
	add_to_group("grabbables")      # so "Clear all" can find pieces that were made by cuts and snaps, not just spawned
	if walkable:
		collision_layer |= WALK_LAYER

## True when gripping this should climb it: standing upright and calm (or left anchored), not carried.
func climb_ready() -> bool:
	if not climbable or is_held():
		return false
	if anchored:
		return true
	return global_basis.y.y > 0.6 and linear_velocity.length() < 0.3 and angular_velocity.length() < 0.5

func climb_begin(hand: Node3D) -> void:
	if not (hand in _climbers):
		_climbers.append(hand)
	if not freeze:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC   # kinematic, not static: hands (areas) still detect it
		freeze = true
	anchored = true

func climb_end(hand: Node3D) -> void:
	_climbers.erase(hand)

func is_climbed() -> bool:
	return not _climbers.is_empty()

func unanchor() -> void:
	if anchored:
		anchored = false
		freeze = false
		sleeping = false

## Freezes the body where it stands (called for ladders let go upright).
func anchor_here() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC   # kinematic, not static: hands (areas) still detect it
	freeze = true
	anchored = true

## How loud this is right now (0..1) at its own position; loud tools override it and join the "noisy" group.
func noise_now() -> float:
	return 0.0

## Tools may refuse to be picked up (e.g. a docked tape hook).
func can_grab(_hand: Node3D) -> bool:
	return not bool(get_meta("rooted", false))     # something cast in concrete cannot be picked out

func is_held() -> bool:
	return not holders.is_empty()

func grab(hand: Node3D) -> void:
	if hand in holders:
		return
	unanchor()
	if snap_kind != "" or has_meta("snap_joints"):
		Snap.unlock(self)
	if holders.is_empty():
		_saved_gravity_scale = gravity_scale
		gravity_scale = 0.0
	holders.append(hand)
	_grip_offsets[hand] = hand.global_transform.affine_inverse() * global_transform
	sleeping = false
	_cmd_v = linear_velocity
	_resist = 0.0
	_knock_prev = 0.0
	if smooth_hold:
		BoardFlex.attach(self)
	Safety.on_grab(self, hand)

func release(hand: Node3D) -> void:
	if not (hand in holders):
		return
	holders.erase(hand)
	_grip_offsets.erase(hand)
	if holders.is_empty():
		gravity_scale = _saved_gravity_scale
		linear_velocity = clamp_throw_velocity(linear_velocity)
		if linear_velocity.length() < SET_DOWN_SPEED and _near_support():
			FlightLog.note("set_down", "set down gently (%.2f m/s cancelled, %.1f kg)" % [linear_velocity.length(), mass], 5.0)
			linear_velocity = Vector3.ZERO          # put down gently on something: it stays there, it does not hop
			angular_velocity *= 0.2
		_after_release()

## What is under this body: &"earth" (the ground), &"wood", &"metal" or &"hard" (anything else), or &"" when nothing is.
func surface_below(reach := 0.8) -> StringName:
	if not is_inside_tree():
		return &""
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * reach)
	q.exclude = [get_rid()]
	q.collision_mask = 0xFFFFF
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return &""
	var c = hit["collider"]
	if c is Grabbable:
		var mat := String((c as Grabbable).get_meta("material_id", ""))
		if mat in ["steel", "galv_steel"] or (c as Grabbable).impact_kind == &"metal":
			return &"metal"
		if mat.begins_with("c") or mat in ["cls", "plywood", "osb", "mdf"] or (c as Grabbable).is_in_group("cuttable"):
			return &"wood"
		return &"hard"
	return &"earth"

## True when something solid is within a couple of centimetres below this body (the floor, a table, another board).
func _near_support() -> bool:
	if not is_inside_tree():
		return false
	var params := PhysicsTestMotionParameters3D.new()
	params.from = global_transform
	params.motion = Vector3(0, -SET_DOWN_REACH, 0)
	params.margin = 0.002
	var result := PhysicsTestMotionResult3D.new()
	return PhysicsServer3D.body_test_motion(get_rid(), params, result)

## Tools can steer where the held body is allowed to go (a saw staying in its kerf).
## Returns [position, basis].
func _adjust_target(pos: Vector3, basis: Basis, _dt: float) -> Array:
	return [pos, basis]

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not contact_monitor:
		return
	support_bodies.clear()
	support_points.clear()
	load_bodies.clear()
	for i in state.get_contact_count():
		var n := state.get_contact_local_normal(i)
		var o = state.get_contact_collider_object(i)
		if n.y > 0.6:
			support_points.append(state.get_contact_local_position(i))
		if n.y > 0.6 and not support_bodies.has(o):
			support_bodies.append(o)   # several contact points per body: list each body once
		elif n.y < -0.6 and not load_bodies.has(o):
			load_bodies.append(o)

## Called when the last hand lets go. Ladders and scaffold settle themselves here.
func _after_release() -> void:
	if snap_kind != "" or is_in_group("cuttable") or has_method("settle"):
		call_deferred("_settle_into_place")

## A ladder or scaffold section that stands upright and still for a moment freezes where it is.
func _settle(dt: float) -> void:
	if not climbable or anchored or not _climbers.is_empty():
		return
	if global_basis.y.y > 0.6 and linear_velocity.length() < 0.05 and angular_velocity.length() < 0.1:
		_calm_time += dt
		if _calm_time > 0.6:
			anchor_here()
	else:
		_calm_time = 0.0

## Runs a frame after letting go (and is simply dropped if the piece has gone by then).
func _settle_into_place() -> void:
	if has_method("settle"):
		call("settle")
	elif snap_kind != "":
		Snap.try_lock(self)
	elif is_in_group("cuttable"):
		Workbench.hold_in_vice(self)

## What the hand feels from a piece it carries: a thump when it hits something, a rumble while it is pushed against
## something (the hand goes on, the piece cannot).
func _held_feedback(dt: float) -> void:
	_hap_cool = maxf(_hap_cool - dt, 0.0)
	var dv := linear_velocity - _cmd_v
	var knock := dv.length()
	_resist = lerpf(_resist, knock, 1.0 - exp(-dt / 0.12))
	if knock > KNOCK_DV and _knock_prev <= KNOCK_DV * 0.6 and _hap_cool <= 0.0:
		_hap_cool = 0.1
		_pulse_holders(clampf(0.3 + knock / 7.0 + mass / 80.0, 0.0, 1.0), 0.07)
		var now := Time.get_ticks_msec()
		if now - _impact_ms >= IMPACT_GAP_MS:
			_impact_ms = now
			Sfx.impact(global_position, knock, mass, impact_kind, surface_below())
		var f := BoardFlex.of(self)
		if f != null:
			f.ring(dv)
	elif _resist > PUSH_DV and _hap_cool <= 0.0:
		_hap_cool = 0.09
		_pulse_holders(clampf(0.05 + _resist * 0.08, 0.0, 0.3), 0.05)
	_knock_prev = knock

func _pulse_holders(amplitude: float, seconds: float) -> void:
	for h in holders:
		if is_instance_valid(h) and h.has_method("pulse"):
			h.pulse(amplitude, seconds)

## A piece sliding along the ground or a bench scrapes: a scrape sound every so often, louder and higher the faster it goes.
func _slide_tick(dt: float) -> void:
	_slide_clock -= dt
	if _slide_clock > 0.0:
		return
	var horizontal := Vector2(linear_velocity.x, linear_velocity.z).length()
	if sleeping or horizontal < SLIDE_MIN or absf(linear_velocity.y) > 0.4 or mass < 0.3:
		_slide_clock = 0.08
		return
	_slide_clock = lerpf(0.26, 0.1, clampf(horizontal / 2.0, 0.0, 1.0))
	if angular_velocity.length() > horizontal * 3.0 + 1.0 or not _near_support():       # tumbling or in the air is not sliding
		return
	Sfx.slide(global_position, horizontal, mass, impact_kind)

func _listen_for_impact() -> void:
	var dv := (linear_velocity - _last_v).length()
	_prev_lin = _last_v
	_last_v = linear_velocity
	if dv < IMPACT_DV or sleeping:
		return
	var now := Time.get_ticks_msec()
	if now - _impact_ms < IMPACT_GAP_MS:
		return
	_impact_ms = now
	Sfx.impact(global_position, dv, mass, impact_kind, surface_below())
	if smooth_hold and dv >= FLEX_KICK_DV:
		BoardFlex.kick(self, linear_velocity - _prev_lin)

func _physics_process(dt: float) -> void:
	# Drop references to hands that vanished (controller lost, node freed).
	for h in holders.duplicate():
		if not is_instance_valid(h) or not h.is_inside_tree():
			holders.erase(h)
			_grip_offsets.erase(h)
	if holders.is_empty():
		if gravity_scale == 0.0 and _saved_gravity_scale != 0.0:
			gravity_scale = _saved_gravity_scale
		_listen_for_impact()
		_slide_tick(dt)
		_settle(dt)
		return
	_last_v = linear_velocity
	var poses: Array[Transform3D] = []
	for h in holders:
		poses.append(h.global_transform * _grip_offsets[h])
	var target_pos := poses[0].origin
	var target_basis := poses[0].basis
	if poses.size() > 1:
		var two := HoldController.two_hand_pose(holders[0].global_transform, holders[1].global_transform, _grip_offsets[holders[0]], _grip_offsets[holders[1]])
		target_pos = two.origin
		target_basis = two.basis
	var adj := _adjust_target(target_pos, target_basis, dt)
	target_pos = adj[0]
	target_basis = adj[1]
	var n := holders.size()
	var feel := clampf(float(Settings.get_value("weight_feel")), 0.5, 2.0)
	if smooth_hold:
		_held_feedback(dt)
		if n == 1 and is_in_group("cuttable"):           # a long board in one hand: the wrist cannot keep it level
			var dr := HoldController.wrist_droop(holders[0].global_position, target_pos, target_basis, mass, feel)
			target_pos = dr[0]
			target_basis = dr[1]
	if smooth_hold:
		linear_velocity = HoldController.follow_velocity(global_position, target_pos, linear_velocity, mass, n, dt, feel)
		angular_velocity = HoldController.follow_angular(global_basis, target_basis, angular_velocity, mass, n, dt, feel)
	else:
		linear_velocity = HoldController.hold_velocity(global_position, target_pos, mass, n, dt, feel)
		angular_velocity = HoldController.hold_angular_velocity(global_basis, target_basis, mass, n, dt, feel)
	_cmd_v = linear_velocity
