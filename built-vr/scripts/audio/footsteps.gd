class_name Footsteps
extends Node
## Footsteps for the player: one step for every 0.7 m the rig moves along the ground, on whatever is underfoot (earth, a
## deck of timber, concrete). Not for the head wobbling about: only for the rig moving, by stick or teleport-less walk.

const STRIDE := 0.7
const MAX_JUMP := 1.5          # a bigger move than this in one frame is a teleport, not walking

var rig: Node3D
var enabled := true
var steps := 0
var last_surface: StringName = &""
var _acc := 0.0
var _prev := Vector3.ZERO
var _have_prev := false

func _physics_process(_dt: float) -> void:
	if rig == null or not is_instance_valid(rig) or not rig.is_inside_tree():
		return
	var p := rig.global_position
	if _have_prev:
		var d := Vector2(p.x - _prev.x, p.z - _prev.z).length()
		if d < MAX_JUMP:
			_acc += d
			if _acc >= STRIDE:
				_acc -= STRIDE
				_step(p)
		else:
			_acc = 0.0
	_prev = p
	_have_prev = true

func _step(p: Vector3) -> void:
	if not enabled or not bool(Settings.get_value("footsteps")):
		return
	last_surface = surface_at(p)
	steps += 1
	Sfx.step(p, last_surface)

## What is under a point on the ground: &"wood" (timber), &"stone" (concrete, tile, steel) or &"earth".
func surface_at(p: Vector3) -> StringName:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.3, p + Vector3.DOWN * 0.6)
	q.collision_mask = 0xFFFFF
	var hit := rig.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return &"earth"
	var c = hit["collider"]
	if c is Grabbable:
		var mat := String((c as Grabbable).get_meta("material_id", ""))
		if mat in ["steel", "galv_steel", "tile", "plasterboard"] or (c as Grabbable).impact_kind == &"brick" or c.is_in_group("concrete"):
			return &"stone"
		return &"wood"
	return &"earth"
