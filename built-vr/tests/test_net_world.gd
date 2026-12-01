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

	for p in [ben, amy, host]:
		(p["s"] as NetSession).leave()
		(p["s"] as NetSession).free()
		(p["objects"] as Node3D).free()
	_arena.free()
	ObjectBudget.reset()
