extends RefCounted
## Doors and windows are real, nailable, sawable timber slabs of the right size.

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var door: Grabbable = ToolFactory.build("door")
	var win: Grabbable = ToolFactory.build("window")
	T.truthy(door != null and win != null, "both can be built")
	for g in [door, win]:
		tree.root.add_child(g)
		T.truthy(g.is_in_group("cuttable"), "it is timber you can saw and nail")
	var dd := BoardGeo.dims(door)
	var ext: Vector3 = dd["ext"]
	T.near(ext[dd["L"]], 2.04, 0.002, "the door is 2040 mm tall")
	T.near(ext[dd["W"]], 0.726, 0.002, "726 mm wide")
	T.near(ext[dd["T"]], 0.035, 0.002, "and 35 mm thick")
	T.truthy(door.mass > 15.0 and door.mass < 30.0, "a hollow-core door weighs about 22 kg (%f)" % door.mass)
	var wd := BoardGeo.dims(win)
	var wext: Vector3 = wd["ext"]
	T.near(wext[wd["L"]], 1.2, 0.002, "the window is 1200 mm")
	T.truthy(win.get_node_or_null("Glass") != null, "with glass")
	T.eq(String(door.get_meta("opening")), "door", "it knows it is a door")
	# a nail goes through the door's edge into a stud like any other piece
	var stud := TimberFactory.build("c16", "4x2", 1200.0)
	tree.root.add_child(stud)
	door.global_position = Vector3(900, 5, 0)
	stud.global_position = Vector3(900.04, 5, 0)
	door.gravity_scale = 0.0
	stud.gravity_scale = 0.0
	var mgr := StructureManager.new()
	var prev := StructureManager.instance
	tree.root.add_child(mgr)
	var n := Embedded.create(FastenerSpec.get_spec("nail_75"), door, Vector3(0.0, 0.0175, 0.0), Vector3(0, -1, 0))
	T.truthy(n != null, "a nail can be driven into the door")
	for r in Embedded.registry.duplicate():
		r.destroy()
	mgr.free()
	StructureManager.instance = prev
	for g in [door, win, stud]:
		g.free()
	ObjectBudget.reset()
