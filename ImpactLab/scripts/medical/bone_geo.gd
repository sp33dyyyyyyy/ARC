class_name BoneGeo
extends RefCounted
## Optimised procedural bone-piece geometry used by the anatomy and X-ray views.
## A bone is drawn as a few tube pieces (a shaft with slightly flared ends, optionally domed)
## whose end faces can be cut at an angle, so a fracture is real geometry: the pieces can be
## displaced, rotated and shortened independently. A whole fractured bone is 2 to 10 small
## pieces (a few hundred triangles) and is rebuilt only when the patient's bones change.

## One tube piece along local Y from y0 (upper end) down to y1.
## cut0/cut1 are (amplitude in metres, azimuth in radians): the end face is the plane
## y = y_end + amplitude * cos(angle - azimuth), so a big amplitude is a long oblique or spiral cut.
static func piece(radius: float, y0: float, y1: float, cut0: Vector2, cut1: Vector2, segs: int, dome0: bool, dome1: bool, flare: float = 1.12) -> Dictionary:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var ring_t := [0.0, 0.1, 0.9, 1.0]
	var ring_r := [1.0, flare, flare, 1.0]
	if dome0:
		ring_r[0] = 0.55
	if dome1:
		ring_r[3] = 0.55
	var rings := ring_t.size()
	for ri in rings:
		var t: float = ring_t[ri]
		var rr: float = radius * float(ring_r[ri])
		for s in segs:
			var a := TAU * float(s) / float(segs)
			var ya := lerpf(y0 + cut0.x * cos(a - cut0.y), y1 + cut1.x * cos(a - cut1.y), t)
			v.append(Vector3(cos(a) * rr, ya, sin(a) * rr))
			n.append(Vector3(cos(a), 0.0, sin(a)))
	for ri in rings - 1:
		for s in segs:
			var s2 := (s + 1) % segs
			var a0 := ri * segs + s
			var a1 := ri * segs + s2
			var b0 := (ri + 1) * segs + s
			var b1 := (ri + 1) * segs + s2
			idx.append_array([a0, b0, a1, a1, b0, b1])
	# end faces: a fan to a centre vertex (flat when cut, a dome when rounded)
	for end in 2:
		var ri := 0 if end == 0 else rings - 1
		var cut: Vector2 = cut0 if end == 0 else cut1
		var yc := (y0 if end == 0 else y1) + (radius * 0.45 * (1.0 if end == 0 else -1.0) if (dome0 if end == 0 else dome1) else 0.0)
		var ci := v.size()
		v.append(Vector3(0.0, yc, 0.0))
		n.append(Vector3(0.0, 1.0 if end == 0 else -1.0, 0.0))
		for s in segs:
			var s2 := (s + 1) % segs
			var a := ri * segs + s
			var b := ri * segs + s2
			if end == 0:
				idx.append_array([ci, a, b])
			else:
				idx.append_array([ci, b, a])
		# the cap ring normals point along the axis so the flat face shades like a face
		for s in segs:
			n[ri * segs + s] = (n[ri * segs + s] + Vector3(0.0, 1.0 if end == 0 else -1.0, 0.0) * (0.35 if not (dome0 if end == 0 else dome1) else 0.9)).normalized()
	return {"v": v, "n": n, "i": idx}

static func transformed(prim: Dictionary, xf: Transform3D) -> Dictionary:
	var v: PackedVector3Array = prim["v"]
	var n: PackedVector3Array = prim["n"]
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	ov.resize(v.size())
	on.resize(v.size())
	var nb := xf.basis.inverse().transposed()
	for i in v.size():
		ov[i] = xf * v[i]
		on[i] = (nb * n[i]).normalized()
	return {"v": ov, "n": on, "i": prim["i"]}

## The fragment pose of the distal piece: rotation about the fracture plane plus a translation.
static func fragment_xf(pivot_y: float, ang: Vector2, twist_deg: float, disp: Vector3) -> Transform3D:
	var b := Basis(Vector3.RIGHT, deg_to_rad(ang.x)) * Basis(Vector3.BACK, deg_to_rad(ang.y)) * Basis(Vector3.UP, deg_to_rad(twist_deg))
	var pv := Vector3(0.0, pivot_y, 0.0)
	return Transform3D(b, pv - b * pv + disp)

