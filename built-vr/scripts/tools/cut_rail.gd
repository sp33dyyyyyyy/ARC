class_name CutRail
extends Grabbable
## A straightedge for the circular saw: a 1.2 m aluminium rail you lay on the wood. Let it go over a board and it stays
## put (like a clamped guide); pick it up to move it. Run the saw's shoe along the rail and the saw lines itself up with
## it and stays against it, so the cut comes out straight whatever your hand does. The rail is not wood, so no saw cuts it.
## Local frame: long axis Z, flat on Y, 60 mm wide.

const LENGTH := 1.2
const WIDTH := 0.06
const THICK := 0.008
const REACH := 0.03               # a shoe within this of touching the rail is drawn against it
const MAX_ANGLE_DEG := 15.0       # and within this of running along it

func _init() -> void:
	super._init()
	mass = 0.9
	smooth_hold = true
	impact_kind = &"metal"
	add_to_group("cut_rails")
	var alu := ShapeKit.mat(Color(0.8, 0.82, 0.86), 0.55, 0.35)
	var rubber := ShapeKit.rubber(Color(0.12, 0.3, 0.18))
	ToolModels.box(self, Vector3(WIDTH, 0.005, LENGTH), Vector3(0, 0.0025, 0), alu)                         # the plate
	ToolModels.box(self, Vector3(0.014, 0.004, LENGTH), Vector3(0.0, 0.007, 0), alu)                        # a raised rib down the middle
	ToolModels.box(self, Vector3(WIDTH * 0.9, 0.0015, LENGTH), Vector3(0, -0.0006, 0), rubber)              # the grippy underside
	ToolModels.box(self, Vector3(0.004, 0.0012, LENGTH), Vector3(WIDTH * 0.5 - 0.004, 0.0056, 0), ShapeKit.plastic(Color(1.0, 0.45, 0.08)))   # an orange edge stripe
	for i in 23:
		ToolModels.box(self, Vector3(0.012, 0.0008, 0.0012), Vector3(-WIDTH * 0.5 + 0.007, 0.0054, -LENGTH * 0.5 + 0.05 + i * 0.05), ShapeKit.rubber())   # ruler ticks
	ToolModels.collider_box(self, Vector3(WIDTH, THICK, LENGTH), Vector3(0, THICK * 0.5, 0))

func _after_release() -> void:
	super._after_release()
	call_deferred("_stick_to_wood")

## Let go over a piece of timber and the rail stays where it is until picked up.
func _stick_to_wood() -> void:
	if is_held() or not is_inside_tree():
		return
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.01, global_position + Vector3.DOWN * 0.04)
	q.exclude = [get_rid()]
	q.collision_mask = 0xFFFFF
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit["collider"] is Grabbable and (hit["collider"] as Grabbable).is_in_group("cuttable") and global_basis.y.y > 0.9:
		anchor_here()

## Where a saw whose shoe reaches `shoe_left` / `shoe_right` metres either side of its blade should be if a rail pulls it
## in: {pos, basis}, or {} when no rail is close enough or lined up.
static func guide(tree: SceneTree, pos: Vector3, basis: Basis, shoe_left := 0.11, shoe_right := 0.04) -> Dictionary:
	var best := {}
	var best_gap := REACH
	var fwd := -basis.z
	fwd.y = 0.0
	if fwd.length() < 0.3:
		return best
	fwd = fwd.normalized()
	for node in tree.get_nodes_in_group("cut_rails"):
		var r := node as CutRail
		if r == null or not is_instance_valid(r) or not r.is_inside_tree() or r.global_basis.y.y < 0.9:
			continue
		var rdir := r.global_basis.z
		rdir.y = 0.0
		rdir = rdir.normalized()
		if absf(fwd.dot(rdir)) < cos(deg_to_rad(MAX_ANGLE_DEG)):
			continue
		if fwd.dot(rdir) < 0.0:
			rdir = -rdir
		var right := rdir.cross(Vector3.UP)
		var rel := pos - r.global_position
		if absf(rel.dot(rdir)) > LENGTH * 0.5 + 0.05 or absf(rel.y) > 0.14:
			continue
		var lat := rel.dot(right)
		var target := (WIDTH * 0.5 + shoe_left) if lat > 0.0 else -(WIDTH * 0.5 + shoe_right)
		var gap := absf(lat - target)
		if gap > best_gap:
			continue
		best_gap = gap
		var turn := fwd.signed_angle_to(rdir, Vector3.UP)
		best = {"pos": pos + right * (target - lat), "basis": Basis(Vector3.UP, turn) * basis}
	return best
