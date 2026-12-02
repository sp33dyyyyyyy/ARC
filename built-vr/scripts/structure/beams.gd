class_name Beams
extends RefCounted
## Beams that bend. A long board or sheet resting on two supports sags under its own weight and whatever sits on it
## (simple-beam formulas with the material's stiffness), the sag is drawn by bending the mesh (the collision shape
## stays straight: the sag is a visual of a few centimetres at most), and a piece whose bending stress passes its
## strength snaps in the middle. Insulation squashes under load. Loads are conservative: things resting on a beam are
## treated as if they sat at midspan.

const MIN_LONG := 0.5              # shorter pieces do not bend
const MIN_SPAN := 0.3
const MIN_SPAN_FRACTION := 0.4     # supports must be at least this share of the length apart
const SAG_VISIBLE := 0.002
const SUBDIVISIONS := 16
const G := 9.81
const SOFT := ["wool", "pir", "felt"]

## The piece's own size along its local axes.
static func dims_of(piece: Grabbable) -> Vector3:
	if piece.has_meta("solid"):
		var verts := Cutter.solid_of(piece).vertices()
		if verts.size() > 0:
			var lo := verts[0]
			var hi := verts[0]
			for v in verts:
				lo = lo.min(v)
				hi = hi.max(v)
			return hi - lo
	return Spawner.piece_size(piece)

static func _axis(i: int) -> Vector3:
	return [Vector3.RIGHT, Vector3.UP, Vector3.BACK][i]

## Bending of a piece resting on its supports: {bends, span, deflection, stress_mpa, ratio, long_axis, depth_axis, depth_sign}.
## `ratio` is bending stress over bending strength: 1 means it snaps.
static func analyze(piece: Grabbable) -> Dictionary:
	var out := {"bends": false, "span": 0.0, "deflection": 0.0, "stress_mpa": 0.0, "ratio": 0.0, "long_axis": 0, "depth_axis": 1, "depth_sign": 1.0}
	if piece.freeze or piece.is_held() or not piece.is_in_group("cuttable"):
		return out
	var size := dims_of(piece)
	var li := 0
	for i in 3:
		if size[i] > size[li]:
			li = i
	var long_len := size[li]
	if long_len < MIN_LONG:
		return out
	var material_id := String(piece.get_meta("material_id", ""))
	if material_id in SOFT:
		return out
	var m := MaterialDB.get_material(material_id)
	var e_pa := float(m.get("stiffness_mpa", 0.0)) * 1.0e6
	var fb_pa := float(m.get("bending_strength_mpa", 0.0)) * 1.0e6
	if e_pa <= 0.0 or fb_pa <= 0.0:
		return out
	# which way is the depth of the section (the more vertical of the two short axes)
	var best_d := -1
	var best_up := -1.0
	for i in 3:
		if i == li:
			continue
		var up := absf((piece.global_basis * _axis(i)).y)
		if up > best_up:
			best_up = up
			best_d = i
	var other := 3 - li - best_d
	var h := size[best_d]
	var b := size[other]
	var sgn := 1.0 if (piece.global_basis * _axis(best_d)).y >= 0.0 else -1.0
	out["long_axis"] = li
	out["depth_axis"] = best_d
	out["depth_sign"] = sgn
	# supports along the long axis
	var axis_w := (piece.global_basis * _axis(li)).normalized()
	var lo := INF
	var hi := -INF
	var count := 0
	for p in piece.support_points:
		var t: float = ((p as Vector3) - piece.global_position).dot(axis_w)
		lo = minf(lo, t)
		hi = maxf(hi, t)
		count += 1
	if count < 2:
		return out
	var span := hi - lo
	if span < MIN_SPAN or span < MIN_SPAN_FRACTION * long_len:
		return out
	var mid := piece.global_position + axis_w * ((lo + hi) * 0.5)
	if _continuously_supported(piece, mid, h * best_up * 0.5):
		return out
	var i_m4 := b * pow(h, 3.0) / 12.0
	var w_self := piece.mass * G
	var load_n := loads_n(piece, long_len)
	var l := span
	var defl := 5.0 * w_self * pow(l, 3.0) / (384.0 * e_pa * i_m4) + load_n * pow(l, 3.0) / (48.0 * e_pa * i_m4)
	var moment := w_self * l / 8.0 + load_n * l / 4.0
	var stress := moment * (h * 0.5) / i_m4
	out["bends"] = true
	out["span"] = span
	out["deflection"] = defl
	out["stress_mpa"] = stress / 1.0e6
	out["ratio"] = stress / fb_pa
	out["mid"] = mid
	out["axis_world"] = axis_w
	return out

