class_name Chainsaw
extends Grabbable
## 36 V cordless chainsaw (CC0 model by Loafbrr). Cuts wood much faster than any other saw and fells trees.
## Hold the trigger until the chain is up to speed, put the bar into the wood and push the saw through it in the plane of
## the bar (down through a log, or sideways through a trunk). It follows the cut it starts like the other saws, and slows
## in thick wood. The bar is 40 cm long, but the body stops against the wood, so it cuts through wood up to about 30 cm across.
## Local frame: the bar points toward -Z with its flat sides facing +-X; the grip is at the origin.

const BAR_Y := -0.144
const BAR_Z0 := -0.17
const BAR_Z1 := -0.455
const BAR_REACH := 0.30        # widest wood the bar can cut through (along the bar)
const PORT_LOCAL := Vector3(0.0, -0.1, 0.1)
const AREA_RATE := 0.075       # m^2 of cut face per second in softwood (the circular saw manages about 0.024)
const SPIN_UP_S := 0.6
const MIN_SPIN := 0.9
const MIN_FEED := 0.003
const LEAD := 0.05
const GUIDE := {"clamp_depth": true, "margin": 0.0, "lateral_release_m": 0.07, "tilt_release_deg": 25.0, "lift_release_m": 1.0e9}

var battery := BatteryPort.new()
var spin := 0.0
var last_status := ""
var _flash_text := ""
var _flash_left := 0.0
var _bog_left := 0.0
var _label: Label3D
var _snd: AudioStreamPlayer3D
var _dust: CPUParticles3D
var _chain: MeshInstance3D
var _chain_mat: StandardMaterial3D
var _prev_origin := Vector3.ZERO
var _prev_valid := false
var _guide_piece: Grabbable
var _guide_kerf: CutProgress
var _locked_out: Grabbable
var _idle := 0.0
var _move := Vector3.ZERO     # how far the saw moved this physics step (world)

func _init() -> void:
	super._init()
	mass = 4.5
	impact_kind = &"tool"
	var model := ToolModels.load_model("res://assets/models/chainsaw/chainsaw.gltf", Vector3(0, 90, 0), Vector3(0.4, 0.4, 0.4), Vector3(-0.036, -0.152, 0.02))
	if model != null:
		add_child(model)
	else:
		ToolModels.box(self, Vector3(0.1, 0.2, 0.3), Vector3(-0.036, -0.085, -0.01), ToolModels.material(Color(1.0, 0.4, 0.1)))
		ToolModels.box(self, Vector3(0.012, 0.06, 0.3), Vector3(0, BAR_Y, -0.31), ToolModels.material(Color(0.5, 0.5, 0.55), 0.8, 0.4))
	ToolModels.collider_box(self, Vector3(0.19, 0.22, 0.30), Vector3(-0.036, -0.085, -0.01))
	_make_chain()
	_dust = ToolModels.particles(self, Color(0.92, 0.8, 0.55), 70, 2.0, -4.0, 0.9, 0.012)
	_dust.position = Vector3(0, BAR_Y, BAR_Z0 - 0.1)
	_label = ToolModels.status_label(self, Vector3(0, 0.22, 0.0))
	_snd = Sfx.make_loop(self, &"chain")

# A moving striped band over the bar's edge shows the chain running.
func _make_chain() -> void:
	var img := Image.create(32, 4, false, Image.FORMAT_RGB8)
	for x in 32:
		var v := 0.12 if (x % 8) < 4 else 0.75
		for y in 4:
			img.set_pixel(x, y, Color(v, v, v * 1.05))
	_chain_mat = StandardMaterial3D.new()
	_chain_mat.albedo_texture = ImageTexture.create_from_image(img)
	_chain_mat.uv1_scale = Vector3(14.0, 1.0, 1.0)
	_chain_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_chain_mat.metallic = 0.6
	_chain_mat.roughness = 0.5
	_chain = ToolModels.box(self, Vector3(0.018, 0.066, BAR_Z0 - BAR_Z1), Vector3(0, BAR_Y, (BAR_Z0 + BAR_Z1) * 0.5), _chain_mat)
	_chain.scale = Vector3(1, 1, 1)

func status_text() -> String:
	if _flash_left > 0.0:
		return _flash_text
	if _bog_left > 0.0 and is_guided():
		return "Too fast - ease off"
	return last_status

func is_guided() -> bool:
	return _guide_kerf != null and is_instance_valid(_guide_piece)

## The bar's centre line, in tool space: the points that must be in the wood for it to cut.
func bar_samples() -> Array:
	var out: Array = []
	for z in [-0.20, -0.255, -0.31, -0.365, -0.42]:
		out.append(Vector3(0, BAR_Y, z))
	return out

func ref_local() -> Vector3:
	return Vector3(0, BAR_Y, -0.31)

