class_name Rope
extends Node3D
## Physical rope made of capsule segments joined by pin joints.
## Ends pin to a body or to a fixed point in the world. Can be cut with the knife or shot.

const SEG_LEN := 0.22
const RADIUS := 0.022
const MAX_SEGS := 36

var start_point := Vector3.ZERO
var end_point := Vector3.ZERO
var hanging := true
var body_a: Node3D = null
var body_b: Node3D = null
var segments: Array[RigidBody3D] = []
var joints: Array[Joint3D] = []
var _built := false
var _mat: Material

static func create_hanging(at: Vector3) -> Rope:
	var r := Rope.new()
	r.name = "Rope"
	r.hanging = true
	r.start_point = at
	r.end_point = at + Vector3.DOWN * 2.5
	r.add_to_group("spawnable")
	r.add_to_group("rope")
	return r

static func create_between(a_body: Node3D, a_point: Vector3, b_body: Node3D, b_point: Vector3) -> Rope:
	var r := Rope.new()
	r.name = "Rope"
	r.hanging = false
	r.body_a = a_body
	r.body_b = b_body
	r.start_point = a_point
	r.end_point = b_point
	r.add_to_group("spawnable")
	r.add_to_group("rope")
	return r

static func from_data(d: Dictionary) -> Rope:
	var a := SaveSystem.v3(d.get("a"))
	var b := SaveSystem.v3(d.get("b"))
	var r: Rope
	if d.get("hang", true):
		r = create_hanging(a)
		r.end_point = b
	else:
		r = create_between(null, a, null, b)
	r.set_meta("loaded", true)
	return r

func serialize() -> Dictionary:
	var a := start_point
	var b := end_point
	if not segments.is_empty() and is_instance_valid(segments[-1]):
		b = segments[-1].global_position
	return {"a": SaveSystem.a3(a), "b": SaveSystem.a3(b), "hang": hanging}

func _ready() -> void:
	_mat = Mats.fabric(Color(0.55, 0.45, 0.3))
	if hanging and not has_meta("loaded"):
		# Find the ceiling above the point so the rope hangs from it.
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(start_point, start_point + Vector3.UP * 8.0, Layers.WORLD_ALL)
		var hit := space.intersect_ray(q)
		if hit:
			start_point = hit["position"] + Vector3.DOWN * 0.02
		else:
			start_point += Vector3.UP * 2.0
		end_point = start_point + Vector3.DOWN * clampf(start_point.y - 0.4, 1.0, 4.0)
	_build()

func _build() -> void:
	var dist := start_point.distance_to(end_point)
	var n := clampi(int(ceil(dist / SEG_LEN)), 2, MAX_SEGS)
	var step := (end_point - start_point) / n
	var dir := step.normalized()
	var seg_basis := _basis_along(dir)
	var prev: RigidBody3D = null
	for i in n:
		var seg := RigidBody3D.new()
		seg.mass = 0.25
		seg.collision_layer = Layers.DEBRIS
		seg.collision_mask = Layers.WORLD_ALL | Layers.PROP | Layers.RAGDOLL
		seg.linear_damp = 0.4
		seg.angular_damp = 2.0
		seg.add_to_group("sim_body")
		seg.add_to_group("rope_segment")
		seg.set_meta("surface", "flesh")
		seg.set_meta("rope", self)
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = RADIUS
		cap.height = step.length() + RADIUS * 2.0
		cs.shape = cap
		seg.add_child(cs)
		MeshKit.add(seg, MeshKit.cyl(RADIUS, RADIUS, step.length() * 1.05, 6), _mat)
		add_child(seg)
		seg.global_transform = Transform3D(seg_basis, start_point + step * (i + 0.5))
		segments.append(seg)
		var pivot := start_point + step * i
		if i == 0:
			_pin(seg, body_a, pivot)
		else:
			_pin(prev, seg, pivot)
		prev = seg
	if not hanging:
		_pin(prev, body_b, end_point)
	_built = true

func _pin(a: Node3D, b: Node3D, at: Vector3) -> void:
	var j := PinJoint3D.new()
	add_child(j)
	j.global_position = at
	if a == null and b == null:
		j.queue_free()
		return
	if a == null:
		a = b
		b = null
	j.node_a = j.get_path_to(a)
	if b != null and is_instance_valid(b):
		j.node_b = j.get_path_to(b)
	joints.append(j)

## Y axis along dir (capsules and cylinders are Y-aligned).
func _basis_along(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var x := y.cross(Vector3.FORWARD)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)

## Cut the rope at a segment (knife or bullet).
func cut_at(seg: Node) -> void:
	var idx := segments.find(seg)
	if idx < 0:
		return
	# Joint idx+1 links segment idx to idx+1 (joint 0 is the start pin).
	var ji := idx + 1
	if ji < joints.size() and is_instance_valid(joints[ji]):
		joints[ji].queue_free()
		joints[ji] = null
		Sfx.play3d("swing", (seg as Node3D).global_position, -10.0, 1.6)

func _physics_process(_delta: float) -> void:
	# Drop the rope cleanly if an attached object was removed.
	if not _built:
		return
	if body_a != null and not is_instance_valid(body_a):
		body_a = null
		if not joints.is_empty() and is_instance_valid(joints[0]):
			joints[0].queue_free()
	if body_b != null and not is_instance_valid(body_b):
		body_b = null
		if not joints.is_empty() and is_instance_valid(joints[-1]):
			joints[-1].queue_free()
