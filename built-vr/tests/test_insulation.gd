extends RefCounted
## Insulation sheets (mineral wool and PIR board).

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300

	# ---- insulation as sheets
	var wool := TimberFactory.sheet("wool", 100.0)
	T.truthy(wool != null, "a mineral wool batt builds")
	T.near(wool.mass, 40.0 * 1.2 * 0.6 * 0.1, 0.01, "its mass follows the density (about 2.9 kg)")
	T.eq(wool.walkable, false, "you cannot stand on insulation")
	T.eq(wool.is_in_group("cuttable"), true, "but you can saw it")
	tree.root.add_child(wool)
	var halves := Cutter.cut(wool, Vector3(1, 0, 0), wool.global_position)
	T.eq(halves.size(), 2, "a batt can be cut in two")
	for h in halves:
		h.free()
	var pir := TimberFactory.sheet("pir", 50.0)
	T.near(pir.mass, 32.0 * 2.4 * 1.2 * 0.05, 0.01, "a PIR board weighs about 4.6 kg")
	pir.free()
	T.eq(MaterialDB.get_material("wool")["fastener_factor"] < 0.2, true, "nails hold very little in insulation")
	ObjectBudget.reset()


	var parent := Node3D.new()
	tree.root.add_child(parent)
	var tab := CatalogueTab.new()
	tab.setup(Spawner.new(), parent, func(): return Vector3(0, 1, -2))
	tab.set_mode("sheets")
	tab.select_entry("sheet:wool:100")
	T.truthy(ItemDB.catalogue_entry("sheet:wool:100").size() > 0, "mineral wool is on the Sheets page")
	T.truthy(ItemDB.catalogue_entry("sheet:pir:50").size() > 0, "and so is PIR board")
	parent.free()
	tab.free()
	ObjectBudget.reset()