# ---------------------------------------------------------------- staying in the cut
func _adjust_target(pos: Vector3, basis: Basis, _dt: float) -> Array:
	if not is_guided():
		return [pos, basis]
	var p := GUIDE.duplicate()
	var lead: float = _guide_kerf.lead_offset
	p["margin"] = (0.0 if is_nan(lead) else lead) + LEAD
	var r := KerfGuide.constrain(_guide_piece.global_transform, _guide_kerf, Transform3D(basis, pos), ref_local(), p)
	if r["released"]:
		_locked_out = _guide_piece
		_guide_piece = null
		_guide_kerf = null
		return [pos, basis]
	var t: Transform3D = r["transform"]
	if t.origin.distance_to(pos) > 0.02:
		_bog_left = 0.3
	return [t.origin, t.basis]

func _overlaps(piece: Grabbable) -> bool:
	var solid := Cutter.solid_of(piece)
	var inv := piece.global_transform.affine_inverse()
	var xf := global_transform
	for s in bar_samples():
		if solid.contains(inv * (xf * s)):
			return true
	return false

# ---------------------------------------------------------------- per frame
func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	var xf := global_transform
	_move = Vector3.ZERO
	if _prev_valid:
		_move = xf.origin - _prev_origin
	_prev_origin = xf.origin
	_prev_valid = true
	var msg := battery.update(self, PORT_LOCAL, dt)
	var trigger := 0.0
	var hand: Node3D = null
	if is_held():
		hand = holders[0]
		trigger = hand.trigger_value() if hand.has_method("trigger_value") else 0.0
	else:
		_guide_piece = null
		_guide_kerf = null
		_locked_out = null
	var want := trigger > 0.3 and battery.has_power()
	spin = move_toward(spin, 1.0 if want else 0.0, dt / SPIN_UP_S)
	if want:
		battery.drain(dt, trigger * 2.5)
	_chain_mat.uv1_offset.x += spin * 6.0 * dt
	var r := {"engaged": false, "gained": 0.0, "completed": false}
	if is_held():
		r = cut_step(_move, dt)
		if hand != null and hand.has_method("pulse"):
			if r["completed"]:
				hand.pulse(1.0, 0.2)
			elif spin > 0.5:
				hand.pulse(0.1 + (0.4 if r["gained"] > 0.0 else 0.0), 0.02)
	_dust.global_position = xf * Vector3(0, BAR_Y, -0.35)
	_dust.emitting = r["gained"] > 0.0
	Sfx.drive(_snd, spin > 0.05, 0.35 + 0.45 * spin + (0.2 if r["engaged"] else 0.0), 0.7 + 0.5 * spin + (0.1 if r["engaged"] else 0.0))
	if r["completed"]:
		Sfx.play_at(&"snap", xf.origin, 1.0)
	_flash_left = maxf(_flash_left - dt, 0.0)
	_bog_left = maxf(_bog_left - dt, 0.0)
	_label.visible = is_held()
	var shown := msg if msg != "" else status_text()
	_label.text = "36 V  %d%%%s" % [battery.percent(), ("\n" + shown) if shown != "" else ""]

