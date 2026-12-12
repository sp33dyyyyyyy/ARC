class_name RagdollGuard
extends RefCounted
## Keeps one NPC ragdoll believable and stable:
##  - soft anatomical joint limits (asymmetric: a knee does not bend backwards, a hip flexes
##    further than it extends) on top of the physics joints,
##  - recovery from explosions, NaNs, runaway speeds, parts torn from the body and the
##    pelvis sinking through the floor,
##  - sleeping: a ragdoll that has lain still for a while is frozen to cost nothing, and
##    woken again by any hit or grab.

const LIMITED := ["spine", "head", "upper_arm_l", "upper_arm_r", "lower_arm_l", "lower_arm_r", "thigh_l", "thigh_r", "shin_l", "shin_r"]
const MAX_SPEED := 38.0          # m/s any part may reach before it is clamped
const MAX_SPREAD := 2.4          # m a part may be from the pelvis
const REST_SPEED := 0.18
const SLEEP_AFTER := 2.5         # s of stillness before a ragdoll is frozen

var npc: Npc
var age := 0.0
var asleep := false
var corrections := 0             # times the guard had to repair the body (tests / debug overlay)
var limit_hits := 0
var _check_t := 0.0
var _still := 0.0
var _good_pos := Vector3.ZERO
var _last_pelvis := Vector3.ZERO

func _init(n: Npc) -> void:
	npc = n
	var pelvis := npc.get_part("pelvis")
	if pelvis:
		_good_pos = pelvis.global_position
		_last_pelvis = _good_pos

func tick(delta: float) -> void:
	age += delta
	if npc.parts.is_empty():
		return
	if asleep:
		return
	_apply_limits()
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.4
		_sanity()
		_sleep_check(0.4)

# ------------------------------------------------------------------ joint limits

## Flexion (about the parent's X), twist (about the limb) and abduction (about the parent's Z)
## of a child segment relative to its parent, in radians. Unlike Euler angles this stays
## well-defined beyond 90 degrees, so a knee folded to 140 degrees reads as 140.
## `up` is true for segments whose limb axis points up (spine, head) and false for hanging limbs.
static func joint_angles(parent_basis: Basis, child_basis: Basis, up: bool, hinge: bool = false) -> Vector3:
	var s := 1.0 if up else -1.0
	var rest_dir := Vector3(0, s, 0)
	var rel := parent_basis.orthonormalized().inverse() * child_basis.orthonormalized()
	var v := rel * rest_dir                       # limb axis in the parent's frame
	var flex := atan2(s * v.z, s * v.y)
	# a hinge (knee, elbow) can only leave its plane slightly, so its abduction is the out-of-plane angle
	var abd := asin(clampf(-s * v.x, -1.0, 1.0)) if hinge else atan2(-s * v.x, s * v.y)
	var swing := Quaternion(rest_dir, v.normalized()) if v.dot(rest_dir) > -0.999 else Quaternion(Vector3.RIGHT, PI)
	var a := swing * Vector3.RIGHT
	var bx := rel * Vector3.RIGHT
	var twist := atan2(a.cross(bx).dot(v.normalized()), a.dot(bx))
	return Vector3(flex, twist, abd)

## How "loose" a limb segment is because its bone is broken: 0 intact (or held by a splint or
## cast), up to 1 for a displaced, unsupported break. A broken shin hyperextends and folds
## sideways at the break instead of acting like a clean hinge.
static func softness(p: Patient, seg: String) -> float:
	if p == null or p.fx.is_empty() or not NpcRig.DEFORM_MAP.has(seg):
		return 0.0
	var best := 0.0
	for bid in NpcRig.DEFORM_MAP[seg]:
		if not p.fx.has(bid) or int(p.frac.get(bid, 0)) <= 0:
			continue
		var region := str(AnatomyDB.get_def(bid).get("region", ""))
		if p.immob(region):
			continue
		var fxr: Dictionary = p.fx[bid]
		var v := 0.45 if str(fxr.get("type", "")) == "partial" else 0.8
		if bool(p.displaced.get(bid, false)):
			v = 1.0
		best = maxf(best, v)
	return best

## Joint range of a broken limb: widened on both sides by up to ~20 degrees.
static func soften(l: Vector2, soft: float) -> Vector2:
	var w := 0.35 * clampf(soft, 0.0, 1.0)
	return Vector2(l.x - w, l.y + w)

static func is_hinge(b: String) -> bool:
	return b.begins_with("lower") or b.begins_with("shin")

