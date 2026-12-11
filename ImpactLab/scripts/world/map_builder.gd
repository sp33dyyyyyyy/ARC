class_name MapBuilder
extends Node3D
## Batched level construction kit.
##
## Everything the map is made of is a box (or a row of boxes). Boxes are merged
## into one mesh per (area chunk, material), so the whole facility renders in a
## few dozen draw calls, while collision stays exact: each box also adds one
## BoxShape3D to a shared StaticBody3D. Textures use world-space UVs so
## neighbouring pieces tile seamlessly, and per-vertex colours bake in subtle
## dirt, grime near the floor and slab-to-slab variation.
##
## Collision layers: normal geometry is WORLD. Real stair steps are STEPS.
## `ramp_hull` adds an invisible smooth slope on RAMP that only characters feel.

const CHUNK := 24.0
const SPLIT := 7.0          # visual pieces longer than this are cut (keeps lights/culling local)

var interiors: Array[Dictionary] = []     # {"box": AABB, "kind": "indoor"|"tunnel"|"hall"}
var occluder_budget := 70
var zone := "map"

var _batches: Dictionary = {}      # key -> {"mat": Material, "st": SurfaceTool, "zone": String}
var _bodies: Dictionary = {}       # key -> StaticBody3D
var _rng := RandomNumberGenerator.new()
var _count_boxes := 0

func _init() -> void:
	_rng.seed = 7041

# ------------------------------------------------------------------ boxes

## Adds a box. `size` is full extents. opts (all optional):
##  rot (Vector3 degrees), surface, collide (bool), visual (bool), layer ("world"/"steps"/"ramp"),
##  occluder (bool), dirt (0..1 grime near bottom), tint (0..1 brightness variation), skip (face bitmask)
func box(center: Vector3, size: Vector3, mat: Variant = "wall_board", opts: Dictionary = {}) -> void:
	_count_boxes += 1
	var rot: Vector3 = opts.get("rot", Vector3.ZERO)
	var basis := Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
	var xf := Transform3D(basis, center)
	if opts.get("collide", true):
		_collider(xf, size, str(opts.get("surface", "concrete")), str(opts.get("layer", "world")))
	if opts.get("visual", true) and mat != null:
		var aligned := rot == Vector3.ZERO
		_visual_box(xf, size, mat, aligned, opts)
		if opts.get("occluder", false) and occluder_budget > 0 and size.x * size.y * size.z > 6.0 and aligned:
			occluder_budget -= 1
			var oi := OccluderInstance3D.new()
			var bo := BoxOccluder3D.new()
			bo.size = size * 0.96
			oi.occluder = bo
			oi.position = center
			add_child(oi)

## Box given by min/max corners.
func slab_box(a: Vector3, b: Vector3, mat: Variant = "floor_worn", opts: Dictionary = {}) -> void:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	box((lo + hi) * 0.5, hi - lo, mat, opts)

## Collision only (invisible).
func collider(center: Vector3, size: Vector3, surface: String = "concrete", rot: Vector3 = Vector3.ZERO, layer: String = "world") -> void:
	box(center, size, null, {"rot": rot, "surface": surface, "layer": layer})

func _collider(xf: Transform3D, size: Vector3, surface: String, layer: String) -> void:
	var key := "%s|%s|%s" % [zone, surface, layer]
	var body: StaticBody3D = _bodies.get(key)
	if body == null:
		body = StaticBody3D.new()
		body.name = "Col_" + key.replace("|", "_")
		match layer:
			"steps":
				body.collision_layer = Layers.STEPS
			"ramp":
				body.collision_layer = Layers.RAMP
			_:
				body.collision_layer = Layers.WORLD
		body.collision_mask = 0
		body.set_meta("surface", surface)
		body.add_to_group("map_fixture")
		add_child(body)
		_bodies[key] = body
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = xf
	body.add_child(cs)

