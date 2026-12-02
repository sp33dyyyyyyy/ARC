class_name CircularSaw
extends Grabbable
## 18 V cordless circular saw. Rest the shoe on the wood with the blade set to the depth you want (B / Y cycles
## 20 / 40 / 65 mm), hold the trigger to spin the blade up, and push it forward along your line. It cuts only
## when the blade is up to speed and you are pushing forwards, slows if you push too fast, and follows the
## groove it starts (it takes a hard sideways pull to tear it out). A cut parts the piece only when the blade
## depth is at least the wood's thickness and the cut began at the edge. Local frame: blade plane is X = 0,
## forward (cutting direction) is -Z, the shoe's underside is Y = 0.

const BLADE_R := 0.095
const DEPTHS := [0.02, 0.04, 0.065]
const PORT_LOCAL := Vector3(-0.07, 0.07, 0.13)
const BASE_FEED := 0.6          # m/s through 40 mm softwood at resistance 0.45
const SPIN_UP_S := 0.4
const MIN_SPIN := 0.9
const MIN_FEED := 0.002
const WEAR_PER_M := 0.024     # blade wear per metre of 40 mm softwood cut (a fifth of what it was)
const KICK_RATIO := 2.4       # feed this many times the limit...
const KICK_AFTER_S := 0.25    # ...for this long and the blade binds and kicks back
const SLOT_WIDTH := 0.0026      # a shallow cut leaves a slot as wide as the blade
const LEAD := 0.04            # how far ahead of the cut the blade may be pushed
const GUIDE := {"clamp_depth": true, "margin": 0.0, "lateral_release_m": 0.06, "tilt_release_deg": 25.0, "lift_release_m": 1.0e9}

var battery := BatteryPort.new()
var blade := BladeWear.new()
var depth_index := -1      # -1 = automatic: the blade sets itself just deeper than the wood is thick (up to 65 mm)
var _auto_depth := 0.04
var _flash_text := ""
var _flash_left := 0.0
var spin := 0.0
var last_status := ""
var _blade_pivot: Node3D
var _label: Label3D
var _snd: AudioStreamPlayer3D
var _cut_snd: AudioStreamPlayer3D       # the wood tearing under the blade, over the motor
var _dust: CPUParticles3D
var _prev_origin := Vector3.ZERO
var _prev_valid := false
var _guide_piece: Grabbable
var _guide_kerf: CutProgress
var _locked_out: Grabbable
var _idle := 0.0
var _depth_btn_prev := false
var _blend := GuideBlend.new()
var _rail_blend := GuideBlend.new()
var _slot_piece: Grabbable          # a shallow cut under way: the blade does not go through, so it makes a slot
var _slot_axis := Vector3.DOWN
var _slot_path := PackedVector3Array()
var _slot_preview: MeshInstance3D
var _rail_exceptions: Array = []
var _cut_line: CutLine
var _line_tick := 0
var slots_cut := 0
var load_ratio := 0.0         # how hard the cut is being pushed against what the blade can take (smoothed; 1 = right at the limit)
var _kick_time := 0.0      # seconds the saw has been forced far too fast through the wood
var _bog_left := 0.0       # seconds the saw has recently been held back by the cut (pushed too fast)

