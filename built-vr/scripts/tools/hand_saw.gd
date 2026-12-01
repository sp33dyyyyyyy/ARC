class_name HandSaw
extends Grabbable
## Hand saw. Local frame: origin at the grip, blade runs along -Z (push direction), teeth point down (-Y),
## the blade plane is local X = 0.
## It collides with timber, so it rests on the wood until a cut is started (push strokes with the teeth on
## the surface). From then on it follows the groove: it sinks as the cut deepens and cannot leave the cut's
## plane until you pull it out sideways with force or lift it clear. Visual: CC0 "Tool Pack 1" hand saw
## (LonesomeDucky), scaled 1.3x, handle at the origin.

const TEETH_Y := -0.067
const TEETH := [
	Vector3(0, TEETH_Y, -0.14), Vector3(0, TEETH_Y, -0.22), Vector3(0, TEETH_Y, -0.30),
	Vector3(0, TEETH_Y, -0.38), Vector3(0, TEETH_Y, -0.46)]
const REF_LOCAL := Vector3(0, TEETH_Y, -0.30)
const BLADE_Z_FROM := -0.05
const BLADE_Z_TO := -0.50
const BLADE_STEP := 0.02     # denser than the narrowest board is thick, so the blade cannot slip between samples
const REACH := 3.6
const MAX_KERFS := 4
const MIN_STROKE_TO_START := 0.002
const TOUCH := 0.004          # teeth within this of the wood count as touching it
const BOTTOM_TOL := 0.008     # teeth must be at the bottom of the cut to deepen it
const GUIDE := {"clamp_depth": true, "margin": 0.006, "lateral_release_m": 0.06, "tilt_release_deg": 28.0, "lift_release_m": 0.03}

var last_status := ""
var blade := BladeWear.new()
var _flash_left := 0.0
var _flash_note := ""
var _prev_origin := Vector3.ZERO
var _prev_valid := false
var _dust: CPUParticles3D
var _label: Label3D
var _snd: AudioStreamPlayer3D
var _guide_piece: Grabbable
var _guide_kerf: CutProgress
var _exceptions: Array = []
var _blend := GuideBlend.new()
var _cut_line: CutLine
var _line_tick := 0
var _locked_out: Grabbable   # a piece the saw was torn out of: no guiding or cutting there until the blade is clear of it

func _init() -> void:
	super._init()
	add_to_group("sharpenable")
	mass = 0.5
	collision_layer = 2
	collision_mask = 5   # ground and timber/objects: the blade cannot pass through wood unless it is in a cut
	var model := ToolModels.load_model("res://assets/models/tool_pack_1/handsaw.glb",
		Vector3(0, -90, 0), Vector3(1.3, 1.3, 1.3), Vector3(0, -0.06, -0.50))
	if model != null:
		add_child(model)
	else:
		ToolModels.box(self, Vector3(0.0015, 0.11, 0.45), Vector3(0, -0.012, -0.275), ToolModels.material(Color(0.72, 0.74, 0.77), 0.9, 0.35))
		ToolModels.box(self, Vector3(0.032, 0.13, 0.115), Vector3(0, 0.0, 0.0), ToolModels.material(Color(0.95, 0.45, 0.1)))
	ToolModels.collider_box(self, Vector3(0.045, 0.13, 0.115), Vector3(0, 0.0, 0.0))
	ToolModels.collider_box(self, Vector3(0.006, 0.11, 0.45), Vector3(0, -0.012, -0.275))
	_dust = CPUParticles3D.new()
	_dust.amount = 40
	_dust.lifetime = 0.8
	_dust.emitting = false
	_dust.local_coords = false
	_dust.direction = Vector3(0, 1, 0)
	_dust.spread = 70.0
	_dust.initial_velocity_min = 0.1
	_dust.initial_velocity_max = 0.5
	_dust.gravity = Vector3(0, -2.0, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.008, 0.008)
	var dm := ToolModels.material(Color(0.9, 0.75, 0.5))
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = dm
	_dust.mesh = q
	_dust.position = Vector3(0, TEETH_Y, -0.30)
	add_child(_dust)
	_label = Label3D.new()
	_label.pixel_size = 0.0007
	_label.font_size = 44
	_label.outline_size = 10
	_label.modulate = Color(1.0, 0.6, 0.15)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position = Vector3(0, 0.17, -0.1)
	_label.visible = false
	add_child(_label)
	_snd = Sfx.make_loop(self, &"saw")