# ------------------------------------------------------------------ visual batching

func _batch(mat: Variant, center: Vector3) -> Dictionary:
	var m: Material = Mats.pbr(mat) if typeof(mat) == TYPE_STRING else mat
	var key := "%d|%d|%d|%d" % [int(floor(center.x / CHUNK)), int(floor(center.z / CHUNK)), int(floor((center.y + 1.0) / 7.0)), m.get_instance_id()]
	if not _batches.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batches[key] = {"mat": m, "st": st, "zone": zone, "n": 0}
	return _batches[key]

func _visual_box(xf: Transform3D, size: Vector3, mat: Variant, aligned: bool, opts: Dictionary) -> void:
	# Cut very long boxes into pieces so chunks stay spatially compact.
	var pieces := 1
	var axis := -1
	if aligned:
		if size.x > SPLIT and size.x >= size.z:
			axis = 0
			pieces = int(ceil(size.x / SPLIT))
		elif size.z > SPLIT:
			axis = 2
			pieces = int(ceil(size.z / SPLIT))
	for i in pieces:
		var c := xf.origin
		var s := size
		if axis == 0:
			s.x = size.x / pieces
			c.x = xf.origin.x - size.x * 0.5 + s.x * (i + 0.5)
		elif axis == 2:
			s.z = size.z / pieces
			c.z = xf.origin.z - size.z * 0.5 + s.z * (i + 0.5)
		_emit_box(Transform3D(xf.basis, c), s, mat, aligned, opts)

