extends RefCounted

func _new_parent() -> Node3D:
	var n := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(n)
	return n

func run() -> void:
	_run_basic()
	test_clear_after_cut()

func _run_basic() -> void:
	var cat := ItemDB.catalogue()
	T.truthy(cat.size() >= 40, "catalogue has timber and sheets, got %d" % cat.size())
	var cats := {}
	for e in cat:
		cats[e["category"]] = true
	T.truthy(cats.has("Timber") and cats.has("Sheet materials"), "timber and sheet categories exist")
	T.eq(ItemDB.catalogue_entry("timber:c16:4x2").get("name", ""), "C16 4x2 (47 x 100 mm)", "entry name shows actual size")
	T.eq(ItemDB.catalogue_entry("sheet:plywood:18").get("name", ""), "Plywood 18 mm (2440 x 1220)", "sheet entry name")
	T.eq(ItemDB.catalogue_entry("nope"), {}, "unknown entry is empty")

	var sp := Spawner.new()
	var parent := _new_parent()
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var entry := ItemDB.catalogue_entry("timber:c16:4x2")
	var made := sp.spawn(entry, 2400.0, 5, parent, Vector3(0, 0.5, -1))
	T.eq(made.size(), 5, "quantity 5 spawns 5")
	T.eq(ObjectBudget.active(), 5, "budget tracks spawned pieces")

	ObjectBudget.reset()
	for g in made:
		g.free()
	made.clear()
	ObjectBudget.limit = 3
	var sp2 := Spawner.new()
	var capped := sp2.spawn(entry, 2400.0, 5, parent, Vector3.ZERO)
	T.eq(capped.size(), 3, "spawn stops at the object cap")
	T.eq(sp2.undo(), true, "undo of capped batch succeeds")
	T.eq(ObjectBudget.active(), 0, "undo returns budget")
	T.eq(sp2.undo(), false, "nothing left to undo")
	T.eq(sp2.redo(), true, "redo respawns the batch")
	T.eq(ObjectBudget.active(), 3, "redo uses budget again")
	T.eq(sp2.clear_all(), 3, "clear_all reports count")
	T.eq(ObjectBudget.active(), 0, "clear_all returns budget to zero")

	ObjectBudget.limit = 300
	ObjectBudget.reset()
	var sp3 := Spawner.new()
	var one := sp3.spawn(entry, 0.0, 1, parent, Vector3.ZERO)
	T.eq(one.size(), 1, "zero length still spawns")
	var sz := Spawner.piece_size(one[0])
	T.near(sz.z, 0.05, 0.0001, "zero length clamps to 50 mm")
	sp3.delete(one[0])
	T.eq(sp3.undo(), true, "undo after manual delete does not error")
	var again := sp3.spawn(entry, 1200.0, 2, parent, Vector3.ZERO)
	again[0].free()
	T.eq(sp3.undo(), true, "undo with an already-freed piece does not error")

	T.eq(sp3.search("4x2").size() > 0, true, "search 4x2 finds entries")
	T.eq(sp3.search("PLYWOOD").size(), sp3.search("plywood").size(), "search is case-insensitive")
	T.eq(sp3.search("").size(), cat.size(), "empty search returns everything")

	sp3.toggle_favourite("timber:c16:4x2")
	T.eq(sp3.favourites(), ["timber:c16:4x2"], "favourite added")
	sp3.toggle_favourite("timber:c16:4x2")
	T.eq(sp3.favourites().size(), 0, "favourite removed")
	var sp4 := Spawner.new()
	for i in 10:
		sp4.spawn(ItemDB.catalogue_entry("timber:c16:4x2" if i % 2 == 0 else "timber:cls:3x2"), 1000.0, 1, parent, Vector3.ZERO)
	T.eq(sp4.recents().size(), 2, "recents has no duplicates")
	for nominal in ["2x1", "2x2", "3x2", "4x2", "6x2", "8x2", "4x4"]:
		sp4.spawn(ItemDB.catalogue_entry("timber:c24:" + nominal), 1000.0, 1, parent, Vector3.ZERO)
	T.eq(sp4.recents().size(), 8, "recents capped at 8")
	T.eq(sp4.recents()[0], "timber:c24:4x4", "newest first")

	var pos := Spawner.stack_positions(5, Vector3(0.047, 0.1, 2.4), Vector3.ZERO)
	T.truthy(pos[3].y > pos[0].y, "fourth piece is above the first")
	T.truthy(pos[4].x > pos[0].x and is_equal_approx(pos[4].y, pos[0].y), "fifth starts a new column beside the first")

	parent.queue_free()
	ObjectBudget.reset()

## "Clear all" also removes pieces that were made by a cut (they were never spawned) and gives their budget back.
func test_clear_after_cut() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var sp := Spawner.new()
	var made := sp.spawn(ItemDB.catalogue_entry("timber:c16:4x2"), 1200.0, 1, tree.root, Vector3(0, 0.5, -30))
	made[0].freeze = true
	var parts := Cutter.cut(made[0], made[0].global_basis.z, made[0].global_position)
	T.eq(parts.size(), 2, "the spawned board was cut in two")
	T.eq(ObjectBudget.active(), 2, "the two halves hold budget slots")
	var n := sp.clear_all()
	T.truthy(n >= 2, "clear all counts them (%d)" % n)
	T.eq(ObjectBudget.active(), 0, "and gives the budget back")
	T.eq(tree.get_nodes_in_group("cuttable").size(), 0, "no cut pieces are left in the world")
