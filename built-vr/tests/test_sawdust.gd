extends RefCounted
## Sawdust on the floor: it builds up where wood is cut, drawn cheaply, and the broom clears it (and stirs up dust).

class StubHand extends Node3D:
	func _ready() -> void:
		add_to_group("hands")
	func pulse(_a: float, _s: float) -> void:
		pass
	func trigger_value() -> float:
		return 0.0

var _tree: SceneTree

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Sawdust.reset()

	# ---------------- piles
	Sawdust.deposit(Vector3(1.0, 0.8, 1.0), 1.4e-5)
	T.near(Sawdust.amount_at(Vector3(1.0, 0.0, 1.0)), 1.4e-5 * Sawdust.UNITS_PER_M3, 1e-6, "a 4x2 sawn through is about 0.07 of a cell")
	T.near(Sawdust.total(), 1.4e-5 * Sawdust.UNITS_PER_M3, 1e-6, "the total matches")
	Sawdust.deposit(Vector3(1.1, 2.0, 1.1), 1.4e-5)
	T.near(Sawdust.amount_at(Vector3(1.0, 0.0, 1.0)), 2.0 * 1.4e-5 * Sawdust.UNITS_PER_M3, 1e-6, "dust from the same spot piles up, whatever height it fell from")
	T.eq(Sawdust.cells.size(), 1, "one cell")
	Sawdust.deposit(Vector3(0, 0, 0), 0.0)
	T.eq(Sawdust.cells.size(), 1, "no wood removed, no dust")
	T.truthy(is_instance_valid(Sawdust.field), "the dust field node exists")
	Sawdust.field._physics_process(0.016)
	T.eq(Sawdust.field.drawn_piles(), 1, "a pile is drawn")
	Sawdust.cells.clear()
	Sawdust.deposit(Vector3(5, 0, 5), 1.0e-6)
	Sawdust.field._physics_process(0.016)
	T.eq(Sawdust.field.drawn_piles(), 0, "a few specks are too small to draw")
	Sawdust.reset()
	for i in 250:
		Sawdust.deposit(Vector3(i * 0.31, 0, 0), 1.0e-5)
	T.truthy(Sawdust.cells.size() <= Sawdust.MAX_CELLS, "the number of piles is capped (%d)" % Sawdust.cells.size())
	var kept := Sawdust.total()
	T.truthy(kept > 249 * 1.0e-5 * Sawdust.UNITS_PER_M3 * 0.99, "and no dust is lost when piles merge (%f)" % kept)
	Sawdust.field._physics_process(0.016)
	T.truthy(Sawdust.field.drawn_piles() <= Sawdust.MAX_CELLS, "the draw count stays inside the multimesh")
	Sawdust.reset()

	# ---------------- cutting makes dust equal to the kerf
	var piece := TimberFactory.build("c16", "4x2", 600.0)
	piece.freeze = true
	_tree.root.add_child(piece)
	piece.global_position = Vector3(6.0, 0.5, 6.0)
	var before := Sawdust.total()
	var parts := Cutter.cut(piece, piece.global_basis.z, piece.global_position)
	T.eq(parts.size(), 2, "the cut parts the board")
	var expect := 0.047 * 0.1 * Cutter.KERF_WIDTH * Sawdust.UNITS_PER_M3
	T.truthy(Sawdust.total() > before + expect * 0.7 and Sawdust.total() < before + expect * 1.3, "the dust is one kerf of wood: %f (expected about %f)" % [Sawdust.total() - before, expect])
	T.truthy(Sawdust.amount_at(Vector3(6.0, 0.0, 6.0)) > 0.0, "and it lands on the floor under the cut")
	for p in parts:
		p.free()
	# a plane/shave and a groove also drop dust
	var plank := TimberFactory.build("c16", "4x2", 600.0)
	plank.freeze = true
	_tree.root.add_child(plank)
	plank.global_position = Vector3(8.0, 0.5, 8.0)
	var t0 := Sawdust.total()
	var shaved := Cutter.shave(plank, plank.global_basis.x, plank.global_position + plank.global_basis.x * 0.0215)   # 2 mm off the top face
	T.truthy(shaved != null and Sawdust.total() > t0, "planing a shaving off leaves dust")
	if shaved != null:
		shaved.free()
	elif is_instance_valid(plank):
		plank.free()

	# ---------------- the sander
	var sander: Sander = ToolFactory.build("sander")
	sander.freeze = true
	_tree.root.add_child(sander)
	var board := TimberFactory.build("c16", "4x2", 600.0)
	board.freeze = true
	_tree.root.add_child(board)
	board.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(10.0, 0.0235, 10.0))
	sander.global_position = Vector3(10.0, 0.0235 * 2.0 + 0.005, 10.0)
	var d0 := Sawdust.total()
	sander.spin = 1.0
	sander.sand_step(0.3, 1.0)
	T.truthy(Sawdust.total() >= d0, "sanding never removes dust")
	sander.free()
	board.free()

	# ---------------- the broom
	Sawdust.reset()
	var c := Sawdust.cell_of(Vector3(2.0, 0.0, 2.0))
	Sawdust.cells[c] = 0.5
	var low := Vector3(2.0 + 0.05, 0.05, 2.0 + 0.05)
	T.near(Sawdust.sweep(low, 0.2, 0.05, 0.1), 0.0, 1e-9, "a motionless broom clears nothing")
	T.near(Sawdust.sweep(Vector3(low.x, 0.6, low.z), 0.2, 0.5, 0.1), 0.0, 1e-9, "a broom held up in the air clears nothing")
	var got := Sawdust.sweep(low, 0.2, 0.5, 0.1)
	T.near(got, Sawdust.SWEEP_RATE * 1.0 * 0.1, 1e-6, "brushing at working speed clears %f a second" % Sawdust.SWEEP_RATE)
	for i in 20:
		Sawdust.sweep(low, 0.2, 0.5, 0.1)
	T.eq(Sawdust.cells.size(), 0, "enough sweeping clears the pile away")
	Sawdust.cells[c] = 0.5
	var far := Vector3(6.0, 0.05, 6.0)
	T.near(Sawdust.sweep(far, 0.2, 0.5, 0.1), 0.0, 1e-9, "the far side of the room is not affected")

	var broom: Broom = ToolFactory.build("broom")
	broom.freeze = true
	_tree.root.add_child(broom)
	var hand := StubHand.new()
	_tree.root.add_child(hand)
	broom.grab(hand)
	broom.freeze = true
	broom.global_position = Vector3(2.0, 0.72, 2.0)
	broom._physics_process(0.1)
	var start_amount := Sawdust.amount_at(Vector3(2.0, 0, 2.0))
	for i in 5:
		broom.global_position += Vector3(0.05, 0, 0.0)
		broom._physics_process(0.1)
	T.truthy(Sawdust.amount_at(Vector3(2.0, 0, 2.0)) < start_amount, "the broom in a hand sweeps dust away (%f -> %f)" % [start_amount, Sawdust.amount_at(Vector3(2.0, 0, 2.0))])
	T.truthy(broom.last_cleared >= 0.0, "it reports what it cleared")
	broom.release(hand)
	broom.free()
	hand.free()

	# ---------------- sweeping raises dust; a mask helps
	var cam := Camera3D.new()
	_tree.root.add_child(cam)
	cam.global_position = Vector3(2.0, 1.4, 2.4)
	cam.current = true
	var sf := Safety.new()
	_tree.root.add_child(sf)
	Sawdust.cells[c] = 0.5
	sf.dust = 0.0
	Sawdust.sweep(Vector3(2.05, 0.05, 2.05), 0.2, 0.5, 0.1)
	var bare := sf.dust
	T.truthy(bare > 0.0, "sweeping without a mask stirs dust into your face (%f)" % bare)
	Sawdust.cells[c] = 0.5
	sf.dust = 0.0
	sf.put_on("mask")
	Sawdust.sweep(Vector3(2.05, 0.05, 2.05), 0.2, 0.5, 0.1)
	T.truthy(sf.dust < bare * 0.2, "with a mask very little reaches you (%f vs %f)" % [sf.dust, bare])
	Sawdust.deposit(Vector3(2.0, 1.2, 2.3), 1.0e-4)
	T.truthy(sf.dust > 0.0, "cutting right next to your face puts dust in the air")
	sf.free()
	cam.free()
	Sawdust.reset()
	T.eq(Sawdust.cells.size(), 0, "reset clears the floor")
