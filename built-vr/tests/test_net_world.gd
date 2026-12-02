extends RefCounted
## Shared pieces online: pieces spawned on the host appear on the others, move with it, can be picked up by anyone and
## put down again, spawned from a joiner's tablet they reach everybody, deleting reaches everybody, and a late joiner
## gets the lot. Three headsets in one process over real loopback connections; each has its own objects node, a long
## way apart so their physics do not meet.

class StubHand extends Node3D:
	func _ready() -> void:
		add_to_group("hands")
	func pulse(_a, _b) -> void:
		pass
	func trigger_value() -> float:
		return 0.0
	func reverse_pressed() -> bool:
		return false

var _tree: SceneTree
var _arena: Node3D

func _wait_until(cond: Callable, seconds := 4.0) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await _tree.create_timer(0.05).timeout
		t += 0.05
	return cond.call()

func _peer(name: String, port: int, x: float) -> Dictionary:
	var objects := Node3D.new()
	objects.name = name + "Objects"
	objects.position = Vector3(x, 0, 0)
	_arena.add_child(objects)
	var s := NetSession.new()
	s.name = name
	s.port = port
	s.display_name = name
	s.avatar_parent = _arena
	_arena.add_child(s)
	s.beacon.port = port + 1
	s.beacon.targets = ["127.0.0.1"]
	var w := NetWorld.new()
	w.name = "World"
	s.add_child(w)
	w.setup(objects)
	return {"s": s, "w": w, "objects": objects, "spawner": Spawner.new()}

