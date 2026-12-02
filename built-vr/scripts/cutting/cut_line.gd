class_name CutLine
extends Node3D
## A thin bright line drawn on the wood where a saw's blade will cut: the blade plane meeting the surface under it, from
## just behind the blade out to where the board ends. It shows while the saw hovers over timber, before the cut starts.
## (Settings > Cut line turns it off.)

const WIDTH := 0.0022
const LIFT := 0.0012
const MAX_LEN := 0.9
const STEP := 0.02
const HOVER_REACH := 0.28

var _mi: MeshInstance3D
var _tick := 0

func _init() -> void:
	top_level = true
	_mi = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(WIDTH, 0.0008, 1.0)
	_mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.18, 0.1)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.1, 0.05)
	m.emission_energy_multiplier = 1.5
	_mi.material_override = m
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mi)
	visible = false

## Where the blade plane (normal `blade_n`) meets the wood under `above` (a point on the blade, world), running the way
## `forward` points. Returns {} when there is no timber under it, else {piece, from, to, normal}.
static func trace(tool: Node3D, above: Vector3, blade_n: Vector3, forward: Vector3) -> Dictionary:
	var space := tool.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * HOVER_REACH)
	q.collision_mask = 0xFFFFF
	if tool is CollisionObject3D:
		q.exclude = [(tool as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return {}
	var piece := hit["collider"] as Grabbable
	if piece == null or not piece.is_in_group("cuttable"):
		return {}
	var n: Vector3 = hit["normal"]
	var along := blade_n.normalized().cross(n)
	if along.length() < 0.2:
		return {}
	along = along.normalized()
	if along.dot(forward) < 0.0:
		along = -along
	var p: Vector3 = hit["position"]
	var solid := Cutter.solid_of(piece)
	var inv := piece.global_transform.affine_inverse()
	var back := 0.0                          # start a little behind the blade, as long as that is still on the wood
	while back < 0.06 and solid.contains(inv * (p - along * (back + STEP) - n * 0.003)):
		back += STEP
	var length := 0.0
	while length < MAX_LEN and solid.contains(inv * (p + along * (length + STEP) - n * 0.003)):
		length += STEP
	if length + back < 0.04:
		return {}
	return {"piece": piece, "from": p - along * back, "to": p + along * length, "normal": n}

## Shows the line for a trace result (or hides it for {}). Updated every other frame, it is cheap enough for the headset.
func show_trace(t: Dictionary) -> void:
	_tick += 1
	if t.is_empty():
		visible = false
		return
	if _tick % 2 != 0 and visible:
		return
	var a: Vector3 = t["from"]
	var b: Vector3 = t["to"]
	var n: Vector3 = t["normal"]
	var dir := (b - a)
	var len := dir.length()
	if len < 0.01:
		visible = false
		return
	dir /= len
	var x := n.cross(dir).normalized()
	global_transform = Transform3D(Basis(x, n, dir), (a + b) * 0.5 + n * LIFT)
	_mi.scale = Vector3(1.0, 1.0, len)
	visible = true
