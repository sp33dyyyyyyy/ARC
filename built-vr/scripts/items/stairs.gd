class_name Stairs
extends RefCounted
## A ready-cut stair stringer: a C16 board, 47 mm thick and as deep as the notches need, sawn into steps of a 175 mm
## rise and a 250 mm going (about 35 degrees, the usual domestic stair). Make a stair from two of them standing on their
## foot about 0.9 m apart, with a board across each notch for a tread (nail or screw it down). Cut one shorter with the
## saw, or notch your own with the jigsaw. The shape is a set of convex blocks, so it is a real, cuttable, nailable piece.
## Local frame: x across the thickness, z is the going (forward), y up, the foot at the floor.

const THICK := 0.047
const RISE := 0.175
const GOING := 0.25
const THROAT := 0.1             # the wood left under the deepest part of each notch (perpendicular to the slope)

## The profile in (z, y) of a stringer for `steps` risers.
static func profile(steps: int, rise := RISE, going := GOING) -> PackedVector2Array:
	var slope := rise / going
	var cos_t := going / sqrt(going * going + rise * rise)
	var drop := THROAT / cos_t
	var z0 := drop / slope                     # where the underside meets the floor
	var top: Array = [Vector2(0.0, 0.0)]
	for i in steps:
		top.append(Vector2(float(i) * going, float(i + 1) * rise))
		top.append(Vector2(float(i + 1) * going, float(i + 1) * rise))
	var pts: Array = [Vector2(0.0, 0.0), Vector2(z0, 0.0), Vector2(float(steps) * going, float(steps) * rise - drop)]
	for k in range(top.size() - 1, 0, -1):
		pts.append(top[k])
	return PackedVector2Array(pts)

## A convex prism from a convex 2D polygon (z, y), thickness across x.
static func _prism(poly: PackedVector2Array) -> ConvexSolid:
	var s := ConvexSolid.new()
	var h := THICK * 0.5
	var c2 := Vector2.ZERO
	for p in poly:
		c2 += p
	c2 /= poly.size()
	var centre := Vector3(0.0, c2.y, c2.x)
	var polys: Array = []
	var cap_a := PackedVector3Array()
	var cap_b := PackedVector3Array()
	for p in poly:
		cap_a.append(Vector3(-h, p.y, p.x))
		cap_b.append(Vector3(h, p.y, p.x))
	polys.append(cap_a)
	polys.append(cap_b)
	for i in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		polys.append(PackedVector3Array([Vector3(-h, p.y, p.x), Vector3(h, p.y, p.x), Vector3(h, q.y, q.x), Vector3(-h, q.y, q.x)]))
	for poly3 in polys:
		var f: PackedVector3Array = poly3
		var mid := Vector3.ZERO
		for v in f:
			mid += v
		mid /= f.size()
		if ConvexSolid._normal(f).dot(mid - centre) < 0.0:
			f.reverse()
		s.faces.append(f)
		s.cut_flags.append(false)
	return s

static func stringer(steps: int, rise := RISE, going := GOING) -> Grabbable:
	steps = clampi(steps, 2, 12)
	var outline := profile(steps, rise, going)
	var convex: Array = Geometry2D.decompose_polygon_in_convex(outline)
	if convex.is_empty():
		var rev := outline.duplicate()
		rev.reverse()
		convex = Geometry2D.decompose_polygon_in_convex(rev)
	var parts: Array = []
	for poly in convex:
		parts.append(_prism(poly))
	if parts.is_empty():
		return null
	var solid := CompoundSolid.from_parts(parts)
	var c := solid.centroid()
	solid.translate(-c)
	var g := Cutter.make_piece(solid, "c16")
	if g != null:
		g.set_meta("stair_steps", steps)
	return g
