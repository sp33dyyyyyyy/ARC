extends RefCounted
## Tying a ladder off to scaffold: two clicks make a strap with a rigid joint; a click at its end cuts it.

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(60, 1, 60)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	ground.collision_layer = 5
	tree.root.add_child(ground)

	var ladder: Ladder = ToolFactory.build("ladder_straight_2m1")
	ladder.position = Vector3(0, 0.02, -20)
	tree.root.add_child(ladder)
	var section: ScaffoldSection = ToolFactory.build("scaffold_section")
	section.position = Vector3(1.4, 0.02, -20)
	tree.root.add_child(section)
	var strap: TieStrap = ToolFactory.build("tie_strap")
	strap.freeze = true
	strap.position = Vector3(5, 5, -20)
	tree.root.add_child(strap)
	for i in 5:
		await tree.physics_frame

	var pa := ladder.to_global(Vector3(0, 1.0, 0))
	var pb := section.to_global(Vector3(-0.576, 1.0, 0))
	T.eq(strap.click(Vector3(8, 3, -20)), "nothing", "a click on empty air does nothing")
	T.eq(strap.has_first_end(), false, "and starts nothing")
	T.eq(strap.click(pa), "first", "the first click puts one end on the ladder")
	T.eq(strap.has_first_end(), true, "the strap remembers it")
	T.eq(strap.click(pa), "same", "clicking the same ladder again is refused")
	T.eq(strap.click(pb), "tied", "the second click on the scaffold ties them")
	T.eq(strap.has_first_end(), false, "the strap is free for the next job")
	T.eq(tree.get_nodes_in_group("lashings").size(), 1, "one strap exists")
	var lash := tree.get_nodes_in_group("lashings")[0] as Lashing
	T.truthy(is_instance_valid(lash.joint), "with a rigid joint")
	T.near(lash.end_a().distance_to(pa), 0.0, 0.001, "ending where it was clicked on the ladder")
	T.near(lash.end_b().distance_to(pb), 0.0, 0.001, "and on the scaffold")

	# tied things move together
	ladder.unanchor()
	section.unanchor()
	var d0 := lash.end_a().distance_to(lash.end_b())
	var s0 := section.global_position
	section.linear_velocity = Vector3(0, 0, 4.0)
	for i in 60:
		await tree.physics_frame
	var ds := section.global_position - s0
	T.truthy(ds.z > 0.2, "the scaffold slid, %f" % ds.z)
	var d1 := lash.end_a().distance_to(lash.end_b())
	T.truthy(absf(d1 - d0) < 0.15, "and the strap kept the ladder with it: the ends are still %f apart (were %f)" % [d1, d0])

	# cutting it loose
	var pa2 := lash.end_a()
	T.eq(strap.click(pa2), "cut", "a click at the end of a strap with the strap idle cuts it")
	T.eq(tree.get_nodes_in_group("lashings").size(), 0, "it is gone")

	# a strap dies with its bodies
	strap.click(ladder.to_global(Vector3(0, 1.0, 0)))
	strap.click(section.to_global(Vector3(-0.576, 1.0, 0)))
	T.eq(tree.get_nodes_in_group("lashings").size(), 1, "tied again")
	ladder.free()
	for i in 3:
		await tree.physics_frame
	T.eq(tree.get_nodes_in_group("lashings").size(), 0, "removing the ladder removes the strap")
	section.free()
	strap.free()
	ground.free()
	ObjectBudget.reset()
