class_name HandSaw
extends Grabbable
## Hand saw. Local frame: origin at the grip, blade runs along -Z (push direction), teeth point down (-Y),
## the blade plane is local X = 0. The saw passes through timber (own collision layer); how far a
## cut has got is tracked per kerf in the timber, driven by how far you push the blade.
## Visual mesh: CC0 "Tool Pack 1" hand saw (LonesomeDucky), scaled 1.3x, handle at the origin.

const TEETH_Y := -0.067
const TEETH := [
	Vector3(0, TEETH_Y, -0.14), Vector3(0, TEETH_Y, -0.22), Vector3(0, TEETH_Y, -0.30),
	Vector3(0, TEETH_Y, -0.38), Vector3(0, TEETH_Y, -0.46)]
const REACH := 3.6
const MAX_KERFS := 4
const MIN_STROKE_TO_START := 0.002

var last_status := ""
var _prev_origin := Vector3.ZERO
var _prev_valid := false
var _dust: CPUParticles3D
var _label: Label3D

func _init() -> void:
	super._init()
	mass = 0.5
	collision_layer = 2
	collision_mask = 4
	var model := ToolModels.load_model("res://assets/models/tool_pack_1/handsaw.glb",
		Vector3(0, -90, 0), Vector3(1.3, 1.3, 1.3), Vector3(0, -0.06, -0.50))
	if model != null:
		add_child(model)
	else:
		ToolModels.box(self, Vector3(0.0015, 0.11, 0.45), Vector3(0, -0.012, -0.275), ToolModels.material(Color(0.72, 0.74, 0.77), 0.9, 0.35))
		ToolModels.box(self, Vector3(0.032, 0.13, 0.115), Vector3(0, 0.0, 0.0), ToolModels.material(Color(0.95, 0.45, 0.1)))
	ToolModels.collider_box(self, Vector3(0.045, 0.13, 0.115), Vector3(0, 0.0, 0.0))
	ToolModels.collider_box(self, Vector3(0.014, 0.11, 0.45), Vector3(0, -0.012, -0.275))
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

func teeth_height() -> float:
	return -TEETH_Y

func status_text() -> String:
	return last_status

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	var xf := global_transform
	var stroke := 0.0
	if _prev_valid:
		stroke = (xf.origin - _prev_origin).dot(-xf.basis.z)
	_prev_origin = xf.origin
	_prev_valid = true
	if not is_held():
		_dust.emitting = false
		_label.visible = false
		return
	var r := saw_step(stroke)
	_dust.emitting = r.gained > 0.0
	_label.text = last_status
	_label.visible = last_status != ""
	var hand := holders[0]
	if hand.has_method("pulse"):
		if r.completed:
			hand.pulse(0.9, 0.12)
		elif r.gained > 0.0:
			hand.pulse(clampf(0.15 + absf(stroke) * 12.0, 0.0, 0.6), 0.03)
		elif r.engaged and absf(stroke) > 0.005:
			hand.pulse(0.1, 0.02)   # dragging the blade without biting

## One cutting step. `stroke_m` is how far the blade moved along its length this step (push positive).
## Returns {engaged, gained, completed, pieces}.
func saw_step(stroke_m: float) -> Dictionary:
	var result := {"engaged": false, "gained": 0.0, "completed": false, "pieces": []}
	last_status = ""
	var xf := global_transform
	var best: Grabbable = null
	var best_inside := 0
	var best_entry := Vector3.ZERO
	var best_dir := Vector3.ZERO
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
		for s in TEETH:
			var lp: Vector3 = inv * (xf * s)
			if solid.contains(lp):
				inside += 1
				var h := lp.dot(dir_l)
				if h < entry_h:
					entry_h = h
					entry = lp
		if inside > best_inside:
			best = g
			best_inside = inside
			best_entry = entry
			best_dir = dir_l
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
		kerf = CutProgress.create(solid2, n_l, d_l, best_dir, best_entry)
		best.kerfs.append(kerf)
		kerf_index = best.kerfs.size() - 1
	var mat := MaterialDB.get_material(best.get_meta("material_id", ""))
	var resistance := float(mat.get("cutting_resistance", 0.5))
	var grain := CutProgress.grain_factor(kerf.n, _grain_local(best, mat))
	var speed := clampf(float(Settings.get_value("cut_speed")), 0.25, 5.0)
	var gained := kerf.advance(stroke_m, resistance, speed, align_deg, grain)
	result.gained = gained
	if kerf.drawn_depth < 0.0 or kerf.depth - kerf.drawn_depth >= 0.0015 or kerf.is_complete():
		_draw_kerf(best, solid2, kerf, kerf_index)
	if kerf.binding:
		last_status = "Binding - straighten the blade"
	elif align_deg >= CutProgress.ALIGN_BIND_DEG:
		last_status = "Blade twisted - straighten it"
	elif kerf.depth > 0.0:
		last_status = "Cutting %d%%" % roundi(100.0 * kerf.depth / kerf.extent)
	else:
		last_status = "Push the saw"
	if kerf.is_complete():
		# the cut follows the kerf the blade was guided by, not wherever the hand has drifted to
		var n_world := (best.global_transform.basis * kerf.n).normalized()
		var p_world := best.to_global(kerf.n * kerf.d)
		var pieces := Cutter.cut(best, n_world, p_world)
		if pieces.size() > 0:
			result.completed = true
			result.pieces = pieces
			last_status = "Cut through!"
		else:
			best.kerfs.erase(kerf)   # could not part it (object cap): leave the wood intact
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

## Draws the kerf as a dark groove where the cut plane meets the piece's faces, down to the current depth.
func _draw_kerf(piece: Grabbable, solid: ConvexSolid, kerf: CutProgress, index: int) -> void:
	kerf.drawn_depth = kerf.depth
	var node_name := "Kerf%d" % index
	var old := piece.get_node_or_null(node_name)
	if old != null:
		piece.remove_child(old)
		old.free()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var lo := kerf.s0 - 0.01    # include the surface the saw entered through
	var hi := kerf.s0 + kerf.depth
	var side := kerf.n * (CutProgress.KERF_WIDTH * 0.5)
	for f in solid.faces:
		var on: PackedVector3Array = ConvexSolid.clip_polygon(f, kerf.n, kerf.d)[2]
		var uniq: Array = []
		for p in on:
			var dup := false
			for q in uniq:
				if q.distance_to(p) < 1e-5:
					dup = true
			if not dup:
				uniq.append(p)
		if uniq.size() != 2:
			continue
		var a: Vector3 = uniq[0]
		var b: Vector3 = uniq[1]
		var sa := a.dot(kerf.dir)
		var sb := b.dot(kerf.dir)
		var t0 := 0.0
		var t1 := 1.0
		if absf(sb - sa) < 1e-9:
			if sa < lo or sa > hi:
				continue
		else:
			var ta := (lo - sa) / (sb - sa)
			var tb := (hi - sa) / (sb - sa)
			t0 = maxf(t0, minf(ta, tb))
			t1 = minf(t1, maxf(ta, tb))
			if t1 <= t0:
				continue
		var pa := a.lerp(b, t0)
		var pb := a.lerp(b, t1)
		var nrm := ConvexSolid._normal(f)
		var lift := nrm * 0.0006
		var quad := [pa - side + lift, pa + side + lift, pb + side + lift, pb - side + lift]
		for idx in [0, 1, 2, 0, 2, 3]:
			verts.append(quad[idx])
			norms.append(nrm)
	if verts.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ToolModels.material(Color(0.07, 0.045, 0.03), 0.0, 1.0)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	piece.add_child(mi)
