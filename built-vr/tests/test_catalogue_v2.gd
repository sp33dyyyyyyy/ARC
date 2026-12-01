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

	T.eq(tab.mode(), "timber", "starts on timber")
	T.eq(tab.selected_id(), "timber:c16:4x2", "starts with a sensible item selected")
	T.eq(tab.size_chip_ids().size(), 7, "seven timber sizes as buttons")
	var all_c16 := true
	for id in tab.size_chip_ids():
		if not id.begins_with("timber:c16:"):
			all_c16 = false
	T.truthy(all_c16, "size buttons belong to the chosen material")
	T.eq(tab.length_row_visible(), true, "timber shows length controls")
	T.truthy(tab._preview.has_model(), "preview shows the selected timber")

	tab.select_grade("c24")
	T.eq(tab.selected_id(), "timber:c24:4x2", "changing material keeps the size")
	T.truthy(tab.size_chip_ids()[0].begins_with("timber:c24:"), "chips follow the material")
	tab.select_entry("timber:c24:6x2")
	tab.select_grade("cls")
	T.eq(tab.selected_id(), "timber:cls:6x2", "6x2 stays 6x2 across materials")

	tab.set_mode("sheets")
	T.eq(tab.size_chip_ids().size(), 8, "eight plywood thicknesses")
	tab.select_entry("sheet:plywood:18")
	tab.select_grade("osb")
	T.eq(tab.selected_id(), "sheet:osb:18", "18 mm stays 18 mm across sheet materials")
	tab.select_grade("mdf")
	T.eq(tab.size_chip_ids().size(), 8, "eight MDF thicknesses")

	tab.set_mode("tools")
	T.eq(tab.visible_entries().size(), 15, "fifteen tools: nine hand tools, ratchet, spanner, the rope, the saw rail, the rafter square and the bar clamp")
	tab.select_entry("tool:pencil")
	T.eq(tab.length_row_visible(), false, "tools hide the length controls")
	T.truthy(tab.info_text().contains("Carpenter"), "tool info names the tool")
	T.truthy(tab.info_text().contains("kg"), "tool info shows the mass")
	T.truthy(tab._preview.has_model(), "preview shows the tool")
	tab.select_entry("tool:tape")
	T.truthy(tab._preview.has_model(), "tape preview builds without a hook")
	tab.select_entry("tool:hand_saw")
	tab.select_entry("tool:spirit_level")
	T.truthy(tab._preview.has_model(), "level preview builds")
	tab.select_entry("tool:pencil")
	tab.set_quantity(1)
	tab.spawn_button.pressed.emit()
	T.eq(_grabbables(parent), 1, "spawn button spawns the selected tool")
	T.eq(tab.spawn_button.text, "Spawn  x1", "spawn button shows the quantity")

	tab.set_mode("fasteners")
	T.eq(tab.visible_entries().size(), 28, "two nails, twelve screws, four bolts, four steel connectors, three nuts and three washers")
	tab.select_entry("fastener:nail_75")
	T.eq(tab.length_row_visible(), false, "fasteners hide the length controls")
	T.truthy(tab.info_text().contains("claw hammer"), "nail info says how to drive it")
	T.truthy(tab._preview.has_model(), "fastener preview builds")
	tab.set_quantity(5)
	tab.spawn_button.pressed.emit()
	var nails := 0
	for c in parent.get_children():
		if c is FastenerItem:
			nails += 1
	T.eq(nails, 5, "quantity 5 spawns five loose nails")
	tab.set_quantity(1)
	tab.select_entry("tool:hammer")
	T.truthy(tab.info_text().contains("nail"), "hammer info mentions nails")
	tab.set_mode("equipment")
	T.eq(tab.visible_entries().size(), 10, "bench page: workbench, sawhorse, three test weights, tool cart, hand truck, frame winch, door and window")
	tab.set_mode("power")
	T.eq(tab.visible_entries().size(), 18, "power page: driver, circular saw, jigsaw, mitre saw, the table saw, five more power tools, two batteries, charger, two bits, three spare blades")
	tab.select_entry("tool:power_drill")
	T.truthy(tab.info_text().contains("bit"), "drill info explains the bits")
	T.eq(tab.length_row_visible(), false, "power tools hide the length controls")
	T.truthy(tab._preview.has_model(), "drill preview builds")
	tab.select_entry("tool:circular_saw")
	T.truthy(tab._preview.has_model(), "circular saw preview builds")
	for id in ["tool:jigsaw", "tool:impact_driver", "tool:nail_gun", "tool:angle_grinder", "tool:sander", "tool:router", "tool:tie_strap"]:
		tab.select_entry(id)
		T.truthy(tab._preview.has_model(), "%s preview builds" % id)
	tab.select_entry("tool:battery_4ah")
	T.truthy(tab._preview.has_model(), "battery preview builds")
	tab.select_entry("tool:bit_ph2")
	tab.set_quantity(3)
	tab.spawn_button.pressed.emit()
	var bits := 0
	for c in parent.get_children():
		if c is BitItem:
			bits += 1
	T.eq(bits, 3, "three bits spawn side by side")
	tab.set_quantity(1)
	tab.set_mode("favourites")
	T.eq(tab.visible_entries().size(), 0, "no favourites yet")
	tab.favourite_button.pressed.emit()
	T.eq(tab.favourite_button.text, "Remove favourite", "button flips after favouriting")
	tab.set_mode("favourites")
	T.eq(tab.visible_entries().size(), 1, "favourite appears in the list")
	tab.set_mode("recents")
	T.eq(tab.visible_entries().size(), 3, "the pencil, the nails and the bits are in recents")

	tab.set_mode("search")
	T.eq(tab._search_box.visible, true, "search shows the keyboard")
	tab.set_search("spirit")
	T.eq(tab.visible_entries().size(), 1, "search finds the level")
	tab.set_mode("timber")
	T.eq(tab._search_box.visible, false, "keyboard hides outside search")
	T.eq(tab.visible_entries().size() > 10, true, "leaving search clears the query")

	tab.queue_free()
	for c in parent.get_children():
		c.free()
	parent.queue_free()
	ObjectBudget.reset()