## Weight in newtons of what rests on the piece. A sleeping piece keeps its old list of loads, so each one is checked
## to still be close by (a weight that has been lifted away and is up in the air no longer counts).
static func loads_n(piece: Grabbable, long_len: float) -> float:
	var total := 0.0
	for body in piece.load_bodies:
		if not is_instance_valid(body) or not (body is Grabbable) or body.is_held():
			continue
		var g := body as Grabbable
		var off := g.global_position - piece.global_position
		if Vector2(off.x, off.z).length() > long_len * 0.5 + 0.3:
			continue
		if off.y < -0.05 or off.y > 0.75:      # a load is on top of the piece, not far above it or below
			continue
		total += g.mass * G
	return total

## True when something solid is right under the middle of the piece (a board lying flat on the ground does not bend).
static func _continuously_supported(piece: Grabbable, mid: Vector3, half_depth: float) -> bool:
	var space := piece.get_world_3d().direct_space_state
	var from := mid + Vector3.DOWN * (half_depth - 0.002)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.03)
	q.exclude = [piece.get_rid()]
	q.collision_mask = 0xFFFFF
	return not space.intersect_ray(q).is_empty()

# ---------------------------------------------------------------- showing it
## Bends the piece's visual by `deflection` metres at midspan (0 puts it back straight). Only plain boxes are bent.
static func apply_sag(piece: Grabbable, info: Dictionary) -> void:
	var defl: float = info["deflection"] if info["bends"] else 0.0
	var mi := _mesh_of(piece)
	if mi == null:
		return
	var last := float(piece.get_meta("sag", 0.0))
	if absf(defl - last) < 0.0005 and not (defl == 0.0 and last != 0.0):
		return
	if defl < SAG_VISIBLE:
		if piece.has_meta("sag_orig"):
			mi.mesh = piece.get_meta("sag_orig")
			piece.remove_meta("sag_orig")
		piece.set_meta("sag", 0.0)
		return
	var li: int = info["long_axis"]
	var di: int = info["depth_axis"]
	var sgn: float = info["depth_sign"]
	var arrays: Array
	var long_len: float
	if piece.has_meta("sag_orig"):
		arrays = piece.get_meta("sag_arrays")
		long_len = float(piece.get_meta("sag_long_len"))
	else:
		if not (mi.mesh is BoxMesh):
			return
		var src := mi.mesh as BoxMesh
		var bm := BoxMesh.new()
		bm.size = src.size
		long_len = src.size[li]
		match li:
			0:
				bm.subdivide_width = SUBDIVISIONS
			1:
				bm.subdivide_height = SUBDIVISIONS
			2:
				bm.subdivide_depth = SUBDIVISIONS
		arrays = bm.get_mesh_arrays()
		piece.set_meta("sag_orig", src)
		piece.set_meta("sag_arrays", arrays)
		piece.set_meta("sag_long_len", long_len)
	var verts: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	for k in verts.size():
		var v := verts[k]
		var s := clampf((v[li] + long_len * 0.5) / long_len, 0.0, 1.0)
		v[di] -= sgn * 4.0 * s * (1.0 - s) * defl
		verts[k] = v
	var bent := arrays.duplicate()
	bent[Mesh.ARRAY_VERTEX] = verts
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bent)
	mi.mesh = am
	piece.set_meta("sag", defl)

static func _mesh_of(piece: Grabbable) -> MeshInstance3D:
	for c in piece.get_children():
		if c is MeshInstance3D:
			return c
	return null

## How far soft insulation is squashed (0..0.5) by what rests on it.
static func squash_strain(piece: Grabbable) -> float:
	var material_id := String(piece.get_meta("material_id", ""))
	if not (material_id in SOFT):
		return 0.0
	var size := dims_of(piece)
	var load_n := loads_n(piece, maxf(size.x, maxf(size.y, size.z)))
	if load_n <= 0.0:
		return 0.0
	var area := minf(size.x * size.y * size.z / maxf(minf(size.x, minf(size.y, size.z)), 0.001), 0.2)
	var e_pa := float(MaterialDB.get_material(material_id).get("stiffness_mpa", 1.0)) * 1.0e6 * 0.2
	return clampf(load_n / area / e_pa, 0.0, 0.5)

## Squashes the visual in the piece's thickness (its bottom stays where it is).
static func apply_squash(piece: Grabbable, strain: float) -> void:
	var mi := _mesh_of(piece)
	if mi == null:
		return
	var size := dims_of(piece)
	var ti := 0
	for i in 3:
		if size[i] < size[ti]:
			ti = i
	var sgn := 1.0 if (piece.global_basis * _axis(ti)).y >= 0.0 else -1.0
	var sc := Vector3.ONE
	sc[ti] = 1.0 - strain
	mi.scale = sc
	var off := Vector3.ZERO
	off[ti] = -sgn * size[ti] * 0.5 * strain
	mi.position = off
	piece.set_meta("squash", strain)

## Snaps the piece across the middle. Returns the pieces made.
static func snap_piece(piece: Grabbable, info: Dictionary) -> Array:
	var axis_w: Vector3 = info["axis_world"]
	return Cutter.cut(piece, axis_w, info["mid"])
