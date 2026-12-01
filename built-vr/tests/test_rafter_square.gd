extends RefCounted
## The rafter (speed) square marks the plumb cut and the birdsmouth on a board at the chosen pitch.

class StubHand extends Node3D:
	var trig := 0.0
	var rev := false
	func _ready() -> void:
		add_to_group("hands")
	func pulse(_a, _b) -> void:
		pass
	func trigger_value() -> float:
		return trig
	func reverse_pressed() -> bool:
		return rev

func _wait(n: int) -> void:
	for i in n:
		await Engine.get_main_loop().physics_frame

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var org := Vector3(500, 0, 0)
	var board := TimberFactory.build("c16", "4x2", 1000.0)
	tree.root.add_child(board)
	board.freeze = true
	board.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), org + Vector3(0, 0.0235, 0))      # lying flat, 100 mm wide along x
	var sq: RafterSquare = ToolFactory.build("rafter_square")
	sq.gravity_scale = 0.0
	tree.root.add_child(sq)
	sq.freeze = true
	# laid on the board's top face, fence along it (towards -z), the across leg pointing in +x
	var sq_basis := Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1))
	sq.global_transform = Transform3D(sq_basis, org + Vector3(-0.0485 + 0.001, 0.0235 + 0.0016, 0.2))

	# ---- pitch
	T.eq(sq.pitch_deg(), 30.0, "it starts at 30 degrees")
	sq.cycle_pitch()
	T.eq(sq.pitch_deg(), 35.0, "B / Y goes up through the pitches")
	for i in 6:
		sq.cycle_pitch()
	T.eq(sq.pitch_deg(), 30.0, "and round")
	sq.cycle_pitch()
	sq.cycle_pitch()
	sq.cycle_pitch()
	T.eq(sq.pitch_deg(), 45.0, "(at 45)")
	sq.pitch_index = 3

	# ---- the birdsmouth
	var r := sq.mark()
	T.eq(r["ok"], true, "marking on the board works (%s)" % r["why"])
	T.eq(r["kind"], "birdsmouth", "in the middle of the board it is a birdsmouth")
	var pts: Array = r["points"]
	T.eq(pts.size(), 3, "three points: corner, notch, back to the edge")
	var a := Vector3(0, 0, -1)
	var plumb: Vector3 = ((pts[1] as Vector3) - (pts[0] as Vector3)).normalized()
	var seat: Vector3 = ((pts[2] as Vector3) - (pts[1] as Vector3)).normalized()
	T.near(rad_to_deg(acos(plumb.dot(a))), 60.0, 0.5, "the plumb line is 90 - pitch from the fence (%f)" % rad_to_deg(acos(plumb.dot(a))))
	T.near(rad_to_deg(acos(seat.dot(a))), 30.0, 0.5, "and the seat line is the pitch from it (%f)" % rad_to_deg(acos(seat.dot(a))))
	T.near(plumb.dot(seat), cos(deg_to_rad(90.0)), 0.02, "the two are square to each other (plumb and level)")
	var depth := ((pts[1] as Vector3) - (pts[0] as Vector3)).length() * cos(deg_to_rad(30.0))
	T.truthy(depth <= 0.1 * RafterSquare.NOTCH_MAX_FRACTION + 0.0005, "the notch is no deeper than a third of the board (%f m)" % depth)
	var strokes: Array = board.get_meta("marks", [])
	T.eq(strokes.size(), 1, "it left one pencil stroke on the board")
	T.eq((strokes[0] as PackedVector3Array).size(), 3, "of three points")
	var seat_len := ((pts[2] as Vector3) - (pts[1] as Vector3)).length()
	T.truthy(seat_len <= RafterSquare.SEAT_MAX + 0.001, "and the seat is not longer than a plate (%f m)" % seat_len)

	# ---- the plumb cut at the end
	sq.global_position = org + Vector3(-0.0485 + 0.001, 0.0235 + 0.0016, -0.49)
	var r2 := sq.mark()
	T.eq(r2["kind"], "plumb", "at the end of the board it is the plumb cut")
	var pp: Array = r2["points"]
	T.eq(pp.size(), 2, "a single line")
	var across: float = ((pp[1] as Vector3) - (pp[0] as Vector3)).dot(Vector3(1, 0, 0))
	T.near(across, 0.1, 0.003, "all the way across the board (%f m)" % across)

	# ---- steeper pitch: a shorter, steeper seat
	sq.pitch_index = 6      # 45 degrees
	sq.global_position = org + Vector3(-0.0485 + 0.001, 0.0235 + 0.0016, 0.2)
	var r3 := sq.mark()
	var p3: Array = r3["points"]
	var seat3 := ((p3[2] as Vector3) - (p3[1] as Vector3)).normalized()
	T.near(rad_to_deg(acos(seat3.dot(a))), 45.0, 0.5, "at 45 degrees the seat is 45 from the fence")

	# ---- refusals
	sq.global_position = org + Vector3(3, 0.0235 + 0.0016, 0)
	T.eq(sq.mark()["ok"], false, "not on a board: it says to lay it on one")
	sq.global_transform = Transform3D(Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)), org + Vector3(-0.0485 + 0.001, 0.0235 + 0.0016, 0.2))
	var r4 := sq.mark()
	T.eq(r4["ok"], false, "with the fence across the board instead of along it, it refuses")

	# ---- by hand: B / Y and the trigger
	var hand := StubHand.new()
	tree.root.add_child(hand)
	sq.freeze = false
	sq.global_transform = Transform3D(sq_basis, org + Vector3(-0.0485 + 0.001, 0.0235 + 0.0036, 0.2))
	hand.global_transform = sq.global_transform
	sq.grab(hand)
	sq.pitch_index = 3
	hand.rev = true
	await _wait(3)
	T.eq(sq.pitch_deg(), 35.0, "B / Y with the square in hand changes the pitch once per press")
	hand.rev = false
	await _wait(2)
	var before := sq.marks_made
	hand.trig = 1.0
	await _wait(4)
	T.eq(sq.marks_made, before + 1, "the trigger marks once per pull (%s) at %s" % [sq.last_status, sq.global_position - org])
	hand.trig = 0.0
	sq.release(hand)
	hand.free()
	sq.free()
	board.free()
