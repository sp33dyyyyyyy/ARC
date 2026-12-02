extends RefCounted
## Saving and loading worlds: pieces from the tablet, cut pieces (any shape), sanding and pencil marks, blade wear,
## nails and the joints they make, sawdust; the slots, the rolling autosaves and the autosaver.

var _tree: SceneTree

func _wait(n: int) -> void:
	for i in n:
		await _tree.physics_frame

func _ground() -> StaticBody3D:
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(80, 1, 80)
	cs.shape = b
	cs.position.y = -0.5
	g.add_child(cs)
	g.collision_layer = 5
	_tree.root.add_child(g)
	return g

func _count(parent: Node, group := "grabbables") -> int:
	var n := 0
	for g in _tree.get_nodes_in_group(group):
		if is_instance_valid(g) and parent.is_ancestor_of(g):
			n += 1
	return n

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Embedded.registry.clear()
	var prev_mgr := StructureManager.instance
	var mgr := StructureManager.new()
	_tree.root.add_child(mgr)
	var ground := _ground()
	var world := Node3D.new()
	world.name = "SaveWorld"
	world.position = Vector3(1000, 0, 0)
	_tree.root.add_child(world)
	var spawner := Spawner.new()
	WorldStore.dir = "user://test_worlds"
	for n in WorldStore.SLOTS + WorldStore.AUTOS:
		WorldStore.delete(n)

	# ---------------- build a small world
	var plank := spawner.spawn(ItemDB.catalogue_entry("timber:c16:4x2"), 1800.0, 1, world, Vector3(0, 0.3, 0))[0]
	var post := spawner.spawn(ItemDB.catalogue_entry("timber:c16:4x4"), 900.0, 1, world, Vector3(0.4, 0.3, 1.0))[0]
	var saw := spawner.spawn(ItemDB.catalogue_entry("tool:hand_saw"), 0.0, 1, world, Vector3(2, 0.3, 0))[0]
	await _wait(60)
	saw.blade.wear = 0.4
	Sanding.set_smoothness(plank, 0.5)
	Marks.add_point(plank, Vector3(0.0, 0.02, -0.3), true)
	Marks.add_point(plank, Vector3(0.0, 0.02, 0.3), false)
	# a cut: the plank into two
	var halves := Cutter.cut(plank, plank.global_basis.z, plank.global_position + plank.global_basis.z * 0.2)
	T.eq(halves.size(), 2, "(a cut makes two pieces)")
	await _wait(30)
	# a nail through one half into the post
	var a: Grabbable = halves[0]
	var nail := Embedded.create(FastenerSpec.get_spec("nail_75"), post, Vector3(0.0, 0.0, 0.0), Vector3(1, 0, 0))
	nail.depth_mm = 40.0
	nail.other = a
	nail.found_at_mm = 20.0
	mgr.restore_fastener(nail)
	var conns_before := mgr.conns.size()
	T.eq(conns_before, 1, "(the nail made a joint)")
	Sawdust.deposit(Vector3(1000, 0, 0), 0.0004)
	var pieces_before := _count(world)
	var data := WorldCodec.encode(world)
	T.eq((data["pieces"] as Array).size(), pieces_before, "every piece is stored (%d)" % pieces_before)
	T.eq((data["fasteners"] as Array).size(), 1, "and the nail")
	T.eq(int(data["skipped"]), 0, "nothing was left out")
	var fp := WorldCodec.fingerprint(data)
	T.eq(WorldCodec.fingerprint(WorldCodec.encode(world)), fp, "the fingerprint does not change while the world does not")

	# ---------------- through a file and back
	T.eq(WorldStore.save("slot1", data), true, "it saves to a slot")
	T.truthy(WorldStore.exists("slot1") and not WorldStore.exists("slot2"), "slot 1 is taken and slot 2 is empty")
	var inf := WorldStore.info("slot1")
	T.eq(inf["pieces"], pieces_before, "the slot says how many pieces")
	T.truthy(WorldStore.summary("slot1").contains("just now"), "and when: %s" % WorldStore.summary("slot1"))
	T.eq(WorldStore.summary("slot3"), "empty", "an empty slot says so")
	var loaded := WorldStore.load_world("slot1")
	T.eq((loaded["pieces"] as Array).size(), pieces_before, "it loads back from the file")

	var vol_before := 0.0
	for g in _tree.get_nodes_in_group("cuttable"):
		if is_instance_valid(g) and world.is_ancestor_of(g):
			vol_before += Cutter.solid_of(g).volume()
	var pos_a := a.global_position
	Embedded.prune()
	# change the world, then load: the changes are gone
	spawner.spawn(ItemDB.catalogue_entry("timber:c16:2x1"), 600.0, 1, world, Vector3(5, 0.3, 5))
	T.eq(_count(world), pieces_before + 1, "(an extra piece, to be replaced)")
	var made: int = await WorldCodec.decode(loaded, world, spawner)
	T.eq(made, pieces_before, "loading remakes every piece")
	T.eq(_count(world), pieces_before, "and nothing else is left")
	var vol_after := 0.0
	for g in _tree.get_nodes_in_group("cuttable"):
		if is_instance_valid(g) and world.is_ancestor_of(g):
			vol_after += Cutter.solid_of(g).volume()
	T.near(vol_after, vol_before, vol_before * 0.001, "the wood is the same: cut pieces keep their shape (%f m3)" % vol_after)
	var found_a: Grabbable = null
	for g in _tree.get_nodes_in_group("cuttable"):
		if is_instance_valid(g) and world.is_ancestor_of(g) and g.global_position.distance_to(pos_a) < 0.05:
			found_a = g
	T.truthy(found_a != null, "each piece is where it was")
	T.eq(Embedded.registry.size(), 1, "the nail is back")
	T.eq(mgr.conns.size(), 1, "and the joint it made")
	var restored_saw: Grabbable = null
	for g in _tree.get_nodes_in_group("grabbables"):
		if is_instance_valid(g) and world.is_ancestor_of(g) and g.has_meta("net_recipe") and String(g.get_meta("net_recipe")["entry_id"]) == "tool:hand_saw":
			restored_saw = g
	T.truthy(restored_saw != null and absf(restored_saw.blade.wear - 0.4) < 0.001, "the saw blade is as worn as it was")
	var marked := false
	var smooth := false
	for g in _tree.get_nodes_in_group("cuttable"):
		if is_instance_valid(g) and world.is_ancestor_of(g):
			marked = marked or g.has_meta("marks")
			smooth = smooth or float(g.get_meta("smoothness", 0.0)) > 0.0
	T.truthy(marked, "pencil marks survive")
	T.truthy(Sawdust.total() > 0.0, "and sawdust")
	T.eq(WorldCodec.fingerprint(WorldCodec.encode(world)), fp, "saving it again gives the same thing")
	await _wait(60)
	var settled := true
	for g in _tree.get_nodes_in_group("cuttable"):
		if is_instance_valid(g) and world.is_ancestor_of(g) and g.global_position.distance_to(world.global_position) > 20.0:
			settled = false
	T.truthy(settled, "nothing flew off after loading")

	# ---------------- autosaves roll
	T.eq(WorldStore.save_auto(data), true, "an autosave is written")
	var data2 := data.duplicate()
	data2["time"] = Time.get_unix_time_from_system() + 1.0
	WorldStore.save_auto(data2)
	WorldStore.save_auto(data2)
	WorldStore.save_auto(data2)
	T.truthy(WorldStore.exists("auto1") and WorldStore.exists("auto2") and WorldStore.exists("auto3"), "three autosaves are kept")
	T.eq(WorldStore.label("auto1"), "Autosave 1", "named for the tablet")
	T.eq(WorldStore.label("slot2"), "Slot 2", "and the slots")

	# ---------------- the autosaver
	for n in WorldStore.AUTOS:
		WorldStore.delete(n)
	var saver := Autosaver.new()
	saver.root = world
	_tree.root.add_child(saver)
	T.eq(saver.save_now(), true, "the autosaver writes when there is something new")
	T.eq(saver.save_now(), false, "and not again when nothing changed")
	spawner.spawn(ItemDB.catalogue_entry("timber:c16:2x1"), 600.0, 1, world, Vector3(6, 0.3, 6))
	T.eq(saver.save_now(), true, "but does when something has")
	saver.free()
	var empty_root := Node3D.new()
	_tree.root.add_child(empty_root)
	var s2 := Autosaver.new()
	s2.root = empty_root
	_tree.root.add_child(s2)
	T.eq(s2.save_now(), false, "an empty world is not saved over a good one")
	s2.free()
	empty_root.free()

	# ---------------- a file from another version or a broken file is refused
	T.eq(await WorldCodec.decode({"version": 999, "pieces": [], "fasteners": []}, world, spawner), -1, "a world from another version is refused")
	var bad := FileAccess.open(ProjectSettings.globalize_path(WorldStore.dir) + "/slot3.world", FileAccess.WRITE)
	bad.store_string("not a world")
	bad.close()
	T.eq(WorldStore.load_world("slot3"), {}, "a broken file loads as nothing")

	for n in WorldStore.SLOTS + WorldStore.AUTOS:
		WorldStore.delete(n)
	WorldStore.dir = WorldStore.DIR
	spawner.clear_all()
	for r in Embedded.registry.duplicate():
		r.destroy()
	world.free()
	ground.free()
	mgr.free()
	StructureManager.instance = prev_mgr
	ObjectBudget.reset()
