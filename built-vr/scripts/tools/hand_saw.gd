class_name HandSaw
extends Grabbable
## Hand saw. Local frame: origin at the grip, blade runs along -Z (push direction), teeth point down (-Y),
## the blade plane is local X = 0. The saw passes through timber (own collision layer); how far a
## cut has got is tracked in the timber's kerfs, driven by how far you push the blade.

const TEETH := [
	Vector3(0, -0.0635, -0.14), Vector3(0, -0.0635, -0.22), Vector3(0, -0.0635, -0.30),
	Vector3(0, -0.0635, -0.38), Vector3(0, -0.0635, -0.46)]
const REACH := 3.6
const SHARPNESS := 1.0

var _prev_origin := Vector3.ZERO
var _prev_valid := false
var _dust: CPUParticles3D

func _init() -> void:
	super._init()
	mass = 0.5
	collision_layer = 2
	collision_mask = 4
	var steel := ToolModels.material(Color(0.72, 0.74, 0.77), 0.9, 0.35)
	var dark := ToolModels.material(Color(0.25, 0.26, 0.28), 0.8, 0.5)
	var grip := ToolModels.material(Color(0.95, 0.45, 0.1), 0.0, 0.5)
	ToolModels.box(self, Vector3(0.0015, 0.10, 0.46), Vector3(0, -0.01, -0.32), steel)
	ToolModels.box(self, Vector3(0.002, 0.007, 0.46), Vector3(0, -0.0635, -0.32), dark)   # teeth
	ToolModels.box(self, Vector3(0.004, 0.012, 0.46), Vector3(0, 0.045, -0.32), steel)    # back
	ToolModels.box(self, Vector3(0.032, 0.11, 0.035), Vector3(0, -0.005, 0.0), grip)       # grip
	ToolModels.box(self, Vector3(0.032, 0.025, 0.11), Vector3(0, 0.0575, -0.045), grip)    # top of handle
	ToolModels.box(self, Vector3(0.032, 0.025, 0.11), Vector3(0, -0.0675, -0.045), grip)   # bottom of handle
	ToolModels.collider_box(self, Vector3(0.04, 0.16, 0.12), Vector3(0, 0, -0.03))
	ToolModels.collider_box(self, Vector3(0.02, 0.10, 0.46), Vector3(0, -0.01, -0.32))
	_dust = CPUParticles3D.new()
	_dust.amount = 16
	_dust.lifetime = 0.6
	_dust.emitting = false
	_dust.local_coords = false
	_dust.direction = Vector3(0, 1, 0)
	_dust.spread = 60.0
	_dust.initial_velocity_min = 0.05
	_dust.initial_velocity_max = 0.3
	_dust.gravity = Vector3(0, -1.5, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.004, 0.004)
	var dm := ToolModels.material(Color(0.85, 0.7, 0.45))
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = dm
	_dust.mesh = q
	_dust.position = Vector3(0, -0.0635, -0.30)
	add_child(_dust)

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
		return
	var r := saw_step(stroke)
	_dust.emitting = r.gained > 0.0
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

	var xb := best.global_transform
	var n_l := (xb.basis.transposed() * xf.basis.x).normalized()
	var d_l := n_l.dot(xb.affine_inverse() * xf.origin)
	var solid2 := Cutter.solid_of(best)
	var kerf: CutProgress = null
	var align_deg := 0.0
	var kerf_index := -1
	for i in best.kerfs.size():
		var m: int = best.kerfs[i].matches(n_l, d_l)
		if m > 0:
			kerf = best.kerfs[i]
			kerf_index = i
			align_deg = rad_to_deg(acos(clampf(absf(kerf.n.dot(n_l)), 0.0, 1.0)))
			break
	if kerf == null:
		if best.kerfs.size() >= 4:
			return result
		kerf = CutProgress.create(solid2, n_l, d_l, best_dir, best_entry)
		best.kerfs.append(kerf)
		kerf_index = best.kerfs.size() - 1
	var resistance := float(MaterialDB.get_material(best.get_meta("material_id", "")).get("cutting_resistance", 0.5))
	var grain_axis := Vector3(0, 0, 1) if MaterialDB.get_material(best.get_meta("material_id", "")).get("grain_axis", "") == "length" else Vector3.ZERO
	var grain := CutProgress.grain_factor(kerf.n, _grain_local(best, grain_axis))
	var gained := kerf.advance(stroke_m, resistance, SHARPNESS, align_deg, grain)
	result.gained = gained
	if kerf.drawn_depth < 0.0 or kerf.depth - kerf.drawn_depth >= 0.002 or kerf.is_complete():
		_draw_kerf(best, solid2, kerf, kerf_index)
	if kerf.is_complete():
		var pieces := Cutter.cut(best, xf.basis.x, xf.origin)
		if pieces.size() > 0:
			result.completed = true
			result.pieces = pieces
		else:
			best.kerfs.erase(kerf)   # could not part (object cap): leave the wood intact
	return result

# Grain runs along the piece's long axis: z for timber bars, x for sheets (y is thickness).
func _grain_local(g: Grabbable, axis: Vector3) -> Vector3:
	if axis == Vector3.ZERO:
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

func _draw_kerf(piece: Grabbable, solid: ConvexSolid, kerf: CutProgress, index: int) -> void:
	kerf.drawn_depth = kerf.depth
	var poly := solid.section(kerf.n, kerf.d)
	if poly.size() < 3:
		return
	var below_entry: PackedVector3Array = ConvexSolid.clip_polygon(poly, kerf.dir, kerf.s0)[0]
	if below_entry.size() < 3:
		return
	var cut_part: PackedVector3Array = ConvexSolid.clip_polygon(below_entry, kerf.dir, kerf.s0 + kerf.depth)[1]
	var node_name := "Kerf%d" % index
	var old := piece.get_node_or_null(node_name)
	if old != null:
		piece.remove_child(old)
		old.free()
	if cut_part.size() < 3:
		return
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for i in range(1, cut_part.size() - 1):
		for p in [cut_part[0], cut_part[i], cut_part[i + 1]]:
			verts.append(p)
			norms.append(kerf.n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ToolModels.material(Color(0.12, 0.08, 0.05), 0.0, 1.0)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	piece.add_child(mi)
