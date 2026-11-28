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
static func cut(g: Grabbable, n_world: Vector3, point_world: Vector3) -> Array:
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

	var material_id: String = g.get_meta("material_id", "")
	var density := float(MaterialDB.get_material(material_id).get("density_kg_m3", 500.0))
	var parent := g.get_parent()
	var holders: Array = g.holders.duplicate()
	var lin := g.linear_velocity
	var ang := g.angular_velocity
	var phys_mat := g.physics_material_override
	var marks: Array = g.get_meta("marks", [])

	for h in holders:
		g.release(h)
	parent.remove_child(g)   # frees one budget slot
	g.free()

	var wood := TimberFactory._wood_material(material_id)
	var fresh := TimberFactory.cut_material(material_id)
	var made: Array = []
	var centres: Array = []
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
		var cs := CollisionShape3D.new()
		cs.shape = part.to_shape()
		p.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = part.to_mesh(wood, fresh)
		p.add_child(mi)
		p.set_meta("solid", part)
		p.set_meta("material_id", material_id)
		p.add_to_group("cuttable")
		p.tree_exiting.connect(ObjectBudget.release, CONNECT_ONE_SHOT)
		parent.add_child(p)
		p.global_transform = xf * Transform3D(Basis.IDENTITY, c)
		p.linear_velocity = lin + ang.cross(xf.basis * c)
		p.angular_velocity = ang
		made.append(p)
		centres.append(c)

	if made.size() == 2:
		var push := n_world.normalized()
		made[0].global_position += push * SEPARATION     # made[0] is the +n side
		made[1].global_position -= push * SEPARATION
		made[0].linear_velocity += push * KICK_SPEED
		made[1].linear_velocity -= push * KICK_SPEED
	if marks.size() > 0 and made.size() == 2:
		_distribute_marks(marks, n_l, d_l, made, centres)

	if not holders.is_empty() and not made.is_empty():
		var biggest: Grabbable = made[0] if made[0].mass >= made[-1].mass else made[-1]
		for h in holders:
			if is_instance_valid(h) and h.has_method("grab_object"):
				h.grab_object(biggest)
			elif is_instance_valid(h):
				biggest.grab(h)
	return made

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