func _init() -> void:
	super._init()
	add_to_group("noisy")
	mass = 2.6
	var steel := ToolModels.material(Color(0.75, 0.77, 0.8), 0.9, 0.3)
	ToolLooks.circular_saw(self)
	ToolModels.base_plate(self, Vector3(0.15, 0.006, 0.27), Vector3(-0.035, 0.003, 0.02))
	ToolModels.collider_box(self, Vector3(0.09, 0.09, 0.15), Vector3(-0.075, 0.06, 0.0))
	ToolModels.collider_box(self, Vector3(0.05, 0.1, 0.14), Vector3(-0.075, 0.12, 0.07))
	_blade_pivot = Node3D.new()
	_blade_pivot.position = Vector3(0, blade_center_y(), 0)
	add_child(_blade_pivot)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = BLADE_R
	cm.bottom_radius = BLADE_R
	cm.height = 0.002
	disc.mesh = cm
	disc.material_override = steel
	disc.rotation_degrees = Vector3(0, 0, 90)
	_blade_pivot.add_child(disc)
	for i in 6:   # dark gullets so the spin is visible
		var m := ToolModels.box(_blade_pivot, Vector3(0.003, 0.016, 0.03), Vector3.ZERO, ToolModels.material(Color(0.2, 0.2, 0.22)))
		var a := i * PI / 3.0
		m.position = Vector3(0, cos(a) * 0.075, sin(a) * 0.075)
		m.rotation.x = -a
	_dust = CPUParticles3D.new()
	_dust.amount = 50
	_dust.lifetime = 0.8
	_dust.emitting = false
	_dust.local_coords = false
	_dust.direction = Vector3(-0.35, 0.5, 0.75)        # the blade throws it out of the back and the side of the guard
	_dust.spread = 45.0
	_dust.initial_velocity_min = 0.3
	_dust.initial_velocity_max = 1.0
	_dust.gravity = Vector3(0, -2.0, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.008, 0.008)
	var dm := ToolModels.material(Color(0.9, 0.75, 0.5))
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = dm
	_dust.mesh = q
	_dust.position = Vector3(0, 0.0, -0.05)
	add_child(_dust)
	_label = Label3D.new()
	_label.pixel_size = 0.0006
	_label.font_size = 40
	_label.outline_size = 10
	_label.modulate = Color(1.0, 0.85, 0.2)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position = Vector3(-0.07, 0.24, 0.04)
	_label.visible = false
	add_child(_label)
	_snd = Sfx.make_loop(self, &"circ")
	_cut_snd = Sfx.make_loop(self, &"saw")

func depth_m() -> float:
	return _auto_depth if depth_index < 0 else DEPTHS[depth_index]

func depth_label() -> String:
	return "Auto" if depth_index < 0 else "%d mm" % roundi(DEPTHS[depth_index] * 1000.0)

## What the label shows: a short "Cut through!" message stays up for a moment after a cut parts.
func status_text() -> String:
	if _flash_left > 0.0:
		return _flash_text
	if _bog_left > 0.0 and is_guided():
		return "Too fast - ease off"
	return last_status

func blade_center_y() -> float:
	return BLADE_R - depth_m()

func cycle_depth() -> void:
	depth_index = (depth_index + 2) % (DEPTHS.size() + 1) - 1   # auto, 20, 40, 65, auto ...
	_blade_pivot.position.y = blade_center_y()

func is_guided() -> bool:
	return _guide_kerf != null and is_instance_valid(_guide_piece)

# The blade's lowest arc, in tool space.
func blade_samples() -> Array:
	var out: Array = []
	for deg in [-50, -35, -20, -10, 0, 10, 20, 35, 50]:
		var a := deg_to_rad(float(deg))
		out.append(Vector3(0, blade_center_y() - BLADE_R * cos(a), BLADE_R * sin(a)))
	return out

# ---------------------------------------------------------------- staying on the line
func _adjust_target(pos: Vector3, basis: Basis, dt: float) -> Array:
	var rail := CutRail.guide(get_tree(), pos, basis)         # a rail beside the shoe draws the saw against it and straight
	var hand := Transform3D(basis, pos)
	var railed: Transform3D = _rail_blend.constrained(Transform3D(rail["basis"], rail["pos"]), hand, dt) if not rail.is_empty() else _rail_blend.unguided(hand, dt)
	pos = railed.origin
	basis = railed.basis
	var raw := Transform3D(basis, pos)
	if not is_guided():
		var f := _blend.unguided(raw, dt)         # just out of a cut: ease from the guided pose to the hand's, no snap
		return [f.origin, f.basis]
	var p := GUIDE.duplicate()
	var lead: float = _guide_kerf.lead_offset
	p["margin"] = (0.0 if is_nan(lead) else lead) + LEAD     # the blade may not get further ahead of the cut than this
	var r := KerfGuide.constrain(_guide_piece.global_transform, _guide_kerf, Transform3D(basis, pos), Vector3(0, blade_center_y(), 0), p)
	if r["released"]:
		_locked_out = _guide_piece
		_guide_piece = null
		_guide_kerf = null
		var f2 := _blend.unguided(raw, dt)
		return [f2.origin, f2.basis]
	var t: Transform3D = _blend.constrained(r["transform"], raw, dt)
	if t.origin.distance_to(pos) > 0.015:
		_bog_left = 0.3
	return [t.origin, t.basis]

