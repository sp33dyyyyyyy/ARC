extends RefCounted
## Curved cuts: compound (non-convex) solids and cutting a solid along a drawn path.

func _plate(x: float, y: float, z: float) -> ConvexSolid:
	return ConvexSolid.from_box(Vector3(x, y, z))

func _sine(x0: float, x1: float, amp: float, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		out.append(Vector3(x, 0.0, amp * sin((x - x0) / (x1 - x0) * TAU)))
	return out

func run() -> void:
	# ---- compound solids
	var a := _plate(0.1, 0.1, 0.1)
	var b := _plate(0.1, 0.1, 0.1)
	b.translate(Vector3(0.1, 0, 0))
	var c := CompoundSolid.from_parts([a, b])
	T.truthy(c is CompoundSolid, "two parts make a compound")
	T.eq(c.faces.size(), 10, "the wall between two touching cubes is hidden: 10 outside faces")
	T.near(c.volume(), 0.002, 1e-9, "volume adds up")
	T.near(c.centroid().x, 0.05, 1e-6, "centroid is the weighted mean")
	T.eq(c.contains(Vector3(0.12, 0, 0)), true, "a point in the second part is inside")
	T.eq(c.contains(Vector3(0.3, 0, 0)), false, "a point beyond is outside")
	T.near(c.ray_exit(Vector3(-0.04, 0, 0), Vector3.RIGHT), 0.19, 1e-3, "a ray leaves after crossing both parts")
	T.truthy(c.sdf(Vector3(0.02, 0, 0)) < 0.0 and c.sdf(Vector3(0.5, 0, 0)) > 0.0, "signed distance is negative inside, positive outside")
	T.eq(CompoundSolid.from_parts([a]) is CompoundSolid, false, "a single part stays a plain convex solid")
	var halves := c.slice(Vector3.RIGHT, 0.05)
	T.eq(halves.size(), 2, "slicing a compound through one part gives two pieces")
	T.near(halves[0].volume() + halves[1].volume(), c.volume(), 1e-9, "no volume lost")
	var split_at_wall := c.slice(Vector3.RIGHT, 0.05)
	T.eq(split_at_wall.size(), 2, "slicing exactly at the wall between parts separates them")
	T.eq(split_at_wall[0].faces.size(), 6, "and the wall becomes an outside face again")
	var moved := c.duplicate()
	moved.translate(Vector3(1, 0, 0))
	T.near(moved.centroid().x, 1.05, 1e-6, "translate moves every part")
	T.near(c.centroid().x, 0.05, 1e-6, "and a duplicate is independent")

	# ---- a straight path is just a flat cut
	var plate := _plate(0.6, 0.02, 0.2)
	var line := PackedVector3Array([Vector3(-0.3, 0, 0), Vector3(-0.1, 0, 0), Vector3(0.1, 0, 0), Vector3(0.3, 0, 0)])
	var straight := PathCut.split(plate, Vector3.UP, line, 0.003)
	T.eq(straight.size(), 2, "a straight path across the plate gives two pieces")
	T.near(straight[0].volume() + straight[1].volume(), plate.volume() - 0.003 * 0.6 * 0.02, 2e-6, "only the kerf is lost, %f" % (plate.volume() - straight[0].volume() - straight[1].volume()))
	T.eq(straight[0].contains(Vector3(0, 0, 0)) or straight[1].contains(Vector3(0, 0, 0)), false, "the kerf itself is empty")

	# ---- an S curve
	var s_path := _sine(-0.3, 0.3, 0.05, 24)
	var curved := PathCut.split(plate, Vector3.UP, s_path, 0.003)
	T.eq(curved.size(), 2, "an S curve from edge to edge gives two pieces")
	if curved.size() == 2:
		var path_len := 0.0
		for i in range(1, s_path.size()):
			path_len += s_path[i].distance_to(s_path[i - 1])
		var lost: float = plate.volume() - curved[0].volume() - curved[1].volume()
		T.truthy(absf(lost - 0.003 * path_len * 0.02) < 0.03 * 0.003 * path_len * 0.02 + 4e-6, "kerf volume is right for the curve length, lost %f expected %f" % [lost, 0.003 * path_len * 0.02])
		var inside_count := 0
		for pc in curved:
			T.truthy(pc is CompoundSolid, "the curved pieces are compound")
			T.truthy(pc.part_list().size() >= 2, "made of several convex parts")
			T.truthy(pc.part_list().size() <= PathCut.MAX_PARTS, "within the part budget, %d" % pc.part_list().size())
		# which side is which: far above and far below the curve at x = 0
		var up := Vector3(0.0, 0.0, 0.09)
		var down := Vector3(0.0, 0.0, -0.09)
		var up_in := 0 if curved[0].contains(up) else 1
		T.eq(curved[up_in].contains(up) and not curved[1 - up_in].contains(up), true, "a point on one side is in exactly one piece")
		T.eq(curved[1 - up_in].contains(down) and not curved[up_in].contains(down), true, "and the opposite side is in the other")
		# near the curve at x = 0.15 the curve is at z = amp*sin(0.75*TAU) = -0.05: points 6 mm either side
		var cz := 0.05 * sin((0.15 + 0.3) / 0.6 * TAU)
		T.eq(curved[0].contains(Vector3(0.15, 0, cz + 0.006)) != curved[0].contains(Vector3(0.15, 0, cz - 0.006)), true, "6 mm either side of the curve belongs to different pieces")

	# ---- a closed loop cuts a disc out
	var circle := PackedVector3Array()
	for i in 33:
		var ang := float(i) / 32.0 * TAU
		circle.append(Vector3(0.06 * cos(ang), 0, 0.06 * sin(ang)))
	var disc_cut := PathCut.split(plate, Vector3.UP, circle, 0.003, true)
	T.eq(disc_cut.size(), 2, "a closed loop gives the disc and the plate with a hole")
	if disc_cut.size() == 2:
		var ring: ConvexSolid = disc_cut[0]
		var disc: ConvexSolid = disc_cut[1]
		T.truthy(ring.volume() > disc.volume(), "the plate is the bigger piece")
		T.near(disc.volume(), PI * 0.0585 * 0.0585 * 0.02, 0.08 * PI * 0.0585 * 0.0585 * 0.02, "the disc is about pi r^2 t less the kerf, %f" % disc.volume())
		T.eq(ring.contains(Vector3.ZERO), false, "the plate has a hole in the middle")
		T.eq(disc.contains(Vector3.ZERO), true, "and the disc fills it")
		T.eq(ring.contains(Vector3(0.2, 0, 0.0)), true, "the rest of the plate is still there")
		T.eq(ring.contains(Vector3(0.0, 0, 0.09)), true, "including just past the hole")

	# ---- paths that do not part the wood
	var plunge := PackedVector3Array([Vector3(0.0, 0, 0.0), Vector3(0.1, 0, 0.02), Vector3(0.2, 0, 0.0), Vector3(0.3, 0, 0.0)])
	T.eq(PathCut.split(plate, Vector3.UP, plunge, 0.003).size(), 0, "a path that starts mid-board does not part it")
	var short := PackedVector3Array([Vector3(0.0, 0, 0.0), Vector3(0.1, 0, 0.0)])
	T.eq(PathCut.split(plate, Vector3.UP, short, 0.003).size(), 0, "nor does one that goes nowhere near an edge")
	var open_loop := PackedVector3Array()
	for i in 20:
		var ang := float(i) / 32.0 * TAU
		open_loop.append(Vector3(0.06 * cos(ang), 0, 0.06 * sin(ang)))
	T.eq(PathCut.split(plate, Vector3.UP, open_loop, 0.003).size(), 0, "an unfinished circle does not part it either")

	# ---- cutting a piece that is already compound
	var again: ConvexSolid = curved[0] if curved.size() == 2 else null
	if again != null:
		var second := PathCut.split(again, Vector3.UP, _sine(-0.3, 0.3, -0.02, 20), 0.003)
		T.truthy(second.size() >= 2, "a piece with a curved edge can be cut again, %d" % second.size())
	# a rotated cutting axis works too
	var tilted := PathCut.split(plate, Vector3(0, 1, 0).rotated(Vector3.RIGHT, 0.1), line, 0.003)
	T.eq(tilted.size(), 2, "a slightly tilted blade still parts the plate")
	await _in_the_world()

func _in_the_world() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var sheet := TimberFactory.sheet("plywood", 18.0, Vector2(600, 400))   # 0.6 (x) by 0.018 by 0.4 (z)
	sheet.position = Vector3(4.0, 0.5, 0.0)
	sheet.gravity_scale = 0.0
	tree.root.add_child(sheet)
	sheet.set_meta("marks", [PackedVector3Array([Vector3(-0.2, 0.009, 0.12), Vector3(0.2, 0.009, 0.12)]), PackedVector3Array([Vector3(-0.2, 0.009, -0.12), Vector3(0.2, 0.009, -0.12)])])
	var mass0 := sheet.mass
	var path := PackedVector3Array()
	for i in 25:
		var x := lerpf(-0.3, 0.3, float(i) / 24.0)
		path.append(Vector3(4.0 + x, 0.5, 0.05 * sin(float(i) / 24.0 * TAU)))
	T.eq(Cutter.cut_path(sheet, Vector3.DOWN, PackedVector3Array([path[0]])).size(), 0, "a one-point path cuts nothing")
	T.truthy(is_instance_valid(sheet), "and leaves the sheet alone")
	var pieces := Cutter.cut_path(sheet, Vector3.DOWN, path)
	T.eq(pieces.size(), 2, "the curved cut gives two rigid bodies")
	if pieces.size() == 2:
		var total := 0.0
		for p in pieces:
			total += p.mass
			T.truthy(p.is_in_group("cuttable") and p.get_meta("solid") is CompoundSolid, "each piece is cuttable and compound")
			var shapes := 0
			for c in p.get_children():
				if c is CollisionShape3D:
					shapes += 1
			T.eq(shapes, (p.get_meta("solid") as CompoundSolid).part_list().size(), "one collision hull per convex part")
		T.truthy(total < mass0 and total > mass0 * 0.96, "only the kerf is lost, %f of %f" % [total, mass0])
		T.truthy(absf(pieces[0].linear_velocity.distance_to(pieces[1].linear_velocity)) > 0.3, "the pieces are pushed apart")
		var strokes := 0
		for p in pieces:
			strokes += (p.get_meta("marks", []) as Array).size()
		T.eq(strokes, 2, "each pencil line stays on the piece it was drawn on")
		T.eq((pieces[0].get_meta("marks", []) as Array).size(), 1, "one on each")
		# a curved piece can be cut again with a straight saw cut
		var again := Cutter.cut(pieces[0], Vector3.RIGHT, pieces[0].global_position)
		T.eq(again.size(), 2, "and sawn straight through afterwards")
		for p in again:
			p.free()
		pieces[1].free()
	ObjectBudget.reset()
