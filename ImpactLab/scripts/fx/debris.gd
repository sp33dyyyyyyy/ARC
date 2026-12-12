class_name Debris
extends RefCounted
## Breakage debris (glass shards, planks). Count-limited and self-removing.

const MAX_DEBRIS := 90
const LIFETIME := 25.0

## Pool of retired debris bodies. Breaking a window or crate reuses bodies (shape, mesh and node
## tree already built) instead of allocating new ones, so there is no spawn hitch and no churn.
static var _free: Array = []
static var _live: Array = []
static var spawned_total := 0
static var reused_total := 0
const POOL_MAX := 160

static func _build() -> RigidBody3D:
	var b := RigidBody3D.new()
	b.collision_layer = Layers.DEBRIS
	b.collision_mask = Layers.WORLD_ALL | Layers.PROP
	b.can_sleep = true
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(mi)
	b.add_to_group("debris")
	Game.debris_root.add_child(b)
	return b

static func _acquire() -> RigidBody3D:
	while not _free.is_empty():
		var v: Variant = _free.pop_back()
		if is_instance_valid(v):
			var b: RigidBody3D = v
			if not b.is_queued_for_deletion() and b.is_inside_tree():
				reused_total += 1
				return b
	spawned_total += 1
	return _build()

static func _make_body(size: Vector3, mat: Material, xf: Transform3D, mass: float, surface: String) -> RigidBody3D:
	var b := _acquire()
	_trim()
	b.process_mode = Node.PROCESS_MODE_INHERIT
	b.visible = true
	b.freeze = false
	b.sleeping = false
	b.mass = mass
	b.collision_layer = Layers.DEBRIS
	b.collision_mask = Layers.WORLD_ALL | Layers.PROP
	b.set_meta("surface", surface)
	b.set_meta("dies_at", Time.get_ticks_msec() + int(LIFETIME * randf_range(0.8, 1.2) * 1000.0))
	b.add_to_group("sim_body")
	((b.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = size
	var mi := b.get_child(1) as MeshInstance3D
	(mi.mesh as BoxMesh).size = size
	mi.material_override = mat
	b.global_transform = xf
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO
	_live.append(b)
	return b

## Returns a body to the pool (switched off: no simulation, not drawn, no collisions).
static func retire(b: RigidBody3D) -> void:
	if not is_instance_valid(b):
		return
	_live.erase(b)
	if _free.size() >= POOL_MAX:
		b.queue_free()
		return
	b.set_meta("dies_at", 0)
	b.collision_layer = 0
	b.collision_mask = 0
	b.freeze = true
	b.visible = false
	b.process_mode = Node.PROCESS_MODE_DISABLED
	b.remove_from_group("sim_body")
	_free.append(b)

static func _trim() -> void:
	_live = _live.filter(func(x): return is_instance_valid(x) and not x.is_queued_for_deletion() and int(x.get_meta("dies_at", 0)) > 0)
	var extra := _live.size() - int(Settings.g("max_debris", MAX_DEBRIS)) + 1
	while extra > 0 and not _live.is_empty():
		retire(_live[0])
		extra -= 1

static var _bone_mat: StandardMaterial3D

## A few pale bone chips thrown out of a shattered bone. Counts against the same debris cap.
static func bone_chips(at: Vector3, dir: Vector3, n: int = 4) -> int:
	if Game.debris_root == null or not bool(Settings.g("fx_bone_chips", true)):
		return 0
	if _bone_mat == null:
		_bone_mat = StandardMaterial3D.new()
		_bone_mat.albedo_color = Color(0.88, 0.84, 0.72)
		_bone_mat.roughness = 0.8
	var made := 0
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	for i in clampi(n, 0, 8):
		var sz := Vector3(randf_range(0.008, 0.02), randf_range(0.008, 0.016), randf_range(0.012, 0.035))
		var xf := Transform3D(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)), at + d * 0.03)
		var b := _make_body(sz, _bone_mat, xf, 0.01, "bone")
		b.linear_velocity = d * randf_range(1.2, 3.5) + Vector3(randf_range(-1, 1), randf_range(0.6, 2.0), randf_range(-1, 1))
		b.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
		b.set_meta("dies_at", Time.get_ticks_msec() + int(randf_range(6.0, 10.0) * 1000.0))
		made += 1
	return made

## Called a few times a second: retires expired debris.
static func tick() -> void:
	var now := Time.get_ticks_msec()
	for b in _live.duplicate():
		if not is_instance_valid(b):
			_live.erase(b)
		elif now >= int(b.get_meta("dies_at", 0)):
			retire(b)

## Builds `n` idle bodies ahead of time so the first window / crate break does not stutter.
static func prewarm(n: int) -> void:
	if Game.debris_root == null:
		return
	for i in n:
		var b := _build()
		retire(b)

static func active_count() -> int:
	return _live.size()

static func pooled_count() -> int:
	return _free.size()

static func reset_pool() -> void:
	_free.clear()
	_live.clear()

## Shards spread over a pane of the given size (local X/Y plane of xf).
static func glass_shards(xf: Transform3D, size: Vector3, vel: Vector3) -> void:
	var mat := Mats.m("glass")
	var count := 10 if Settings.g("physics_quality", 1) == 0 else 16
	for i in count:
		var s := Vector3(randf_range(0.08, 0.28), randf_range(0.08, 0.3), 0.01)
		var lp := Vector3(randf_range(-0.5, 0.5) * size.x, randf_range(-0.5, 0.5) * size.y, 0)
		var sxf := Transform3D(xf.basis.rotated(xf.basis.z.normalized(), randf_range(-PI, PI)), xf * lp)
		var b := _make_body(s, mat, sxf, 0.3, "glass")
		b.linear_velocity = vel * randf_range(0.3, 0.9) + Vector3(randf_range(-1, 1), randf_range(0, 1.5), randf_range(-1, 1))
		b.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))

## Planks / chunks from a broken crate.
static func planks(xf: Transform3D, size: Vector3, vel: Vector3, count: int, mat: Material) -> void:
	for i in count:
		var s: Vector3
		if count == 1:
			s = size
		else:
			s = Vector3(size.x * randf_range(0.5, 1.0), size.y * 0.12, size.z * 0.18)
		var lp := Vector3(randf_range(-0.3, 0.3) * size.x, randf_range(-0.4, 0.4) * size.y, randf_range(-0.3, 0.3) * size.z)
		var pxf := Transform3D(xf.basis.rotated(Vector3.UP, randf_range(-PI, PI)), xf * lp)
		var b := _make_body(s, mat, pxf, 1.2, "wood")
		b.linear_velocity = vel * 0.4 + Vector3(randf_range(-2, 2), randf_range(0.5, 3), randf_range(-2, 2))
		b.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5))