## Pieces of a fractured long bone, in the bone's local space (axis = Y, centred on 0).
## Returns [{prim, colour_key}], where colour_key is "bone", "shard" or "plate" so the caller can pick colours.
static func fractured(length: float, radius: float, fx: Dictionary, segs: int, max_shards: int) -> Array:
	var out: Array = []
	var type := str(fx["type"])
	var t: float = float(fx["pos"])
	var py: float = length * 0.5 - length * t
	var az: float = deg_to_rad(float(fx["az"]))
	var tilt: float = float(fx["tilt"])
	var amp: float = tan(deg_to_rad(clampf(tilt, 0.0, 78.0))) * radius
	if type == "spiral":
		amp = maxf(amp, radius * 2.6)
	var disp: Vector3 = fx["disp"]
	var ang: Vector2 = fx["ang"]
	var twist: float = float(fx["twist"])
	var top := length * 0.5
	var bot := -length * 0.5
	match type:
		"partial":
			# one piece with a small kink and a crack; the crack itself is drawn by the caller
			var whole := piece(radius, top, bot, Vector2.ZERO, Vector2.ZERO, segs, true, true)
			out.append({"prim": transformed(whole, fragment_xf(py, ang * 0.5, 0.0, Vector3.ZERO)), "key": "bone"})
		"complete", "spiral":
			var prox := piece(radius, top, py, Vector2.ZERO, Vector2(amp, az), segs, true, false)
			var dist := piece(radius, py, bot, Vector2(amp, az), Vector2.ZERO, segs, false, true)
			out.append({"prim": prox, "key": "bone"})
			out.append({"prim": transformed(dist, fragment_xf(py, ang, twist, disp)), "key": "bone"})
		"compression":
			var hv := minf(length * 0.14, 0.045)
			var c: float = float(fx["collapse"])
			var yh := py + hv * 0.5
			var yl := py - hv * 0.5
			var prox2 := piece(radius, top, yh, Vector2.ZERO, Vector2.ZERO, segs, true, false)
			var block := piece(radius * (1.0 + 0.5 * c), yh, yl + hv * c, Vector2(hv * 0.35 * ang.x / 12.0, 0.0), Vector2.ZERO, segs, false, false, 1.0)
			var dist2 := piece(radius, yl, bot, Vector2.ZERO, Vector2.ZERO, segs, false, true)
			out.append({"prim": prox2, "key": "bone"})
			out.append({"prim": block, "key": "bone"})
			out.append({"prim": transformed(dist2, Transform3D(Basis.IDENTITY, Vector3(0.0, hv * c, 0.0))), "key": "bone"})
		"comminuted":
			var gap := radius * 0.5
			var prox3 := piece(radius, top, py + gap * 0.5, Vector2.ZERO, Vector2(amp, az), segs, true, false)
			var dist3 := piece(radius, py - gap * 0.5, bot, Vector2(amp, az + PI), Vector2.ZERO, segs, false, true)
			out.append({"prim": prox3, "key": "bone"})
			out.append({"prim": transformed(dist3, fragment_xf(py, ang, twist, disp)), "key": "bone"})
			var spread := clampf(0.35 + Vector2(disp.x, disp.z).length() / maxf(radius, 0.001) * 0.4 + ang.length() / 14.0, 0.35, 1.4)
			var shards: Array = fx["shards"]
			var k := 0
			for sh in shards:
				if k >= max_shards:
					break
				var off: Array = sh["off"]
				var s: float = float(sh["s"])
				var sp := piece(radius * 0.55 * s, radius * (0.9 + s), -radius * (0.9 + s), Vector2(radius * 0.4, 0.0), Vector2(radius * 0.4, 1.0), maxi(5, segs - 2), false, false, 1.0)
				var rot := Basis(Vector3.RIGHT, deg_to_rad(float(sh["rot"]))) * Basis(Vector3.BACK, deg_to_rad(float(sh["rot"]) * 0.6))
				var pos := Vector3(float(off[0]) * radius * 1.7 * spread, py + float(sh["t"]) * length + (float(off[1])) * radius * 0.6, float(off[1]) * radius * 1.7 * spread)
				out.append({"prim": transformed(sp, Transform3D(rot, pos)), "key": "shard"})
				k += 1
		_:
			out.append({"prim": piece(radius, top, bot, Vector2.ZERO, Vector2.ZERO, segs, true, true), "key": "bone"})
	return out

## Surgical plate and screws drawn along a fixed fracture.
static func plate(length: float, radius: float, fx: Dictionary) -> Array:
	var out: Array = []
	var py: float = length * 0.5 - length * float(fx["pos"])
	var h := minf(length * 0.4, 0.14)
	var pl := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	out.append({"box": Transform3D(Basis.from_scale(Vector3(radius * 0.35, h, radius * 0.9)), Vector3(radius * 1.15, py, 0.0)), "key": "plate"})
	for k in 4:
		var yy := py + (float(k) - 1.5) * h * 0.24
		out.append({"sph": Transform3D(Basis.from_scale(Vector3(radius * 0.32, radius * 0.32, radius * 0.32)), Vector3(radius * 0.7, yy, 0.0)), "key": "plate"})
	return out
