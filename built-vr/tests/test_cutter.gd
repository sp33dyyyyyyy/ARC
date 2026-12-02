extends RefCounted

func _shape_kind(g: Grabbable) -> String:
	for c in g.get_children():
		if c is CollisionShape3D:
			return c.shape.get_class()
	return ""

func _bar(parent: Node) -> Grabbable:
	var b := TimberFactory.build("c16", "4x2", 2400.0)
	b.position = Vector3(0, 1, 0)
	parent.add_child(b)
	return b

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var parent := Node3D.new()
	tree.root.add_child(parent)
	ObjectBudget.reset()
	ObjectBudget.limit = 300

	var bar := _bar(parent)
	var mass0 := bar.mass
	T.truthy(bar.is_in_group("cuttable"), "timber is cuttable")
	var pieces := Cutter.cut(bar, Vector3(0, 0, 1), bar.global_position + Vector3(0, 0, 0.6))
	T.eq(pieces.size(), 2, "cut gives two pieces")
	T.eq(is_instance_valid(bar), false, "original removed")
	T.eq(ObjectBudget.active(), 2, "budget: one piece became two")
	var m := 0.0
	for p in pieces:
		m += p.mass
	T.truthy(m < mass0 and m > mass0 - 0.01, "cut removes only a 2.5 mm kerf of wood, lost %f kg" % (mass0 - m))
	T.near(pieces[0].mass, mass0 * 0.25, 0.01, "short offcut is a quarter of the mass")
	T.eq(_shape_kind(pieces[0]), "ConvexPolygonShape3D", "cut piece collides with a convex shape")
	T.near(pieces[0].global_position.z, 0.9, 6e-3, "short piece sits at its own centre")
	T.near(pieces[1].global_position.z, -0.3, 6e-3, "long piece sits at its own centre")
	T.truthy(pieces[0].is_in_group("cuttable"), "offcuts are cuttable")
	T.eq(pieces[0].smooth_hold, true, "offcuts glide to the hand too")

	var long_piece: Grabbable = pieces[1]
	var before := long_piece.mass
	var diag := Cutter.cut(long_piece, Vector3(0, 1, 1).normalized(), long_piece.global_position)
	T.eq(diag.size(), 2, "an offcut can be cut again at an angle")
	var dm := 0.0
	for p in diag:
		dm += p.mass
	T.near(dm, before, 0.01, "mass conserved by the angled second cut")
	T.eq(ObjectBudget.active(), 3, "three pieces after two cuts")

	T.eq(Cutter.cut(pieces[0], Vector3(0, 0, 1), pieces[0].global_position + Vector3(0, 0, 50)).size(), 0, "plane missing the piece cuts nothing")
	T.eq(is_instance_valid(pieces[0]), true, "missed cut leaves the piece alone")
	ObjectBudget.limit = ObjectBudget.active()
	T.eq(Cutter.cut(pieces[0], Vector3(0, 1, 0), pieces[0].global_position).size(), 0, "no cut when the object cap is full")
	T.eq(is_instance_valid(pieces[0]), true, "piece untouched at the cap")
	ObjectBudget.limit = 300

	# holders keep the biggest offcut
	var hand := Hand.new()
	tree.root.add_child(hand)
	var b2 := _bar(parent)
	hand.grab_object(b2)
	var halves := Cutter.cut(b2, Vector3(0, 0, 1), b2.global_position + Vector3(0, 0, 0.8))
	T.eq(halves.size(), 2, "held bar cuts")
	T.truthy(hand.held() != null and is_instance_valid(hand.held()), "hand still holds something valid")
	T.truthy(hand.held().mass > 2.0, "hand holds the bigger offcut")
	T.truthy(hand in hand.held().holders, "offcut knows its holder")
	hand.held().release(hand)
	T.eq(hand.held().holders.size(), 0, "release works on the offcut")

	# marks follow the wood
	var b3 := _bar(parent)
	b3.set_meta("marks", [PackedVector3Array([Vector3(0, 0.05, -0.5), Vector3(0, 0.05, 0.5)])])
	var sides := Cutter.cut(b3, Vector3(0, 0, 1), b3.global_position)
	T.eq(sides.size(), 2, "marked bar cuts")
	var all_marks := 0
	for p in sides:
		var mk: Array = p.get_meta("marks", [])
		all_marks += mk.size()
		for stroke in mk:
			for pt in stroke:
				var world_z: float = p.global_transform.basis.z.z * pt.z + p.global_position.z
				T.truthy(absf(world_z - (0.0)) <= 0.51, "mark point stays on its piece")
	T.eq(all_marks, 2, "a stroke crossing the cut is split in two")

	for c in parent.get_children():
		c.free()
	hand.queue_free()
	parent.queue_free()
	ObjectBudget.reset()
