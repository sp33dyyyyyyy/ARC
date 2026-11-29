class_name Jigsaw
extends Grabbable
## 18 V cordless jigsaw for curved cuts. Set the shoe flat on the wood with the blade at your line, pull the trigger
## to bring the blade up to speed, and steer it along the line by turning the saw: it only cuts forwards and can't
## skate sideways. A cut parts the wood when you take it from one edge to another, or all the way round a shape.
## Local frame: the shoe's underside is Y = 0, forward (the teeth) is -Z, the blade hangs below the shoe.

const BLADE_LEN := 0.12           # blade below the shoe (max wood thickness: a 4x2 on edge is 97 mm)
const BLADE_Z := -0.085
const PORT_LOCAL := Vector3(0.0, 0.085, 0.11)
const SPIN_UP_S := 0.35
const MIN_SPIN := 0.9
const JIG_FEED := 0.6              # m/s a worn blade can be pushed (a new blade is not limited)
const WEAR_PER_M := 0.25          # blade wear per metre of 40 mm wood cut
const STEP_M := 0.004             # a path point is added each time the blade has moved this far
const TEAR_OUT_M := 0.15          # a hand this far to the side of the saw tears the blade out of the cut
const MAX_TILT_DEG := 20.0
const MIN_LOOP_M := 0.12
const LOOP_CLOSE_M := 0.012

var battery := BatteryPort.new()
var blade := BladeWear.new()
var spin := 0.0
var last_status := ""
var _flash_text := ""
var _flash_left := 0.0
var _blade: Node3D
var _label: Label3D
var _snd: AudioStreamPlayer3D
var _dust: CPUParticles3D
var _prev_origin := Vector3.ZERO
var _prev_valid := false
var _t := 0.0
# the cut being made
var _piece: Grabbable
var _axis_w := Vector3.DOWN
var _path := PackedVector3Array()
var _path_len := 0.0
var _groove: MeshInstance3D
var _locked_out: Grabbable   # a piece the blade was torn out of: no cutting there until the blade is clear

func _init() -> void:
	super._init()
	add_to_group("noisy")
	mass = 2.0
	impact_kind = &"tool"
	var orange := ToolModels.material(Color(1.0, 0.48, 0.1), 0.1, 0.5)
	var black := ToolModels.material(Color(0.1, 0.1, 0.11), 0.1, 0.6)
	var steel := ToolModels.material(Color(0.75, 0.77, 0.8), 0.9, 0.3)
	ToolModels.box(self, Vector3(0.09, 0.006, 0.2), Vector3(0, 0.003, 0.0), steel)                       # shoe
	ToolModels.box(self, Vector3(0.07, 0.07, 0.17), Vector3(0, 0.041, 0.0), orange)                       # motor housing
	ToolModels.box(self, Vector3(0.045, 0.04, 0.05), Vector3(0, 0.075, -0.06), orange)                    # head
	ToolModels.box(self, Vector3(0.04, 0.05, 0.2), Vector3(0, 0.118, 0.03), black)                        # top handle
	ToolModels.box(self, Vector3(0.04, 0.09, 0.035), Vector3(0, 0.075, 0.115), black)                     # rear grip
	ToolModels.box(self, Vector3(0.055, 0.045, 0.075), Vector3(0, 0.067, 0.115), ToolModels.material(Color(1.0, 0.8, 0.1)))   # battery
	ToolModels.base_plate(self, Vector3(0.09, 0.006, 0.2), Vector3(0, 0.003, 0.0))
	ToolModels.collider_box(self, Vector3(0.07, 0.07, 0.17), Vector3(0, 0.041, 0.0))
	ToolModels.collider_box(self, Vector3(0.04, 0.09, 0.2), Vector3(0, 0.12, 0.03))
	_blade = Node3D.new()
	add_child(_blade)
	ToolModels.box(_blade, Vector3(0.0012, BLADE_LEN, 0.012), Vector3(0, -BLADE_LEN * 0.5 + 0.01, BLADE_Z), steel)
	for i in 8:   # a few dark teeth along the front edge
		ToolModels.box(_blade, Vector3(0.0016, 0.004, 0.004), Vector3(0, -0.075 + i * 0.009, BLADE_Z - 0.0075), black)
	_dust = CPUParticles3D.new()
	_dust.amount = 40
	_dust.lifetime = 0.7
	_dust.emitting = false
	_dust.local_coords = false
	_dust.direction = Vector3(0, 1, 0)
	_dust.spread = 80.0
	_dust.initial_velocity_min = 0.2
	_dust.initial_velocity_max = 0.7
	_dust.gravity = Vector3(0, -2.0, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.007, 0.007)
	var dm := ToolModels.material(Color(0.9, 0.75, 0.5))
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = dm
	_dust.mesh = q
	_dust.position = Vector3(0, 0.002, BLADE_Z - 0.01)
	add_child(_dust)
	_label = Label3D.new()
	_label.pixel_size = 0.0006
	_label.font_size = 40
	_label.outline_size = 10
	_label.modulate = Color(1.0, 0.6, 0.15)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position = Vector3(0, 0.24, 0.0)
	_label.visible = false
	add_child(_label)
	_snd = Sfx.make_loop(self, &"jig")

