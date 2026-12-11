class_name GlassWindow
extends StaticBody3D
## A breakable window built into the map. Restored by "Reset environment".

var size := Vector3(2, 1.5, 0.02)
var intact := true
var _mesh: MeshInstance3D
var _shape: CollisionShape3D

static func create(sz: Vector3) -> GlassWindow:
	var w := GlassWindow.new()
	w.size = sz
	w.collision_layer = Layers.WORLD
	w.collision_mask = 0
	w.set_meta("surface", "glass")
	w.add_to_group("map_fixture")
	w.add_to_group("glass_window")
	w._mesh = MeshKit.add(w, MeshKit.box(sz), Mats.m("glass"))
	w._shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(sz.x, sz.y, maxf(sz.z, 0.04))
	w._shape.shape = b
	w.add_child(w._shape)
	return w

func apply_hit(_point: Vector3, dir: Vector3, _impulse: float, _damage: float, _kind: String = "bullet") -> void:
	shatter(dir.normalized() * 5.0)

func prop_hit(_prop: Node, vel: Vector3, energy: float) -> void:
	if energy > 120.0:
		shatter(vel * 0.5)

func shatter(vel: Vector3) -> void:
	if not intact:
		return
	intact = false
	_mesh.visible = false
	_shape.set_deferred("disabled", true)
	Debris.glass_shards(global_transform, size, vel)
	Sfx.play3d("glass_break", global_position, 3.0)
	Game.emit_noise(global_position, 22.0, "crash", self)

func restore() -> void:
	intact = true
	_mesh.visible = true
	_shape.set_deferred("disabled", false)
