class_name PaintDrip
extends Node3D
## A run of paint down a vertical surface where the roller was overloaded. A thin streak that grows downwards for a
## few seconds and then stops. A piece keeps at most Paint.MAX_DRIPS of them (the oldest go first).

var length := 0.004
var target := 0.05
var _mesh: MeshInstance3D
var _bm: BoxMesh

## Adds a drip to `piece` at `point_local` on a surface with outward normal `normal_local`.
static func spawn(piece: Grabbable, point_local: Vector3, normal_local: Vector3, colour: Color) -> PaintDrip:
	var d := PaintDrip.new()
	d.target = randf_range(0.03, 0.09)
	d.setup(piece, point_local, normal_local, colour)
	var list: Array = piece.get_meta("drips", [])
	list = list.filter(func(x): return is_instance_valid(x))
	list.append(d)
	while list.size() > Paint.MAX_DRIPS:
		var old = list.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	piece.set_meta("drips", list)
	return d

func setup(piece: Grabbable, point_local: Vector3, normal_local: Vector3, colour: Color) -> void:
	var down := (piece.global_basis.transposed() * Vector3.DOWN).normalized()
	var n := normal_local.normalized()
	var run := (down - n * down.dot(n))
	if run.length() < 0.05:
		run = n.cross(Vector3.RIGHT)
	run = run.normalized()
	var side := n.cross(run).normalized()
	_bm = BoxMesh.new()
	_bm.size = Vector3(0.005, length, 0.0015)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = _bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour.darkened(0.12)
	mat.roughness = 0.35
	_mesh.material_override = mat
	add_child(_mesh)
	piece.add_child(self)
	# box x = across the streak, y = along it (down the surface), z = out of the surface
	transform = Transform3D(Basis(side, run, n), point_local + n * 0.0008)
	_set_length(length)
	if is_inside_tree() and get_tree() != null:
		var tw := create_tween()
		tw.tween_method(_set_length, length, target, randf_range(2.5, 4.0))

func _set_length(v: float) -> void:
	length = v
	_bm.size = Vector3(0.005, v, 0.0015)
	_mesh.position = Vector3(0, v * 0.5, 0)      # grows from the top of the streak, down the surface

## Stops the growing and shows the finished streak (tests, and anything that cannot wait).
func finish() -> void:
	_set_length(target)