func status_text() -> String:
	return _flash_text if _flash_left > 0.0 else last_status

func is_cutting() -> bool:
	return _piece != null and is_instance_valid(_piece)

func path_length() -> float:
	return _path_len

# The point under the shoe where the blade enters the wood, in tool space.
func _entry_local() -> Vector3:
	return Vector3(0, -0.005, BLADE_Z)

# ---------------------------------------------------------------- holding: the saw can't skate sideways
## You cut as fast as you move it. The blade only goes forward along its heading (so you steer by turning the saw);
## a push to the side is mostly ignored, and a hard pull to the side tears the blade out of the cut.
func _adjust_target(pos: Vector3, basis: Basis, _dt: float) -> Array:
	if not is_cutting() or spin < MIN_SPIN:
		return [pos, basis]
	var cur := global_position
	var d := pos - cur
	var along_axis := _axis_w * d.dot(_axis_w)
	var plane_d := d - along_axis
	var heading := -global_basis.z
	heading = (heading - _axis_w * heading.dot(_axis_w)).normalized()
	var f := plane_d.dot(heading)
	var lateral := plane_d - heading * f
	if lateral.length() > TEAR_OUT_M:
		_locked_out = _piece
		_abort("Torn out of the cut")      # a hard sideways pull rips the blade out
		return [pos, basis]
	lateral = lateral.limit_length(0.35 * absf(f) + 0.002)
	return [cur + heading * f + lateral + along_axis, basis]

# ---------------------------------------------------------------- per frame
func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	_t += dt
	var xf := global_transform
	var feed := 0.0
	if _prev_valid:
		feed = (xf.origin - _prev_origin).dot(-xf.basis.z)
	_prev_origin = xf.origin
	_prev_valid = true
	var msg := battery.update(self, PORT_LOCAL, dt)
	var bmsg := blade.update(self, Vector3(0, -0.04, BLADE_Z), "jigsaw", dt)
	if bmsg != "":
		msg = bmsg
	var trigger := 0.0
	var hand: Node3D = null
	if is_held():
		hand = holders[0]
		trigger = hand.trigger_value() if hand.has_method("trigger_value") else 0.0
	elif is_cutting():
		_abort("")
	var want := trigger > 0.3 and battery.has_power()
	spin = move_toward(spin, 1.0 if want else 0.0, dt / SPIN_UP_S)
	if want:
		battery.drain(dt, trigger)
	_blade.position.y = sin(_t * 190.0) * 0.006 * spin
	var r := {"engaged": false, "completed": false, "pieces": []}
	if is_held():
		r = cut_step(feed, dt)
		if hand != null and hand.has_method("pulse"):
			if r["completed"]:
				hand.pulse(0.9, 0.12)
			elif spin > 0.5:
				hand.pulse(0.06 + (0.2 if r["engaged"] else 0.0), 0.02)
	_dust.emitting = r["engaged"] and absf(feed) > 0.0005
	Sfx.drive(_snd, spin > 0.05, 0.3 + 0.35 * spin + (0.25 if r["engaged"] else 0.0), 0.7 + 0.5 * spin)
	if r["completed"]:
		Sfx.play_at(&"snap", xf.origin, 1.0)
	_flash_left = maxf(_flash_left - dt, 0.0)
	_label.visible = is_held()
	var shown := msg if msg != "" else status_text()
	_label.text = "18 V  %d%%\n%s%s" % [battery.percent(), blade.label(), ("\n" + shown) if shown != "" else ""]