# Face table: normal, u axis, v axis (local space)
const _FACES := [
	[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
	[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
	[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
	[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
	[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
	[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
]

func _emit_box(xf: Transform3D, size: Vector3, mat: Variant, aligned: bool, opts: Dictionary) -> void:
	var b := _batch(mat, xf.origin)
	var st: SurfaceTool = b["st"]
	var mname: String = mat if typeof(mat) == TYPE_STRING else ""
	var tile := Mats.meters_per_tile(mname) if mname != "" else 2.0
	var half := size * 0.5
	var skip: int = opts.get("skip", 0)
	var dirt: float = opts.get("dirt", 0.6)
	var tint_var: float = opts.get("tint", 0.07)
	var base_tint := 1.0 + _rng.randf_range(-tint_var, tint_var * 0.5)
	var ground_y := xf.origin.y - half.y
	var uv_off := Vector2.ZERO
	if not aligned:
		uv_off = Vector2(_rng.randf(), _rng.randf())
	var use_vc: bool = true
	for fi in 6:
		if skip & (1 << fi):
			continue
		var f: Array = _FACES[fi]
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var lu: float = absf(u.x) * size.x + absf(u.y) * size.y + absf(u.z) * size.z
		var lv: float = absf(v.x) * size.x + absf(v.y) * size.y + absf(v.z) * size.z
		var origin_local: Vector3 = n * (absf(n.x) * half.x + absf(n.y) * half.y + absf(n.z) * half.z) - u * lu * 0.5 - v * lv * 0.5
		# subdivision along v for wall grime gradient
		var cuts: Array[float] = [0.0]
		var vertical := absf(n.y) < 0.5
		if vertical and dirt > 0.0 and lv > 1.8:
			cuts.append(1.0 / lv)
			if lv > 3.6:
				cuts.append(2.2 / lv)
		cuts.append(1.0)
		var w_n := (xf.basis * n).normalized()
		for ci in range(cuts.size() - 1):
			var v0 := cuts[ci] * lv
			var v1 := cuts[ci + 1] * lv
			var corners := [
				origin_local + v * v0,
				origin_local + u * lu + v * v0,
				origin_local + u * lu + v * v1,
				origin_local + v * v1,
			]
			var wp: Array[Vector3] = []
			var uvs: Array[Vector2] = []
			var cols: Array[Color] = []
			for k in 4:
				var lp: Vector3 = corners[k]
				var w := xf * lp
				wp.append(w)
				var src := w if aligned else lp
				var uvp: Vector2
				if absf(n.y) > 0.5:
					uvp = Vector2(src.x, src.z)
				elif absf(n.x) > 0.5:
					uvp = Vector2(src.z, -src.y)
				else:
					uvp = Vector2(src.x, -src.y)
				uvs.append(uvp / tile + uv_off)
				var shade := base_tint
				if vertical and dirt > 0.0:
					var hgt := w.y - ground_y
					shade *= 1.0 - dirt * 0.38 * exp(-maxf(hgt, 0.0) / 0.95)
				elif n.y < -0.5:
					shade *= 0.8
				cols.append(Color(shade, shade, shade * 1.01, 1.0))
			# winding: Godot front faces are clockwise
			var order := [0, 1, 2, 0, 2, 3]
			var cr := (wp[1] - wp[0]).cross(wp[2] - wp[0])
			if cr.dot(w_n) > 0.0:
				order = [0, 2, 1, 0, 3, 2]
			for idx in order:
				st.set_normal(w_n)
				st.set_uv(uvs[idx])
				st.set_color(cols[idx])
				st.add_vertex(wp[idx])
	b["n"] += 1

# ------------------------------------------------------------------ composite helpers

## Wall along X (constant z) or along Z (constant x), with openings.
## openings: [{"from": f, "to": t, "bottom": y, "top": y, "kind": "door"|"window"|"gap"}] in world coords along the wall.
func wall(along_x: bool, fixed: float, from: float, to: float, base_y: float, height: float, thick: float, mat: Variant, openings: Array = [], opts: Dictionary = {}) -> void:
	var ops := openings.duplicate()
	ops.sort_custom(func(a, b): return a["from"] < b["from"])
	var cursor := from
	for o in ops:
		var of: float = o["from"]
		var ot: float = o["to"]
		var ob: float = o.get("bottom", 0.0)
		var otop: float = o.get("top", height)
		if of > cursor:
			_wall_piece(along_x, fixed, cursor, of, base_y, base_y + height, thick, mat, opts)
		if ob > 0.0:
			_wall_piece(along_x, fixed, of, ot, base_y, base_y + ob, thick, mat, opts)
		if otop < height:
			_wall_piece(along_x, fixed, of, ot, base_y + otop, base_y + height, thick, mat, opts)
		if o.get("kind", "gap") == "window":
			var ww := ot - of
			var hh := otop - ob
			var win := GlassWindow.create(Vector3(ww, hh, 0.03))
			add_child(win)
			var c := (of + ot) * 0.5
			var y := base_y + (ob + otop) * 0.5
			if along_x:
				win.position = Vector3(c, y, fixed)
			else:
				win.position = Vector3(fixed, y, c)
				win.rotation_degrees = Vector3(0, 90, 0)
			# steel frame
			var fm := Mats.paint(Color(0.16, 0.17, 0.18), 0.45, 0.8)
			var t := thick + 0.06
			if along_x:
				box(Vector3(of + 0.04, y, fixed), Vector3(0.08, hh, t), fm, {"collide": false})
				box(Vector3(ot - 0.04, y, fixed), Vector3(0.08, hh, t), fm, {"collide": false})
				box(Vector3(c, base_y + ob + 0.04, fixed), Vector3(ww, 0.08, t), fm, {"collide": false})
				box(Vector3(c, base_y + otop - 0.04, fixed), Vector3(ww, 0.08, t), fm, {"collide": false})
				if ww > 2.5:
					box(Vector3(c, y, fixed), Vector3(0.05, hh, 0.05), fm, {"collide": false})
			else:
				box(Vector3(fixed, y, of + 0.04), Vector3(t, hh, 0.08), fm, {"collide": false})
				box(Vector3(fixed, y, ot - 0.04), Vector3(t, hh, 0.08), fm, {"collide": false})
				box(Vector3(fixed, base_y + ob + 0.04, c), Vector3(t, 0.08, ww), fm, {"collide": false})
				box(Vector3(fixed, base_y + otop - 0.04, c), Vector3(t, 0.08, ww), fm, {"collide": false})
				if ww > 2.5:
					box(Vector3(fixed, y, c), Vector3(0.05, hh, 0.05), fm, {"collide": false})
		elif o.get("kind", "gap") == "door":
			# steel door frame trim
			var fm2 := Mats.paint(Color(0.16, 0.17, 0.18), 0.5, 0.8)
			var t2 := thick + 0.04
			var c2 := (of + ot) * 0.5
			var ytop := base_y + otop
			if along_x:
				box(Vector3(of + 0.05, base_y + otop * 0.5, fixed), Vector3(0.1, otop, t2), fm2, {"collide": false})
				box(Vector3(ot - 0.05, base_y + otop * 0.5, fixed), Vector3(0.1, otop, t2), fm2, {"collide": false})
				box(Vector3(c2, ytop - 0.05, fixed), Vector3(ot - of, 0.1, t2), fm2, {"collide": false})
			else:
				box(Vector3(fixed, base_y + otop * 0.5, of + 0.05), Vector3(t2, otop, 0.1), fm2, {"collide": false})
				box(Vector3(fixed, base_y + otop * 0.5, ot - 0.05), Vector3(t2, otop, 0.1), fm2, {"collide": false})
				box(Vector3(fixed, ytop - 0.05, c2), Vector3(t2, 0.1, ot - of), fm2, {"collide": false})
		cursor = ot
	if cursor < to:
		_wall_piece(along_x, fixed, cursor, to, base_y, base_y + height, thick, mat, opts)

func _wall_piece(along_x: bool, fixed: float, a: float, b: float, y0: float, y1: float, thick: float, mat: Variant, opts: Dictionary) -> void:
	var ln := b - a
	var h := y1 - y0
	if ln <= 0.01 or h <= 0.01:
		return
	var c := (a + b) * 0.5
	var y := (y0 + y1) * 0.5
	var o := opts.duplicate()
	if not o.has("occluder"):
		o["occluder"] = h > 2.5 and ln > 3.0
	if along_x:
		box(Vector3(c, y, fixed), Vector3(ln, h, thick), mat, o)
	else:
		box(Vector3(fixed, y, c), Vector3(thick, h, ln), mat, o)

## Floor/roof slab covering [x0,x1]x[z0,z1] with top at y_top. holes: Array of Rect2(x, z, w, d).
func slab(x0: float, z0: float, x1: float, z1: float, y_top: float, thick: float, mat: Variant = "floor_worn", holes: Array = [], opts: Dictionary = {}) -> void:
	var xs: Array[float] = [x0, x1]
	var zs: Array[float] = [z0, z1]
	for h in holes:
		var r: Rect2 = h
		for x in [r.position.x, r.end.x]:
			if x > x0 and x < x1:
				xs.append(x)
		for z in [r.position.y, r.end.y]:
			if z > z0 and z < z1:
				zs.append(z)
	xs.sort()
	zs.sort()
	var o := opts.duplicate()
	if not o.has("dirt"):
		o["dirt"] = 0.0
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var cx := (xs[i] + xs[i + 1]) * 0.5
			var cz := (zs[j] + zs[j + 1]) * 0.5
			var inside := false
			for h in holes:
				if (h as Rect2).has_point(Vector2(cx, cz)):
					inside = true
					break
			if inside or xs[i + 1] - xs[i] < 0.01 or zs[j + 1] - zs[j] < 0.01:
				continue
			box(Vector3(cx, y_top - thick * 0.5, cz), Vector3(xs[i + 1] - xs[i], thick, zs[j + 1] - zs[j]), mat, o)

## Straight staircase. `from` is the bottom-front centre of the lowest tread, `dir_deg` the yaw
## (0 = towards -Z, 90 = towards -X...). Returns the top end position (centre of last tread top edge).
func stairs(from: Vector3, dir_deg: float, width: float, rise: float, mat: Variant = "diamond_plate", opts: Dictionary = {}) -> Vector3:
	var riser_h := 0.18
	var n := maxi(int(round(rise / riser_h)), 2)
	var r := rise / n
	var tread := float(opts.get("tread", 0.28))
	var run := tread * n
	var fwd := Vector3(-sin(deg_to_rad(dir_deg)), 0, -cos(deg_to_rad(dir_deg)))
	var yaw := Vector3(0, dir_deg, 0)
	var side_mat: Variant = opts.get("side_mat", "wall_dark")
	for i in n:
		var top := from.y + r * (i + 1)
		var base_y := from.y - float(opts.get("depth", 0.0))
		var h := top - base_y
		var c := from + fwd * (tread * (i + 0.5))
		c.y = base_y + h * 0.5
		# collision: solid column to the floor so props/shots behave
		box(c, Vector3(width, h, tread), null, {"rot": yaw, "surface": "metal" if str(mat) in ["diamond_plate", "corrugated"] else "concrete", "layer": "steps"})
		# visual: tread slab + riser
		var vc := from + fwd * (tread * (i + 0.5))
		vc.y = top - 0.04
		box(vc, Vector3(width, 0.08, tread + 0.02), mat, {"rot": yaw, "collide": false, "dirt": 0.0, "tint": 0.04})
		var rc := from + fwd * (tread * i)
		rc.y = top - r * 0.5
		box(rc, Vector3(width, r, 0.05), "wall_dark", {"rot": yaw, "collide": false, "dirt": 0.0})
	# smooth slope for characters (through the middle of each tread)
	var length := sqrt(run * run + rise * rise)
	var pitch := atan2(rise, run)
	var mid := from + fwd * (run * 0.5) + Vector3(0, rise * 0.5 + r * 0.5 - 0.16, 0)
	var hull_rot := Vector3(rad_to_deg(pitch) * 1.0, dir_deg, 0)
	# rotate about the local X axis so +pitch lifts the far (-Z local) end
	box(mid, Vector3(width, 0.3, length), null, {"rot": hull_rot, "layer": "ramp", "surface": "metal"})
	# concrete stringers on both sides + underside slab
	var side_h := 0.5
	for sgn: float in [-1.0, 1.0]:
		var off := Vector3(-fwd.z, 0, fwd.x) * (width * 0.5 + 0.08) * sgn
		var sc := from + fwd * (run * 0.5) + off + Vector3(0, rise * 0.5 + r * 0.5, 0)
		box(sc, Vector3(0.16, side_h, length), side_mat, {"rot": hull_rot, "collide": false, "dirt": 0.0})
	var under := from + fwd * (run * 0.5) + Vector3(0, rise * 0.5 - 0.2, 0)
	box(under, Vector3(width + 0.3, 0.12, length), side_mat, {"rot": hull_rot, "collide": false, "dirt": 0.0})
	if opts.get("rails", true):
		var top_pos := from + fwd * run + Vector3(0, rise, 0)
		for sgn: float in [-1.0, 1.0]:
			var off2 := Vector3(-fwd.z, 0, fwd.x) * (width * 0.5 + 0.08) * sgn
			if opts.get("rail_side", 0) == 0 or opts.get("rail_side", 0) == sgn:
				rail(from + off2 + Vector3(0, 0.0, 0), top_pos + off2, 0.95, true)
	return from + fwd * run + Vector3(0, rise, 0)

## Smooth walkable slope (box) from a (low end) to b (high end), centre-line, with width and thickness.
func ramp(a: Vector3, b: Vector3, width: float, thick: float = 0.3, mat: Variant = "floor_worn", opts: Dictionary = {}) -> void:
	var d := b - a
	var horiz := Vector2(d.x, d.z).length()
	var pitch := atan2(d.y, horiz)
	var yaw := atan2(-d.x, -d.z)   # forward = -Z rotated by yaw
	var length := d.length()
	var mid := (a + b) * 0.5 - Vector3(0, thick * 0.5, 0).rotated(Vector3.RIGHT, 0)
	# place so the top surface runs through a..b
	var up := Vector3(0, 1, 0)
	var basis := Basis.from_euler(Vector3(pitch, yaw, 0), EULER_ORDER_YXZ)
	up = basis * Vector3.UP
	mid = (a + b) * 0.5 - up * thick * 0.5
	var rot_deg := basis.get_euler(EULER_ORDER_YXZ) * (180.0 / PI)
	var o := opts.duplicate()
	o["rot"] = rot_deg
	box(mid, Vector3(width, thick, length), mat, o)

## Industrial railing between two points (posts + two rails), with optional invisible collider.
func rail(a: Vector3, b: Vector3, height: float = 1.05, collide: bool = true) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 0.05:
		return
	var steel := Mats.paint(Color(0.2, 0.21, 0.22), 0.45, 0.85)
	var yaw := atan2(d.x, d.z)
	var pitch := -atan2(d.y, Vector2(d.x, d.z).length())
	var rot := Vector3(rad_to_deg(pitch), rad_to_deg(yaw), 0)
	var mid := (a + b) * 0.5
	for h in [height, height * 0.55, 0.12]:
		box(mid + Vector3(0, h, 0), Vector3(0.045, 0.045, ln), steel, {"rot": rot, "collide": false, "dirt": 0.0, "tint": 0.0})
	var posts := maxi(int(ln / 1.6), 1)
	for i in posts + 1:
		var p := a + d * (float(i) / posts)
		box(p + Vector3(0, height * 0.5, 0), Vector3(0.05, height, 0.05), steel, {"collide": false, "dirt": 0.0, "tint": 0.0})
	if collide:
		box(mid + Vector3(0, height * 0.5, 0), Vector3(0.08, height, ln), null, {"rot": rot, "surface": "metal"})

## Rectangular perimeter rail (list of corner points, closed or open).
func rail_loop(points: Array, closed: bool = false, height: float = 1.05, skip_segments: Array = []) -> void:
	var n := points.size()
	for i in n - (0 if closed else 1):
		if i in skip_segments:
			continue
		rail(points[i], points[(i + 1) % n], height)

## Vertical pillar with a base and capital.
func pillar(center_xz: Vector2, y0: float, y1: float, size: float = 0.8, mat: Variant = "wall_board") -> void:
	box(Vector3(center_xz.x, (y0 + y1) * 0.5, center_xz.y), Vector3(size, y1 - y0, size), mat, {"occluder": false})

func interior(a: Vector3, b: Vector3, kind: String = "indoor") -> void:
	var box_ := AABB(Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z)), Vector3(absf(b.x - a.x), absf(b.y - a.y), absf(b.z - a.z)))
	interiors.append({"box": box_, "kind": kind})

func interior_kind_at(p: Vector3) -> String:
	var best := ""
	for it in interiors:
		if (it["box"] as AABB).has_point(p):
			var k: String = it["kind"]
			if best == "" or k == "tunnel":
				best = k
	return best

# ------------------------------------------------------------------ finish

func finish() -> void:
	var meshes := 0
	for key in _batches:
		var b: Dictionary = _batches[key]
		var st: SurfaceTool = b["st"]
		st.generate_tangents()
		var mesh := st.commit()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = b["mat"]
		mi.name = "M_" + str(b["zone"]) + "_" + str(meshes)
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		add_child(mi)
		meshes += 1
	_batches.clear()
	print("MapBuilder: %d boxes -> %d meshes, %d collision bodies" % [_count_boxes, meshes, _bodies.size()])
