class_name BoardGeo
extends RefCounted
## Shape helpers for timber pieces: which way a board runs, whether it is a bar or a sheet, and frames built from axes.
## Profile maths used by the structure and the rafter square.

static func dims(g: Grabbable) -> Dictionary:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for v in Cutter.solid_of(g).vertices():
		lo = lo.min(v)
		hi = hi.max(v)
	var ext := hi - lo
	var idx := [0, 1, 2]
	idx.sort_custom(func(a, b): return ext[a] > ext[b])
	return {"c": (lo + hi) * 0.5, "ext": ext, "L": idx[0], "W": idx[1], "T": idx[2]}

static func is_bar(d: Dictionary) -> bool:
	var e: Vector3 = d["ext"]
	return e[d["L"]] >= 2.5 * e[d["W"]] and e[d["L"]] >= 0.2

static func is_sheet(d: Dictionary) -> bool:
	var e: Vector3 = d["ext"]
	return e[d["W"]] >= 4.0 * e[d["T"]] and e[d["L"]] >= 0.3 and e[d["T"]] <= 0.05

static func col(b: Basis, i: int) -> Vector3:
	return b.x if i == 0 else (b.y if i == 1 else b.z)

static func unit(i: int) -> Vector3:
	return Vector3(1 if i == 0 else 0, 1 if i == 1 else 0, 1 if i == 2 else 0)

## A rotation whose local axis i maps to `ci` and local axis j to `cj` (unit, perpendicular); the third follows.
static func basis_from(i: int, ci: Vector3, j: int, cj: Vector3) -> Basis:
	var k := 3 - i - j
	var ck := ci.cross(cj) if j == (i + 1) % 3 else cj.cross(ci)
	var cols := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	cols[i] = ci
	cols[j] = cj
	cols[k] = ck
	return Basis(cols[0], cols[1], cols[2]).orthonormalized()