## One cutting step: moves the cut along if the blade is in wood, finishes it if the blade has left the wood.
## Returns {engaged, completed, pieces}.
func cut_step(feed_m: float, dt: float) -> Dictionary:
	var result := {"engaged": false, "completed": false, "pieces": []}
	last_status = ""
	if spin < MIN_SPIN:
		if is_cutting():
			_abort("")
		return result
	var xf := global_transform
	var entry := xf * _entry_local()
	var best: Grabbable = null
	# the blade is judged to be in the wood if a point just under the shoe, or one a little deeper (the saw is not
	# pressed hard onto the wood), is inside a piece
	for probe in [_entry_local(), Vector3(0, -0.012, BLADE_Z)]:
		var pw: Vector3 = xf * probe
		for node in get_tree().get_nodes_in_group("cuttable"):
			var g := node as Grabbable
			if g == null or not is_instance_valid(g) or not g.is_inside_tree():
				continue
			if g.global_position.distance_to(xf.origin) > 3.6:
				continue
			if Cutter.solid_of(g).contains(g.global_transform.affine_inverse() * pw):
				best = g
				entry = pw
				break
		if best != null:
			break
	if best == null:
		_locked_out = null
		if is_cutting():
			return _finish(false)
		return result
	if best == _locked_out:
		last_status = "Pull the saw clear of the wood"
		return result
	if int(best.get_meta("fastener_count", 0)) > 0:
		last_status = "Pull the nails and screws out first"
		return result
	var solid := Cutter.solid_of(best)
	var xb := best.global_transform
	var axis_w := (-xf.basis.y).normalized()
	var axis_l := (xb.basis.transposed() * axis_w).normalized()
	var p_l := xb.affine_inverse() * entry
	var thickness := solid.ray_exit(p_l, axis_l) + solid.ray_exit(p_l, -axis_l)
	if thickness > BLADE_LEN - 0.002:
		last_status = "Blade too short for %d mm wood" % roundi(thickness * 1000.0)
		return result
	result.engaged = true
	if _piece != best:
		if is_cutting():
			_abort("")
		_begin(best, axis_w, thickness)
	var tilt := rad_to_deg(acos(clampf(axis_w.dot(_axis_w), -1.0, 1.0)))
	if tilt > MAX_TILT_DEG:
		_locked_out = best
		_abort("Keep the saw square to the wood")
		return result
	if blade.wear > 0.15 and feed_m > JIG_FEED * blade.sharpness() * dt:
		last_status = "Dull blade - ease off, or swap it"      # a worn blade bogs down: the cut does not move on
		return result
	if _path.is_empty() or entry.distance_to(_path[_path.size() - 1]) >= STEP_M:
		if not _path.is_empty():
			_path_len += entry.distance_to(_path[_path.size() - 1])
			blade.use(entry.distance_to(_path[_path.size() - 1]) * WEAR_PER_M * (thickness / 0.04))
		_path.append(entry)
		_update_groove(best)
	if _path_len > MIN_LOOP_M and _path.size() > 12 and entry.distance_to(_path[0]) < LOOP_CLOSE_M:
		return _finish(true)
	last_status = "Cutting - %d cm, take it to an edge or all the way round" % roundi(_path_len * 100.0)
	return result

func _begin(g: Grabbable, axis_w: Vector3, _thickness: float) -> void:
	_piece = g
	_axis_w = axis_w
	_path = PackedVector3Array()
	_path_len = 0.0

func _finish(closed: bool) -> Dictionary:
	var result := {"engaged": false, "completed": false, "pieces": []}
	var g := _piece
	var path := _path
	var axis := _axis_w
	_clear()
	if g == null or not is_instance_valid(g) or path.size() < 3:
		return result
	var pieces := Cutter.cut_path(g, axis, path, closed)
	if pieces.size() >= 2:
		result.completed = true
		result.pieces = pieces
		_flash("Cut through!")
	else:
		_flash("The cut did not part the wood - run it edge to edge or all the way round")
	return result

func _abort(reason: String) -> void:
	_clear()
	if reason != "":
		_flash(reason)

func _flash(text: String) -> void:
	_flash_text = text
	_flash_left = 1.5 if text == "Cut through!" else 2.5

func _clear() -> void:
	if is_instance_valid(_groove):
		_groove.queue_free()
	_groove = null
	_piece = null
	_path = PackedVector3Array()
	_path_len = 0.0

# A dark ribbon on the wood's top face shows the line cut so far (the kerf itself is inside the wood).
func _update_groove(g: Grabbable) -> void:
	if _groove == null or not is_instance_valid(_groove):
		_groove = MeshInstance3D.new()
		var m := ToolModels.material(Color(0.12, 0.08, 0.05))
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_groove.material_override = m
		g.add_child(_groove)
	var solid := Cutter.solid_of(g)
	var inv := g.global_transform.affine_inverse()
	var axis_l := (g.global_transform.basis.transposed() * _axis_w).normalized()
	var top: Array = []
	for p in _path:
		var pl: Vector3 = inv * p
		top.append(pl - axis_l * (solid.ray_exit(pl, -axis_l) - 0.0006))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, top.size()):
		var a: Vector3 = top[i - 1]
		var b: Vector3 = top[i]
		var side := axis_l.cross((b - a).normalized()) * 0.0015
		st.add_vertex(a - side)
		st.add_vertex(a + side)
		st.add_vertex(b + side)
		st.add_vertex(a - side)
		st.add_vertex(b + side)
		st.add_vertex(b - side)
	_groove.mesh = st.commit()

## How loud it is right now, 0..1 (read by the safety system for hearing muffling).
func noise_now() -> float:
	return spin * 0.8
