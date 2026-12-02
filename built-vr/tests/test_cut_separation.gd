extends RefCounted
## When a cut finishes the pieces must visibly part, and an offcut with nothing under it must fall.

func _world_z_range(g: Grabbable) -> Vector2:
	var lo := INF
	var hi := -INF
	for v in Cutter.solid_of(g).vertices():
		var w: Vector3 = g.global_transform * v
		lo = minf(lo, w.z)
		hi = maxf(hi, w.z)
	return Vector2(lo, hi)

func _ground(tree: SceneTree) -> StaticBody3D:
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(50, 1, 50)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	ground.collision_layer = 5
	tree.root.add_child(ground)
	return ground

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var ground := _ground(tree)

	# ---- a board lying on the floor: the halves part by a clear gap and slide apart
	var bar := TimberFactory.build("c16", "4x2", 1200.0)
	bar.position = Vector3(0, 0.05, 0)
	tree.root.add_child(bar)
	for i in 30:
		await tree.physics_frame
	var pieces := Cutter.cut(bar, Vector3(0, 0, 1), Vector3(0, 0.05, 0.0))
	T.eq(pieces.size(), 2, "the cut gives two pieces")
	var r0 := _world_z_range(pieces[0])
	var r1 := _world_z_range(pieces[1])
	var gap := r0.x - r1.y   # pieces[0] is the +z side
	T.truthy(gap >= 0.005, "the cut faces start at least 5 mm apart, gap %f mm" % (gap * 1000.0))
	T.truthy(pieces[0].linear_velocity.z - pieces[1].linear_velocity.z >= 0.8, "and are pushed apart, relative speed %f" % (pieces[0].linear_velocity.z - pieces[1].linear_velocity.z))
	for i in 60:
		await tree.physics_frame
	var r0b := _world_z_range(pieces[0])
	var r1b := _world_z_range(pieces[1])
	T.truthy(r0b.x - r1b.y > 0.02, "a second later they have slid clearly apart, gap %f mm" % ((r0b.x - r1b.y) * 1000.0))
	for p in pieces:
		p.free()

	# ---- an offcut with nothing under it falls
	var block := StaticBody3D.new()
	var bs := CollisionShape3D.new()
	var bb := BoxShape3D.new()
	bb.size = Vector3(1.0, 0.5, 1.2)
	bs.shape = bb
	block.add_child(bs)
	block.position = Vector3(0, 0.25, -0.6)        # top at y = 0.5, covers z from -1.2 to 0
	block.collision_layer = 5
	tree.root.add_child(block)
	var board := TimberFactory.build("c16", "4x2", 1200.0)
	board.position = Vector3(0, 0.5 + 0.05 + 0.002, -0.3)   # lies on the block, z from -0.9 to +0.3: 0.3 m overhangs
	tree.root.add_child(board)
	for i in 60:
		await tree.physics_frame
	T.truthy(board.global_position.y > 0.5, "the board rests on the block before the cut")
	var halves := Cutter.cut(board, Vector3(0, 0, 1), Vector3(0, board.global_position.y, 0.1))
	T.eq(halves.size(), 2, "cut the overhanging end off")
	var offcut: Grabbable = halves[0] if halves[0].mass < halves[1].mass else halves[1]
	var main: Grabbable = halves[1] if offcut == halves[0] else halves[0]
	var start_y := offcut.global_position.y
	for i in 90:
		await tree.physics_frame
	T.truthy(offcut.global_position.y < start_y - 0.25, "the offcut falls to the floor: %f -> %f" % [start_y, offcut.global_position.y])
	T.truthy(main.global_position.y > 0.5, "the main piece stays on the block")
	for n in [offcut, main, block]:
		n.free()

	# ---- the circular saw's automatic depth cuts 47 mm timber that a fixed 40 mm cannot
	var csaw := CircularSaw.new()
	csaw.freeze = true
	tree.root.add_child(csaw)
	T.eq(csaw.depth_index, -1, "a new circular saw starts in automatic depth")
	T.eq(csaw.depth_label(), "Auto", "and shows it")
	csaw.cycle_depth()
	T.near(csaw.depth_m(), 0.02, 1e-9, "B steps to 20 mm")
	csaw.cycle_depth()
	csaw.cycle_depth()
	T.near(csaw.depth_m(), 0.065, 1e-9, "then 40 and 65 mm")
	csaw.cycle_depth()
	T.eq(csaw.depth_index, -1, "and back to automatic")
	var thick := TimberFactory.build("c16", "4x2", 600.0)
	thick.rotation = Vector3(0, 0, PI * 0.5)
	thick.position = Vector3(20.0, 0.0235, 0.0)
	thick.freeze = true
	tree.root.add_child(thick)
	csaw.spin = 1.0
	csaw.global_transform = Transform3D(Basis.IDENTITY, Vector3(20.0, 0.047, 0.35))
	var z := 0.35
	var feed := 0.5 / 72.0
	var done := {}
	for i in 200:
		z -= feed
		csaw.global_position = Vector3(20.0, 0.047, z)
		done = csaw.cut_step(feed, 1.0 / 72.0)
		if done["completed"]:
			break
	T.eq(done.get("completed", false), true, "automatic depth sets itself to the timber and parts it")
	T.truthy(csaw.depth_m() >= 0.047, "the blade went deeper than the 47 mm board, depth %f" % csaw.depth_m())
	T.truthy(csaw.status_text().begins_with("Cut through!"), "and the saw says so")
	csaw.cut_step(0.0, 1.0 / 72.0)
	T.truthy(csaw.status_text().begins_with("Cut through!"), "the message stays up for a moment instead of vanishing next frame")
	for p in done.get("pieces", []):
		p.free()
	csaw.free()
	ground.free()
	ObjectBudget.reset()
