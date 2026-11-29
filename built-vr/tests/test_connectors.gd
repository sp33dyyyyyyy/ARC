extends RefCounted
## Steel connectors: nailed to two pieces they carry load between them through the joint system.

var _tree: SceneTree

func _flat(at: Vector3, len_mm: float) -> Grabbable:       # 4x2 lying with its 100 mm face up (47 mm thick)
	var b := TimberFactory.build("c16", "4x2", len_mm)
	b.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), at)
	b.freeze = true
	_tree.root.add_child(b)
	return b

func _nail(host: Grabbable, entry_world: Vector3, dir_world: Vector3, depth_mm: float, spec_id := "nail_50") -> Embedded:
	var spec := FastenerSpec.get_spec(spec_id)
	var axis_local := (host.global_basis.transposed() * dir_world).normalized()
	var rec := Embedded.create(spec, host, host.to_local(entry_world), axis_local)
	rec.depth_mm = depth_mm
	rec.update_visual()
	StructureManager.instance.update_fastener(rec)
	return rec

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Embedded.registry.clear()
	var mgr := StructureManager.new()
	_tree.root.add_child(mgr)

	# ---------------- the four connectors
	for kind in ["joist_hanger", "angle_bracket", "strap_300", "gusset_plate"]:
		var c := Connector.build(kind)
		T.truthy(c != null, "%s builds" % kind)
		T.truthy(c.is_in_group("connectors") and not c.is_in_group("cuttable"), "%s takes nails but is not sawable" % kind)
		T.truthy(c.mass > 0.05 and c.mass < 1.0, "%s weighs a believable %.2f kg" % [kind, c.mass])
		T.truthy(Cutter.solid_of(c).volume() > 0.0, "%s has a solid for the fastener code" % kind)
		T.truthy(c.get_meta("material_id") == "galv_steel", "%s is galvanised steel" % kind)
		var shapes := 0
		for ch in c.get_children():
			if ch is CollisionShape3D:
				shapes += 1
		T.eq(shapes, Connector.SPECS[kind]["parts"].size(), "%s has a collider per plate" % kind)
		c.free()
	T.truthy(MaterialDB.get_material("galv_steel").size() > 0, "the material is in the database")
	T.eq(ItemDB.catalogue().filter(func(e): return e["id"] in ["tool:joist_hanger", "tool:angle_bracket", "tool:strap_300", "tool:gusset_plate"]).size(), 4, "all four are on the Fasteners page")

	# ---------------- a strap across a butt joint ties two boards together
	var a := _flat(Vector3(0, 0.0235, 0), 600.0)           # runs along world Z? (z is the long axis of the piece, lying so x is width)
	var b := _flat(Vector3(0, 0.0235, 0.62), 600.0)         # a second board end to end, 20 mm gap
	var strap := Connector.build("strap_300")
	_tree.root.add_child(strap)
	strap.freeze = true
	strap.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.047 + Connector.T * 0.5, 0.31))     # long axis along Z, lying on both
	var n1 := _nail(strap, Vector3(0.0, 0.047 + Connector.T, 0.20), Vector3.DOWN, 50.0)
	T.eq(n1.split, false, "a nail through the plate does not split it (pre-punched)")
	T.near(n1.quality, 1.0, 1e-6, "and holds fully")
	T.truthy(mgr.conn_between(strap, a) != null, "the first nail joins the strap to the first board")
	T.truthy(mgr.conn_between(strap, b) == null, "and not yet to the second")
	var n2 := _nail(strap, Vector3(0.0, 0.047 + Connector.T, 0.43), Vector3.DOWN, 50.0)
	T.truthy(mgr.conn_between(strap, b) != null, "a nail into the second board joins that too")
	T.truthy(mgr.conn_between(a, b) == null, "the boards are not nailed to each other directly")
	var cap_one: float = mgr.conn_between(strap, a).capacity_n
	_nail(strap, Vector3(0.0, 0.047 + Connector.T, 0.27), Vector3.DOWN, 50.0)
	_nail(strap, Vector3(0.0, 0.047 + Connector.T, 0.14), Vector3.DOWN, 50.0)
	T.truthy(mgr.conn_between(strap, a).capacity_n > cap_one, "more nails, more strength")
	T.truthy(cap_one > 50.0, "one nail through the strap holds something (%f N)" % cap_one)
	T.eq(strap.get_meta("fastener_count", 0), 4, "the strap carries four nails")
	# saws and the like leave it alone
	var in_cuttable := false
	for n in _tree.get_nodes_in_group("cuttable"):
		if n == strap:
			in_cuttable = true
	T.eq(in_cuttable, false, "saws never see the strap")
	for r in Embedded.registry.duplicate():
		r.destroy()
	strap.free()
	a.free()
	b.free()

	# ---------------- an angle bracket: the horizontal leg lies on a plate, the vertical leg stands against a stud
	var plate := _flat(Vector3(5, 0.0235, 0), 600.0)               # top face at y = 0.047
	var stud := TimberFactory.build("c16", "4x2", 600.0)
	stud.global_transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(5, 0.047 + 0.3, 0.0))     # on end, long axis vertical; 47 mm along x
	stud.freeze = true
	_tree.root.add_child(stud)
	var bracket := Connector.build("angle_bracket")
	_tree.root.add_child(bracket)
	bracket.freeze = true
	# drawing coordinates: horizontal leg along +z at y = 0, vertical leg up from it at z = 0. Turn it so the vertical
	# leg is the plane x = 5.0235 (the stud's +x face) and the horizontal leg runs out along +x on the plate.
	var bb := Basis(Vector3.UP, PI * 0.5)
	bracket.global_transform = Transform3D(bb, Vector3(5.0235, 0.047 + Connector.T * 0.5, 0.0) + bb * bracket.offset)     # drawing (0,0,0) sits on the stud face, on the plate
	var vleg := bracket.world_of(Vector3(0, 0.03, Connector.T * 0.5))
	var hleg := bracket.world_of(Vector3(0, 0.0, 0.03))
	T.truthy(absf(vleg.x - 5.0235) < 0.01, "the vertical leg stands against the stud's face (x %f)" % vleg.x)
	T.truthy(hleg.x > 5.0235 and absf(hleg.y - 0.048) < 0.005, "and the horizontal leg lies on the plate (%s)" % str(hleg))
	var nb1 := _nail(bracket, bracket.world_of(Vector3(0, 0.04, Connector.T)), Vector3(-1, 0, 0), 40.0, "nail_50")
	T.eq(nb1.other, stud, "a nail through the vertical leg goes into the stud")
	var nb2 := _nail(bracket, bracket.world_of(Vector3(0.0, Connector.T * 0.5, 0.012)), Vector3.DOWN, 40.0, "nail_50")
	T.eq(nb2.other, plate, "a nail through the horizontal leg goes into the plate")
	T.truthy(mgr.conn_between(bracket, stud) != null and mgr.conn_between(bracket, plate) != null, "the bracket joins stud and plate")
	for r in Embedded.registry.duplicate():
		r.destroy()
	bracket.free()
	plate.free()
	stud.free()

	# ---------------- a joist hanger on a beam
	var beam := TimberFactory.build("c16", "4x2", 600.0)         # lying on its edge, long along X; its face is the plane z = 0
	beam.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, 0.0), Vector3(10, 0.05, -0.0235))
	beam.freeze = true
	_tree.root.add_child(beam)
	var hanger := Connector.build("joist_hanger")
	_tree.root.add_child(hanger)
	hanger.freeze = true
	hanger.global_transform = Transform3D(Basis.IDENTITY, Vector3(10, 0.0, 0.0) + hanger.offset)       # drawing (0,0,0) is the seat's beam-end centre
	var joist := TimberFactory.build("c16", "4x2", 500.0)
	joist.global_transform = Transform3D(Basis.IDENTITY, Vector3(10, 0.05 + Connector.T * 0.5, 0.25))   # sits in the seat, end on the beam face
	joist.freeze = true
	_tree.root.add_child(joist)
	var wing_in_beam := beam.to_local(hanger.world_of(Vector3(0.0257 + Connector.T + 0.016, 0.05, 0.0))).abs()
	T.truthy(absf(wing_in_beam.x - 0.0235) < 0.003, "the wing lies on the beam face (%f)" % wing_in_beam.x)
	var wn := _nail(hanger, hanger.world_of(Vector3(0.0257 + Connector.T + 0.016, 0.05, Connector.T)), Vector3(0, 0, -1.0), 40.0, "nail_50")
	T.eq(wn.other, beam, "a nail through the wing goes into the beam")
	var sn := _nail(hanger, hanger.world_of(Vector3(-0.0257 - Connector.T, 0.05, 0.05)), Vector3(1, 0, 0), 40.0, "nail_50")
	T.eq(sn.other, joist, "a nail through the side goes into the joist")
	T.truthy(mgr.conn_between(hanger, beam) != null and mgr.conn_between(hanger, joist) != null, "the hanger joins beam and joist")
	T.truthy(mgr.conn_between(joist, beam) == null, "the joist is not nailed into the beam itself")
	for r in Embedded.registry.duplicate():
		r.destroy()
	hanger.free()
	beam.free()
	joist.free()
	for n in _tree.get_nodes_in_group("fasteners_loose"):
		n.free()
	mgr.free()