func _overlaps(piece: Grabbable) -> bool:
	var solid := Cutter.solid_of(piece)
	var inv := piece.global_transform.affine_inverse()
	var xf := global_transform
	for deg in range(-60, 61, 10):
		var a := deg_to_rad(float(deg))
		var y := blade_center_y() - BLADE_R * cos(a)
		for k in [1.0, 0.7]:
			if solid.contains(inv * (xf * Vector3(0, blade_center_y() - (blade_center_y() - y) * k, BLADE_R * sin(a) * k))):
				return true
	return false

## The line showing where the blade would cut, while the saw is held above the wood and not yet in a cut.
func _update_cut_line() -> void:
	if _cut_line == null:
		_cut_line = CutLine.new()
		add_child(_cut_line)
	_line_tick += 1
	var show := bool(Settings.get_value("cut_line")) and is_held() and not is_guided()
	if not show:
		_cut_line.visible = false
		return
	if _line_tick % 2 != 0:
		return
	_cut_line.show_trace(CutLine.trace(self, to_global(Vector3(0, 0.22, 0)), global_basis.x, -global_basis.z))

# ---------------------------------------------------------------- per frame
func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	for r in get_tree().get_nodes_in_group("cut_rails"):      # the rail is a guide, not an obstacle: the shoe slides along it
		if not (r in _rail_exceptions) and is_instance_valid(r):
			add_collision_exception_with(r)
			_rail_exceptions.append(r)
	var xf := global_transform
	var feed := 0.0
	if _prev_valid:
		feed = (xf.origin - _prev_origin).dot(-xf.basis.z)
	_prev_origin = xf.origin
	_prev_valid = true
	var msg := battery.update(self, PORT_LOCAL, dt)
	var bmsg := blade.update(self, Vector3(0, blade_center_y(), 0), "circular", dt)
	if bmsg != "":
		msg = bmsg
	var trigger := 0.0
	var hand: Node3D = null
	if is_held():
		hand = holders[0]
		trigger = hand.trigger_value() if hand.has_method("trigger_value") else 0.0
		var btn: bool = hand.has_method("reverse_pressed") and hand.reverse_pressed()
		if btn and not _depth_btn_prev:
			cycle_depth()
		_depth_btn_prev = btn
	else:
		_guide_piece = null
		_guide_kerf = null
		_locked_out = null
		_finish_slot()
		_blend.reset()
		_rail_blend.reset()
	_update_cut_line()
	var want := trigger > 0.3 and battery.has_power()
	spin = move_toward(spin, 1.0 if want else 0.0, dt / SPIN_UP_S)
	_blade_pivot.rotate_x(spin * 70.0 * dt)
	if want:
		battery.drain(dt, trigger)
	var r := {"engaged": false, "gained": 0.0, "completed": false}
	if is_held():
		r = cut_step(feed, dt)
		if hand != null and hand.has_method("pulse"):
			if r["completed"]:
				hand.pulse(0.9, 0.12)
			elif spin > 0.5:
				hand.pulse(haptic_amount(load_ratio, blade.sharpness()) if r["gained"] > 0.0 else 0.06, 0.02)
	if r["gained"] <= 0.0:
		load_ratio = lerpf(load_ratio, 0.0, 0.15)
	Sfx.drive(_cut_snd, r["gained"] > 0.0, 0.25 + 0.3 * clampf(load_ratio, 0.0, 1.5), 0.8 + 0.35 * clampf(load_ratio, 0.0, 1.2))
	Sfx.drive(_snd, spin > 0.05, (0.35 + 0.45 * spin) + (0.2 if r["gained"] > 0.0 else 0.0) + 0.2 * clampf(load_ratio, 0.0, 1.0), engine_pitch(spin, load_ratio))
	_dust.initial_velocity_max = 0.6 + 1.6 * clampf(load_ratio, 0.0, 1.5)
	if r["completed"]:
		Sfx.play_at(&"snap", xf.origin, 1.0)
	_dust.emitting = r["gained"] > 0.0
	_label.visible = is_held()
	_flash_left = maxf(_flash_left - dt, 0.0)
	_bog_left = maxf(_bog_left - dt, 0.0)
	var shown := msg if msg != "" else status_text()
	_label.text = "18 V  %d%%\nDepth %s\n%s%s" % [battery.percent(), depth_label(), blade.label(), ("\n" + shown) if shown != "" else ""]

