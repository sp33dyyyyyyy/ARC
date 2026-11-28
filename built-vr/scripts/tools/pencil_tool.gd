class_name PencilTool
extends Grabbable
## Carpenter's pencil: hold the trigger with the tip on timber to draw a persistent mark.

const TIP := Vector3(0, 0, -0.0885)
const CONTINUE_DISTANCE := 0.05

var _drawing := false
var _last_collider: Grabbable
var _last_point := Vector3.ZERO
var _since_rebuild := 0
var _dirty: Grabbable

func _init() -> void:
	super._init()
	mass = 0.02
	ToolModels.box(self, Vector3(0.009, 0.02, 0.14), Vector3(0, 0, 0.0), ToolModels.material(Color(0.9, 0.2, 0.12), 0.0, 0.5))
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.height = 0.0185
	cm.top_radius = 0.0
	cm.bottom_radius = 0.0045
	cone.mesh = cm
	cone.material_override = ToolModels.material(Color(0.82, 0.65, 0.42))
	cone.rotation_degrees = Vector3(-90, 0, 0)
	cone.position = Vector3(0, 0, -0.07925)
	add_child(cone)
	ToolModels.collider_box(self, Vector3(0.012, 0.022, 0.17), Vector3(0, 0, -0.01))

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if not is_held():
		mark_step(false)
		return
	var h := holders[0]
	var pressed: bool = h.has_method("trigger_value") and h.trigger_value() > 0.5
	if mark_step(pressed) and h.has_method("pulse") and _since_rebuild == 0:
		h.pulse(0.12, 0.02)

## Draws a point if pressed and the tip touches timber. Returns true when a mark was made.
func mark_step(pressed: bool) -> bool:
	if not pressed:
		if _drawing and _dirty != null and is_instance_valid(_dirty):
			Marks.rebuild(_dirty)
		_drawing = false
		_dirty = null
		return false
	var xf := global_transform
	var tip := xf * TIP
	var back := xf * (TIP + Vector3(0, 0, 0.01))
	var ahead := xf * (TIP + Vector3(0, 0, -0.004))
	var q := PhysicsRayQueryParameters3D.create(back, ahead, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not (hit["collider"] is Grabbable) or not (hit["collider"] as Grabbable).is_in_group("cuttable"):
		_drawing = false
		return false
	var g: Grabbable = hit["collider"]
	var p := g.to_local(hit["position"])
	var new_stroke := not _drawing or g != _last_collider or p.distance_to(_last_point) > CONTINUE_DISTANCE
	Marks.add_point(g, p, new_stroke)
	_since_rebuild += 1
	if new_stroke or _since_rebuild >= 3:
		Marks.rebuild(g)
		_since_rebuild = 0
	_dirty = g
	_drawing = true
	_last_collider = g
	_last_point = p
	return true
