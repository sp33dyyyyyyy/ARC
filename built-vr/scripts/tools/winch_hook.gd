class_name WinchHook
extends Grabbable
## The hook on the end of a winch's cable. Carry it to a frame and let go with it touching the timber: it clips on and
## stays on (it follows the board as the frame rises). Grab it to unclip. Its cable runs back to the winch, which only
## lets it go so far (10 m).
## Local frame: the eye (where the cable is) at the top (+Y), the hook's mouth at the bottom.

const CLIP_REACH := 0.04
const EYE := Vector3(0, 0.07, 0)

var winch: Winch
var clipped: Grabbable
var _local := Transform3D.IDENTITY

func _init() -> void:
	super._init()
	mass = 0.5
	smooth_hold = false
	impact_kind = &"metal"
	linear_damp = 0.3
	angular_damp = 1.0
	add_to_group("winch_hooks")
	var steel := ShapeKit.steel(Color(0.7, 0.72, 0.76))
	var orange := ShapeKit.plastic(Color(1.0, 0.45, 0.08))
	ShapeKit.cylinder(self, 0.012, 0.014, ShapeKit.AX, Vector3(0, 0.062, 0), steel)                           # the eye
	ShapeKit.cylinder(self, 0.009, 0.05, ShapeKit.AY, Vector3(0, 0.03, 0), steel)                           # the shank
	var hook := ShapeKit.arc(0.0, -0.012, 0.03, PI * 0.5, PI * 2.0, 12)                               # a deep C: the bowl of the hook
	var inner := ShapeKit.arc(0.0, -0.012, 0.019, PI * 0.5, PI * 2.0, 12)
	inner.reverse()
	hook.append_array(inner)
	ShapeKit.extrude(self, hook, -0.007, 0.007, steel)
	ToolModels.box(self, Vector3(0.012, 0.012, 0.016), Vector3(0, -0.044, 0.012), orange)                    # the tip, painted so you see it
	ToolModels.collider_box(self, Vector3(0.03, 0.12, 0.05), Vector3(0, 0.0, 0.0))

func is_clipped() -> bool:
	return clipped != null and is_instance_valid(clipped)

func tip_world() -> Vector3:
	return to_global(Vector3(0, -0.03, 0.0))

func grab(hand: Node3D) -> void:
	if is_clipped():
		unclip()
	super.grab(hand)

func _after_release() -> void:
	super._after_release()
	call_deferred("_try_clip")

## Let go with the hook's mouth in or against some timber (within about 7 cm of the hook) and it clips on.
func _try_clip() -> void:
	if is_held() or is_clipped() or not is_inside_tree():
		return
	var probes: Array[Vector3] = []
	for centre in [global_position, tip_world()]:
		for dx in [-1.0, 0.0, 1.0]:
			for dy in [-1.0, 0.0, 1.0]:
				for dz in [-1.0, 0.0, 1.0]:
					probes.append((centre as Vector3) + Vector3(dx, dy, dz) * CLIP_REACH)
	var best: Grabbable = null
	var best_hits := 0
	for node in get_tree().get_nodes_in_group("cuttable") + get_tree().get_nodes_in_group("connectors"):
		var g := node as Grabbable
		if g == null or not is_instance_valid(g) or not g.is_inside_tree() or g.global_position.distance_to(global_position) > 3.0:
			continue
		var solid := Cutter.solid_of(g)
		var inv := g.global_transform.affine_inverse()
		var hits := 0
		for p in probes:
			if solid.contains(inv * p):
				hits += 1
		if hits > best_hits:
			best_hits = hits
			best = g
	if best != null:
		clip(best)
	elif is_instance_valid(winch):
		winch.last_status = "The hook missed: let go with it touching the wood"
		FlightLog.log("winch hook missed: no timber within %d cm of the hook" % roundi(CLIP_REACH * 100.0))

func clip(g: Grabbable) -> void:
	clipped = g
	add_collision_exception_with(g)      # it sits in the timber: do not let the two push each other
	_local = g.global_transform.affine_inverse() * global_transform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	Sfx.play_at(&"clunk", global_position, 0.6, 1.4)
	FlightLog.log("winch hook clipped to a %s piece, %.1f kg" % [String(g.get_meta("material_id", "?")), g.mass])
	if is_instance_valid(winch):
		winch.last_status = ""

func unclip() -> void:
	if clipped != null:
		FlightLog.log("winch hook unclipped")
	if clipped != null and is_instance_valid(clipped):
		remove_collision_exception_with(clipped)
	clipped = null
	freeze = false
	sleeping = false

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if clipped != null:
		if not is_instance_valid(clipped):
			unclip()
		else:
			global_transform = clipped.global_transform * _local
	elif is_instance_valid(winch) and winch.is_inside_tree() and not is_held():
		# the cable only reaches so far: past that the hook is drawn back
		var to_winch := winch.cable_origin() - global_position
		if to_winch.length() > Winch.CABLE_LEN:
			linear_velocity = to_winch.normalized() * 3.0
