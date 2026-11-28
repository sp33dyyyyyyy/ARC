class_name Lashing
extends Node3D
## A strap tied between two bodies (a ladder to its scaffold): a rigid joint plus a visible rope. It goes away when
## either body does, or when someone cuts it with the strap tool.

var a: Grabbable
var b: Grabbable
var a_local := Vector3.ZERO
var b_local := Vector3.ZERO
var joint: Generic6DOFJoint3D
var _rope: MeshInstance3D

static func create(parent: Node, a_in: Grabbable, a_pt_world: Vector3, b_in: Grabbable, b_pt_world: Vector3) -> Lashing:
	var l := Lashing.new()
	l.a = a_in
	l.b = b_in
	l.a_local = a_in.to_local(a_pt_world)
	l.b_local = b_in.to_local(b_pt_world)
	parent.add_child(l)
	l.add_to_group("lashings")
	l._rope = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.008
	cm.bottom_radius = 0.008
	cm.height = 1.0
	cm.radial_segments = 6
	l._rope.mesh = cm
	var m := ToolModels.material(Color(1.0, 0.55, 0.1), 0.0, 0.8)
	l._rope.material_override = m
	l.add_child(l._rope)
	var j := Generic6DOFJoint3D.new()
	a_in.add_child(j)
	j.global_transform = b_in.global_transform
	j.node_a = j.get_path_to(a_in)
	j.node_b = j.get_path_to(b_in)
	for ax in ["x", "y", "z"]:
		j.call("set_flag_" + ax, Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
		j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
		j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
		j.call("set_flag_" + ax, Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
		j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, 0.0)
		j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.0)
	l.joint = j
	l._update_rope()
	return l

func end_a() -> Vector3:
	return a.to_global(a_local)

func end_b() -> Vector3:
	return b.to_global(b_local)

func _process(_dt: float) -> void:
	if not is_instance_valid(a) or not is_instance_valid(b) or not a.is_inside_tree() or not b.is_inside_tree():
		untie()
		return
	_update_rope()

func _update_rope() -> void:
	var p := end_a()
	var q := end_b()
	var len := maxf(p.distance_to(q), 0.001)
	var dir := (q - p) / len
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var x := up.cross(dir).normalized()
	var z := x.cross(dir).normalized()
	_rope.global_transform = Transform3D(Basis(x, dir, z).scaled(Vector3(1, len, 1)), (p + q) * 0.5)

func untie() -> void:
	if is_instance_valid(joint):
		joint.queue_free()
	remove_from_group("lashings")
	queue_free()

## The nearest lashing end within `reach` of `point` (for cutting), or null.
static func near(tree: SceneTree, point: Vector3, reach: float) -> Lashing:
	var best: Lashing = null
	var best_d := reach
	for n in tree.get_nodes_in_group("lashings"):
		var l := n as Lashing
		if l == null or not is_instance_valid(l) or not is_instance_valid(l.a) or not is_instance_valid(l.b):
			continue
		var d := minf(point.distance_to(l.end_a()), point.distance_to(l.end_b()))
		if d < best_d:
			best_d = d
			best = l
	return best
