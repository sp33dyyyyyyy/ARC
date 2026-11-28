class_name PlayerLift
extends Node
## Vertical movement for the player rig: climb by gripping ladders and scaffold, stand on decks, boards and
## sheets (a probe under the head finds the surface), and drop back down when you step off.

const STEP_UP := 0.5          # the highest ledge you can step up onto
const SEARCH_DOWN := 12.0
const FLAT := 0.75            # surface normal.y needed to stand on it

var rig: Node3D
var head: Node3D
var base_offset := 0.0        # seated play raises the rig this much
var climbing := false
var vy := 0.0
var _prev: Dictionary = {}

func setup(r: Node3D, h: Node3D, base := 0.0) -> void:
	rig = r
	head = h
	base_offset = base
	rig.add_child(self)

func _physics_process(dt: float) -> void:
	if rig == null or not is_instance_valid(head):
		return
	var grips := _climbing_hands()
	if not grips.is_empty():
		climbing = true
		vy = 0.0
		var shift := Vector3.ZERO
		var inv := rig.global_transform.affine_inverse()
		for h in grips:
			var cur: Vector3 = inv * h.global_position
			if _prev.has(h):
				shift += Locomotion.climb_shift(_prev[h], cur)
			_prev[h] = cur
		for h in _prev.keys():
			if not (h in grips):
				_prev.erase(h)
		shift /= float(grips.size())
		rig.global_position += rig.global_basis * shift
		if rig.global_position.y < base_offset:
			rig.global_position.y = base_offset
		return
	_prev.clear()
	climbing = false
	var target := ground_height() + base_offset
	var y := rig.global_position.y
	if y > target + 0.0005:
		var f := Locomotion.fall_step(y, vy, target, dt)
		rig.global_position.y = f[0]
		vy = f[1]
	else:
		vy = 0.0
		rig.global_position.y = Locomotion.step_up(y, target, dt)

func _climbing_hands() -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("hands"):
		if n is Hand and rig.is_ancestor_of(n) and n.climbing_on() != null:
			out.append(n)
	return out

## Height of the surface under the head that the feet can reach, or 0 for the floor.
func ground_height() -> float:
	var p := head.global_position
	var feet_y := rig.global_position.y - base_offset
	var from := Vector3(p.x, feet_y + STEP_UP, p.z)
	var to := from + Vector3.DOWN * (STEP_UP + SEARCH_DOWN)
	var space := rig.get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	for i in 4:
		var q := PhysicsRayQueryParameters3D.create(from, to, Grabbable.WALK_LAYER)
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return 0.0
		var body = hit["collider"]
		if body is Grabbable and (body.is_held() or body.linear_velocity.length() > 1.0):
			exclude.append(hit["rid"])
			continue
		if (hit["normal"] as Vector3).y < FLAT:
			exclude.append(hit["rid"])
			continue
		return maxf((hit["position"] as Vector3).y, 0.0)
	return 0.0