func teeth_height() -> float:
	return -TEETH_Y

## How hard the saw is to work: 1 with a sharp blade, up to about 3 with a worn-out one (it is the same push for less cut).
func effort() -> float:
	return 1.0 / blade.sharpness()

## Where the dust goes: thrown along the stroke and up.
static func dust_direction(stroke_m: float) -> Vector3:
	return Vector3(0.0, 0.5, -0.7 if stroke_m >= 0.0 else 0.7)

func status_text() -> String:
	var base := ("Cut through!\n" + _flash_note) if _flash_left > 0.0 else last_status
	if _flash_left <= 0.0 and base != "" and blade.wear > 0.02:
		base += "\n" + blade.label()
	return base

const WEAR_PER_M := 0.1           # blade wear per metre of cut depth made
const IDEAL_STROKE := 1.0        # m/s: a good steady stroke; much faster tears the cut, much slower with a dull blade burns it

## Where a stone has to be to sharpen the teeth, and the sharpening itself (returns the wear removed).
func sharpen_point() -> Vector3:
	return to_global(REF_LOCAL)

func sharpen(amount: float) -> float:
	var before := blade.wear
	blade.restore(amount)
	return before - blade.wear

func is_guided() -> bool:
	return _guide_kerf != null and is_instance_valid(_guide_piece)

func guide_kerf() -> CutProgress:
	return _guide_kerf

# ------------------------------------------------------------------ staying in the groove
func _adjust_target(pos: Vector3, basis: Basis, dt: float) -> Array:
	var raw := Transform3D(basis, pos)
	if not is_guided():
		var f := _blend.unguided(raw, dt)         # just out of a cut: ease from the guided pose to the hand's, no snap
		return [f.origin, f.basis]
	var r := KerfGuide.constrain(_guide_piece.global_transform, _guide_kerf, raw, REF_LOCAL, GUIDE)
	if r["released"]:
		_end_guide(true)
		var f2 := _blend.unguided(raw, dt)
		return [f2.origin, f2.basis]
	var t: Transform3D = _blend.constrained(r["transform"], raw, dt)
	return [t.origin, t.basis]

func _begin_guide(piece: Grabbable, kerf: CutProgress) -> void:
	if _guide_kerf == kerf and _guide_piece == piece:
		return
	_guide_piece = piece
	_guide_kerf = kerf
	if not (piece in _exceptions):
		add_collision_exception_with(piece)
		_exceptions.append(piece)

func _end_guide(torn_out := false) -> void:
	if torn_out and is_instance_valid(_guide_piece):
		_locked_out = _guide_piece
	_guide_piece = null
	_guide_kerf = null

# The saw stops colliding with a piece while it is in its cut, and only starts again once it is clear of it.
func _update_exceptions() -> void:
	for e in _exceptions.duplicate():
		if not is_instance_valid(e):
			_exceptions.erase(e)
		elif e != _guide_piece and not _overlaps(e):
			remove_collision_exception_with(e)
			_exceptions.erase(e)

func _overlaps(piece: Grabbable) -> bool:
	var solid := Cutter.solid_of(piece)
	var inv := piece.global_transform.affine_inverse()
	var xf := global_transform
	var z := BLADE_Z_FROM
	while z >= BLADE_Z_TO:
		for y in [TEETH_Y, -0.03, 0.0, 0.04]:
			if solid.contains(inv * (xf * Vector3(0, y, z))):
				return true
		z -= BLADE_STEP
	return false

