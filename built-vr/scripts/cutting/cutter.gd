class_name Cutter
extends RefCounted

const KERF_WIDTH := 0.003    # metres of wood the saw turns to sawdust
const SEPARATION := 0.002    # each half is shifted this much further apart when it parts
const KICK_SPEED := 0.45     # and pushed apart at this speed, so a finished cut is unmistakable
## Turns a completed saw cut into two real rigid bodies: recentred, remassed, with convex collision.

static func solid_of(g: Grabbable) -> ConvexSolid:
	if g.has_meta("solid"):
		return g.get_meta("solid")
	return ConvexSolid.from_box(Spawner.piece_size(g))

## Slices `g` by the world-space plane through `point_world` with normal `n_world`.
## Returns the new pieces ([] if nothing was cut: plane misses, sliver, or the object cap is full).
static func cut(g: Grabbable, n_world: Vector3, point_world: Vector3, topple_dir := Vector3.ZERO) -> Array:
	if not is_instance_valid(g) or not g.is_inside_tree():
		return []
	if ObjectBudget.active() >= ObjectBudget.limit:
		return []
	if int(g.get_meta("fastener_count", 0)) > 0:
		return []   # nails and screws would wreck the blade: pull them first
	var xf := g.global_transform
	var n_l := (xf.basis.transposed() * n_world).normalized()
	var d_l := n_l.dot(xf.affine_inverse() * point_world)
	var solid := solid_of(g)
	var parts := _kerf_slice(solid, n_l, d_l)
	if parts.size() < 2:
		return []

	var made := _replace(g, parts)
	var pieces: Array = made["pieces"]
	var centres: Array = made["centres"]
	if pieces.size() == 2 and g_had_crown(made):
		_topple(pieces, topple_dir, point_world)
	elif pieces.size() == 2:
		var push := n_world.normalized()
		pieces[0].global_position += push * SEPARATION     # pieces[0] is the +n side
		pieces[1].global_position -= push * SEPARATION
		pieces[0].linear_velocity += push * KICK_SPEED
		pieces[1].linear_velocity -= push * KICK_SPEED
	if made["marks"].size() > 0 and pieces.size() == 2:
		_distribute_marks(made["marks"], n_l, d_l, pieces, centres)
	_hand_over(made["holders"], pieces)
	return pieces

static func g_had_crown(made: Dictionary) -> bool:
	return bool(made.get("crowned", false))

## A tree cut through: the part with the crown leans away from `dir` (or a direction picked from where the cut was) and falls.
static func _topple(pieces: Array, dir: Vector3, at: Vector3) -> void:
	var up: Grabbable = null
	for p in pieces:
		if not bool(p.get_meta("rooted", false)):
			up = p
	if up == null:
		return
	var d := Vector3(dir.x, 0.0, dir.z)
	if d.length() < 0.1:
		var a := float(absi(hash(Vector2i(roundi(at.x * 10.0), roundi(at.z * 10.0))) % 628)) / 100.0
		d = Vector3(cos(a), 0.0, sin(a))
	d = d.normalized()
	up.linear_velocity += d * 0.3
	up.angular_velocity += Vector3.UP.cross(d) * 0.5     # rolling over in the direction d

## Cuts `g` along a drawn path (a jigsaw): `axis_world` is the way the blade points, `path_world` the blade's track.
## Returns the new pieces, or [] if the path did not part the wood (it stays in one piece).
static func cut_path(g: Grabbable, axis_world: Vector3, path_world: PackedVector3Array, closed := false) -> Array:
	if not is_instance_valid(g) or not g.is_inside_tree() or path_world.size() < 2:
		return []
	if ObjectBudget.active() >= ObjectBudget.limit:
		return []
	if int(g.get_meta("fastener_count", 0)) > 0:
		return []
	var inv := g.global_transform.affine_inverse()
	var axis_l := (g.global_transform.basis.transposed() * axis_world).normalized()
	var path_l := PackedVector3Array()
	for p in path_world:
		path_l.append(inv * p)
	var parts := PathCut.split(solid_of(g), axis_l, path_l, KERF_WIDTH * 0.8, closed)
	if parts.size() < 2:
		return []
	var made := _replace(g, parts)
	var pieces: Array = made["pieces"]
	var centres: Array = made["centres"]
	if pieces.size() >= 2:
		var all_c := Vector3.ZERO
		for p in pieces:
			all_c += p.global_position
		all_c /= pieces.size()
		for p in pieces:
			var away: Vector3 = p.global_position - all_c
			away.y = 0.0
			if away.length() > 0.005:
				var dir := away.normalized()
				p.global_position += dir * SEPARATION
				p.linear_velocity += dir * KICK_SPEED
	if made["marks"].size() > 0:
		_distribute_marks_by_solid(made["marks"], pieces, centres)
	_hand_over(made["holders"], pieces)
	return pieces

