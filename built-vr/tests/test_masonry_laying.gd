extends RefCounted
## Laying bricks so they stay together: forgiving snapping, dipping a brick in the bucket, being told why it did not
## bond, the ghost showing where it will land, bonding to every wet neighbour, and bonding to a set concrete slab.

class StubHand extends Node3D:
	func _ready() -> void:
		add_to_group("hands")
	func pulse(_a: float, _s: float) -> void:
		pass
	func trigger_value() -> float:
		return 0.0

var _tree: SceneTree

func _brick(pos: Vector3) -> MasonryUnit:
	var b := MasonryUnit.new()
	b.setup("brick")
	_tree.root.add_child(b)
	b.freeze = true
	b.global_position = pos
	return b

func _ground() -> StaticBody3D:
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(80, 1, 80)
	cs.shape = bx
	cs.position.y = -0.5
	g.add_child(cs)
	g.collision_layer = 5
	_tree.root.add_child(g)
	return g

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var ground := _ground()

	# ---------------- forgiving: let go 14 cm up and a bit crooked, it still snaps on
	var base := _brick(Vector3(0, 0.0325, 0))
	base.put_bed(2)
	var top := _brick(Vector3(0.05, 0.0325 + 0.065 + 0.01 + 0.14, 0.01))
	top.global_basis = Basis(Vector3.UP, deg_to_rad(20.0)) * Basis(Vector3.RIGHT, deg_to_rad(25.0))
	T.truthy(MasonryBond.preview(top) != null, "the ghost finds the seat from 14 cm up with the brick tilted 25 degrees")
	T.eq(MasonryBond.try_lay(top), true, "and it lays")
	T.near(top.global_position.y, 0.0325 + 0.065 + 0.01, 0.002, "seated on a 10 mm joint")
	T.near(top.global_basis.y.dot(Vector3.UP), 1.0, 1e-4, "squared up")
	T.eq(Snap.locked_count(top), 1, "and bonded")
	var far := _brick(Vector3(0, 0.0325 + 0.065 + 0.01 + 0.30, 0))
	base.put_bed(2)       # the first bed is already used: a new brick needs a new bed
	T.eq(MasonryBond.try_lay(far), false, "30 cm up is too far")
	far.free()
	var sideways := _brick(Vector3(3, 0.5, 0))
	sideways.global_basis = Basis(Vector3.RIGHT, deg_to_rad(80.0))
	T.truthy(MasonryBond.preview(sideways) == null, "a brick standing on its end nowhere near anything has no seat")
	sideways.free()
	top.free()
	base.free()

	# ---------------- dipping a brick in the mortar bucket
	var bucket := MortarBucket.new()
	_tree.root.add_child(bucket)
	bucket.freeze = true
	bucket.global_position = Vector3(10, 0, 0)
	var dipped := _brick(Vector3(10, 0.28 + 0.0325, 0))
	var hand := StubHand.new()
	_tree.root.add_child(hand)
	dipped.grab(hand)
	dipped.freeze = true
	T.near(bucket.level, 1.0, 1e-9, "a full bucket")
	var face := dipped.dip_step()
	T.eq(face, 3, "the base (face -Y) of a brick lowered into the mortar picks some up")
	T.truthy(dipped.bed_wet(3), "it has a wet bed on its base")
	T.near(bucket.level, 1.0 - MasonryUnit.DIP_COST, 1e-9, "and the bucket is down a trowelful")
	T.eq(dipped.dip_step(), -1, "it cannot dip again at once")
	dipped.global_position = Vector3(10, 1.0, 0)
	dipped._dip_cool = 0.0
	T.eq(dipped.dip_step(), -1, "held clear of the bucket it picks up nothing")
	dipped.global_position = Vector3(10, 0.28 + 0.0325, 0)
	dipped.global_basis = Basis(Vector3.RIGHT, deg_to_rad(45.0))      # held crooked: no face is within 40 degrees of straight down
	dipped._dip_cool = 0.0
	dipped.beds.clear()
	T.eq(dipped.dip_step(), -1, "a brick held crooked (no face pointing down) does not take mortar")
	dipped.release(hand)
	# set the dipped brick on a dry one: it bonds, using its own bed
	dipped.global_basis = Basis.IDENTITY
	dipped.put_bed(3)
	dipped.global_position = Vector3(20, 0.0325 + 0.065 + 0.01 + 0.02, 0)
	var dry := _brick(Vector3(20, 0.0325, 0))
	T.eq(dry.beds.size(), 0, "the brick below has no mortar at all")
	T.eq(MasonryBond.try_lay(dipped), true, "a brick with mortar on its own base bonds to a clean brick")
	T.eq(dipped.beds[3]["used"], true, "using its own bed")
	T.eq(Snap.locked_count(dry), 1, "and the two are bonded")
	dipped.free()
	dry.free()
	bucket.free()

	# ---------------- bonded to the brick beside as well as the brick below
	var a := _brick(Vector3(30, 0.0325, 0))
	var b := _brick(Vector3(30.2255, 0.0325, 0))
	var c := _brick(Vector3(30.1127, 0.0325 + 0.0755 + 0.02, 0))        # a brick over the joint, one course up
	a.put_bed(2)
	b.put_bed(2)
	T.eq(MasonryBond.try_lay(c), true, "a brick over two wet beds lays")
	T.eq(Snap.locked_count(c), 1, "and is held by exactly one bond (a tree of bonds, never a loop)")
	T.truthy(c in MasonryBond.cluster(a) or c in MasonryBond.cluster(b), "which joins it to one of the bricks below")
	a.free()
	b.free()
	c.free()

	# no closed loops: a brick laid over two bricks that are already bonded together gets one bond, not two
	var l1 := _brick(Vector3(35, 0.0325, 0))
	var l2 := _brick(Vector3(35.2255, 0.0325, 0))
	l1.put_bed(0)
	l2.global_position = l1.global_position + Vector3(0.2255, 0.02, 0)
	T.eq(MasonryBond.try_lay(l2), true, "two bricks are bonded end to end")
	l1.put_bed(2)
	l2.put_bed(2)
	var l3 := _brick(Vector3(35.1127, 0.0325 + 0.075 + 0.02, 0))
	T.eq(MasonryBond.try_lay(l3), true, "a brick laid over both")
	T.eq(Snap.locked_count(l3), 1, "has one bond, not a loop of two (%d)" % Snap.locked_count(l3))
	l1.free()
	l2.free()
	l3.free()

	# ---------------- being told why
	var m1 := _brick(Vector3(40, 0.0325, 0))
	var m2 := _brick(Vector3(40, 0.0325 + 0.065 + 0.01 + 0.03, 0))
	T.eq(MasonryBond.release(m2), false, "no mortar: it does not bond")
	T.truthy(m2._hint != null and m2._hint.visible and m2._hint.text.contains("No wet mortar"), "and tells you so: %s" % (m2._hint.text if m2._hint != null else "(nothing)"))
	m1.put_bed(2)
	m1.beds[2]["age"] = MasonryUnit.MORTAR_WET_S + 1.0
	m2._hint.visible = false
	T.eq(MasonryBond.release(m2), false, "dried mortar: it does not bond")
	T.truthy(m2._hint.visible and m2._hint.text.contains("dried"), "and says the mortar has dried: %s" % m2._hint.text)
	var lone := _brick(Vector3(60, 0.0325, 0))
	T.eq(MasonryBond.release(lone), false, "a brick put down on its own does not bond")
	T.truthy(lone._hint == null or not lone._hint.visible, "and says nothing")
	m2._hint_left = 0.0
	m2._physics_process(0.1)
	T.eq(m2._hint.visible, false, "the message fades")
	m1.free()
	m2.free()
	lone.free()

	# ---------------- the ghost
	var gb := _brick(Vector3(50, 0.0325, 0))
	gb.put_bed(2)
	var held := _brick(Vector3(50, 0.0325 + 0.065 + 0.01 + 0.05, 0))
	held.grab(hand)
	held.freeze = true
	for i in 3:
		held._physics_process(0.016)
	T.truthy(held._ghost != null and held._ghost.visible, "a held brick over a wet bed shows the ghost")
	T.near(held._ghost.global_position.y, 0.0325 + 0.065 + 0.01, 0.002, "where it will land")
	held.global_position = Vector3(55, 1.0, 0)
	for i in 3:
		held._physics_process(0.016)
	T.eq(held._ghost.visible, false, "and hides it when there is nowhere to lay")
	held.release(hand)
	hand.free()
	held.free()
	gb.free()

	# ---------------- a set concrete slab takes the first course
	var slab := ConcreteMould.new()
	_tree.root.add_child(slab)
	slab.freeze = true
	slab.global_position = Vector3(70, 0, 0)
	slab.volume_l = 0.8 * 0.5 * 0.05 * 1000.0
	slab.hard = true
	var seat := Vector3(70, slab.top_local_y() + 0.01 + 0.0325 + 0.02, 0)
	var on_slab := _brick(seat)
	T.eq(MasonryBond.try_lay(on_slab), false, "a brick on a slab with no mortar does not bond")
	on_slab.global_position = Vector3(75, 3, 0)
	T.eq(slab.bed_wet(), false, "no bed on the slab yet")
	var trowel := Trowel.new()
	_tree.root.add_child(trowel)
	trowel.freeze = true
	trowel.loaded = true
	var res := trowel.click(slab.to_global(Vector3(0.0, slab.top_local_y() + 0.01, 0)))
	T.eq(res, "laid", "the trowel lays a bed on the set slab")
	T.eq(slab.bed_wet(), true, "it is wet")
	on_slab.global_position = seat
	T.eq(MasonryBond.try_lay(on_slab), true, "now a brick set on it bonds")
	T.eq(Snap.locked_count(slab), 1, "to the slab")
	T.near(on_slab.global_position.y, slab.global_position.y + slab.top_local_y() + 0.01 + 0.0325, 0.002, "seated on the slab on a 10 mm joint")
	T.eq(slab.slab_bed["used"], true, "using the bed")
	var edge := _brick(Vector3(70 + 0.6, slab.top_local_y() + 0.01 + 0.0325 + 0.02, 0))
	slab.slab_bed["used"] = false
	slab.slab_bed["age"] = 0.0
	T.eq(MasonryBond.try_lay(edge), false, "a brick well off the edge of the slab is not seated on it")
	slab.slab_bed["age"] = MasonryUnit.MORTAR_WET_S + 1.0
	var late := _brick(Vector3(70 + 0.2, slab.top_local_y() + 0.01 + 0.0325 + 0.02, 0))
	T.eq(MasonryBond.try_lay(late), false, "once the slab's mortar has dried it no longer bonds")
	var soft := ConcreteMould.new()
	_tree.root.add_child(soft)
	soft.freeze = true
	soft.global_position = Vector3(90, 0, 0)
	soft.volume_l = 20.0
	T.eq(soft.put_bed(), false, "soft concrete takes no mortar bed")
	for n in [on_slab, edge, late, slab, trowel, soft]:
		n.free()

	# ---------------- a wall laid the easy way stands: dip, set down, repeat
	var rows: Array = []
	var bucket2 := MortarBucket.new()
	_tree.root.add_child(bucket2)
	bucket2.freeze = true
	bucket2.global_position = Vector3(30, 0, 3)
	var h2 := StubHand.new()
	_tree.root.add_child(h2)
	for course in 4:
		var row: Array = []
		for k in 3:
			var x := 30.0 + k * 0.2255 + (0.11275 if course % 2 == 1 else 0.0)
			var y := 0.0325 + course * 0.0755
			var brk := _brick(Vector3(30, 0.28 + 0.0325, 3))
			brk.grab(h2)
			brk.freeze = true
			brk._dip_cool = 0.0
			brk.global_position.y = 0.1 + 0.19 * bucket2.level - 0.01 + 0.0325       # lowered until its base is in the mortar
			var dres := brk.dip_step()
			T.truthy(dres == 3, "course %d brick %d takes mortar from the bucket" % [course, k])
			brk.release(h2)
			brk.freeze = false
			await _wait(2)               # (let the physics server see it as a normal body again before it is moved and bonded)
			brk.global_position = Vector3(x, y + 0.02, 0)
			brk.linear_velocity = Vector3.ZERO
			if course == 0 and k > 0:
				brk.global_position = Vector3(30 + k * 0.2255 + 0.01, y + 0.02, 0)
			if course == 0:
				brk.global_position.y = 0.0325            # the first course just stands on the ground
			else:
				T.truthy(MasonryBond.try_lay(brk), "course %d brick %d is laid on the mortar on its base" % [course, k])
			row.append(brk)
		rows.append(row)
		await _wait(10)
	await _wait(144)
	var moved := 0
	for course in rows.size():
		for brk in rows[course]:
			if absf(brk.global_position.y - (0.0325 + course * 0.0755)) > 0.012:
				moved += 1
	T.eq(moved, 0, "the wall stands: nothing has slumped by more than 12 mm")
	T.truthy(bucket2.level < 1.0 - 11 * MasonryUnit.DIP_COST + 0.01, "twelve dips took mortar from the bucket (%f left)" % bucket2.level)
	h2.free()
	bucket2.free()
	for row in rows:
		for brk in row:
			brk.free()
	ground.free()

func _wait(n: int) -> void:
	for i in n:
		await _tree.physics_frame