## The motor's pitch: it climbs with the spin and drops when the blade is loaded (pushed hard through wood).
static func engine_pitch(spin_amount: float, load: float) -> float:
	return (0.5 + 0.7 * spin_amount) * (1.0 - 0.28 * clampf(load, 0.0, 1.5))

## How much the grip buzzes while cutting: more the harder the push, and more again with a blunt blade.
static func haptic_amount(load: float, sharpness: float) -> float:
	return clampf(0.06 + 0.3 * clampf(load, 0.0, 1.3) + 0.2 * (1.0 - sharpness), 0.0, 0.8)

## One cutting step: the saw moved `feed_m` forward along its blade plane in `dt` seconds.
## Returns {engaged, gained, completed, pieces}.
func cut_step(feed_m: float, dt: float) -> Dictionary:
	var result := {"engaged": false, "gained": 0.0, "completed": false, "pieces": []}
	last_status = ""
	if _locked_out != null:
		if not is_instance_valid(_locked_out) or not _overlaps(_locked_out):
			_locked_out = null
		else:
			last_status = "Pull the saw clear"
			return result
	if spin < MIN_SPIN:
		_finish_slot()
		if is_guided() and spin < 0.1:
			_guide_piece = null
			_guide_kerf = null
		return result
	var xf := global_transform
	var best: Grabbable = null
	var best_inside := 0
	var best_samples: Array = []
	var forward_world := -xf.basis.z
	for node in get_tree().get_nodes_in_group("cuttable"):
		var g := node as Grabbable
		if g == null or not is_instance_valid(g) or not g.is_inside_tree():
			continue
		if g.global_position.distance_to(xf.origin) > 3.6:
			continue
		var inv := g.global_transform.affine_inverse()
		var solid := Cutter.solid_of(g)
		var samples: Array = []
		for s in blade_samples():
			var lp: Vector3 = inv * (xf * s)
			if solid.contains(lp):
				samples.append(lp)
		if samples.size() > best_inside or (samples.size() == best_inside and samples.size() > 0 and g == _guide_piece):
			best = g
			best_inside = samples.size()
			best_samples = samples
	if best == null and is_guided() and _guide_kerf.depth >= 0.8 * _guide_kerf.extent and _guide_kerf.through:
		var inv_g := _guide_piece.global_transform.affine_inverse()
		var centre_l: Vector3 = inv_g * (xf * Vector3(0, blade_center_y(), 0))
		if centre_l.dot(_guide_kerf.dir) >= _guide_kerf.s0 + _guide_kerf.extent - 0.03:
			_guide_kerf.depth = _guide_kerf.extent       # the blade has come out of the far side: that is a finished cut
			var done_piece := _guide_piece
			var done_kerf := _guide_kerf
			result.engaged = true
			_part(done_piece, done_kerf, result)
			return result
	if best == null:
		_finish_slot()
		_idle += dt
		if _idle > 0.3:
			_guide_piece = null
			_guide_kerf = null
		return result
	_idle = 0.0
	result.engaged = true
	if int(best.get_meta("fastener_count", 0)) > 0:
		last_status = "Pull the nails and screws out first"
		return result
	var xb := best.global_transform
	var n_l := (xb.basis.transposed() * xf.basis.x).normalized()
	var d_l := n_l.dot(xb.affine_inverse() * xf.origin)
	var dir_l := (xb.basis.transposed() * forward_world).normalized()
	var down_l := (xb.basis.transposed() * (-xf.basis.y)).normalized()
	var solid2 := Cutter.solid_of(best)
	var kerf: CutProgress = null
	var kerf_index := -1
	var best_match := 3
	for i in best.kerfs.size():
		var m: int = best.kerfs[i].matches(n_l, d_l)
		if m > 0 and m < best_match and best.kerfs[i].dir.dot(dir_l) > 0.8:
			best_match = m
			kerf = best.kerfs[i]
			kerf_index = i
	var rear: Vector3 = best_samples[0]
	for lp in best_samples:
		if lp.dot(dir_l) < rear.dot(dir_l):
			rear = lp
	var up_dist := solid2.ray_exit(rear, -down_l)
	var down_dist := solid2.ray_exit(rear, down_l)
	var thickness := up_dist + down_dist
	var reach := float(DEPTHS[DEPTHS.size() - 1]) if depth_index < 0 else depth_m()      # in automatic the blade sets itself to the wood, up to its deepest
	if reach < thickness - 0.002:                  # the blade will not go through: this is a slot, not a cut
		return _slot_step(best, thickness, feed_m, dt, result)
	_finish_slot()
	if kerf == null:
		if feed_m < MIN_FEED:
			last_status = "Push the saw forward to cut"
			return result
		if best.kerfs.size() >= 4:
			best.kerfs.remove_at(0)
		var snapped := LineAssist.snap(best, n_l, d_l, down_l)       # cut on the pencil line if one is right there
		if snapped["snapped"]:
			n_l = snapped["n"]
			d_l = snapped["d"]
		kerf = CutProgress.create(solid2, n_l, d_l, dir_l, rear)
		kerf.on_line = snapped["snapped"]
		var lo := INF
		for v in CutProgress.cut_points(solid2, n_l, d_l):
			lo = minf(lo, v.dot(dir_l))
		kerf.back_gap = maxf(kerf.s0 - lo, 0.0)
		kerf.lead_offset = (xb.affine_inverse() * (xf * Vector3(0, blade_center_y(), 0))).dot(dir_l) - kerf.s0
		best.kerfs.append(kerf)
		kerf_index = best.kerfs.size() - 1
	if depth_index < 0 and best.kerfs.size() > 0 and kerf == best.kerfs[best.kerfs.size() - 1] and kerf.depth <= 0.0:
		_auto_depth = clampf(thickness + 0.004, DEPTHS[0], DEPTHS[DEPTHS.size() - 1])   # set itself to the wood as the cut starts
		_blade_pivot.position.y = blade_center_y()
	kerf.through = depth_m() >= thickness - 0.002
	if is_nan(kerf.lead_offset):     # picking up an old groove: stay where the saw is now
		kerf.lead_offset = (xb.affine_inverse() * (xf * Vector3(0, blade_center_y(), 0))).dot(dir_l) - kerf.s0 - kerf.depth
	_guide_piece = best
	_guide_kerf = kerf
	var res := float(MaterialDB.get_material(best.get_meta("material_id", "")).get("cutting_resistance", 0.5))
	var limit := BASE_FEED * (0.04 / maxf(thickness, 0.01)) / (res / 0.45) * blade.sharpness()   # a worn blade needs a slower push
	CutQuality.refresh(best, kerf)
	if kerf.pinched:
		limit *= 0.5                           # the sagging offcut grips the blade: it will not take the same push
		last_status = "The offcut is pinching the blade - support it"
	load_ratio = lerpf(load_ratio, clampf(feed_m / maxf(limit * dt, 0.000001), 0.0, 2.0), 0.25)
	var allowed := minf(maxf(feed_m, 0.0), limit * dt)
	if feed_m > limit * dt * 1.6 and not kerf.pinched:
		last_status = "Too fast - ease off"
	if feed_m > limit * dt * KICK_RATIO:
		_kick_time += dt
		if _kick_time >= KICK_AFTER_S:
			_kick_time = 0.0
			_kickback(best)
			return result
	else:
		_kick_time = maxf(_kick_time - dt, 0.0)
	if allowed > 0.0:
		var before := kerf.depth
		kerf.depth = minf(kerf.depth + allowed, kerf.extent)
		result.gained = kerf.depth - before
		blade.use(result.gained * WEAR_PER_M * (thickness / 0.04) * (res / 0.45))
		kerf.note(result.gained, blade.sharpness(), feed_m / maxf(limit * dt, 0.000001), 0.0)
	if kerf.drawn_depth < 0.0 or kerf.depth - kerf.drawn_depth >= 0.0015 or kerf.is_complete():
		KerfVisual.draw(best, solid2, kerf, kerf_index)
	if last_status == "":
		last_status = "Cutting %d%%%s" % [roundi(100.0 * kerf.depth / maxf(kerf.extent, 0.001)), " on your line" if kerf.on_line else ""]
	if kerf.is_complete():
		_part(best, kerf, result)
	return result