# ------------------------------------------------------------------ sawing
func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	_update_exceptions()
	_flash_left = maxf(_flash_left - dt, 0.0)
	var xf := global_transform
	var stroke := 0.0
	if _prev_valid:
		stroke = (xf.origin - _prev_origin).dot(-xf.basis.z)
	_prev_origin = xf.origin
	_prev_valid = true
	if not is_held():
		if _cut_line != null:
			_cut_line.visible = false
		_blend.reset()
		Sfx.drive(_snd, false, 0.0, 1.0)
		_dust.emitting = false
		_label.visible = false
		_end_guide()
		_locked_out = null
		return
	var r := saw_step(stroke, dt)
	_update_cut_line()
	var speed := absf(stroke) / maxf(dt, 0.001)
	Sfx.drive(_snd, r.engaged and speed > 0.05, clampf(speed / 1.2, 0.15, 1.0), 0.85 + 0.35 * clampf(speed / 1.2, 0.0, 1.0))
	if r.completed:
		Sfx.play_at(&"snap", xf.origin, 1.0)
	_dust.emitting = r.gained > 0.0
	_dust.direction = dust_direction(stroke)
	_label.text = status_text()
	_label.visible = status_text() != ""
	var hand := holders[0]
	if hand.has_method("pulse"):
		if r.completed:
			hand.pulse(0.9, 0.12)
		elif r.gained > 0.0:
			hand.pulse(clampf((0.15 + absf(stroke) * 12.0) * (0.7 + 0.3 * effort()), 0.0, 0.8), 0.03)     # a blunt blade shakes the hand more
		elif r.engaged and absf(stroke) > 0.005:
			hand.pulse(0.1, 0.02)   # dragging the blade without biting

## The line showing where the blade would cut, while the saw is held above the wood and not yet in a cut.
func _update_cut_line() -> void:
	if _cut_line == null:
		_cut_line = CutLine.new()
		add_child(_cut_line)
	_line_tick += 1
	if not bool(Settings.get_value("cut_line")) or not is_held() or is_guided():
		_cut_line.visible = false
		return
	if _line_tick % 2 != 0:
		return
	_cut_line.show_trace(CutLine.trace(self, to_global(Vector3(0, -0.03, -0.30)), global_basis.x, -global_basis.z))