## Routs a groove along a path (a router): returns the replacement piece (the board is rebuilt with the groove in
## it), or null if nothing was cut.
static func groove(g: Grabbable, axis_world: Vector3, path_world: PackedVector3Array, width: float, depth: float) -> Grabbable:
	if not is_instance_valid(g) or not g.is_inside_tree() or path_world.size() < 2:
		return null
	if int(g.get_meta("fastener_count", 0)) > 0:
		return null
	var inv := g.global_transform.affine_inverse()
	var axis_l := (g.global_transform.basis.transposed() * axis_world).normalized()
	var path_l := PackedVector3Array()
	for p in path_world:
		path_l.append(inv * p)
	var solid := PathCut.groove(solid_of(g), axis_l, path_l, width, depth)
	if solid == null:
		return null
	var made := _replace(g, [solid])
	var pieces: Array = made["pieces"]
	if pieces.is_empty():
		return null
	if made["marks"].size() > 0:
		_distribute_marks_by_solid(made["marks"], pieces, made["centres"])
	_hand_over(made["holders"], pieces)
	return pieces[0]

## Planes a thin layer off `g`: everything on the positive side of the plane through `point_world` (normal `n_world`) is
## removed. Returns the replacement piece, or null if the plane missed or left nothing worth keeping.
static func shave(g: Grabbable, n_world: Vector3, point_world: Vector3) -> Grabbable:
	if not is_instance_valid(g) or not g.is_inside_tree():
		return null
	var xf := g.global_transform
	var n_l := (xf.basis.transposed() * n_world).normalized()
	var d_l := n_l.dot(xf.affine_inverse() * point_world)
	var parts := solid_of(g).slice(n_l, d_l)
	if parts.size() < 2:
		return null
	var keep: ConvexSolid = parts[1]
	var made := _replace(g, [keep])
	var pieces: Array = made["pieces"]
	if pieces.is_empty():
		return null
	if made["marks"].size() > 0:
		_distribute_marks_by_solid(made["marks"], pieces, made["centres"])
	_hand_over(made["holders"], pieces)
	return pieces[0]

## Swaps `g` for rigid bodies built from the solids in `parts`. Returns {pieces, centres, holders, marks}.
static func _replace(g: Grabbable, parts: Array) -> Dictionary:
	var xf := g.global_transform
	var material_id: String = g.get_meta("material_id", "")
	var density := float(MaterialDB.get_material(material_id).get("density_kg_m3", 500.0))
	var parent := g.get_parent()
	var holders: Array = g.holders.duplicate()
	var lin := g.linear_velocity
	var ang := g.angular_velocity
	var phys_mat := g.physics_material_override
	var marks: Array = g.get_meta("marks", [])
	var smooth := Sanding.smoothness(g)
	var crown_data: Dictionary = g.get_meta("crown", {})
	var crown_node := g.get_node_or_null("Crown") as Node3D
	var crown_world := xf * crown_node.transform if crown_node != null else Transform3D.IDENTITY
	var rooted: bool = bool(g.get_meta("rooted", false))
	var root_local: Vector3 = g.get_meta("root_local", Vector3(0, 0.02, 0))

	for h in holders:
		g.release(h)
	parent.remove_child(g)   # frees one budget slot
	g.free()

	var wood := TimberFactory._wood_material(material_id)
	var fresh := TimberFactory.cut_material(material_id)
	var made: Array = []
	var centres: Array = []
	var root_piece: Grabbable = null
	for part in parts:
		if not ObjectBudget.try_acquire():
			break
		var c: Vector3 = part.centroid()
		part.translate(-c)
		var p := Grabbable.new()
		p.mass = maxf(density * part.volume(), 0.001)
		p.smooth_hold = true
		p.walkable = true
		p.linear_damp = 0.08
		p.angular_damp = 0.8
		p.physics_material_override = phys_mat
		part.add_collision(p)
		var mi := MeshInstance3D.new()
		mi.mesh = part.to_mesh(wood, fresh)
		p.add_child(mi)
		p.set_meta("solid", part)
		p.set_meta("material_id", material_id)
		if smooth > 0.0:
			Sanding.set_smoothness(p, smooth)
		p.add_to_group("cuttable")
		p.tree_exiting.connect(ObjectBudget.release, CONNECT_ONE_SHOT)
		parent.add_child(p)
		p.global_transform = xf * Transform3D(Basis.IDENTITY, c)
		p.linear_velocity = lin + ang.cross(xf.basis * c)
		p.angular_velocity = ang
		made.append(p)
		centres.append(c)
		if rooted and root_piece == null and part.contains(root_local - c):
			root_piece = p
			p.set_meta("root_local", root_local - c)
	# a tree's leafy top goes with the piece it is nearest to; the piece still in the ground stays planted
	if not crown_data.is_empty() and not made.is_empty():
		var centre := Crown.centre_world(crown_data, crown_world)
		var best: Grabbable = made[0]
		for p in made:
			if p.global_position.distance_to(centre) < best.global_position.distance_to(centre):
				best = p
		Crown.attach(best, crown_data, best.global_transform.affine_inverse() * crown_world)
	if root_piece != null:
		root_piece.set_meta("rooted", true)
		root_piece.anchor_here()
	return {"pieces": made, "centres": centres, "holders": holders, "marks": marks, "crowned": not crown_data.is_empty()}

