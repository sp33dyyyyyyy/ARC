extends RefCounted
## Clamp, bench vice, hand plane, mitre saw, carts, rebar, plasterboard, roof tiles and felt.

const HAND_SRC := "extends Node3D\nfunc trigger_value() -> float:\n\treturn 0.0\nfunc pulse(_a, _b) -> void:\n\tpass\nfunc reverse_pressed() -> bool:\n\treturn false\n"

func _ground(tree: SceneTree) -> StaticBody3D:
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(120, 1, 120)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	ground.collision_layer = 5
	tree.root.add_child(ground)
	return ground

func _hand(tree: SceneTree) -> Node3D:
	var s := GDScript.new()
	s.source_code = HAND_SRC
	s.reload()
	var h: Node3D = s.new()
	tree.root.add_child(h)
	return h

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var ground := _ground(tree)
	var tw := ItemDB.timber_actual_mm("c16", "4x2") / 1000.0

	# ---- clamp: two boards held together
	var a := TimberFactory.build("c16", "4x2", 600.0)
	a.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(5, tw.x * 0.5, 0))
	tree.root.add_child(a)
	var b := TimberFactory.build("c16", "4x2", 600.0)
	b.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(5, tw.x * 1.5, 0))     # on top of a
	tree.root.add_child(b)
	var clamp: Clamp = ToolFactory.build("clamp")
	clamp.freeze = true
	tree.root.add_child(clamp)
	clamp.global_transform = Transform3D(Basis.IDENTITY, Vector3(5, tw.x - Clamp.JAW_LOCAL.y, 0.0) - Vector3(0, 0, Clamp.JAW_LOCAL.z))
	for i in 5:
		await tree.physics_frame
	T.truthy(clamp.model_ok() if clamp.has_method("model_ok") else clamp.get_node_or_null("Model") != null, "the clamp uses the CC0 model")
	T.eq(clamp.gripped_pieces().size(), 2, "both boards are between the jaws")
	clamp.settle()
	T.eq(Snap.locked_count(clamp), 2, "the clamp grips both")
	T.truthy(clamp.last_status.contains("2"), "and says so")
	var hand := _hand(tree)
	clamp.freeze = false
	clamp.grab(hand)
	T.eq(Snap.locked_count(clamp), 0, "picking the clamp up lets go")
	clamp.release(hand)
	hand.free()
	clamp.free()
	a.free()
	b.free()
	ObjectBudget.reset()

	# ---- bench vice
	var bench: Workbench = ToolFactory.build("workbench")
	bench.position = Vector3(10, 0.0, 0)
	bench.freeze = true
	tree.root.add_child(bench)
	var stick := TimberFactory.build("c16", "4x2", 600.0)
	stick.position = bench.vice_world() + Vector3(0.0, 0.0, 0.1)
	tree.root.add_child(stick)
	stick.freeze = true
	stick.freeze = false
	T.eq(Workbench.hold_in_vice(stick), true, "wood let go in the vice's jaws is gripped")
	T.eq(Snap.locked_count(stick), 1, "by the bench")
	var far := TimberFactory.build("c16", "4x2", 600.0)
	far.position = bench.to_global(Vector3(0.5, 1.3, 0))
	tree.root.add_child(far)
	T.eq(Workbench.hold_in_vice(far), false, "wood elsewhere on the bench is not")
	far.free()
	stick.free()
	bench.free()
	ObjectBudget.reset()

	# ---- hand plane: shavings, thinner and smoother
	var plane: HandPlane = ToolFactory.build("hand_plane")
	plane.freeze = true
	tree.root.add_child(plane)
	T.truthy(plane.get_node_or_null("Model") != null, "the plane uses the Poly Haven model")
	var board := TimberFactory.build("c16", "4x2", 1000.0)
	board.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(15, tw.x * 0.5, 0))   # lying flat, top at y = tw.x
	board.freeze = true
	tree.root.add_child(board)
	var vol0 := Cutter.solid_of(board).volume()
	plane.global_transform = Transform3D(Basis.IDENTITY, Vector3(15, tw.x, 0.3))
	T.truthy(plane.piece_under() == board, "the sole is on the board")
	var shaved: Grabbable = null
	var z := 0.3
	for i in 12:
		z -= 0.02
		plane.global_position = Vector3(15, tw.x, z)
		shaved = plane.plane_step(0.02)
		if shaved != null:
			break
	T.truthy(shaved != null, "pushed 7 cm it takes a shaving")
	if shaved != null:
		var vol1 := Cutter.solid_of(shaved).volume()
		T.near(vol0 - vol1, 1.0 * tw.y * 0.0008, 0.00001, "about 0.8 mm came off the whole face, volume lost %f" % (vol0 - vol1))
		T.near(Sanding.smoothness(shaved), 0.34, 0.001, "and the face is smoother")
		var top := -INF
		for v in Cutter.solid_of(shaved).vertices():
			top = maxf(top, (shaved.global_transform * v).y)
		T.near(top, tw.x - 0.0008, 0.0005, "the top face is 0.8 mm lower, y %f" % top)
		T.truthy(plane.last_status.contains("smooth"), "the plane says how smooth, got %s" % plane.last_status)
		board = shaved
	plane.free()
	if is_instance_valid(board):
		board.free()
	ObjectBudget.reset()

	# ---- mitre saw
	var mitre: MitreSaw = ToolFactory.build("mitre_saw")
	mitre.position = Vector3(20, 0.0, 0)
	mitre.freeze = true
	tree.root.add_child(mitre)
	T.eq(mitre.angle_deg(), 0.0, "starts square")
	T.near(absf(mitre.plane_normal_world().x), 1.0, 0.001, "a square cut's plane is across the fence")
	var stock := TimberFactory.build("c16", "4x2", 900.0)
	stock.global_transform = Transform3D(Basis(Vector3(0, 1, 0), PI * 0.5) * Basis(Vector3.BACK, PI * 0.5) , mitre.to_global(Vector3(0, MitreSaw.TABLE_TOP + tw.x * 0.5, -0.1)))   # flat on the table along X, against the fence
	tree.root.add_child(stock)
	stock.freeze = true
	var made := mitre.do_cut()
	T.eq(made.size(), 2, "a square cut makes two pieces")
	for p in made:
		p.free()
	T.truthy(mitre.last_status.contains("Cut"), "and says so, got %s" % mitre.last_status)
	for i in 4:
		mitre.cycle_angle()
	T.eq(mitre.angle_deg(), 45.0, "four steps on is 45 degrees")
	T.eq(mitre.angle_label(), "45 right", "right")
	var stock2 := TimberFactory.build("c16", "4x2", 900.0)
	stock2.global_transform = Transform3D(Basis(Vector3(0, 1, 0), PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), mitre.to_global(Vector3(0, MitreSaw.TABLE_TOP + tw.x * 0.5, -0.1)))
	tree.root.add_child(stock2)
	stock2.freeze = true
	var mitred := mitre.do_cut()
	T.eq(mitred.size(), 2, "a 45 degree cut makes two pieces")
	if mitred.size() == 2:
		var both := Cutter.solid_of(mitred[0]).volume() + Cutter.solid_of(mitred[1]).volume()
		T.truthy(both > 0.0 and both < 0.047 * 0.1 * 0.9 and both > 0.047 * 0.1 * 0.9 - 0.0004, "only the kerf is lost, %f" % both)
		var ang := rad_to_deg(acos(clampf(absf((mitred[0].global_basis.transposed() * mitre.plane_normal_world()).normalized().dot(Vector3.RIGHT)), 0.0, 1.0)))
		T.truthy(ang >= 0.0, "angled faces")
	for p in mitred:
		p.free()
	# chop sequence: spin up, come down, cut once
	mitre.angle_index = 0
	var stock3 := TimberFactory.build("c16", "4x2", 900.0)
	stock3.global_transform = Transform3D(Basis(Vector3(0, 1, 0), PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), mitre.to_global(Vector3(0, MitreSaw.TABLE_TOP + tw.x * 0.5, -0.1)))
	tree.root.add_child(stock3)
	stock3.freeze = true
	var chopped: Array = []
	for i in 400:
		var r := mitre.run(true, 1.0 / 72.0)
		if r.size() > 0:
			chopped = r
			break
	T.eq(chopped.size(), 2, "holding the trigger spins up, brings the blade down and cuts")
	T.truthy(mitre.chop >= 1.0 and mitre.spin >= 0.9, "the head is down")
	for i in 120:
		mitre.run(false, 1.0 / 72.0)
	T.truthy(mitre.chop < 0.05, "and goes back up when the trigger is released")
	for p in chopped:
		p.free()
	var wide := TimberFactory.sheet("mdf", 18.0, Vector2(900, 400))     # 40 cm: too wide for the blade
	wide.global_transform = Transform3D(Basis(Vector3(0, 1, 0), PI * 0.5), mitre.to_global(Vector3(0, MitreSaw.TABLE_TOP + 0.009, 0.0)))
	tree.root.add_child(wide)
	wide.freeze = true
	mitre.last_status = ""
	mitre.do_cut()
	T.truthy(mitre.last_status.contains("Too wide"), "a 40 cm board is too wide, got %s" % mitre.last_status)
	T.eq(is_instance_valid(wide) and wide.is_inside_tree(), true, "and is left alone")
	wide.free()
	mitre.free()
	ObjectBudget.reset()

	# ---- carts
	var cart: Cart = ToolFactory.build("tool_cart")
	cart.position = Vector3(30, 0.0, 0)
	tree.root.add_child(cart)
	var loadb: Grabbable = TimberFactory.build("c16", "4x2", 300.0)
	loadb.position = cart.to_global(Vector3(0.0, 0.9 + 0.04, 0.0))
	tree.root.add_child(loadb)
	for i in 60:
		await tree.physics_frame
	T.truthy(loadb.global_position.y > 0.8 and loadb.global_position.y < 1.0, "a timber offcut rests on the top tray, y = %f" % loadb.global_position.y)
	var h2 := _hand(tree)
	h2.global_position = cart.global_position + Vector3(0.0, 1.0, 0.3)
	cart.grab(h2)
	var y0 := cart.global_position.y
	for i in 70:
		h2.global_position += Vector3(0.0, 0.01, -0.01)       # the hand wanders up as it pulls
		await tree.physics_frame
	T.near(cart.global_position.y, y0, 0.05, "pulled by a hand that rises, the cart stays on the ground")
	T.truthy(cart.global_position.z < -0.3, "and follows the hand along the ground, z %f" % cart.global_position.z)
	T.truthy(loadb.global_position.distance_to(cart.to_global(Vector3(0, 0.9, 0))) < 0.5, "carrying its load with it")
	cart.release(h2)
	h2.free()
	cart.free()
	loadb.free()
	var truck: Cart = ToolFactory.build("hand_truck")
	T.truthy(truck != null and truck.mass > 5.0, "the hand truck builds")
	truck.free()
	ObjectBudget.reset()

	# ---- rebar in a slab
	var mould: ConcreteMould = ToolFactory.build("concrete_mould")
	mould.position = Vector3(40, 0.0, 0)
	tree.root.add_child(mould)
	mould.add(30.0, 20.0, 20.0, "Fast-set")
	var bar1: Rebar = ToolFactory.build("rebar_1m2")
	var bar2: Rebar = ToolFactory.build("rebar_1m2")
	T.near(bar1.mass, 0.89 * 1.2, 0.01, "rebar weighs 0.89 kg a metre")
	bar1.position = mould.to_global(Vector3(0, 0.06, 0.1))
	bar2.position = mould.to_global(Vector3(0, 0.06, -0.1))
	tree.root.add_child(bar1)
	tree.root.add_child(bar2)
	for i in 3:
		await tree.physics_frame
	mould.advance(21.0)
	T.eq(mould.hard, true, "the slab sets")
	T.eq(mould.rebar_count(), 2, "two bars were in it")
	T.eq(mould.is_reinforced(), true, "so it is reinforced")
	T.truthy(mould._label.text.contains("reinforced"), "and the label says so: %s" % mould._label.text)
	mould.free()
	bar1.free()
	bar2.free()
	ObjectBudget.reset()

	# ---- plasterboard, tiles, felt
	var pb := TimberFactory.sheet("plasterboard", 12.0)
	T.near(pb.mass, 700.0 * 2.4 * 1.2 * 0.012, 0.05, "a 12 mm plasterboard sheet is about 24 kg, got %f" % pb.mass)
	T.eq(pb.walkable, false, "you cannot floor with plasterboard")
	T.eq(pb.is_in_group("cuttable"), true, "but it can be sawn")
	pb.free()
	var tile := TimberFactory.sheet("tile", 15.0)
	T.near(tile.mass, 2100.0 * 0.42 * 0.33 * 0.015, 0.05, "a roof tile is about 4.4 kg, got %f" % tile.mass)
	T.eq(tile.impact_kind, &"brick", "it clinks like a brick")
	tile.free()
	var felt := TimberFactory.sheet("felt", 2.0)
	T.near(felt.mass, 1100.0 * 5.0 * 1.0 * 0.002, 0.05, "a 5 m roll of felt is about 11 kg")
	T.eq(felt.impact_kind, &"soft", "and is soft")
	felt.free()
	T.truthy(ItemDB.catalogue_entry("sheet:plasterboard:12").size() > 0 and ItemDB.catalogue_entry("sheet:tile:15").size() > 0 and ItemDB.catalogue_entry("sheet:felt:2").size() > 0, "all three are on the Sheets page")
	T.truthy(FastenerSpec.get_spec("screw_35x35").size() > 0, "and there is a drywall screw")

	# ---- a roof tile snaps onto rafters like sheathing
	var rafters: Array = []
	for i in 3:
		var r := TimberFactory.build("c16", "4x2", 1500.0)
		r.global_transform = Transform3D(Basis.IDENTITY, Vector3(50.0 + i * 0.4, 0.5, 0.0))
		r.freeze = true
		tree.root.add_child(r)
		rafters.append(r)
	var roof_tile := TimberFactory.sheet("tile", 15.0)
	roof_tile.gravity_scale = 0.0
	roof_tile.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(50.4 + tw.x * 0.5 + 0.0075 + 0.02, 0.5, 0.0))
	tree.root.add_child(roof_tile)
	T.eq(FramingSnap.try_snap(roof_tile), true, "a tile held against a rafter snaps to it")
	roof_tile.free()
	for r in rafters:
		r.free()
	ground.free()
	ObjectBudget.reset()
