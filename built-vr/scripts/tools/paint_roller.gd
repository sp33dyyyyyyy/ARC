class_name PaintRoller
extends Grabbable
## A paint roller. Dip the sleeve in a paint tin to load it, then hold the trigger and roll the sleeve over wood,
## sheet, brick or steel: every piece you roll over gets paint in proportion to the area covered. A load covers
## about a third of a square metre. A freshly dipped, overloaded roller leaves drips running down vertical
## surfaces: roll off the excess on a flat surface first, or dip lightly. Paint stays through cuts.
## Local frame: grip at the origin, the sleeve at -Z (axis along X).

const SLEEVE_LOCAL := Vector3(0, 0, -0.22)
const SLEEVE_R := 0.025
const SLEEVE_W := 0.18
const LOAD_PER_M2 := 3.0           # load used per square metre covered (a full load: 0.33 m2)
const DRIP_ABOVE := 0.8            # a load above this drips on vertical surfaces
const DRIPS_PER_M := 8.0           # at a full load
const DIP_COOLDOWN := 0.8
const CONTACT := 0.004

var load := 0.0
var colour := Color.WHITE
var colour_id := ""
var last_status := ""
var last_coat := 0.0
var _sleeve_mat: StandardMaterial3D
var _label: Label3D
var _prev := Vector3.ZERO
var _prev_valid := false
var _dip_cool := 0.0
var _drip_accum := 0.0

func _init() -> void:
	super._init()
	mass = 0.35
	impact_kind = &"tool"
	var steel := ToolModels.material(Color(0.6, 0.62, 0.66), 0.8, 0.4)
	var grip := ToolModels.material(Color(0.9, 0.5, 0.1), 0.0, 0.7)
	ToolModels.box(self, Vector3(0.026, 0.026, 0.12), Vector3(0, 0, 0.0), grip)
	ToolModels.box(self, Vector3(0.004, 0.004, 0.14), Vector3(0, 0.0, -0.12), steel)
	ToolModels.box(self, Vector3(0.20, 0.004, 0.004), Vector3(0, 0.0, -0.19), steel)
	var sleeve := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = SLEEVE_R
	cm.bottom_radius = SLEEVE_R
	cm.height = SLEEVE_W
	sleeve.mesh = cm
	_sleeve_mat = ToolModels.material(Color(0.85, 0.85, 0.82), 0.0, 1.0)
	sleeve.material_override = _sleeve_mat
	sleeve.rotation_degrees = Vector3(0, 0, 90)
	sleeve.position = SLEEVE_LOCAL
	add_child(sleeve)
	ToolModels.collider_box(self, Vector3(0.03, 0.03, 0.12), Vector3(0, 0, 0.0))
	ToolModels.collider_box(self, Vector3(SLEEVE_W, SLEEVE_R * 2.0, SLEEVE_R * 2.0), SLEEVE_LOCAL)
	_label = ToolModels.status_label(self, Vector3(0, 0.1, -0.1))
	add_to_group("paint_rollers")

func sleeve_world() -> Vector3:
	return to_global(SLEEVE_LOCAL)

func set_load(amount: float, paint_colour: Color, id := "") -> void:
	load = clampf(amount, 0.0, 1.0)
	if load > 0.0:
		colour = paint_colour
		colour_id = id
	_sleeve_mat.albedo_color = Color(0.85, 0.85, 0.82).lerp(colour, clampf(load * 1.5, 0.0, 1.0))

## Dips into any tin the sleeve is in. Returns true if it took paint.
func dip_step(dt: float) -> bool:
	_dip_cool = maxf(_dip_cool - dt, 0.0)
	if _dip_cool > 0.0:
		return false
	var p := sleeve_world()
	for n in get_tree().get_nodes_in_group("paint_tins"):
		var t := n as PaintTin
		if t == null or not is_instance_valid(t) or t.level <= 0.01:
			continue
		var lp := t.to_local(p)
		if Vector2(lp.x, lp.z).length() < PaintTin.RADIUS - 0.015 and lp.y < t.surface_local_y() + SLEEVE_R and lp.y > 0.02:
			if t.dip():
				set_load(1.0, Paint.COLOURS[t.colour_id], t.colour_id)
				_dip_cool = DIP_COOLDOWN
				Sfx.play_at(&"squish", p, 0.4, 1.3)
				last_status = "Loaded: %s" % t.colour_id
				return true
	return false

## The sleeve moved `move` (world) in `dt` seconds with the trigger `pressed`. Paints whatever it is rolling over.
## Returns {piece, coat, dripped}.
func roll_step(move: Vector3, pressed: bool) -> Dictionary:
	var out := {"piece": null, "coat": 0.0, "dripped": 0}
	last_coat = 0.0
	if not pressed:
		return out
	if load <= 0.02:
		last_status = "Dip the roller in a paint tin"
		return out
	var p := sleeve_world()
	var best: Grabbable = null
	var best_sd := INF
	var best_n := Vector3.UP
	var cands: Array = []
	for grp in ["cuttable", "masonry", "connectors"]:
		cands.append_array(get_tree().get_nodes_in_group(grp))
	for node in cands:
		var g := node as Grabbable
		if g == null or not is_instance_valid(g) or not g.is_inside_tree() or g == self:
			continue
		if g.global_position.distance_to(p) > 3.6:
			continue
		var solid := Cutter.solid_of(g)
		var lp := g.to_local(p)
		var sd := solid.sdf(lp)
		if sd < SLEEVE_R + CONTACT and sd > -0.03 and absf(sd) < best_sd:
			best_sd = absf(sd)
			best = g
			best_n = FastenerDriver._surface_normal(solid, lp)
	if best == null:
		last_status = ""
		return out
	var n_world := (best.global_basis * best_n).normalized()
	var tangent := move - n_world * move.dot(n_world)
	var rolled := tangent.length()
	if rolled < 0.0005:
		return out
	var area := rolled * SLEEVE_W
	var used := minf(area, load / LOAD_PER_M2)
	var solid2 := Cutter.solid_of(best)
	var coat := used / Paint.area_of(solid2)
	Paint.apply(best, colour, coat)
	set_load(load - used * LOAD_PER_M2, colour, colour_id)
	out["piece"] = best
	out["coat"] = coat
	last_coat = coat
	last_status = "%s: %d%% coat" % [colour_id.capitalize() if colour_id != "" else "Paint", roundi(Paint.coat_of(best) * 100.0)]
	if load + used * LOAD_PER_M2 > DRIP_ABOVE and absf(n_world.y) < 0.5:
		_drip_accum += rolled * (load + used * LOAD_PER_M2 - DRIP_ABOVE) / (1.0 - DRIP_ABOVE) * DRIPS_PER_M
		while _drip_accum >= 1.0:
			_drip_accum -= 1.0
			PaintDrip.spawn(best, best.to_local(p), best_n, colour)
			out["dripped"] = int(out["dripped"]) + 1
	return out

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	var p := sleeve_world()
	var move := Vector3.ZERO
	if _prev_valid:
		move = p - _prev
	_prev = p
	_prev_valid = true
	if not is_held():
		_label.visible = false
		return
	dip_step(dt)
	var hand := holders[0]
	var pressed: bool = hand.has_method("trigger_value") and hand.trigger_value() > 0.3
	var r := roll_step(move, pressed)
	if r["piece"] != null and hand.has_method("pulse"):
		hand.pulse(0.08, 0.02)
	_label.text = "%s\nLoad %d%%" % [last_status, roundi(load * 100.0)] if last_status != "" else "Load %d%%" % roundi(load * 100.0)
	_label.visible = true