static func _hand_over(holders: Array, made: Array) -> void:
	if holders.is_empty() or made.is_empty():
		return
	var biggest: Grabbable = made[0]
	for p in made:
		if p.mass > biggest.mass:
			biggest = p
	for h in holders:
		if is_instance_valid(h) and h.has_method("grab_object"):
			h.grab_object(biggest)
		elif is_instance_valid(h):
			biggest.grab(h)

## Slices out a real kerf: the wood within KERF_WIDTH of the plane becomes sawdust.
## Returns [positive piece, negative piece], or one element if nothing could be cut.
static func _kerf_slice(solid: ConvexSolid, n: Vector3, d: float) -> Array:
	var a := solid.slice(n, d + KERF_WIDTH * 0.5)
	if a.size() < 2:
		return a
	var c: Array = (a[1] as ConvexSolid).slice(n, d - KERF_WIDTH * 0.5)
	if c.size() < 2:
		return c
	return [a[0], c[1]]

static func _distribute_marks(marks: Array, n: Vector3, d: float, pieces: Array, centres: Array) -> void:
	var out: Array = [[], []]   # [positive-side strokes, negative-side strokes], in the old local frame
	for stroke in marks:
		var cur := PackedVector3Array()
		var cur_side := -1
		for i in stroke.size():
			var p: Vector3 = stroke[i]
			var side := 0 if n.dot(p) - d >= 0.0 else 1
			if i > 0 and side != cur_side:
				var prev: Vector3 = stroke[i - 1]
				var da := n.dot(prev) - d
				var db := n.dot(p) - d
				var x: Vector3 = prev + (p - prev) * (da / (da - db))
				cur.append(x)
				if cur.size() >= 2:
					out[cur_side].append(cur)
				cur = PackedVector3Array([x])
			cur_side = side
			cur.append(p)
		if cur.size() >= 2:
			out[cur_side].append(cur)
	for i in 2:
		var local: Array = []
		for s in out[i]:
			var shifted := PackedVector3Array()
			for pt in s:
				shifted.append(pt - centres[i])
			local.append(shifted)
		pieces[i].set_meta("marks", local)
		Marks.rebuild(pieces[i])

## Marks after a path cut: each point stays with the piece whose surface it is closest to.
static func _distribute_marks_by_solid(marks: Array, pieces: Array, centres: Array) -> void:
	var out: Array = []
	for i in pieces.size():
		out.append([])
	for stroke in marks:
		var cur := PackedVector3Array()
		var cur_i := -1
		for p in stroke:
			var best := -1
			var best_d := INF
			for i in pieces.size():
				var d: float = (pieces[i].get_meta("solid") as ConvexSolid).sdf(p - centres[i])
				if d < best_d:
					best_d = d
					best = i
			if best_d > 0.002:
				best = -1    # in the kerf or off the wood
			if best != cur_i:
				if cur_i >= 0 and cur.size() >= 2:
					out[cur_i].append(cur)
				cur = PackedVector3Array()
				cur_i = best
			if best >= 0:
				cur.append(p - centres[best])
		if cur_i >= 0 and cur.size() >= 2:
			out[cur_i].append(cur)
	for i in pieces.size():
		pieces[i].set_meta("marks", out[i])
		Marks.rebuild(pieces[i])
