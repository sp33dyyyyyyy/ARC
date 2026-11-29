class_name PencilTool
extends Grabbable
## Carpenter's pencil: hold the trigger with the tip on timber to draw a persistent mark.
## The collision box ends exactly at the tip, so the tip rests on the wood instead of hovering.

const TIP := Vector3(0, 0, -0.088)
const LENGTH := 0.176
const CONTINUE_DISTANCE := 0.05
const REACH_BEHIND := 0.012   # ray starts this far up the pencil
const REACH_AHEAD := 0.008    # and reaches this far past the tip

var _drawing := false
var _scratch_from := Vector3.ZERO
var _last_collider: Grabbable
var _last_point := Vector3.ZERO
var _since_rebuild := 0
var _dirty: Grabbable

func _init() -> void:
	super._init()
	mass = 0.02
	# CC0 model (Squareish Design), scaled from 110 mm to a 176 mm carpenter's pencil; +Y tip -> -Z
	var model := ToolModels.load_model("res://assets/models/low_poly_tools/pencil02.gltf",
		Vector3(-90, 0, 0), Vector3(1.6, 1.6, 1.6), Vector3(0, 0, 0.0752))
	if model != null:
		add_child(model)
	else:
		ToolModels.box(self, Vector3(0.009, 0.02, LENGTH), Vector3.ZERO, ToolModels.material(Color(0.9, 0.2, 0.12), 0.0, 0.5))
	ToolModels.collider_box(self, Vector3(0.014, 0.022, LENGTH), Vector3.ZERO)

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
	var back := xf * (TIP + Vector3(0, 0, REACH_BEHIND))
	var ahead := xf * (TIP + Vector3(0, 0, -REACH_AHEAD))
	var q := PhysicsRayQueryParameters3D.create(back, ahead, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not (hit["collider"] is Grabbable) or not (hit["collider"] as Grabbable).is_in_group("cuttable"):
		_drawing = false
		return false
	var g: Grabbable = hit["collider"]
	var p := g.to_local(hit["position"])
	var new_stroke := not _drawing or g != _last_collider or p.distance_to(_last_point) > CONTINUE_DISTANCE
	if new_stroke or p.distance_to(_scratch_from) > 0.06:
		Sfx.play_at(&"scrape", hit["position"], 0.12, randf_range(1.5, 1.9))     # a quiet scratch every few centimetres
		_scratch_from = p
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
