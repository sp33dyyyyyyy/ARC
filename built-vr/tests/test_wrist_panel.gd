extends RefCounted

func _grabbables(parent: Node) -> int:
	var n := 0
	for c in parent.get_children():
		if c is Grabbable:
			n += 1
	return n

func run() -> void:
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var tree := Engine.get_main_loop() as SceneTree
	var parent := Node3D.new()
	tree.root.add_child(parent)
	var spawner := Spawner.new()
	var tab := CatalogueTab.new()
	tab.setup(spawner, parent, func() -> Vector3: return Vector3(0, 0.5, -1))
	tree.root.add_child(tab)

	tab.select_entry("timber:c16:4x2")
	T.eq(tab.selected_id(), "timber:c16:4x2", "entry selected")
	T.truthy(tab.info_text().contains("C16 4x2"), "info shows the name")
	T.truthy(tab.info_text().contains("kg"), "info shows the mass")
	T.truthy(tab.info_text().contains("47 x 100"), "info shows actual size")

	tab.set_length(2400.0)
	tab.set_quantity(2)
	tab.spawn_button.pressed.emit()
	T.eq(_grabbables(parent), 2, "spawn button creates quantity pieces")

	tab.set_quantity(0)
	T.eq(tab.quantity(), 1, "quantity clamps to 1")
	tab.set_quantity(999)
	T.truthy(tab.quantity() <= 50, "quantity has an upper limit")
	tab.set_length(-5.0)
	T.near(tab.length_mm(), 50.0, 0.001, "length clamps up to 50 mm")
	tab.set_length(99999.0)
	T.near(tab.length_mm(), 6000.0, 0.001, "length clamps down to 6000 mm")
	tab.set_length(1200.0)
	tab.set_quantity(1)

	tab.undo_button.pressed.emit()
	T.eq(_grabbables(parent), 0, "undo removes the spawned batch")
	tab.undo_button.pressed.emit()
	T.eq(_grabbables(parent), 0, "extra undo is harmless")
	tab.redo_button.pressed.emit()
	T.eq(_grabbables(parent), 2, "redo restores the batch")

	tab.set_search("ply")
	var names := tab.visible_entries()
	T.truthy(names.size() > 0, "search finds plywood")
	var all_match := true
	for e in names:
		if not e["name"].to_lower().contains("ply"):
			all_match = false
	T.truthy(all_match, "every search result matches")
	tab.set_search("")
	T.truthy(tab.visible_entries().size() >= 40, "empty search shows everything")
	tab.set_category("Timber")
	var only_timber := true
	for e in tab.visible_entries():
		if e["category"] != "Timber":
			only_timber = false
	T.truthy(only_timber, "category filter works")
	tab.set_category("All")

	tab.favourite_button.pressed.emit()
	T.eq(spawner.favourites().size(), 1, "favourite button toggles")

	var before := _grabbables(parent)
	tab.clear_button.pressed.emit()
	T.eq(tab.confirm_visible(), true, "clear asks for confirmation")
	T.eq(_grabbables(parent), before, "nothing cleared before confirming")
	tab.confirm_button.pressed.emit()
	T.eq(_grabbables(parent), 0, "confirm clears everything")
	T.eq(ObjectBudget.active(), 0, "budget back to zero")
	tab.queue_free()
	parent.queue_free()
	ObjectBudget.reset()
