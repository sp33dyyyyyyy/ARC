class_name WoodRouter
extends Grabbable
## 18 V plunge router with a 6 mm straight bit. Rest the base plate flat on the wood, spin the bit up, and move the
## router about: it routs a groove along the path your hand takes. B / Y sets the depth (3 / 6 / 9 mm). The groove is
## finished when the bit comes out of the wood. Local frame: the base plate's underside is Y = 0, the bit points down.

const DEPTHS := [0.003, 0.006, 0.009]
const BIT_R := 0.00318
const PORT_LOCAL := Vector3(0, 0.13, 0.06)
const SPIN_UP_S := 0.5
const MIN_SPIN := 0.9
const STEP_M := 0.003
const BASE_FEED := 0.12      # m/s at 6 mm deep in softwood

var battery := BatteryPort.new()
var depth_index := 1
var spin := 0.0
var last_status := ""
var _flash_text := ""
var _flash_left := 0.0
var _bit: MeshInstance3D
var _label: Label3D
var _snd: AudioStreamPlayer3D
var _dust: CPUParticles3D
var _piece: Grabbable
var _axis_w := Vector3.DOWN
var _path := PackedVector3Array()
var _preview: MeshInstance3D
var _btn_prev := false
var _limit := 0.1
var _dt_cache := 1.0 / 72.0

func _init() -> void:
	super._init()
	add_to_group("noisy")
	mass = 2.4
	impact_kind = &"tool"
	var orange := ToolModels.material(Color(1.0, 0.48, 0.1), 0.1, 0.5)
	var black := ToolModels.material(Color(0.1, 0.1, 0.11), 0.1, 0.6)
	var steel := ToolModels.material(Color(0.75, 0.77, 0.8), 0.9, 0.3)
	ToolModels.box(self, Vector3(0.13, 0.012, 0.13), Vector3(0, 0.006, 0), ToolModels.material(Color(0.15, 0.15, 0.17), 0.3, 0.6))   # base plate
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.045
	cm.height = 0.13
	body.mesh = cm
	body.material_override = orange
	body.position = Vector3(0, 0.077, 0)
	add_child(body)
	ToolModels.box(self, Vector3(0.03, 0.03, 0.03), Vector3(-0.075, 0.115, 0), black)      # knobs
	ToolModels.box(self, Vector3(0.03, 0.03, 0.03), Vector3(0.075, 0.115, 0), black)
	ToolModels.box(self, Vector3(0.05, 0.03, 0.07), Vector3(0, 0.135, 0.06), ToolModels.material(Color(1.0, 0.8, 0.1)))   # battery
	ToolModels.base_plate(self, Vector3(0.13, 0.012, 0.13), Vector3(0, 0.006, 0))
	ToolModels.collider_box(self, Vector3(0.09, 0.13, 0.09), Vector3(0, 0.077, 0))
	_bit = ToolModels.box(self, Vector3(BIT_R * 2.0, depth_m(), BIT_R * 2.0), Vector3(0, -depth_m() * 0.5, 0), steel)
	_dust = ToolModels.particles(self, Color(0.9, 0.78, 0.55), 40, 0.8, -2.0, 0.7, 0.006)
	_label = ToolModels.status_label(self, Vector3(0, 0.25, 0.0))
	_snd = Sfx.make_loop(self, &"router")

func depth_m() -> float:
	return DEPTHS[depth_index]

func cycle_depth() -> void:
	depth_index = (depth_index + 1) % DEPTHS.size()
	_bit.mesh.size = Vector3(BIT_R * 2.0, depth_m(), BIT_R * 2.0)
	_bit.position = Vector3(0, -depth_m() * 0.5, 0)

func is_routing() -> bool:
	return _piece != null and is_instance_valid(_piece)

func status_text() -> String:
	return _flash_text if _flash_left > 0.0 else last_status

func _entry_local() -> Vector3:
	return Vector3(0, -0.0015, 0)

# a router cuts slowly: pushing harder only makes it lag behind the hand
func _adjust_target(pos: Vector3, basis: Basis, _dt: float) -> Array:
	if not is_routing() or spin < MIN_SPIN:
		return [pos, basis]
	var cur := global_position
	var d := pos - cur
	var along := _axis_w * d.dot(_axis_w)
	var plane_d := d - along
	return [cur + plane_d.limit_length(_limit * _dt_cache) + along, basis]

