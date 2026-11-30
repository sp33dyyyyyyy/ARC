class_name RemoteAvatar
extends Node3D
## Another player: a head with a visor, two hands and a name above. It is driven by pose packets from the network
## (head, left hand, right hand) and smooths towards the latest one so 20 packets a second look continuous.
## Purely visual: no collision, so it never shoves anything.

const COLOURS := [Color(0.95, 0.55, 0.15), Color(0.2, 0.65, 0.95), Color(0.4, 0.85, 0.4), Color(0.85, 0.35, 0.75), Color(0.95, 0.85, 0.2)]
const SMOOTH := 18.0

var peer_id := 0
var head: Node3D
var left: Node3D
var right: Node3D
var _label: Label3D
var _target := {}

func setup(id: int, display_name: String) -> void:
	peer_id = id
	var col: Color = COLOURS[id % COLOURS.size()]
	head = Node3D.new()
	add_child(head)
	var skull := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.24
	skull.mesh = sm
	skull.material_override = ToolModels.material(col, 0.0, 0.6)
	head.add_child(skull)
	var visor := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(0.17, 0.05, 0.05)
	visor.mesh = vm
	visor.material_override = ToolModels.material(Color(0.08, 0.08, 0.1), 0.2, 0.3)
	visor.position = Vector3(0, 0.01, -0.09)
	head.add_child(visor)
	left = _hand(col)
	right = _hand(col)
	_label = Label3D.new()
	_label.text = display_name
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.0012
	_label.font_size = 40
	_label.outline_size = 10
	_label.no_depth_test = true
	_label.modulate = Color.WHITE
	_label.position = Vector3(0, 0.26, 0)
	head.add_child(_label)

func _hand(col: Color) -> Node3D:
	var h := Node3D.new()
	add_child(h)
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.045
	s.height = 0.09
	m.mesh = s
	m.material_override = ToolModels.material(col.lightened(0.25), 0.0, 0.7)
	h.add_child(m)
	return h

func set_name_text(t: String) -> void:
	if _label != null:
		_label.text = t

## Sets where the three parts should be (world transforms) and, with `snap`, puts them there at once.
func set_pose(head_t: Transform3D, left_t: Transform3D, right_t: Transform3D, snap := false) -> void:
	_target = {"head": head_t, "left": left_t, "right": right_t}
	if snap or not is_inside_tree():
		head.global_transform = head_t if is_inside_tree() else head.global_transform
		if is_inside_tree():
			left.global_transform = left_t
			right.global_transform = right_t

func _process(dt: float) -> void:
	if _target.is_empty():
		return
	var k := 1.0 - exp(-SMOOTH * dt)
	_ease(head, _target["head"], k)
	_ease(left, _target["left"], k)
	_ease(right, _target["right"], k)

func _ease(n: Node3D, t: Transform3D, k: float) -> void:
	var cur := n.global_transform
	var q := cur.basis.get_rotation_quaternion().slerp(t.basis.get_rotation_quaternion(), k)
	n.global_transform = Transform3D(Basis(q), cur.origin.lerp(t.origin, k))