## One cutting step. `stroke_m` is how far the blade moved along its length this step (push positive).
## Returns {engaged, gained, completed, pieces}.
func saw_step(stroke_m: float, dt := 1.0 / 72.0) -> Dictionary:
	var result := {"engaged": false, "gained": 0.0, "completed": false, "pieces": []}
	last_status = ""
	if _locked_out != null:
		if not is_instance_valid(_locked_out) or not _overlaps(_locked_out):
			_locked_out = null
		else:
			last_status = "Pull the saw clear of the wood"
			return result
	var xf := global_transform
	var best: Grabbable = null
	var best_inside := 0
	var best_entry := Vector3.ZERO
	var best_dir := Vector3.ZERO
	var best_samples: Array = []
	for node in get_tree().get_nodes_in_group("cuttable"):
		var g := node as Grabbable
		if g == null or not is_instance_valid(g) or not g.is_inside_tree():
			continue
		if g.global_position.distance_to(xf.origin) > REACH:
			continue
		var inv := g.global_transform.affine_inverse()
		var dir_l := (g.global_transform.basis.transposed() * (-xf.basis.y)).normalized()
		var solid := Cutter.solid_of(g)
		var inside := 0
		var entry := Vector3.ZERO
		var entry_h := INF
		var samples: Array = []
		for s in TEETH:
			var lp: Vector3 = inv * (xf * s)
			if solid.contains(lp) or solid.contains(lp + dir_l * TOUCH):   # in the wood, or touching its surface
				inside += 1
				samples.append(lp)
				var h := lp.dot(dir_l)
				if h < entry_h:
					entry_h = h
					entry = lp
		if inside > best_inside or (inside == best_inside and inside > 0 and g == _guide_piece):
			best = g
			best_inside = inside
			best_entry = entry
			best_dir = dir_l
			best_samples = samples
	if best == null:
		return result
	result.engaged = true
	if int(best.get_meta("fastener_count", 0)) > 0:
		last_status = "Pull the nails and screws out first"
		return result

	var xb := best.global_transform
	var n_l := (xb.basis.transposed() * xf.basis.x).normalized()
	var d_l := n_l.dot(xb.affine_inverse() * xf.origin)
	var solid2 := Cutter.solid_of(best)
	var kerf: CutProgress = null
	var kerf_index := -1
	var best_match := 3
	for i in best.kerfs.size():
		var m: int = best.kerfs[i].matches(n_l, d_l)
		if m > 0 and m < best_match:
			best_match = m
			kerf = best.kerfs[i]
			kerf_index = i
	var align_deg := 0.0
	if kerf != null:
		align_deg = rad_to_deg(acos(clampf(absf(kerf.n.dot(n_l)), 0.0, 1.0)))
	else:
		if absf(stroke_m) < MIN_STROKE_TO_START:
			last_status = "Push the saw to start a cut"
			return result
		if best.kerfs.size() >= MAX_KERFS:
			_drop_weakest_kerf(best)
		var snapped := LineAssist.snap(best, n_l, d_l, best_dir)          # cut on the pencil line if one is right there
		if snapped["snapped"]:
			n_l = snapped["n"]
			d_l = snapped["d"]
		kerf = CutProgress.create(solid2, n_l, d_l, best_dir, best_entry)
		kerf.on_line = snapped["snapped"]
		best.kerfs.append(kerf)
		kerf_index = best.kerfs.size() - 1
	_begin_guide(best, kerf)

	# the teeth have to be down at the bottom of the cut to deepen it
	var reach := -INF
	for lp in best_samples:
		reach = maxf(reach, lp.dot(kerf.dir))
	var at_bottom := reach >= kerf.s0 + kerf.depth - BOTTOM_TOL
	var mat := MaterialDB.get_material(best.get_meta("material_id", ""))
	var resistance := float(mat.get("cutting_resistance", 0.5))
	var grain := CutProgress.grain_factor(kerf.n, _grain_local(best, mat))
	var speed := clampf(float(Settings.get_value("cut_speed")), 0.25, 5.0) * blade.sharpness()    # a worn blade cuts slower
	CutQuality.refresh(best, kerf)
	var gained := 0.0
	if at_bottom:
		gained = kerf.advance(stroke_m, resistance, speed * (0.5 if kerf.pinched else 1.0), align_deg, grain)
		blade.use(gained * WEAR_PER_M * (resistance / 0.45))
		kerf.note(gained, blade.sharpness(), (absf(stroke_m) / maxf(dt, 0.001)) / IDEAL_STROKE, align_deg)
	result.gained = gained
	if kerf.drawn_depth < 0.0 or kerf.depth - kerf.drawn_depth >= 0.0015 or kerf.is_complete():
		KerfVisual.draw(best, solid2, kerf, kerf_index)
	if kerf.pinched:
		last_status = "The offcut is pinching the blade - support it"
	elif kerf.binding:
		last_status = "Binding - straighten the blade"
	elif align_deg >= CutProgress.ALIGN_BIND_DEG:
		last_status = "Blade twisted - straighten it"
	elif not at_bottom:
		last_status = "Press the saw down into the cut"
	elif kerf.depth > 0.0:
		last_status = "Cutting %d%%%s" % [roundi(100.0 * kerf.depth / kerf.extent), " on your line" if kerf.on_line else ""]
	else:
		last_status = "Push the saw"
	if kerf.is_complete():
		# the cut follows the kerf the blade was guided by, not wherever the hand has drifted to
		var n_world := (best.global_transform.basis * kerf.n).normalized()
		var p_world := best.to_global(kerf.n * kerf.d)
		var edge := CutQuality.edge_of(kerf)
		var pieces := Cutter.cut(best, n_world, p_world, edge)
		if pieces.size() > 0:
			result.completed = true
			result.pieces = pieces
			last_status = "Cut through!"
			_flash_note = CutQuality.describe(edge)
			_flash_left = 1.5
			_end_guide()
		else:
			last_status = "Object limit reached - delete something" if ObjectBudget.active() >= ObjectBudget.limit else "The cut did not part the wood"
			best.kerfs.erase(kerf)   # could not part it: leave the wood intact
	return result

func _drop_weakest_kerf(g: Grabbable) -> void:
	var weakest := 0
	for i in g.kerfs.size():
		if g.kerfs[i].depth < g.kerfs[weakest].depth:
			weakest = i
	g.kerfs.remove_at(weakest)
	var node := g.get_node_or_null("Kerf%d" % weakest)
	if node != null:
		g.remove_child(node)
		node.free()

# Grain runs along the piece's longest axis (z for timber bars, x for sheets).
func _grain_local(g: Grabbable, mat: Dictionary) -> Vector3:
	if mat.get("grain_axis", "") != "length":
		return Vector3.ZERO
	var size := Spawner.piece_size(g) if not g.has_meta("solid") else _extent(g.get_meta("solid"))
	var longest := 0
	for i in 3:
		if size[i] > size[longest]:
			longest = i
	var a := Vector3.ZERO
	a[longest] = 1.0
	return a

func _extent(solid: ConvexSolid) -> Vector3:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for v in solid.vertices():
		lo = lo.min(v)
		hi = hi.max(v)
	return hi - lo