## A cut that stops short of the far side: the blade runs along the wood leaving a slot of its depth. Nothing parts; the
## slot is cut into the board when the blade comes out (or the saw stops), like a router groove.
func _slot_step(best: Grabbable, thickness: float, feed_m: float, dt: float, result: Dictionary) -> Dictionary:
	result.engaged = true
	if _slot_piece != best:
		_finish_slot()
		_slot_piece = best
		_slot_path = PackedVector3Array()
	_slot_axis = -global_basis.y
	var entry := to_global(Vector3(0, -0.0015, 0))
	if _slot_path.is_empty() or entry.distance_to(_slot_path[_slot_path.size() - 1]) >= 0.01:
		if not _slot_path.is_empty():
			result.gained = entry.distance_to(_slot_path[_slot_path.size() - 1])
			blade.use(result.gained * WEAR_PER_M * (depth_m() / 0.04) * 0.5)
		_slot_path.append(entry)
		_slot_preview = GroovePreview.update(best, _slot_axis, _slot_path, SLOT_WIDTH * 0.5, _slot_preview)
	var res := float(MaterialDB.get_material(best.get_meta("material_id", "")).get("cutting_resistance", 0.5))
	var limit := BASE_FEED * (0.04 / maxf(depth_m(), 0.01)) / (res / 0.45) * blade.sharpness()
	if feed_m > limit * dt * 1.6:
		last_status = "Too fast - ease off"
	else:
		last_status = "Cutting a %d mm slot (the blade is set shallower than the %d mm wood)" % [roundi(depth_m() * 1000.0), roundi(thickness * 1000.0)]
	return result

