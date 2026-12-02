class_name PathCut
extends RefCounted
## Cuts a solid along a drawn path, the way a jigsaw does: the blade travels along `axis`, so the cut surface is
## the path swept along that axis. The path (with a kerf's width) splits the solid's outline into regions; each
## region is cut into convex pieces and intersected with the solid, so every result is a valid rigid body shape.

const SIMPLIFY := 0.004     # path points closer than this to a straight run are dropped (m)
const MAX_PARTS := 40       # convex pieces per result; coarser paths are used if a curve needs more
const EDGE_REACH := 0.008   # a path end this near the surface counts as leaving the wood

## Returns the pieces (2 or more ConvexSolid / CompoundSolid, biggest first) or [] if the path does not part the solid.
## `path` is in the solid's local space. An open path must start and end at the surface, or it is a closed loop.
static func split(solid: ConvexSolid, axis: Vector3, path: PackedVector3Array, kerf: float, closed := false) -> Array:
	var a := axis.normalized()
	var ref := Vector3.UP if absf(a.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var u := a.cross(ref).normalized()
	var v := a.cross(u)
	var tol := SIMPLIFY
	for attempt in 3:
		var groups := _regions(solid, u, v, path, kerf, closed, tol)
		if groups.size() >= 2:
			var out := _pieces(solid, groups, u, v)
			if out.size() >= 2 or attempt == 2:
				return out
			if out.size() == 1:
				return []
		elif attempt == 2 or groups.size() < 2:
			return []
		tol *= 2.0
	return []

static func _regions(solid: ConvexSolid, u: Vector3, v: Vector3, path: PackedVector3Array, kerf: float, closed: bool, tol: float) -> Array:
	var pts: Array = []
	for p in path:
		pts.append(Vector2(p.dot(u), p.dot(v)))
	if closed and pts.size() > 2 and (pts[0] as Vector2).distance_to(pts[-1]) < 0.02:
		pts.pop_back()
	pts = _simplify(pts, tol, closed)
	if pts.size() < 3 and closed:
		return []
	if pts.size() < 2:
		return []
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for q in solid.vertices():
		var p2 := Vector2(q.dot(u), q.dot(v))
		lo = lo.min(p2)
		hi = hi.max(p2)
	var pad := 0.25
	var box := PackedVector2Array([Vector2(lo.x - pad, lo.y - pad), Vector2(hi.x + pad, lo.y - pad), Vector2(hi.x + pad, hi.y + pad), Vector2(lo.x - pad, hi.y + pad)])
	var diag := (hi - lo).length() + 1.0
	var groups: Array = []
	if closed:
		var loop := PackedVector2Array(pts)
		if _area(loop) < 0.0:
			loop.reverse()
		var inner := Geometry2D.offset_polygon(loop, -kerf * 0.5, Geometry2D.JOIN_SQUARE)
		var outer := Geometry2D.offset_polygon(loop, kerf * 0.5, Geometry2D.JOIN_SQUARE)
		var inner_polys: Array = []
		for poly in inner:
			if _area(poly) > 0.0:
				inner_polys.append(poly)
		var cx := (lo.x + hi.x) * 0.5
		var halves := [
			PackedVector2Array([Vector2(lo.x - pad, lo.y - pad), Vector2(cx, lo.y - pad), Vector2(cx, hi.y + pad), Vector2(lo.x - pad, hi.y + pad)]),
			PackedVector2Array([Vector2(cx, lo.y - pad), Vector2(hi.x + pad, lo.y - pad), Vector2(hi.x + pad, hi.y + pad), Vector2(cx, hi.y + pad)]),
		]
		var ring: Array = []
		for h in halves:
			var regs: Array = [h]
			for o in outer:
				regs = _subtract(regs, o)
			ring.append_array(regs)
		if inner_polys.is_empty() or ring.is_empty():
			return []
		groups.append(inner_polys)
		groups.append(ring)
		return groups
	var line: Array = pts.duplicate()
	var first_near := _near_surface(solid, u, v, line[0])
	var last_near := _near_surface(solid, u, v, line[-1])
	if first_near:
		line.insert(0, line[0] - ((line[1] - line[0]) as Vector2).normalized() * diag)
	if last_near:
		line.append(line[-1] + ((line[-1] - line[-2]) as Vector2).normalized() * diag)
	if not (first_near and last_near):
		return []
	var strips := Geometry2D.offset_polyline(PackedVector2Array(line), kerf * 0.5, Geometry2D.JOIN_SQUARE, Geometry2D.END_BUTT)
	var regions: Array = [box]
	for strip in strips:
		if _area(strip) > 0.0:
			regions = _subtract(regions, strip)
	for r in regions:
		groups.append([r])
	return groups

## True when the 2D point is within EDGE_REACH of (or outside) the solid's outline seen along the blade axis.
static func _near_surface(solid: ConvexSolid, u: Vector3, v: Vector3, p2: Vector2) -> bool:
	var best := -INF
	for part in (solid.part_list() if solid is CompoundSolid else [solid]):
		var pts := PackedVector2Array()
		for q in part.vertices():
			pts.append(Vector2(q.dot(u), q.dot(v)))
		var hull := Geometry2D.convex_hull(pts)
		if hull.size() > 1 and hull[0].is_equal_approx(hull[hull.size() - 1]):
			hull.remove_at(hull.size() - 1)
		if _area(hull) < 0.0:
			hull.reverse()
		var margin := INF
		for i in hull.size():
			var e := hull[(i + 1) % hull.size()] - hull[i]
			if e.length() < 1e-9:
				continue
			margin = minf(margin, (e.x * (p2.y - hull[i].y) - e.y * (p2.x - hull[i].x)) / e.length())
		best = maxf(best, margin)
	return best <= EDGE_REACH

static func _subtract(regions: Array, cutter: PackedVector2Array) -> Array:
	var out: Array = []
	for r in regions:
		var sign := signf(_area(r))
		for piece in Geometry2D.clip_polygons(r, cutter):
			if signf(_area(piece)) == sign and absf(_area(piece)) > 1e-8:
				out.append(piece)
	return out

static func _area(poly: PackedVector2Array) -> float:
	var s := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		s += p.x * q.y - q.x * p.y
	return s * 0.5

static func _simplify(pts: Array, tol: float, closed: bool) -> Array:
	if pts.size() < 3:
		return pts
	if closed:
		# split the loop at its two farthest-apart points and simplify each half
		var i0 := 0
		var j := 0
		var best := -1.0
		for i in pts.size():
			var d: float = (pts[i] as Vector2).distance_to(pts[0])
			if d > best:
				best = d
				j = i
		var h1 := _rdp(pts.slice(0, j + 1), tol)
		var h2 := _rdp(pts.slice(j) + [pts[0]], tol)
		var out: Array = h1.slice(0, h1.size() - 1) + h2.slice(0, h2.size() - 1)
		return out
	return _rdp(pts, tol)

static func _rdp(pts: Array, tol: float) -> Array:
	if pts.size() < 3:
		return pts
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[-1]
	var worst := 0.0
	var idx := -1
	for i in range(1, pts.size() - 1):
		var d := _seg_dist(pts[i], a, b)
		if d > worst:
			worst = d
			idx = i
	if worst <= tol:
		return [a, b]
	var left := _rdp(pts.slice(0, idx + 1), tol)
	var right := _rdp(pts.slice(idx), tol)
	return left.slice(0, left.size() - 1) + right

static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-12:
		return p.distance_to(a)
	return p.distance_to(a + ab * clampf((p - a).dot(ab) / l2, 0.0, 1.0))

# ------------------------------------------------------------------ 2D regions -> convex 3D pieces
static func _pieces(solid: ConvexSolid, groups: Array, u: Vector3, v: Vector3) -> Array:
	var sources: Array = solid.part_list() if solid is CompoundSolid else [solid]
	var results: Array = []
	for g in groups:
		var parts: Array = []
		for poly in g:
			var polygon: PackedVector2Array = poly
			if _area(polygon) < 0.0:
				polygon.reverse()
			var convex: Array = Geometry2D.decompose_polygon_in_convex(polygon)
			if convex.is_empty():
				convex = [polygon]
			for cp in convex:
				var c: PackedVector2Array = cp
				if _area(c) < 0.0:
					c.reverse()
				for src in sources:
					var piece := _prism_part(src, c, u, v)
					if piece != null and piece.volume() > ConvexSolid.MIN_VOLUME:
						parts.append(piece)
		if parts.is_empty():
			continue
		var s := CompoundSolid.from_parts(parts)
		if s.volume() > ConvexSolid.MIN_VOLUME:
			results.append(s)
	results.sort_custom(func(x, y): return x.volume() > y.volume())
	return results

# The part of `part` inside the convex polygon `poly` (counter-clockwise in (u, v)) swept along the axis.
static func _prism_part(part: ConvexSolid, poly: PackedVector2Array, u: Vector3, v: Vector3) -> ConvexSolid:
	var cur: ConvexSolid = part
	for i in poly.size():
		var p0 := poly[i]
		var p1 := poly[(i + 1) % poly.size()]
		var e := p1 - p0
		if e.length() < 1e-6:
			continue
		var m2 := Vector2(-e.y, e.x).normalized()   # inward for a counter-clockwise polygon
		var m := u * m2.x + v * m2.y
		var c := m2.dot(p0)
		var r := cur.slice(m, c)
		if r.size() == 2:
			cur = r[0]
		elif m.dot(cur.centroid()) - c < 0.0:
			return null
	return cur

## Routs a groove: the wood within `width` of the path is removed from the surface down `depth` (along `axis`, the way
## the bit points). Returns the grooved solid (one piece, usually compound) or null if nothing could be cut.
static func groove(solid: ConvexSolid, axis: Vector3, path: PackedVector3Array, width: float, depth: float) -> ConvexSolid:
	var a := axis.normalized()
	var ref := Vector3.UP if absf(a.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var u := a.cross(ref).normalized()
	var v := a.cross(u)
	var pts: Array = []
	for p in path:
		pts.append(Vector2(p.dot(u), p.dot(v)))
	pts = _simplify(pts, 0.0012, false)
	if pts.size() < 2:
		return null
	var strips: Array = []     # the groove's outline(s)
	var holes: Array = []      # islands left inside a groove that closes on itself
	var closed := pts.size() >= 4 and (pts[0] as Vector2).distance_to(pts[-1]) < 0.015
	if closed:
		var loop := PackedVector2Array(pts.slice(0, pts.size() - 1))
		if _area(loop) < 0.0:
			loop.reverse()
		for s in Geometry2D.offset_polygon(loop, width * 0.5, Geometry2D.JOIN_SQUARE):
			if _area(s) > 0.0:
				strips.append(s)
		for s in Geometry2D.offset_polygon(loop, -width * 0.5, Geometry2D.JOIN_SQUARE):
			if _area(s) > 1e-8:
				holes.append(s)
	else:
		for s in Geometry2D.offset_polyline(PackedVector2Array(pts), width * 0.5, Geometry2D.JOIN_SQUARE, Geometry2D.END_ROUND):
			if _area(s) > 0.0:
				strips.append(s)
			elif absf(_area(s)) > 1e-8:
				var hp: PackedVector2Array = s
				hp.reverse()
				holes.append(hp)
	if strips.is_empty():
		return null
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for q in solid.vertices():
		var p2 := Vector2(q.dot(u), q.dot(v))
		lo = lo.min(p2)
		hi = hi.max(p2)
	var pad := 0.25
	var s_lo := Vector2(INF, INF)
	var s_hi := Vector2(-INF, -INF)
	for s in strips:
		for p2 in s:
			s_lo = s_lo.min(p2)
			s_hi = s_hi.max(p2)
	var c := (s_lo + s_hi) * 0.5
	var l := lo - Vector2(pad, pad)
	var h := hi + Vector2(pad, pad)
	# four quadrants meeting at the groove's centre: the groove always crosses their dividing lines, so no region has a hole
	var quads := [
		PackedVector2Array([Vector2(l.x, l.y), Vector2(c.x, l.y), Vector2(c.x, c.y), Vector2(l.x, c.y)]),
		PackedVector2Array([Vector2(c.x, l.y), Vector2(h.x, l.y), Vector2(h.x, c.y), Vector2(c.x, c.y)]),
		PackedVector2Array([Vector2(c.x, c.y), Vector2(h.x, c.y), Vector2(h.x, h.y), Vector2(c.x, h.y)]),
		PackedVector2Array([Vector2(l.x, c.y), Vector2(c.x, c.y), Vector2(c.x, h.y), Vector2(l.x, h.y)]),
	]
	var regions: Array = []       # wood left whole (outside the groove, and any island inside it)
	var strip_pieces: Array = []  # the groove itself, where the wood below the floor stays
	for qd in quads:
		var rs: Array = [qd]
		for s in strips:
			rs = _subtract(rs, s)
		regions.append_array(rs)
		for hp in holes:
			for isle in Geometry2D.intersect_polygons(qd, hp):
				if _area(isle) > 1e-8:
					regions.append(isle)
		for s in strips:
			var sp: Array = []
			for piece in Geometry2D.intersect_polygons(qd, s):
				if _area(piece) > 1e-8:
					sp.append(piece)
			for hp in holes:
				sp = _subtract(sp, hp)
			strip_pieces.append_array(sp)
	var sources: Array = solid.part_list() if solid is CompoundSolid else [solid]
	var top := INF
	for q in solid.vertices():
		top = minf(top, q.dot(a))
	var parts: Array = []
	for poly in regions:
		for conv in _convex_parts(poly):
			for src in sources:
				var piece := _prism_part(src, conv, u, v)
				if piece != null and piece.volume() > ConvexSolid.MIN_VOLUME:
					parts.append(piece)
	var floor_d := top + depth
	for s in strip_pieces:
		for conv in _convex_parts(s):
			for src in sources:
				var piece := _prism_part(src, conv, u, v)
				if piece == null:
					continue
				var r := piece.slice(a, floor_d)       # keep the wood below the groove floor
				var keep: ConvexSolid = null
				if r.size() == 2:
					keep = r[0]
				elif a.dot(piece.centroid()) - floor_d >= 0.0:
					keep = r[0]
				if keep != null and keep.volume() > ConvexSolid.MIN_VOLUME:
					parts.append(keep)
	if parts.is_empty():
		return null
	return CompoundSolid.from_parts(parts)

static func _convex_parts(poly: PackedVector2Array) -> Array:
	var polygon := poly
	if _area(polygon) < 0.0:
		polygon.reverse()
	var convex: Array = Geometry2D.decompose_polygon_in_convex(polygon)
	if convex.is_empty():
		convex = [polygon]
	var out: Array = []
	for cp in convex:
		var cc: PackedVector2Array = cp
		if _area(cc) < 0.0:
			cc.reverse()
		out.append(cc)
	return out
