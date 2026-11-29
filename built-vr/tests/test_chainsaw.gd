extends RefCounted
## Chainsaw and trees: rooted pines, felling, speed against the circular saw, crown carried through cuts.

const FAKE := "extends Node3D\nfunc trigger_value() -> float:\n\treturn 1.0\nfunc pulse(_a, _b) -> void:\n\tpass\nfunc reverse_pressed() -> bool:\n\treturn false\n"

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

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var ground := _ground(tree)

	# ---- the tree
	var pine: FellableTree = ToolFactory.build("tree_pine")
	T.truthy(pine != null, "the factory builds a pine")
	T.eq(pine.get_meta("rooted"), true, "it is rooted")
	T.eq(pine.can_grab(null), false, "so it cannot be picked up")
	T.eq(pine.is_in_group("cuttable"), true, "but it can be cut")
	T.truthy(pine.get_node_or_null("Crown") != null, "it has a crown")
	T.truthy(pine.mass > 200.0 and pine.mass < 700.0, "and weighs a few hundred kg, got %f" % pine.mass)
	T.near(Cutter.solid_of(pine).volume(), PI * 0.13 * 0.13 * 5.6 * 0.96, 0.02, "the trunk is a 26 cm column 5.6 m tall")
	var young: FellableTree = ToolFactory.build("tree_pine_young")
	T.truthy(young.mass < pine.mass * 0.4, "the young pine is much lighter")
	young.free()
	pine.free()
	ObjectBudget.reset()

	# ---- previews on the tablet
	var parent := Node3D.new()
	tree.root.add_child(parent)
	var tab := CatalogueTab.new()
	tab.setup(Spawner.new(), parent, func(): return Vector3(0, 1, -2))
	tab.set_mode("power")
	tab.select_entry("tool:chainsaw")
	T.truthy(tab._preview.has_model(), "the chainsaw preview builds")
	tab.set_mode("trees")
	T.eq(tab.visible_entries().size(), 2, "trees page: a pine and a young pine")
	for id in ["tool:tree_pine", "tool:tree_pine_young"]:
		tab.select_entry(id)
		T.truthy(tab._preview.has_model(), "%s preview builds" % id)
	parent.free()
	tab.free()
	ObjectBudget.reset()

	# ---- the chainsaw
	var saw: Chainsaw = ToolFactory.build("chainsaw")
	T.truthy(saw != null and saw.get_node_or_null("Model") != null, "the factory builds a chainsaw with the CC0 model")
	T.near(saw.mass, 4.5, 0.01, "4.5 kg")
	T.eq(saw.bar_samples().size(), 5, "five points along the bar")
	saw.free()
	ObjectBudget.reset()

	# ---- felling a tree: bar flat, pushed forward through the trunk
	var src := GDScript.new()
	src.source_code = FAKE
	src.reload()
	var hand: Node3D = src.new()
	tree.root.add_child(hand)
	var pine2: FellableTree = ToolFactory.build("tree_pine")
	pine2.position = Vector3(30, 0, 0)
	tree.root.add_child(pine2)
	var chain: Chainsaw = ToolFactory.build("chainsaw")
	tree.root.add_child(chain)
	chain.gravity_scale = 0.0
	var flat := Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))      # bar plane horizontal, pointing along -z
	chain.global_transform = Transform3D(flat, Vector3(30 - 0.144, 0.6, 0.65))
	hand.global_transform = chain.global_transform
	chain.grab(hand)
	for i in 60:
		await tree.physics_frame
	T.truthy(chain.spin > 0.9, "the chain is up to speed")
	var cut_frames := -1
	for i in 500:
		hand.global_position.z -= 0.5 / 72.0
		await tree.physics_frame
		if not is_instance_valid(pine2) or not pine2.is_inside_tree():
			cut_frames = i
			break
	T.truthy(cut_frames > 0, "pushed through the trunk, the chainsaw fells the tree (status: %s)" % chain.status_text())
	T.truthy(cut_frames < 300, "in a few seconds, took %d frames" % cut_frames)
	var stump: Grabbable = null
	var top: Grabbable = null
	for n in tree.get_nodes_in_group("cuttable"):
		if n is Grabbable and n.global_position.distance_to(Vector3(30, 0.5, 0)) < 4.0:
			if bool(n.get_meta("rooted", false)):
				stump = n
			else:
				top = n
	T.truthy(stump != null and top != null, "a stump and the rest of the tree")
	if stump != null and top != null:
		T.eq(stump.anchored, true, "the stump stays in the ground")
		T.eq(stump.can_grab(null), false, "and cannot be picked up")
		T.truthy(top.get_node_or_null("Crown") != null, "the crown went with the top")
		T.truthy(top.mass > 150.0, "which is heavy, %f kg" % top.mass)
		for i in 360:
			await tree.physics_frame
		T.truthy(top.global_basis.y.y < 0.5, "and the tree falls over, up axis y = %f" % top.global_basis.y.y)
		T.truthy(top.global_position.y < 2.0, "and lies near the ground, y = %f" % top.global_position.y)
	chain.release(hand)
	hand.free()
	chain.free()
	for n in tree.get_nodes_in_group("cuttable"):
		n.free()
	ObjectBudget.reset()

	# ---- faster than the circular saw: the same 4x2 crosscut
	var rates := {}
	for kind in ["circular", "chain"]:
		var h2: Node3D = src.new()
		tree.root.add_child(h2)
		var board := TimberFactory.build("c16", "4x2", 1200.0)
		board.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(40, 0.0235, 0))   # flat, 47 mm thick, 100 wide, long along z
		tree.root.add_child(board)
		var s: Grabbable
		if kind == "circular":
			s = CircularSaw.new()
			tree.root.add_child(s)
			s.gravity_scale = 0.0
			s.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(40.3, 0.048, 0.0))     # heading -x
		else:
			s = Chainsaw.new()
			tree.root.add_child(s)
			s.gravity_scale = 0.0
			# bar plane vertical (normal = z), cutting down through the board's thickness... push sideways along -x across the width
			var b := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0))                          # tool -z = world -x; tool x = world z (the plane normal)
			s.global_transform = Transform3D(b, Vector3(40.0 + 0.8, 0.0235 + 0.144, 0.0))
		h2.global_transform = s.global_transform
		s.grab(h2)
		for i in 50:
			await tree.physics_frame
		var frames := -1
		for i in 600:
			h2.global_position.x -= 3.0 / 72.0     # shoving hard: the saw is held back by its own cutting speed
			await tree.physics_frame
			if not is_instance_valid(board) or not board.is_inside_tree():
				frames = i
				break
		rates[kind] = frames
		s.release(h2)
		h2.free()
		s.free()
		for n in tree.get_nodes_in_group("cuttable"):
			n.free()
	T.truthy(rates["circular"] > 0 and rates["chain"] > 0, "both saws part the board (circular %d frames, chain %d)" % [rates["circular"], rates["chain"]])
	if rates["circular"] > 0 and rates["chain"] > 0:
		T.truthy(rates["chain"] < rates["circular"], "the chainsaw gets through faster: %d frames against %d" % [rates["chain"], rates["circular"]])

	# ---- wood wider than the bar is not cut through
	var wide := TimberFactory.sheet("mdf", 50.0, Vector2(600, 500))      # 0.5 m of width along the bar
	wide.position = Vector3(50, 0.025, 0)
	tree.root.add_child(wide)
	wide.freeze = true
	var cs2 := Chainsaw.new()
	tree.root.add_child(cs2)
	cs2.freeze = true
	cs2.spin = 1.0
	var go := Vector3(0, 0, -1)
	cs2.global_transform = Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(50 - 0.144, 0.025, 0.7))
	var said_thick := false
	for i in 900:
		var step := 0.004 if cs2.is_guided() == false else 0.0014       # start the cut, then a patient push: no faster than the saw cuts 50 cm of wood
		cs2.global_position += go * step
		cs2.cut_step(go * step, 1.0 / 72.0)
		if cs2.last_status.contains("Too thick"):
			said_thick = true
			break
	T.eq(said_thick, true, "a board 50 cm across is too wide for the bar, and the saw says so: %s" % cs2.last_status)
	T.eq(is_instance_valid(wide) and wide.is_inside_tree(), true, "and it is left in one piece")
	cs2.free()
	wide.free()
	ground.free()
	ObjectBudget.reset()