func _apply_limits() -> void:
	for b in LIMITED:
		var c: RigidBody3D = npc.parts.get(b)
		var pn: String = NpcRig.PARENT[b]
		var pr: RigidBody3D = npc.parts.get(pn)
		if c == null or pr == null or c.freeze:
			continue
		var pb := pr.global_basis.orthonormalized()
		var ang := joint_angles(pb, c.global_basis, b == "spine" or b == "head", is_hinge(b))
		var lim: Array = AnatomyDB.BONE_LIMITS[b]
		var axes := [pb[0], c.global_basis.orthonormalized()[1], pb[2]]     # flexion, twist, abduction
		var lims := [lim[0], lim[1], lim[2]]
		var soft := softness(npc.health.patient, b)
		if soft > 0.0:
			for li in 3:
				lims[li] = soften(lims[li], soft)
		var tq := Vector3.ZERO
		var hit := false
		var worst := 0.0
		for i in 3:
			var l: Vector2 = lims[i]
			var over: float = ang[i] - clampf(ang[i], l.x, l.y)
			if absf(over) > 0.03:
				hit = true
				worst = maxf(worst, absf(over))
				tq -= (axes[i] as Vector3) * over
		if not hit:
			continue
		limit_hits += 1
		# a joint far past its limit (violent throw) gets a progressively stronger correction
		var boost := 1.0 + clampf((worst - 0.5) * 4.0, 0.0, 3.0)
		var k := 40.0 * c.mass * boost * (1.0 - 0.45 * soft)
		var relw := c.angular_velocity - pr.angular_velocity
		var t := tq * k - relw * (2.5 * c.mass * boost)
		var cap := 90.0 * c.mass * boost
		if t.length() > cap:
			t = t.normalized() * cap
		c.apply_torque(t)
		pr.apply_torque(-t * 0.5)

# ------------------------------------------------------------------ sanity

func _sanity() -> void:
	var pelvis: RigidBody3D = npc.parts.get("pelvis")
	if pelvis == null:
		return
	var pp := pelvis.global_position
	var broken := not pp.is_finite() or pp.length() > 5000.0
	if not broken:
		for b in npc.parts:
			var rb: RigidBody3D = npc.parts[b]
			var p := rb.global_position
			if not p.is_finite() or not rb.linear_velocity.is_finite() or p.distance_to(pp) > MAX_SPREAD:
				broken = true
				break
	if broken:
		_reassemble()
		return
	for b in npc.parts:
		var rb2: RigidBody3D = npc.parts[b]
		if rb2.linear_velocity.length() > MAX_SPEED:
			rb2.linear_velocity = rb2.linear_velocity.normalized() * MAX_SPEED
			corrections += 1
		if rb2.angular_velocity.length() > 60.0:
			rb2.angular_velocity = rb2.angular_velocity.normalized() * 60.0
			corrections += 1
	# pelvis through the floor: ray from above its last good position
	var space := npc.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pp + Vector3.UP * 0.6, pp + Vector3.DOWN * 0.4, Layers.WORLD_ALL)
	var below := space.intersect_ray(q)
	if below.is_empty():
		var q2 := PhysicsRayQueryParameters3D.create(_good_pos + Vector3.UP * 0.8, pp + Vector3.DOWN * 0.1, Layers.WORLD_ALL)
		var through := space.intersect_ray(q2)
		if not through.is_empty() and pp.y < (through["position"] as Vector3).y - 0.12:
			_lift(Vector3(0, (through["position"] as Vector3).y + 0.2 - pp.y, 0))
			corrections += 1
	else:
		_good_pos = pp

func _lift(off: Vector3) -> void:
	for b in npc.parts:
		var rb: RigidBody3D = npc.parts[b]
		rb.global_position += off
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO

## Puts every part back around the pelvis in the pose of the animated skeleton.
func _reassemble() -> void:
	corrections += 1
	var pelvis: RigidBody3D = npc.parts.get("pelvis")
	var centre := _good_pos
	if pelvis and pelvis.global_position.is_finite() and pelvis.global_position.length() < 5000.0:
		centre = pelvis.global_position
		if centre.distance_to(_good_pos) > 6.0:
			centre = _good_pos
	var rig_pelvis: Node3D = npc.rig.bones["pelvis"]
	for b in npc.parts:
		var rb: RigidBody3D = npc.parts[b]
		var bn: Node3D = npc.rig.bones[b]
		var local := rig_pelvis.global_transform.affine_inverse() * bn.global_transform
		var xf := Transform3D(Basis.IDENTITY, centre) * Transform3D(local.basis, local.origin)
		rb.global_transform = xf
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
		rb.sleeping = false

# ------------------------------------------------------------------ sleeping

func _sleep_check(dt: float) -> void:
	if npc.parts.is_empty() or npc.state == Npc.S.RAGDOLL and npc.health.is_conscious():
		_still = 0.0
		return
	for b in npc.parts:
		var rb: RigidBody3D = npc.parts[b]
		if rb.has_meta("grabbed") or rb.linear_velocity.length() > REST_SPEED or rb.angular_velocity.length() > 0.6:
			_still = 0.0
			return
	_still += dt
	if _still >= SLEEP_AFTER:
		sleep()

## Freeze the ragdoll in place (zero simulation cost) until something hits or grabs it.
func sleep() -> void:
	if asleep:
		return
	asleep = true
	for b in npc.parts:
		var rb: RigidBody3D = npc.parts[b]
		if rb.freeze:
			continue
		rb.set_meta("gsleep", true)
		rb.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		rb.freeze = true

func wake() -> void:
	if not asleep:
		return
	asleep = false
	_still = 0.0
	for b in npc.parts:
		var rb: RigidBody3D = npc.parts[b]
		if rb.has_meta("gsleep"):
			rb.remove_meta("gsleep")
			if not rb.has_meta("fz"):
				rb.freeze = false
				rb.sleeping = false