## One cutting step: the saw moved `move` (world) this step. Returns {engaged, gained, completed, pieces}.
func cut_step(move: Vector3, dt: float) -> Dictionary:
	var result := {"engaged": false, "gained": 0.0, "completed": false, "pieces": []}
	last_status = ""
	if _locked_out != null:
		if not is_instance_valid(_locked_out) or not _overlaps(_locked_out):
			_locked_out = null
		else:
			last_status = "Pull the saw clear"
			return result
	if spin < MIN_SPIN:
		if is_guided() and spin < 0.1:
			_guide_piece = null
			_guide_kerf = null
		return result
	var xf := global_transform
	var best: Grabbable = null
	var best_inside := 0
	var best_samples: Array = []
	for node in get_tree().get_nodes_in_group("cuttable"):
		var g := node as Grabbable
		if g == null or not is_instance_valid(g) or not g.is_inside_tree():
			continue
		if g.global_position.distance_to(xf.origin) > 8.0:
			continue
		var inv := g.global_transform.affine_inverse()
		var solid := Cutter.solid_of(g)
		var samples: Array = []
		for s in bar_samples():
			var lp: Vector3 = inv * (xf * s)
			if solid.contains(lp):
				samples.append(lp)
		if samples.size() > best_inside or (samples.size() == best_inside and samples.size() > 0 and g == _guide_piece):
			best = g
			best_inside = samples.size()
			best_samples = samples
	if best == null and is_guided() and _guide_kerf.depth >= 0.8 * _guide_kerf.extent and _guide_kerf.through:
		var inv_g := _guide_piece.global_transform.affine_inverse()
		var ref_l: Vector3 = inv_g * (xf * ref_local())
		if ref_l.dot(_guide_kerf.dir) >= _guide_kerf.s0 + _guide_kerf.extent - 0.03:
			_guide_kerf.depth = _guide_kerf.extent       # the bar has come out the far side: finished
			result.engaged = true
			_part(_guide_piece, _guide_kerf, result)
			return result
	if best == null:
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
	# the way the cut travels: the way the saw is moving, within the plane of the bar
	var in_plane := move - xf.basis.x * move.dot(xf.basis.x)
	var kerf: CutProgress = null
	var kerf_index := -1
	var best_match := 3
	var dir_l := Vector3.ZERO
	if in_plane.length() > MIN_FEED:
		dir_l = (xb.basis.transposed() * in_plane).normalized()
	for i in best.kerfs.size():
		var m: int = best.kerfs[i].matches(n_l, d_l)
		if m > 0 and m < best_match and (dir_l == Vector3.ZERO or best.kerfs[i].dir.dot(dir_l) > 0.5):
			best_match = m
			kerf = best.kerfs[i]
			kerf_index = i
	var solid2 := Cutter.solid_of(best)
	if kerf == null:
		if dir_l == Vector3.ZERO:
			last_status = "Push the saw through the wood to cut"
			return result
		var rear: Vector3 = best_samples[0]
		for lp in best_samples:
			if lp.dot(dir_l) < rear.dot(dir_l):
				rear = lp
		if best.kerfs.size() >= 4:
			best.kerfs.remove_at(0)
		kerf = CutProgress.create(solid2, n_l, d_l, dir_l, rear)
		var lo := INF
		for v in CutProgress.cut_points(solid2, n_l, d_l):
			lo = minf(lo, v.dot(dir_l))
		kerf.back_gap = maxf(kerf.s0 - lo, 0.0)
		kerf.lead_offset = (xb.affine_inverse() * (xf * ref_local())).dot(dir_l) - kerf.s0
		best.kerfs.append(kerf)
		kerf_index = best.kerfs.size() - 1
	# how wide the wood is along the bar decides whether the bar reaches through it, and how fast the chain gets through
	var bar_l := (xb.basis.transposed() * (-xf.basis.z)).normalized()
	var wlo := INF
	var whi := -INF
	for v in CutProgress.cut_points(solid2, n_l, d_l):
		wlo = minf(wlo, v.dot(bar_l))
		whi = maxf(whi, v.dot(bar_l))
	var width := maxf(whi - wlo, 0.02)
	kerf.through = width <= BAR_REACH
	if is_nan(kerf.lead_offset):
		kerf.lead_offset = (xb.affine_inverse() * (xf * ref_local())).dot(kerf.dir) - kerf.s0 - kerf.depth
	_guide_piece = best
	_guide_kerf = kerf
	var res := float(MaterialDB.get_material(best.get_meta("material_id", "")).get("cutting_resistance", 0.5))
	var limit := AREA_RATE / width / (res / 0.45)
	# progress follows how far the bar has been pushed along the cut, at the chain's cutting speed (so a saw held up
	# against the wood still finishes the cut, and pushing harder just makes it lag)
	var travel := (xb.affine_inverse() * (xf * ref_local())).dot(kerf.dir) - kerf.lead_offset - kerf.s0
	var ahead := travel - kerf.depth
	var allowed := clampf(ahead, 0.0, limit * dt)
	if ahead > limit * dt * 4.0:
		last_status = "Too fast - ease off"
	if allowed > 0.0:
		var before := kerf.depth
		kerf.depth = minf(kerf.depth + allowed, kerf.extent)
		result.gained = kerf.depth - before
	if kerf.drawn_depth < 0.0 or kerf.depth - kerf.drawn_depth >= 0.004 or kerf.is_complete():
		KerfVisual.draw(best, solid2, kerf, kerf_index)
	if last_status == "":
		last_status = "Cutting %d%%" % roundi(100.0 * kerf.depth / maxf(kerf.extent, 0.001))
	if kerf.is_complete():
		_part(best, kerf, result)
	return result

func _part(piece: Grabbable, kerf: CutProgress, result: Dictionary) -> void:
	if not kerf.through:
		last_status = "Too thick for the bar - cut from both sides"
	elif kerf.back_gap > 0.03:
		last_status = "Start the cut at the edge to part it"
	else:
		var n_world := (piece.global_transform.basis * kerf.n).normalized()
		var p_world := piece.to_global(kerf.n * kerf.d)
		var was_tree := piece.has_meta("crown")
		var pos := piece.global_position
		var kd := (piece.global_transform.basis * kerf.dir)
		var pieces := Cutter.cut(piece, n_world, p_world, kd)
		if pieces.size() > 0:
			result.completed = true
			result.pieces = pieces
			last_status = "Cut through!"
			_flash_text = "Timber!" if was_tree else "Cut through!"
			_flash_left = 1.5
			if was_tree:
				Sfx.play_at(&"treefall", pos, 1.0, 1.0)
			_guide_piece = null
			_guide_kerf = null
		else:
			last_status = "Object limit reached - delete something" if ObjectBudget.active() >= ObjectBudget.limit else "The cut did not part the wood"
			piece.kerfs.erase(kerf)