func _spawn(p: Dictionary, entry_id: String, len_mm: float, at: Vector3) -> Grabbable:
	var made: Array = (p["spawner"] as Spawner).spawn(ItemDB.catalogue_entry(entry_id), len_mm, 1, p["objects"], at)
	if made.is_empty():
		return null
	made[0].gravity_scale = 0.0          # (there is no floor in this test)
	made[0]._saved_gravity_scale = 0.0
	return made[0]

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 400
	_arena = Node3D.new()
	_arena.name = "ArenaWorld"
	_tree.root.add_child(_arena)

	var host := _peer("WHost", 24850, 0.0)
	var amy := _peer("WAmy", 24860, 300.0)
	var ben := _peer("WBen", 24870, 600.0)
	var hs: NetSession = host["s"]
	var hw: NetWorld = host["w"]
	var aw: NetWorld = amy["w"]
	var bw: NetWorld = ben["w"]
	T.eq(hw.active(), false, "offline, nothing is shared")
	T.eq(hs.host_world(), OK, "a world opens")

	# a piece spawned before anyone joins reaches a joiner when they arrive
	var early := _spawn(host, "timber:c16:4x2", 1200.0, Vector3(0, 1.0, 0))
	T.truthy(await _wait_until(func(): return hw.id_of(early) != 0), "the host numbers a piece it spawned")
	(amy["s"] as NetSession).join_address("127.0.0.1", 24850)
	T.truthy(await _wait_until(func(): return (amy["s"] as NetSession).state == NetSession.State.CONNECTED and aw.objs.size() == 1), "a joiner gets the pieces already there")
	var early_id := hw.id_of(early)
	var early_copy: Grabbable = aw.objs[early_id]
	T.truthy(early_copy != null and String(early_copy.get_meta("net_recipe")["entry_id"]) == "timber:c16:4x2", "as the same kind of piece")
	T.truthy(early_copy.freeze, "which is a frozen copy")
	T.truthy(await _wait_until(func(): return aw.objs.size() == 1 and (early_copy.transform.origin - early.transform.origin).length() < 0.02), "in the same place (relative to its own world): %s vs %s" % [early_copy.transform.origin, early.transform.origin])
	(ben["s"] as NetSession).join_address("127.0.0.1", 24850)
	T.truthy(await _wait_until(func(): return (ben["s"] as NetSession).state == NetSession.State.CONNECTED and bw.objs.size() == 1), "and so does a third player")

	# the host moves it
	early.freeze = true
	early.global_position = Vector3(0.5, 1.4, -0.3)
	early.global_basis = Basis(Vector3.UP, 0.8)
	T.truthy(await _wait_until(func(): return (early_copy.transform.origin - early.transform.origin).length() < 0.02 and early_copy.transform.basis.get_rotation_quaternion().angle_to(early.transform.basis.get_rotation_quaternion()) < 0.05), "when the host moves it, the others see it move")
	var ben_copy: Grabbable = bw.objs[early_id]
	T.truthy(await _wait_until(func(): return (ben_copy.transform.origin - early.transform.origin).length() < 0.02), "all of them")
	early.freeze = false

	# a tool spawned on the host shows up too
	var saw := _spawn(host, "tool:hand_saw", 1200.0, Vector3(1.5, 1.0, 0))
	T.truthy(await _wait_until(func(): return aw.objs.size() == 2 and bw.objs.size() == 2), "so does a tool")

	# a joiner spawns from their own tablet: it reaches the host and the other joiner, and keeps its number
	var mine := _spawn(amy, "timber:c16:2x1", 900.0, Vector3(-1.0, 1.0, 0))
	T.truthy(await _wait_until(func(): return hw.objs.size() == 3 and bw.objs.size() == 3 and aw.id_of(mine) != 0), "a piece spawned on a joiner's tablet reaches everybody")
	T.eq(aw.objs.size(), 3, "(the joiner's own copy is kept, not doubled)")
	var mine_id := aw.id_of(mine)
	T.truthy(hw.objs.has(mine_id) and bw.objs.has(mine_id), "with the same number everywhere")

	# a joiner picks up the host's piece: the host's copy follows her hand, and it lands where she lets go
	var hand := StubHand.new()
	_tree.root.add_child(hand)
	hand.global_position = early_copy.global_position + Vector3(0.0, 0.05, 0.0)
	early_copy.grab(hand)
	T.truthy(await _wait_until(func(): return hw.held_by.has(early_id)), "the host learns that Amy has it")
	T.truthy(early.freeze, "and holds its copy still for her")
	hand.global_position += Vector3(0.0, 0.0, 1.0)
	T.truthy(await _wait_until(func(): return early_copy.global_position.distance_to(hand.global_position) < 0.4), "her copy follows her hand")
	T.truthy(await _wait_until(func(): return (early.global_position - early_copy.global_position + Vector3(300, 0, 0)).length() < 0.1 or (early.transform.origin - early_copy.transform.origin).length() < 0.1), "and the host's copy follows hers")
	early_copy.release(hand)
	T.truthy(await _wait_until(func(): return not hw.held_by.has(early_id)), "letting go hands it back to the host")
	T.truthy(not early.freeze, "which simulates it again")
	hand.free()

	# a cut on the host: the piece is replaced by its two halves everywhere, with the right shapes
	var mgr := StructureManager.new()
	_tree.root.add_child(mgr)
	var before_cut := hw.objs.size()
	var vol_whole := Cutter.solid_of(early).volume()
	early.freeze = true
	var halves := Cutter.cut(early, early.global_basis.z, early.global_position)
	T.eq(halves.size(), 2, "(the host cuts the board)")
	for h in halves:
		h.gravity_scale = 0.0
		h._saved_gravity_scale = 0.0
	T.truthy(await _wait_until(func(): return aw.objs.size() == before_cut + 1 and bw.objs.size() == before_cut + 1 and hw.objs.size() == before_cut + 1), "a cut piece is replaced by its halves on every headset")
	var vol_a := 0.0
	for g in aw.objs.values():
		if is_instance_valid(g) and g.has_meta("solid"):
			vol_a += Cutter.solid_of(g).volume()
	T.near(vol_a, vol_whole, vol_whole * 0.05, "with the same wood in them (%f of %f m3)" % [vol_a, vol_whole])
	T.truthy(not aw.objs.has(early_id), "and the whole board is gone from theirs")

	# a nail on the host reaches the others, with its joint
	var host_halves: Array = []
	for g in hw.objs.values():
		if is_instance_valid(g) and g.has_meta("solid"):
			host_halves.append(g)
	T.eq(host_halves.size(), 2, "(two halves on the host)")
	var half_a: Grabbable = host_halves[0]
	var half_b: Grabbable = host_halves[1]
	var conns_before := mgr.conns.size()
	var nail := Embedded.create(FastenerSpec.get_spec("nail_75"), half_a, Vector3(0, 0, 0), Vector3(1, 0, 0))
	nail.depth_mm = 30.0
	nail.other = half_b
	nail.found_at_mm = 15.0
	mgr.restore_fastener(nail)
	T.truthy(await _wait_until(func(): return aw.fasteners.size() == 1 and bw.fasteners.size() == 1 and hw.fasteners.size() == 1), "a nail driven on the host appears on both joiners")
	var on_amy: Embedded = aw.fasteners.values()[0]
	T.truthy(on_amy != nail and is_instance_valid(on_amy.host) and aw.id_of(on_amy.host) == hw.id_of(half_a), "in the same piece")
	T.truthy(is_instance_valid(on_amy.other) and aw.id_of(on_amy.other) == hw.id_of(half_b), "reaching the same second piece")
	T.truthy(mgr.conns.size() >= conns_before + 3, "each headset has the joint it makes (%d joints)" % (mgr.conns.size() - conns_before))
	# driven deeper: the others follow
	nail.depth_mm = 55.0
	T.truthy(await _wait_until(func(): return absf(on_amy.depth_mm - 55.0) < 0.5), "driving it deeper reaches the others")

	# a joiner drives one: the host and the other joiner get it
	var amy_a: Grabbable = aw.objs[hw.id_of(half_a)]
	var amy_b: Grabbable = aw.objs[hw.id_of(half_b)]
	var nail2 := Embedded.create(FastenerSpec.get_spec("nail_75"), amy_b, Vector3(0, 0, 0.1), Vector3(1, 0, 0))
	nail2.depth_mm = 30.0
	nail2.other = amy_a
	nail2.found_at_mm = 15.0
	mgr.restore_fastener(nail2)
	T.truthy(await _wait_until(func(): return hw.fasteners.size() == 2 and bw.fasteners.size() == 2 and aw.fasteners.size() == 2), "a nail a joiner drives reaches the host and the other joiner")
	T.truthy(nail2.net_id != 0 and hw.fasteners.has(nail2.net_id), "and keeps its number")
	# pulled out
	nail2.destroy()
	T.truthy(await _wait_until(func(): return hw.fasteners.size() == 1 and bw.fasteners.size() == 1 and aw.fasteners.size() == 1), "pulling it out removes it everywhere")
	for r in Embedded.registry.duplicate():
		r.destroy()
	T.truthy(await _wait_until(func(): return hw.fasteners.is_empty() and aw.fasteners.is_empty() and bw.fasteners.is_empty()), "all gone")
	mgr.conns.clear()

	# deleting
	var host_before := hw.objs.size()
	(host["spawner"] as Spawner).delete(saw)
	T.truthy(await _wait_until(func(): return aw.objs.size() == host_before - 1 and bw.objs.size() == host_before - 1), "deleting on the host deletes it for everybody")
	(amy["spawner"] as Spawner).delete(mine)
	T.truthy(await _wait_until(func(): return hw.objs.size() == host_before - 2 and bw.objs.size() == host_before - 2), "deleting on a joiner's tablet deletes it for the host and the other joiner")
	T.eq(aw.objs.size(), host_before - 2, "and her list agrees")

	# clearing everything
	(host["spawner"] as Spawner).clear_all()
	T.truthy(await _wait_until(func(): return aw.objs.is_empty() and bw.objs.is_empty()), "Clear all on the host clears the others' worlds")

	mgr.free()
	# leaving the world turns the copies back into ordinary, free pieces
	var spare := _spawn(host, "timber:c16:2x1", 600.0, Vector3(0, 1, 0))
	T.truthy(await _wait_until(func(): return aw.objs.size() == 1), "(a piece to leave behind)")
	var copy: Grabbable = aw.objs.values()[0]
	T.truthy(copy.freeze, "(it is a frozen copy while Amy is in the world)")
	(amy["s"] as NetSession).leave()
	T.truthy(aw.objs.is_empty() and not copy.freeze and not copy.has_meta("net_id"), "once Amy leaves, her copy is a free ordinary piece again")
	for p in [ben, amy, host]:
		(p["s"] as NetSession).leave()
		(p["s"] as NetSession).free()
		(p["objects"] as Node3D).free()
	_arena.free()
	ObjectBudget.reset()
