class_name Clamp
extends Grabbable
## G-clamp (CC0 model from "Low Poly Tools"). Let it go with its jaws round one or two pieces and it grips them: two
## pieces are held together exactly as they are, one piece (or the bench) is held to the clamp. Pick the clamp up to let go.

const JAW_LOCAL := Vector3(0.0, -0.02, 0.10)
const JAW_REACH := 0.07

var last_status := ""

func _init() -> void:
	super._init()
	_build()
	add_to_group("clamps")

## The look and shape of the clamp (the bar clamp builds its own).
func _build() -> void:
	mass = 0.9
	impact_kind = &"metal"
	var model := ToolModels.load_model("res://assets/models/low_poly_tools/clamp01.gltf", Vector3.ZERO, Vector3(1.0, 1.0, 1.0), Vector3(0, 0.0, -0.05))
	if model != null:
		add_child(model)
	else:
		ToolModels.box(self, Vector3(0.03, 0.3, 0.03), Vector3(0, 0.1, 0), ToolModels.material(Color(0.6, 0.6, 0.62), 0.8, 0.4))
	ToolModels.collider_box(self, Vector3(0.034, 0.3, 0.04), Vector3(0, 0.09, -0.03))
	ToolModels.collider_box(self, Vector3(0.034, 0.04, 0.16), Vector3(0, -0.07, 0.03))

func jaw_local() -> Vector3:
	return JAW_LOCAL

func jaw_reach() -> float:
	return JAW_REACH

func jaw_world() -> Vector3:
	return to_global(jaw_local())

## What is between the jaws.
func gripped_pieces() -> Array:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = jaw_reach()
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, jaw_world())
	q.collision_mask = 0xFFFFF
	q.exclude = [get_rid()]
	var out: Array = []
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 12):
		var g := hit["collider"] as Grabbable
		if g != null and g != self and is_instance_valid(g) and g.is_inside_tree() and not g.is_held() and not (g is Clamp) and not (g in out):
			out.append(g)
	return out

## Called a frame after the clamp is let go.
func settle() -> void:
	if is_held() or not is_inside_tree():
		return
	var pieces := gripped_pieces()
	if pieces.is_empty():
		last_status = ""
		return
	for g in pieces:
		Snap._join(self, g)
	last_status = "Clamped %d" % pieces.size()
	Sfx.play_at(&"ratchet", jaw_world(), 0.9, 1.1)
