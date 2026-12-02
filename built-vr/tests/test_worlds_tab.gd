extends RefCounted
## The tablet's Worlds page, the quick row ("Save now" and the last things spawned) and the toast line.

var _tree: SceneTree

func _wait(n: int) -> void:
	for i in n:
		await _tree.physics_frame

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	WorldStore.dir = "user://test_worlds_tab"
	for n in WorldStore.SLOTS + WorldStore.AUTOS:
		WorldStore.delete(n)
	var root := Node3D.new()
	root.position = Vector3(2000, 0, 0)
	_tree.root.add_child(root)
	var spawner := Spawner.new()
	var saver := Autosaver.new()
	saver.root = root
	_tree.root.add_child(saver)
	var tab := WorldsTab.new()
	_tree.root.add_child(tab)
	tab.setup(root, spawner, saver)
	var toasts: Array = []
	tab.toast.connect(func(t): toasts.append(t))

	T.eq(tab.rows.size(), 6, "three slots and three autosaves are listed")
	T.truthy((tab.rows["slot1"]["label"] as Label).text.contains("empty"), "an empty slot says so")
	T.eq((tab.rows["slot1"]["load"] as Button).disabled, true, "and cannot be loaded")
	T.eq(tab.do_save("slot1"), false, "saving an empty world does nothing")
	T.truthy(toasts.size() > 0 and String(toasts[-1]).contains("empty"), "and says why: %s" % str(toasts[-1]))

	var made := spawner.spawn(ItemDB.catalogue_entry("timber:c16:4x2"), 1200.0, 3, root, Vector3(0, 0.5, 0))
	T.eq(made.size(), 3, "(three boards)")
	for g in made:
		g.gravity_scale = 0.0
		g._saved_gravity_scale = 0.0
	T.eq(tab.do_save("slot1"), true, "a world with something in it saves")
	T.truthy((tab.rows["slot1"]["label"] as Label).text.contains("3 pieces"), "and the slot says so: %s" % (tab.rows["slot1"]["label"] as Label).text)
	T.eq((tab.rows["slot1"]["load"] as Button).disabled, false, "and can now be loaded")
	T.truthy(String(toasts[-1]).contains("Saved"), "with a message")

	# asking first
	tab.ask("save", "slot1")
	T.eq(tab.question.visible, true, "saving over a slot asks")
	T.truthy(tab.question.text.contains("Replace"), tab.question.text)
	tab.cancel()
	T.eq(tab.question.visible, false, "No puts the question away")
	tab.ask("save", "slot2")
	T.truthy(WorldStore.exists("slot2"), "saving into an empty slot does not ask")
	tab.ask("delete", "slot2")
	T.eq(tab.question.visible, true, "deleting asks")
	tab.confirm()
	T.eq(WorldStore.exists("slot2"), false, "Yes deletes it")

	# loading replaces the world, and autosaves the old one first
	spawner.spawn(ItemDB.catalogue_entry("timber:c16:2x1"), 600.0, 2, root, Vector3(4, 0.5, 4))
	var extra := 0
	for g in _tree.get_nodes_in_group("grabbables"):
		if root.is_ancestor_of(g):
			extra += 1
	T.eq(extra, 5, "(five pieces now)")
	tab.ask("load", "slot1")
	T.eq(tab.question.visible, true, "loading asks")
	T.truthy(tab.question.text.contains("autosaved"), "and says the old world is kept: %s" % tab.question.text)
	var ok: bool = await tab.do_load("slot1")
	T.eq(ok, true, "it loads")
	var n := 0
	for g in _tree.get_nodes_in_group("grabbables"):
		if is_instance_valid(g) and root.is_ancestor_of(g):
			n += 1
	T.eq(n, 3, "and the world is the saved one")
	T.truthy(WorldStore.exists("auto1"), "the world that was replaced is in Autosave 1")
	T.eq(WorldStore.info("auto1")["pieces"], 5, "with its five pieces")

	# only the host loads online
	var sess := NetSession.new()
	sess.port = 24990
	_tree.root.add_child(sess)
	tab.session = sess
	T.eq(tab.can_load(), true, "offline, loading is allowed")
	sess.state = NetSession.State.CONNECTED
	T.eq(tab.can_load(), false, "a joiner cannot load a world")
	tab.ask("load", "slot1")
	T.eq(tab.question.visible, false, "and is not even asked")
	T.truthy(String(toasts[-1]).contains("host"), "it says why: %s" % str(toasts[-1]))
	sess.state = NetSession.State.OFFLINE
	tab.session = null

	# the quick row and toast
	var panel := WristPanel.new()
	_tree.root.add_child(panel)
	panel.setup(spawner, root, null, null, null, Callable(), null, saver)
	T.truthy(panel.quick_row.get_child_count() >= 2, "the strip above the pages has Save now")
	var buttons_before := panel.quick_row.get_child_count()
	panel.catalogue.select_entry("timber:c16:4x2")
	panel.catalogue.spawn_button.pressed.emit()
	await _wait(2)
	T.truthy(panel.quick_row.get_child_count() > 2 and buttons_before >= 2, "the strip lists recent spawns")
	var newest := panel.quick_row.get_child(2) as Button
	T.truthy(newest != null and newest.text == WristPanel._short(String(ItemDB.catalogue_entry("timber:c16:4x2")["name"])), "newest first, after spawning something it offers to spawn it again (%s)" % newest.text)
	var count_before := ObjectBudget.active()
	panel.spawn_again("timber:c16:4x2")
	T.truthy(ObjectBudget.active() > count_before, "one tap spawns another")
	T.truthy(panel.toast_label.visible and panel.toast_label.text.contains("Spawned"), "and the tablet says so")
	panel.show_mode("worlds")
	T.eq(panel.worlds_tab.visible and not panel.catalogue.visible, true, "the Worlds button shows the Worlds page")
	var has_rail := false
	for r in WristPanel.RAIL:
		has_rail = has_rail or r[0] == "worlds"
	T.truthy(has_rail, "and is on the rail")

	spawner.clear_all()
	panel.free()
	tab.free()
	sess.free()
	saver.free()
	root.free()
	for nm in WorldStore.SLOTS + WorldStore.AUTOS:
		WorldStore.delete(nm)
	WorldStore.dir = WorldStore.DIR
	ObjectBudget.reset()
