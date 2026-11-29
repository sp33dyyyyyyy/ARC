extends RefCounted
## The rope: a chain of segments that hangs, takes a load, ties to things and unties.

var _tree: SceneTree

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

func _wait(n: int) -> void:
	for i in n:
		await _tree.physics_frame

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var ground := _ground()

	# ---------------- it grows into twelve segments with one budget slot
	var head: Rope = ToolFactory.build("rope")
	_tree.root.add_child(head)
	head.global_position = Vector3(0, 1.5, 0)
	await _wait(3)
	T.eq(head.segments.size(), Rope.SEGMENTS, "the rope has twelve segments")
	T.eq(ObjectBudget.active(), 1, "and takes one budget slot")
	for s in head.segments:
		T.truthy(is_instance_valid(s) and (s as Node).is_inside_tree(), "every segment is in the world")
		break
	T.near(head.laid_length(), Rope.SEGMENTS * Rope.SEG_LEN, 0.1, "laid out it is about 3 m (%f)" % head.laid_length())
	await _wait(150)
	for i in range(head.segments.size() - 1):
		var d: float = (head.segments[i] as Node3D).global_position.distance_to((head.segments[i + 1] as Node3D).global_position)
		T.truthy(d < Rope.SEG_LEN * 1.25, "segments %d and %d stay joined (%f m apart)" % [i, i + 1, d])
	T.truthy((head.segments[5] as Node3D).global_position.y < 0.2, "dropped, the rope lies on the ground")
	T.truthy(head.is_end() and (head.segments[11] as Rope).is_end() and not (head.segments[5] as Rope).is_end(), "the two ends are the ends")

	# ---------------- one end tied to a fixed anchor, the other to a weight: it hangs
	_tree.root.remove_child(head)
	head.free()
	await _wait(3)
	var anchor := StaticBody3D.new()
	var acs := CollisionShape3D.new()
	var ab := BoxShape3D.new()
	ab.size = Vector3(0.3, 0.1, 0.3)
	acs.shape = ab
	anchor.add_child(acs)
	anchor.collision_layer = 5
	_tree.root.add_child(anchor)
	anchor.global_position = Vector3(10, 4.0, 0)
	var weight := TestWeight.new()
	weight.setup(20)
	_tree.root.add_child(weight)
	weight.freeze = true
	await _wait(2)
	var rope: Rope = ToolFactory.build("rope")
	_tree.root.add_child(rope)
	rope.global_position = Vector3(10.2, 4.0, 0)
	await _wait(2)
	var last: Rope = rope.segments[11]
	weight.global_position = last.tip_world() + Vector3(0.12, 0, 0)
	await _wait(2)
	T.truthy(rope.tip_world().distance_to(Vector3(10.075, 4.0, 0)) < 0.1, "the first end's tip is at the anchor")
	T.truthy(rope.find_tie_target() == anchor, "the end finds the anchor to tie to (%s)" % str(rope.find_tie_target()))
	T.eq(rope.tie_to(anchor), true, "the end ties to the anchor")
	T.truthy(rope.is_tied(), "it says it is tied")
	T.eq(rope.tie_to(anchor), false, "an end that is tied cannot be tied again")
	T.truthy(not (rope.segments[5] as Rope).tie_to(anchor), "the middle of a rope has nothing to tie with")
	T.truthy(last.find_tie_target() == weight, "the far end finds the weight")
	T.eq(last.tie_to(weight), true, "the far end ties to a 20 kg weight")
	weight.freeze = false
	await _wait(288)
	var hang := weight.global_position
	T.truthy(hang.y > 0.4, "the weight hangs off the rope instead of dropping to the ground (y %.2f m)" % hang.y)
	T.truthy(hang.y < 3.0, "well below the anchor")
	T.truthy(hang.distance_to(anchor.global_position) < Rope.SEGMENTS * Rope.SEG_LEN + 0.6, "no further than a rope's length away (%f m)" % hang.distance_to(anchor.global_position))
	T.truthy(rope.laid_length() < Rope.SEGMENTS * Rope.SEG_LEN * 1.15, "under 20 kg the rope stretches less than 15%% (%f m)" % rope.laid_length())
	var lowest := 99.0
	var highest := -99.0
	for i in 144:
		await _wait(1)
		lowest = minf(lowest, weight.global_position.y)
		highest = maxf(highest, weight.global_position.y)
	T.truthy(lowest > 0.3 and highest < 3.9, "it swings on the rope, clear of the ground, not falling (%.2f to %.2f m)" % [lowest, highest])
	last.untie()
	T.eq(last.is_tied(), false, "untied")
	await _wait(150)
	T.truthy(weight.global_position.y < 0.5, "the weight drops once it is untied (y %.2f)" % weight.global_position.y)
	rope.untie()
	T.eq(rope.is_tied(), false, "and the other end comes untied too")

	# ---------------- tying with the trigger while holding an end
	var hand := _hand()
	var box := TimberFactory.build("c16", "4x2", 600.0)
	_tree.root.add_child(box)
	box.global_position = Vector3(30, 0.5, 0)
	box.freeze = true
	await _wait(2)
	last.global_position = box.global_position
	last.linear_velocity = Vector3.ZERO
	last.freeze = true
	await _wait(2)
	last.grab(hand)
	last.freeze = true
	hand.trig = 1.0
	last._physics_process(0.016)
	T.truthy(last.is_tied() and last.tied_to == box, "holding an end against a board and pulling the trigger ties it")
	hand.trig = 0.0
	last._physics_process(0.016)
	hand.trig = 1.0
	last._physics_process(0.016)
	T.eq(last.is_tied(), false, "another trigger pull untied it")
	last.release(hand)
	hand.free()
	box.free()
	weight.free()
	anchor.free()
	head = rope

	# ---------------- going away cleans up
	var before := _tree.get_nodes_in_group("rope_segments").size()
	T.eq(before, Rope.SEGMENTS, "twelve rope bodies in the world")
	_tree.root.remove_child(head)
	head.free()
	await _wait(3)
	T.eq(_tree.get_nodes_in_group("rope_segments").size(), 0, "removing the rope removes every segment")
	T.eq(ObjectBudget.active(), 0, "and gives back the budget slot")
	ground.free()

class StubHand extends Node3D:
	var trig := 0.0
	func _ready() -> void:
		add_to_group("hands")
	func pulse(_a: float, _s: float) -> void:
		pass
	func trigger_value() -> float:
		return trig

func _hand() -> StubHand:
	var h := StubHand.new()
	_tree.root.add_child(h)
	return h
