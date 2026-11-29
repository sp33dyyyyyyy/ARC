class_name HandPlane
extends Grabbable
## Bench plane (Poly Haven "Hand Plane No4"). Hold the trigger with the sole flat on timber and push it forward along the
## wood: every few centimetres it takes a thin shaving off the face (about 0.8 mm), so the piece gets thinner, smoother
## and paler. Local frame: the sole's underside is Y = 0, the knob at the front (-Z), the handle at the back.

const SHAVE_M := 0.0008
const PASS_M := 0.07          # how far you push for each shaving
const SMOOTH_PER_SHAVE := 0.34
const MIN_THICKNESS := 0.004

var last_status := ""
var _travel := 0.0
var _prev := Vector3.ZERO
var _prev_valid := false
var _shavings: CPUParticles3D
var _label: Label3D

func _init() -> void:
	super._init()
	mass = 1.6
	impact_kind = &"tool"
	var model := ToolModels.load_model("res://assets/models/hand_plane_no4/hand_plane_no4.gltf", Vector3(0, -90, 0), Vector3.ONE, Vector3(0, 0, -0.02))
	if model != null:
		add_child(model)
	else:
		ToolModels.box(self, Vector3(0.084, 0.06, 0.33), Vector3(0, 0.03, 0), ToolModels.material(Color(0.5, 0.5, 0.52), 0.8, 0.4))
	ToolModels.base_plate(self, Vector3(0.084, 0.012, 0.33), Vector3(0, 0.006, 0), 0.02)
	ToolModels.collider_box(self, Vector3(0.05, 0.1, 0.2), Vector3(0, 0.07, 0.02))
	_shavings = ToolModels.particles(self, Color(0.95, 0.85, 0.6), 24, 1.0, -3.0, 0.8, 0.008)
	_label = ToolModels.status_label(self, Vector3(0, 0.3, 0))

## The piece the sole is lying on, or null.
func piece_under() -> Grabbable:
	for depth in [0.002, 0.006]:
		var p := to_global(Vector3(0, -depth, 0))
		for n in get_tree().get_nodes_in_group("cuttable"):
			var g := n as Grabbable
			if g == null or not is_instance_valid(g) or not g.is_inside_tree() or g.global_position.distance_to(p) > 3.6:
				continue
			if Cutter.solid_of(g).contains(g.to_local(p)):
				return g
	return null

## Pushes the plane `forward_m` along the wood. Returns the new piece if a shaving was taken, else null.
func plane_step(forward_m: float) -> Grabbable:
	var g := piece_under()
	if g == null:
		_travel = 0.0
		return null
	if int(g.get_meta("fastener_count", 0)) > 0:
		last_status = "Pull the nails and screws out first"
		return null
	if forward_m <= 0.0:
		return null
	_travel += forward_m
	if _travel < PASS_M:
		return null
	_travel = 0.0
	var smooth := Sanding.smoothness(g)
	var n_w := global_basis.y.normalized()
	var p_w := global_position - n_w * SHAVE_M
	var out := Cutter.shave(g, n_w, p_w)
	if out == null:
		last_status = "Nothing to take off"
		return null
	Sanding.set_smoothness(out, smooth + SMOOTH_PER_SHAVE)
	last_status = "Planed: %d%% smooth" % roundi(Sanding.smoothness(out) * 100.0)
	Sfx.play_at(&"scrape", global_position, 0.7, randf_range(1.2, 1.5))
	_shavings.global_position = global_position
	_shavings.restart()
	_shavings.emitting = true
	return out

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	var fwd := 0.0
	if _prev_valid:
		fwd = (global_position - _prev).dot(-global_basis.z)
	_prev = global_position
	_prev_valid = true
	if not is_held():
		_label.visible = false
		_travel = 0.0
		return
	var hand := holders[0]
	var trig: float = hand.trigger_value() if hand.has_method("trigger_value") else 0.0
	_label.visible = true
	_label.text = last_status if last_status != "" else "Trigger and push along the wood"
	if trig > 0.5:
		var out := plane_step(fwd)
		if out != null and hand.has_method("pulse"):
			hand.pulse(0.3, 0.04)
	else:
		_travel = 0.0
