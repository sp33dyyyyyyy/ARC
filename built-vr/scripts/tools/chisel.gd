class_name Chisel
extends Grabbable
## A bench chisel for clearing the waste between two saw cuts (half-laps, rebates, notches). Local frame: the handle at
## the origin, the blade running away along -Z with its flat face down (-Y) and the cutting edge at the tip.
## Lay the flat face on the wood with the edge just in, HOLD THE TRIGGER and push forward along the blade: the wood in
## front of the edge, down to the flat face, comes away over the width of the chisel. One stroke takes at most 6 mm
## off, so go over it again to go deeper. B / Y changes the width (6, 12, 19, 25 mm).

const TIP := Vector3(0, -0.0025, -0.24)
const WIDTHS := [0.006, 0.012, 0.019, 0.025]
const MAX_PASS := 0.006           # the most one stroke can take off
const STEP := 0.008
const MIN_STROKE := 0.012
const SEAT := 0.0012              # the edge is "in the wood" when this much further along the blade's push is still inside it

var width_index := 2
var last_status := ""
var strokes := 0
var _piece: Grabbable
var _axis := Vector3.DOWN
var _path := PackedVector3Array()
var _preview: MeshInstance3D
var _btn_prev := false
var _label: Label3D
var _snd_cool := 0.0

func _init() -> void:
	super._init()
	mass = 0.28
	smooth_hold = false
	impact_kind = &"tool"
	ToolLooks.chisel(self)
	ToolModels.collider_box(self, Vector3(0.034, 0.034, 0.12), Vector3(0, 0, 0.055))
	ToolModels.collider_box(self, Vector3(0.026, 0.006, 0.2), Vector3(0, 0, -0.14))
	_label = ToolModels.status_label(self, Vector3(0, 0.1, -0.05))

func width_m() -> float:
	return WIDTHS[width_index]

func cycle_width() -> void:
	width_index = (width_index + 1) % WIDTHS.size()

func tip_world() -> Vector3:
	return to_global(TIP)

func is_paring() -> bool:
	return _piece != null and is_instance_valid(_piece)

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	_snd_cool = maxf(_snd_cool - dt, 0.0)
	var trigger := 0.0
	if is_held():
		var hand := holders[0]
		trigger = hand.trigger_value() if hand.has_method("trigger_value") else 0.0
		var btn: bool = hand.has_method("reverse_pressed") and hand.reverse_pressed()
		if btn and not _btn_prev and not is_paring():
			cycle_width()
		_btn_prev = btn
	elif is_paring():
		_finish()
	var engaged := false
	if is_held():
		engaged = pare_step(trigger > 0.6)
		if engaged and not holders.is_empty() and holders[0].has_method("pulse"):
			holders[0].pulse(0.12, 0.02)
	_label.visible = is_held()
	_label.text = "Chisel %d mm%s" % [roundi(width_m() * 1000.0), ("\n" + last_status) if last_status != "" else ""]

## One step. With the trigger down and the edge in the wood, the path of the edge is recorded; letting go of the trigger
## or lifting out ends the stroke and takes the wood off. Returns true while paring.
func pare_step(trigger_down: bool) -> bool:
	last_status = ""
	if not trigger_down:
		if is_paring():
			_finish()
		return false
	var edge := tip_world()
	var axis := -global_basis.y
	var best: Grabbable = null
	for node in get_tree().get_nodes_in_group("cuttable"):
		var g := node as Grabbable
		if g == null or not is_instance_valid(g) or not g.is_inside_tree() or g.global_position.distance_to(edge) > 3.0:
			continue
		if Cutter.solid_of(g).contains(g.global_transform.affine_inverse() * (edge + axis * SEAT)):
			best = g
			break
	if best == null:
		if is_paring():
			_finish()
		last_status = "Edge into the wood, flat face down"
		return false
	if int(best.get_meta("fastener_count", 0)) > 0:
		last_status = "Pull the nails and screws out first"
		return false
	if _piece != best:
		if is_paring():
			_finish()
		_piece = best
		_path = PackedVector3Array()
	_axis = axis
	if _path.is_empty() or edge.distance_to(_path[_path.size() - 1]) >= STEP:
		_path.append(edge)
		_preview = GroovePreview.update(best, _axis, _path, width_m() * 0.5, _preview)
		if _snd_cool <= 0.0:
			Sfx.play_at(&"scrape", edge, 0.3, randf_range(1.1, 1.4))
			_snd_cool = 0.25
	last_status = "Paring %d cm" % roundi(_stroke_length() * 100.0)
	return true

func _stroke_length() -> float:
	var l := 0.0
	for i in range(1, _path.size()):
		l += _path[i].distance_to(_path[i - 1])
	return l

## How far below the top of the piece the wood already is along the path (the floor of what has been cut so far).
static func surface_depth(g: Grabbable, axis_world: Vector3, path_world: PackedVector3Array) -> Dictionary:
	var solid := Cutter.solid_of(g)
	var inv := g.global_transform.affine_inverse()
	var axis_l := (g.global_transform.basis.transposed() * axis_world).normalized()
	var top := INF
	var bottom := -INF
	for v in solid.vertices():
		top = minf(top, v.dot(axis_l))
		bottom = maxf(bottom, v.dot(axis_l))
	var surf := 0.0
	var edge_depth := 0.0
	for p in path_world:
		var pl: Vector3 = inv * p
		var at_top := pl - axis_l * (pl.dot(axis_l) - top)
		var d := 0.0
		while d < bottom - top and not solid.contains(at_top + axis_l * (d + 0.0005)):
			d += 0.0005
		surf = maxf(surf, d)
		edge_depth += pl.dot(axis_l) - top
	edge_depth /= float(maxi(path_world.size(), 1))
	return {"surface": surf, "edge": edge_depth, "thickness": bottom - top}

func _finish() -> void:
	var g := _piece
	var path := _path
	var axis := _axis
	if is_instance_valid(_preview):
		_preview.queue_free()
	_preview = null
	_piece = null
	_path = PackedVector3Array()
	if g == null or not is_instance_valid(g) or path.size() < 2:
		return
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i].distance_to(path[i - 1])
	if length < MIN_STROKE:
		return
	var d := surface_depth(g, axis, path)
	var surf: float = d["surface"]
	var floor_depth := minf(float(d["edge"]), surf + MAX_PASS)
	floor_depth = minf(floor_depth, float(d["thickness"]) - 0.002)
	if floor_depth < surf + 0.0008:
		last_status = "Press the chisel down into the wood"
		return
	var out := Cutter.groove(g, axis, path, width_m(), floor_depth)
	if out != null:
		strokes += 1
		Sfx.play_at(&"click", out.global_position, 0.5, 1.2)
		last_status = "Pared %d mm" % roundi((floor_depth - surf) * 1000.0)
