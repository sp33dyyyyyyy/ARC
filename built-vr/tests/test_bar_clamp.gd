extends RefCounted
## The bar clamp: a long reach, B / Y steps the opening, and it grips what is between its jaws when let go.

class StubHand extends Node3D:
	var rev := false
	func _ready() -> void:
		add_to_group("hands")
	func pulse(_a, _b) -> void:
		pass
	func trigger_value() -> float:
		return 0.0
	func reverse_pressed() -> bool:
		return rev

func _wait(n: int) -> void:
	for i in n:
		await Engine.get_main_loop().physics_frame

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var c: BarClamp = ToolFactory.build("bar_clamp")
	tree.root.add_child(c)
	c.freeze = true
	c.global_transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(700, 1.0, 0))
	T.truthy(c is Clamp and c.is_in_group("clamps"), "it is a clamp")
	T.eq(c.opening_m(), 0.3, "it starts 300 mm open")
	var r0 := c.jaw_reach()
	var j0 := c.jaw_local()
	c.cycle_opening()
	T.eq(c.opening_m(), 0.45, "B / Y opens it wider")
	T.truthy(c.jaw_reach() > r0 and c.jaw_local().y > j0.y, "and the grip zone moves out and grows (%f)" % c.jaw_reach())
	c.cycle_opening()
	c.cycle_opening()
	T.eq(c.opening_m(), 0.15, "round to 150")
	c.cycle_opening()
	T.eq(c.opening_m(), 0.3, "and back to 300")
	var slide_y := (c.get_node("Slide") as Node3D).position.y
	T.truthy(slide_y > BarClamp.FIXED_Y + 0.3, "the sliding jaw sits 300 mm up the bar (%f)" % slide_y)

	# two boards in the jaws
	var centre := c.jaw_world()
	var a := TimberFactory.build("c16", "4x2", 600.0)
	var b := TimberFactory.build("c16", "4x2", 600.0)
	for p in [a, b]:
		p.gravity_scale = 0.0
		tree.root.add_child(p)
	a.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), centre + Vector3(-0.06, 0, 0))
	b.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), centre + Vector3(0.06, 0, 0))
	await _wait(2)
	var found := c.gripped_pieces()
	T.eq(found.size(), 2, "both boards between the jaws are found")
	c.settle()
	T.eq(Snap.locked_count(a), 1, "and held to the clamp")
	T.eq(Snap.locked_count(b), 1, "both of them")
	T.truthy(c.last_status.contains("Clamped"), "it says so (%s)" % c.last_status)

	# a board outside the opening is not caught
	Snap.unlock(a)
	Snap.unlock(b)
	a.global_position = centre + Vector3(0.5, 0, 0)
	b.global_position = centre + Vector3(0.6, 0, 0)
	await _wait(2)
	T.eq(c.gripped_pieces().size(), 0, "boards beyond the sliding jaw are not gripped")

	# by hand
	var hand := StubHand.new()
	tree.root.add_child(hand)
	c.freeze = false
	c.gravity_scale = 0.0
	hand.global_transform = c.global_transform
	c.grab(hand)
	hand.rev = true
	await _wait(3)
	T.eq(c.opening_m(), 0.45, "B / Y in the hand steps the opening once per press")
	hand.rev = false
	await _wait(1)
	c.release(hand)
	hand.free()
	for p in [a, b, c]:
		p.free()