## The blade has come out of the wood: cut the slot it made.
func _finish_slot() -> void:
	var g := _slot_piece
	var path := _slot_path
	var axis := _slot_axis
	if is_instance_valid(_slot_preview):
		_slot_preview.queue_free()
	_slot_preview = null
	_slot_piece = null
	_slot_path = PackedVector3Array()
	if g == null or not is_instance_valid(g) or path.size() < 2:
		return
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i].distance_to(path[i - 1])
	if length < 0.012:
		return
	var out := Cutter.groove(g, axis, path, SLOT_WIDTH, depth_m())
	if out != null:
		Sfx.play_at(&"click", out.global_position, 0.6, 0.8)
		_flash_text = "Slot cut"
		_flash_left = 1.5
		slots_cut += 1

## The blade binds in wood that is being forced: the saw jumps out of the cut and the hand is jolted
## (gloves halve the jolt). Sticks with the piece until the saw is pulled clear.
func _kickback(piece: Grabbable) -> void:
	_guide_piece = null
	_guide_kerf = null
	_locked_out = piece
	var f := Safety.kickback_factor()
	FlightLog.log("circular saw kickback (grip factor %.1f)" % f)
	if is_held() and holders[0].has_method("pulse"):
		holders[0].pulse(1.0 * f, 0.25)
	apply_central_impulse((global_basis.z * 1.0 + global_basis.y * 0.6) * mass * 2.0 * f)
	_flash_text = "KICKBACK! Ease off the push"
	_flash_left = 1.5
	last_status = _flash_text
	Sfx.play_at(&"clang", global_position, 0.9, 0.8)
	if Safety.instance != null:
		Safety.instance.say("Kickback! Push slower; gloves help your grip")

## The cut has gone all the way: part the piece if the blade was deep enough and the cut began at an edge.
func _part(piece: Grabbable, kerf: CutProgress, result: Dictionary) -> void:
	if not kerf.through:
		last_status = "Blade too shallow to cut through - raise the depth (B)"
	elif kerf.back_gap > 0.02:
		last_status = "Start the cut at the edge to part it"
	else:
		var n_world := (piece.global_transform.basis * kerf.n).normalized()
		var p_world := piece.to_global(kerf.n * kerf.d)
		var edge := CutQuality.edge_of(kerf)
		var pieces := Cutter.cut(piece, n_world, p_world, edge)
		if pieces.size() > 0:
			result.completed = true
			result.pieces = pieces
			last_status = "Cut through!"
			_flash_text = "Cut through!\n" + CutQuality.describe(edge)
			_flash_left = 1.5
			_guide_piece = null
			_guide_kerf = null
		else:
			last_status = "Object limit reached - delete something" if ObjectBudget.active() >= ObjectBudget.limit else "The cut did not part the wood"
			piece.kerfs.erase(kerf)

## How loud it is right now, 0..1 (read by the safety system for hearing muffling).
func noise_now() -> float:
	return spin
