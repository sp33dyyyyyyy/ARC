class_name Debris
extends RefCounted
## Breakage debris (glass shards, planks). Count-limited and self-removing.

const MAX_DEBRIS := 90
const LIFETIME := 25.0

static func _make_body(mesh: Mesh, mat: Material, shape: Shape3D, xf: Transform3D, mass: float, surface: String) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.collision_layer = Layers.DEBRIS
	b.collision_mask = Layers.WORLD_ALL | Layers.PROP
	b.mass = mass
	b.set_meta("surface", surface)
	b.add_to_group("sim_body")
	b.add_to_group("debris")
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	MeshKit.add(b, mesh, mat)
	_trim()
	Game.debris_root.add_child(b)
	b.global_transform = xf
	var t := Timer.new()
	t.wait_time = LIFETIME * randf_range(0.8, 1.2)
	t.one_shot = true
	t.autostart = true
	t.timeout.connect(b.queue_free)
	b.add_child(t)
	return b

static func _trim() -> void:
	var kids := Game.debris_root.get_children()
	var extra := kids.size() - int(Settings.g("max_debris", MAX_DEBRIS))
	for i in maxi(extra, 0):
		kids[i].queue_free()

## Shards spread over a pane of the given size (local X/Y plane of xf).
static func glass_shards(xf: Transform3D, size: Vector3, vel: Vector3) -> void:
	var mat := Mats.m("glass")
	var count := 10 if Settings.g("physics_quality", 1) == 0 else 16
	for i in count:
		var s := Vector3(randf_range(0.08, 0.28), randf_range(0.08, 0.3), 0.01)
		var lp := Vector3(randf_range(-0.5, 0.5) * size.x, randf_range(-0.5, 0.5) * size.y, 0)
		var sxf := Transform3D(xf.basis.rotated(xf.basis.z.normalized(), randf_range(-PI, PI)), xf * lp)
		var shape := BoxShape3D.new()
		shape.size = s
		var b := _make_body(MeshKit.box(s), mat, shape, sxf, 0.3, "glass")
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
		var shape := BoxShape3D.new()
		shape.size = s
		var b := _make_body(MeshKit.box(s), mat, shape, pxf, 1.2, "wood")
		b.linear_velocity = vel * 0.4 + Vector3(randf_range(-2, 2), randf_range(0.5, 3), randf_range(-2, 2))
		b.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5))
