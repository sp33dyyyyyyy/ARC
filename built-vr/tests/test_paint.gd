extends RefCounted
## Paint: tins, the roller, coats, mixing, drips and paint through cuts.

class StubHand extends Node3D:
	var trig := 1.0
	func _ready() -> void:
		add_to_group("hands")
	func pulse(_a: float, _s: float) -> void:
		pass
	func trigger_value() -> float:
		return trig

var _tree: SceneTree

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300

	# ---------------- the paint record
	var board := TimberFactory.build("c16", "4x2", 1200.0)
	board.freeze = true
	_tree.root.add_child(board)
	board.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.0235, 0))
	T.near(Paint.coat_of(board), 0.0, 1e-9, "unpainted")
	Paint.apply(board, Paint.COLOURS["red"], 0.4)
	T.near(Paint.coat_of(board), 0.4, 1e-6, "0.4 of a coat")
	T.truthy(Paint.colour_of(board).is_equal_approx(Paint.COLOURS["red"]), "red")
	var mi: MeshInstance3D = null
	for c in board.get_children():
		if c is MeshInstance3D:
			mi = c
	T.truthy(mi != null and mi.material_overlay != null, "paint is an overlay on the piece's mesh")
	T.near((mi.material_overlay as StandardMaterial3D).albedo_color.a, 0.4 * 0.96, 1e-3, "its opacity follows the coat")
	Paint.apply(board, Paint.COLOURS["red"], 0.9)
	T.near(Paint.coat_of(board), 1.0, 1e-6, "coats cap at 1")
	Paint.apply(board, Paint.COLOURS["white"], 0.5)
	T.near(Paint.coat_of(board), 1.0, 1e-6, "still 1")
	var mixed := Paint.colour_of(board)
	T.truthy(mixed.g > Paint.COLOURS["red"].g and mixed.b > Paint.COLOURS["red"].b, "white over red lightens it (%s)" % str(mixed))
	T.truthy(mixed.b < Paint.COLOURS["white"].b, "but does not cover it completely")
	Paint.apply(board, Paint.COLOURS["blue"], 0.0)
	T.truthy(Paint.colour_of(board).is_equal_approx(mixed), "no paint added, no change")

	# ---------------- sanding does not wipe paint
	Sanding.set_smoothness(board, 0.5)
	mi = null
	for c in board.get_children():
		if c is MeshInstance3D:
			mi = c
	T.truthy(mi.material_overlay != null, "sanding afterwards keeps the paint (it is an overlay)")

	# ---------------- cutting carries paint to both halves
	var parts := Cutter.cut(board, board.global_basis.z, board.global_position)
	T.eq(parts.size(), 2, "the painted board is cut in two")
	for p in parts:
		T.truthy(Paint.coat_of(p) > 0.9, "each half keeps its coat (%f)" % Paint.coat_of(p))
		T.truthy(Paint.colour_of(p).is_equal_approx(mixed), "and its colour")
		var pm: MeshInstance3D = null
		for c in p.get_children():
			if c is MeshInstance3D:
				pm = c
		T.truthy(pm.material_overlay != null, "and still draws it")
		p.free()

	# ---------------- tins
	for cid in Paint.COLOURS:
		var tin := PaintTin.build(cid)
		T.truthy(tin != null and tin.is_in_group("paint_tins"), "%s tin builds" % cid)
		T.near(tin.mass, PaintTin.FULL_MASS, 1e-6, "a full tin is heavy")
		tin.free()
	var tin := PaintTin.build("blue")
	_tree.root.add_child(tin)
	tin.freeze = true
	tin.global_position = Vector3(5, 0, 5)
	T.truthy(tin.dip(), "a dip takes paint")
	T.near(tin.level, 0.95, 1e-9, "5% of the tin")
	T.truthy(tin.mass < PaintTin.FULL_MASS, "and gets lighter")
	tin.set_level(0.0)
	T.eq(tin.dip(), false, "an empty tin gives nothing")
	tin.set_level(1.0)
	T.truthy(ItemDB.catalogue().filter(func(e): return e["id"].begins_with("tool:paint_")).size() == 7, "six tins and the roller are catalogued")
	T.truthy(ToolFactory.build("paint_red") is PaintTin and ToolFactory.build("paint_roller") is PaintRoller, "the factory builds them")

	# ---------------- the roller: dipping
	var roller := PaintRoller.new()
	roller.freeze = true
	_tree.root.add_child(roller)
	roller.global_position = Vector3(0, 3, 0)
	T.eq(roller.dip_step(0.1), false, "away from a tin the roller takes nothing")
	# the sleeve inside the tin, a little below the paint surface
	roller.global_transform = Transform3D(Basis.IDENTITY, tin.to_global(Vector3(0, tin.surface_local_y() - 0.005, 0)) - Vector3(0, 0, -0.22))
	T.truthy(roller.sleeve_world().distance_to(tin.to_global(Vector3(0, tin.surface_local_y() - 0.005, 0))) < 0.001, "the sleeve is in the paint")
	T.eq(roller.dip_step(0.1), true, "dipping loads the roller")
	T.near(roller.load, 1.0, 1e-9, "full load")
	T.eq(roller.colour_id, "blue", "with the tin's colour")
	T.near(tin.level, 0.95, 1e-6, "and the tin is down 5%")
	T.eq(roller.dip_step(0.1), false, "it needs a moment before the next dip")
	roller.free()
	tin.free()

	# ---------------- the roller: rolling paints in proportion to the area
	var wall := TimberFactory.build("c16", "4x2", 2400.0)    # flat, wide face up: the top is 100 x 2400 mm
	wall.freeze = true
	_tree.root.add_child(wall)
	wall.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(10, 0.0235, 0))
	var r1 := PaintRoller.new()
	r1.freeze = true
	_tree.root.add_child(r1)
	r1.set_load(1.0, Paint.COLOURS["green"], "green")
	var y_sleeve := 0.047 + PaintRoller.SLEEVE_R
	r1.global_transform = Transform3D(Basis.IDENTITY, Vector3(10, y_sleeve, -1.0) - Vector3(0, 0, -0.22))
	var none := r1.roll_step(Vector3(0, 0, 0.1), false)
	T.eq(none["piece"], null, "trigger up: no paint")
	T.near(Paint.coat_of(wall), 0.0, 1e-9, "still bare")
	var area_piece := Paint.area_of(Cutter.solid_of(wall))
	var out := r1.roll_step(Vector3(0, 0, 0.5), true)
	T.eq(out["piece"], wall, "rolling over the board paints it")
	var expect := 0.5 * PaintRoller.SLEEVE_W / area_piece
	T.near(Paint.coat_of(wall), expect, expect * 0.02, "the coat is the area rolled over the area of the piece (%f)" % Paint.coat_of(wall))
	T.near(r1.load, 1.0 - 0.5 * PaintRoller.SLEEVE_W * PaintRoller.LOAD_PER_M2, 1e-6, "and the roller's load goes down with it")
	T.truthy(r1.last_status.contains("coat"), "the label reports the coat: %s" % r1.last_status)
	# a lift off the surface paints nothing
	var held := Paint.coat_of(wall)
	r1.global_position += Vector3(0, 0.2, 0)
	T.eq(r1.roll_step(Vector3(0, 0, 0.3), true)["piece"], null, "a roller held off the surface paints nothing")
	r1.global_position -= Vector3(0, 0.2, 0)
	# running out of paint
	r1.set_load(0.0, Paint.COLOURS["green"], "green")
	var dry := r1.roll_step(Vector3(0, 0, 0.3), true)
	T.eq(dry["piece"], null, "an empty roller does not paint")
	T.truthy(r1.last_status.contains("Dip"), "and tells you to dip: %s" % r1.last_status)
	T.near(Paint.coat_of(wall), held, 1e-9, "the coat did not change")
	# paint limited by what is left on the roller
	r1.set_load(0.1, Paint.COLOURS["green"], "green")
	var c_before := Paint.coat_of(wall)
	r1.roll_step(Vector3(0, 0, 2.0), true)
	var limit_area := 0.1 / PaintRoller.LOAD_PER_M2
	T.near(Paint.coat_of(wall) - c_before, limit_area / area_piece, 1e-4, "a nearly dry roller only covers what it carries")
	T.near(r1.load, 0.0, 1e-9, "and runs dry")
	# sideways motion into the surface does not count as rolling
	r1.set_load(1.0, Paint.COLOURS["green"], "green")
	var c2 := Paint.coat_of(wall)
	r1.roll_step(Vector3(0, -0.2, 0), true)
	T.near(Paint.coat_of(wall), c2, 1e-9, "pressing straight down is not rolling")
	# horizontal surface: a full load never drips
	r1.set_load(1.0, Paint.COLOURS["green"], "green")
	var drips0: Array = wall.get_meta("drips", [])
	r1.roll_step(Vector3(0, 0, 0.5), true)
	T.eq((wall.get_meta("drips", []) as Array).size(), drips0.size(), "paint does not drip on a flat top")

	# ---------------- drips on a vertical surface
	var post := TimberFactory.build("c16", "4x2", 1200.0)
	post.freeze = true
	_tree.root.add_child(post)
	post.global_transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(20, 0.6, 0))     # standing on end: long faces vertical
	# the +x face of the post is the plane x = 20.0235 (the board is 47 mm in x)
	r1.global_transform = Transform3D(Basis.IDENTITY, Vector3(20.0235 + PaintRoller.SLEEVE_R, 0.6, 0.0) - Vector3(0, 0, -0.22))
	r1.set_load(1.0, Paint.COLOURS["yellow"], "yellow")
	var rolled := r1.roll_step(Vector3(0, 0.5, 0), true)
	T.eq(rolled["piece"], post, "the roller paints the vertical face")
	T.truthy(int(rolled["dripped"]) >= 2, "an overloaded roller drips on a wall (%d drips)" % int(rolled["dripped"]))
	var drips: Array = post.get_meta("drips", [])
	T.eq(drips.size(), int(rolled["dripped"]), "the drips are recorded on the piece")
	var d0: PaintDrip = drips[0]
	T.truthy(d0.is_inside_tree() and d0.get_parent() == post, "each is a streak on the piece")
	d0.finish()
	T.near(d0.length, d0.target, 1e-9, "a finished streak has its full length")
	T.truthy(d0.target >= 0.03 and d0.target <= 0.09, "3 to 9 cm long")
	# a lightly loaded roller does not drip
	r1.set_load(0.5, Paint.COLOURS["yellow"], "yellow")
	var n_before := (post.get_meta("drips", []) as Array).size()
	r1.roll_step(Vector3(0, -0.4, 0), true)
	T.eq((post.get_meta("drips", []) as Array).size(), n_before, "dipped lightly it does not drip")
	# cap on drips
	for i in 40:
		r1.set_load(1.0, Paint.COLOURS["yellow"], "yellow")
		r1.roll_step(Vector3(0, 0.3, 0), true)
	T.truthy((post.get_meta("drips", []) as Array).size() <= Paint.MAX_DRIPS, "a piece never has more than %d drips (%d)" % [Paint.MAX_DRIPS, (post.get_meta("drips", []) as Array).size()])
	# a painted piece keeps painting in layers and mixes colours
	T.truthy(Paint.coat_of(post) > 0.5, "the post is well covered (%f)" % Paint.coat_of(post))

	# ---------------- a block of timber and steel take paint too
	var offcut := TimberFactory.build("c16", "4x2", 215.0)
	offcut.freeze = true
	_tree.root.add_child(offcut)
	offcut.global_position = Vector3(30, 0.0325, 0)
	r1.global_transform = Transform3D(Basis.IDENTITY, Vector3(30, 0.065 + PaintRoller.SLEEVE_R, 0.0) - Vector3(0, 0, -0.22))
	r1.set_load(1.0, Paint.COLOURS["white"], "white")
	var rb := r1.roll_step(Vector3(0.1, 0, 0), true)
	T.eq(rb["piece"], offcut, "a timber offcut can be painted")
	T.truthy(Paint.coat_of(offcut) > 0.0, "and keeps the coat")
	var strap := Connector.build("strap_300")
	_tree.root.add_child(strap)
	strap.freeze = true
	strap.global_position = Vector3(40, 0.002, 0)
	r1.global_transform = Transform3D(Basis.IDENTITY, Vector3(40, Connector.T + PaintRoller.SLEEVE_R, 0.0) - Vector3(0, 0, -0.22))
	r1.set_load(1.0, Paint.COLOURS["red"], "red")
	var rs := r1.roll_step(Vector3(0, 0, 0.1), true)
	T.truthy(rs["piece"] == strap, "a steel strap can be painted")

	# ---------------- the physics path with a hand
	var hand := StubHand.new()
	_tree.root.add_child(hand)
	r1.grab(hand)
	r1.freeze = true
	r1.set_load(0.7, Paint.COLOURS["black"], "black")
	r1.global_transform = Transform3D(Basis.IDENTITY, Vector3(10, y_sleeve, -0.8) - Vector3(0, 0, -0.22))
	r1._physics_process(0.016)      # first frame sets the previous position
	var before_c := Paint.coat_of(wall)
	for i in 10:
		r1.global_position += Vector3(0, 0, 0.03)
		r1._physics_process(0.016)
	T.truthy(Paint.coat_of(wall) > before_c, "in a hand with the trigger held the roller paints (%f -> %f)" % [before_c, Paint.coat_of(wall)])
	hand.trig = 0.0
	var before2 := Paint.coat_of(wall)
	for i in 5:
		r1.global_position += Vector3(0, 0, 0.03)
		r1._physics_process(0.016)
	T.near(Paint.coat_of(wall), before2, 1e-9, "trigger released: no paint")
	r1.release(hand)
	hand.free()
	for n in [r1, wall, post, offcut, strap, board]:
		if is_instance_valid(n):
			n.free()