func _physics_process(dt: float) -> void:
	_dt_cache = dt
	super._physics_process(dt)
	_flash_left = maxf(_flash_left - dt, 0.0)
	var msg := battery.update(self, PORT_LOCAL, dt)
	var trigger := 0.0
	var btn := false
	if is_held():
		var hand := holders[0]
		trigger = hand.trigger_value() if hand.has_method("trigger_value") else 0.0
		btn = hand.has_method("reverse_pressed") and hand.reverse_pressed()
		if btn and not _btn_prev and not is_routing():
			cycle_depth()
	elif is_routing():
		_finish()
	_btn_prev = btn
	var want := trigger > 0.3 and battery.has_power()
	spin = move_toward(spin, 1.0 if want else 0.0, dt / SPIN_UP_S)
	if want:
		battery.drain(dt, trigger * 0.8)
	_bit.rotate_y(spin * 120.0 * dt)
	var engaged := false
	if is_held():
		engaged = route_step(dt)
	_dust.global_position = to_global(Vector3(0, 0.003, 0))
	_dust.emitting = engaged
	Sfx.drive(_snd, spin > 0.05, 0.25 + 0.4 * spin + (0.2 if engaged else 0.0), 0.7 + 0.6 * spin)
	_label.visible = is_held()
	var shown := msg if msg != "" else status_text()
	_label.text = "18 V  %d%%\nDepth %d mm%s" % [battery.percent(), roundi(depth_m() * 1000.0), ("\n" + shown) if shown != "" else ""]

## One routing step. Returns true while the bit is cutting. Finishes the groove when the bit leaves the wood or spins down.
func route_step(_dt: float) -> bool:
	last_status = ""
	if spin < MIN_SPIN:
		if is_routing():
			_finish()
		return false
	var xf := global_transform
	var entry := xf * _entry_local()
	var best: Grabbable = null
	for node in get_tree().get_nodes_in_group("cuttable"):
		var g := node as Grabbable
		if g == null or not is_instance_valid(g) or not g.is_inside_tree() or g.global_position.distance_to(xf.origin) > 3.6:
			continue
		if Cutter.solid_of(g).contains(g.global_transform.affine_inverse() * entry):
			best = g
			break
	if best == null:
		if is_routing():
			_finish()
		return false
	if int(best.get_meta("fastener_count", 0)) > 0:
		last_status = "Pull the nails and screws out first"
		return false
	var solid := Cutter.solid_of(best)
	var axis_w := (-xf.basis.y).normalized()
	var axis_l := (best.global_transform.basis.transposed() * axis_w).normalized()
	var p_l := best.global_transform.affine_inverse() * entry
	var thickness := solid.ray_exit(p_l, axis_l) + solid.ray_exit(p_l, -axis_l)
	if depth_m() > thickness - 0.003:
		last_status = "Too deep for this wood - lower the depth (B)"
		return false
	if _piece != best:
		if is_routing():
			_finish()
		_piece = best
		_axis_w = axis_w
		_path = PackedVector3Array()
		var res := float(MaterialDB.get_material(best.get_meta("material_id", "")).get("cutting_resistance", 0.5))
		_limit = maxf(BASE_FEED * sqrt(0.006 / depth_m()) / (res / 0.45), 0.02)
	if _path.is_empty() or entry.distance_to(_path[_path.size() - 1]) >= STEP_M:
		_path.append(entry)
		_preview = GroovePreview.update(best, _axis_w, _path, BIT_R, _preview)
	last_status = "Routing %d cm" % roundi(_path_length() * 100.0)
	return true

func _path_length() -> float:
	var l := 0.0
	for i in range(1, _path.size()):
		l += _path[i].distance_to(_path[i - 1])
	return l

func _finish() -> void:
	var g := _piece
	var path := _path
	var axis := _axis_w
	var length := _path_length()
	if is_instance_valid(_preview):
		_preview.queue_free()
	_preview = null
	_piece = null
	_path = PackedVector3Array()
	if g == null or not is_instance_valid(g) or path.size() < 2 or length < 0.006:
		return
	var out := Cutter.groove(g, axis, path, BIT_R * 2.0, depth_m())
	if out != null:
		Sfx.play_at(&"click", out.global_position, 0.6, 0.9)
	_flash_text = "Groove routed" if out != null else "Nothing routed"
	_flash_left = 1.5

## How loud it is right now, 0..1 (read by the safety system for hearing muffling).
func noise_now() -> float:
	return spin * 0.8
