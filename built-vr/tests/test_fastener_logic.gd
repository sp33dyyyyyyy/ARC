extends RefCounted

func run() -> void:
	# ---------------- FastenerSpec
	var n75 := FastenerSpec.get_spec("nail_75")
	T.eq(n75["kind"], "nail", "nail_75 is a nail")
	T.near(n75["length_mm"], 75.0, 1e-6, "nail_75 length")
	T.eq(FastenerSpec.get_spec("nope"), {}, "unknown fastener is empty")
	T.eq(FastenerSpec.all_ids().size(), 18, "eighteen fasteners defined: two nails, twelve screws, four bolts")
	T.near(FastenerSpec.embed_fraction(n75, 25.0), 1.0, 1e-6, "25 mm of a 3.1 mm nail is full embedment (8 x d)")
	T.near(FastenerSpec.embed_fraction(n75, 12.4), 0.5, 1e-6, "half the embedment gives half")
	T.eq(FastenerSpec.embed_fraction(n75, -5.0), 0.0, "no embedment, no hold")
	var scr := FastenerSpec.get_spec("screw_5x60")
	T.near(FastenerSpec.embed_fraction(scr, 30.0), 1.0, 1e-6, "30 mm of a 5 mm screw is full embedment (6 x d)")
	# capacity: pulled along its axis = withdrawal, across it = shear, in between = interaction
	T.near(FastenerSpec.capacity_n(n75, 25.0, 1.0, 0.0, 1.0), 210.0, 1e-3, "axial load uses withdrawal capacity")
	T.near(FastenerSpec.capacity_n(n75, 25.0, 1.0, 90.0, 1.0), 520.0, 1e-3, "lateral load uses shear capacity")
	var mid := FastenerSpec.capacity_n(n75, 25.0, 1.0, 45.0, 1.0)
	T.truthy(mid > 210.0 and mid < 520.0, "oblique load is between the two, got %f" % mid)
	T.truthy(FastenerSpec.capacity_n(n75, 25.0, 0.6, 90.0, 1.0) < FastenerSpec.capacity_n(n75, 25.0, 1.0, 90.0, 1.0), "weak wood (MDF) holds less")
	T.truthy(FastenerSpec.capacity_n(n75, 25.0, 1.0, 90.0, 0.4) < FastenerSpec.capacity_n(n75, 25.0, 1.0, 90.0, 1.0), "damage lowers capacity")
	T.eq(FastenerSpec.capacity_n(n75, 0.0, 1.0, 90.0, 1.0), 0.0, "a fastener that has not entered the second piece holds nothing")
	T.near(MaterialDB.get_material("mdf")["fastener_factor"], 0.6, 1e-6, "MDF is poor at holding fasteners")

	# ---------------- Driving: nails
	var soft := Driving.nail_advance_mm(0.3, 0.0, 0.45, 75.0, 0.0)
	T.eq(soft["advance_mm"], 0.0, "a feather-light tap does nothing")
	var tap := Driving.nail_advance_mm(1.0, 0.0, 0.45, 75.0, 0.0)
	T.truthy(tap["advance_mm"] > 0.3 and tap["advance_mm"] < 2.0, "a 1 m/s tap seats the nail a little, got %f" % tap["advance_mm"])
	var blow := Driving.nail_advance_mm(5.0, 0.0, 0.45, 75.0, 0.0)
	T.truthy(blow["advance_mm"] > 8.0 and blow["advance_mm"] < 12.0, "a 5 m/s swing drives about 10 mm, got %f" % blow["advance_mm"])
	T.near(blow["bend_deg"], 0.0, 1e-6, "a straight blow does not bend the nail")
	var blows := 0
	var depth := 0.0
	while depth < 75.0 and blows < 100:
		depth += Driving.nail_advance_mm(5.0, 0.0, 0.45, 75.0, depth)["advance_mm"]
		blows += 1
	T.truthy(blows >= 6 and blows <= 10, "a 75 mm nail takes 6 to 10 good blows, took %d" % blows)
	T.near(Driving.nail_advance_mm(5.0, 0.0, 0.45, 75.0, 74.0)["advance_mm"], 1.0, 1e-6, "cannot drive past the full length")
	var hard: float = Driving.nail_advance_mm(5.0, 0.0, 0.6, 75.0, 0.0)["advance_mm"]
	T.truthy(hard < blow["advance_mm"], "harder wood drives slower")
	var crooked := Driving.nail_advance_mm(5.0, 35.0, 0.45, 75.0, 0.0)
	T.truthy(crooked["bend_deg"] > 5.0, "a crooked blow bends the nail, got %f" % crooked["bend_deg"])
	T.truthy(crooked["advance_mm"] < blow["advance_mm"], "a crooked blow drives less")
	T.eq(Driving.nail_advance_mm(5.0, 80.0, 0.45, 75.0, 0.0)["advance_mm"], 0.0, "a glancing blow drives nothing")
	var bent := Driving.nail_advance_mm(5.0, 0.0, 0.45, 75.0, 10.0, 50.0)
	T.eq(bent["advance_mm"], 0.0, "a nail bent over 45 degrees will not go further")

	# ---------------- Driving: screws
	T.near(Driving.screw_advance_mm(TAU, 1.75, 0.45, 0.0), 1.75, 1e-6, "one turn advances one pitch")
	T.near(Driving.screw_advance_mm(PI, 2.3, 0.45, 0.0), 1.15, 1e-6, "half a turn, half a pitch")
	T.eq(Driving.screw_advance_mm(TAU, 1.75, 0.45, 40.0), 0.0, "driver 40 degrees off axis cams out, no progress")
	T.eq(Driving.screw_advance_mm(-TAU, 1.75, 0.45, 0.0), 0.0, "turning the wrong way does not drive")
	T.truthy(Driving.screw_extract_mm(-TAU, 1.75) > 1.7, "anticlockwise turns extract")
	T.eq(Driving.screw_extract_mm(TAU, 1.75), 0.0, "clockwise does not extract")

	# ---------------- ConvexSolid.ray_exit
	var box := ConvexSolid.from_box(Vector3(0.05, 0.1, 1.0))
	T.near(box.ray_exit(Vector3(0, 0.05, 0), Vector3(0, -1, 0)), 0.1, 1e-6, "ray down through the 100 mm width exits after 100 mm")
	T.near(box.ray_exit(Vector3(0.025, 0, 0), Vector3(-1, 0, 0)), 0.05, 1e-6, "ray across the 50 mm thickness")
	T.near(box.ray_exit(Vector3(0, 0.05, 0), Vector3(0, 1, 0)), 0.0, 1e-6, "ray pointing out of the surface exits at once")

	# ---------------- StructureSolver
	var g := StructureSolver.G
	var r1 := StructureSolver.analyze(
		{"A": {"mass": 50.0, "supported": true}, "B": {"mass": 10.0, "supported": false}},
		[{"id": "e1", "a": "A", "b": "B", "capacity_n": 200.0}])
	T.near(r1["e1"]["load_n"], 10.0 * g, 1e-6, "an unsupported 10 kg board hangs 98 N on its joint")
	T.near(r1["e1"]["utilization"], 10.0 * g / 200.0, 1e-6, "utilisation is load over capacity")
	var r2 := StructureSolver.analyze(
		{"A": {"mass": 50.0, "supported": true}, "B": {"mass": 5.0, "supported": false}, "C": {"mass": 5.0, "supported": false}},
		[{"id": "ab", "a": "A", "b": "B", "capacity_n": 500.0}, {"id": "bc", "a": "B", "b": "C", "capacity_n": 500.0}])
	T.near(r2["ab"]["load_n"], 10.0 * g, 1e-6, "the joint nearest the support carries the whole chain")
	T.near(r2["bc"]["load_n"], 5.0 * g, 1e-6, "the far joint carries only the end piece")
	var r3 := StructureSolver.analyze(
		{"A": {"mass": 50.0, "supported": true}, "B": {"mass": 3.0, "supported": false}, "C": {"mass": 4.0, "supported": false}},
		[{"id": "ab", "a": "A", "b": "B", "capacity_n": 500.0}, {"id": "ac", "a": "A", "b": "C", "capacity_n": 500.0}])
	T.near(r3["ab"]["load_n"], 3.0 * g, 1e-6, "branches load their own joints")
	T.near(r3["ac"]["load_n"], 4.0 * g, 1e-6, "branches load their own joints (2)")
	var r4 := StructureSolver.analyze(
		{"A": {"mass": 50.0, "supported": true}, "B": {"mass": 10.0, "supported": true}},
		[{"id": "e", "a": "A", "b": "B", "capacity_n": 100.0}])
	T.near(r4["e"]["load_n"], 0.0, 1e-9, "two supported pieces put no weight on the joint")
	var r5 := StructureSolver.analyze(
		{"A": {"mass": 5.0, "supported": false}, "B": {"mass": 5.0, "supported": false}},
		[{"id": "e", "a": "A", "b": "B", "capacity_n": 100.0}])
	T.near(r5["e"]["load_n"], 0.0, 1e-9, "a floating pair has nothing to hang from")
	var r6 := StructureSolver.analyze(
		{"A": {"mass": 50.0, "supported": true}, "B": {"mass": 10.0, "supported": false}},
		[{"id": "e", "a": "A", "b": "B", "capacity_n": 0.0}])
	T.truthy(r6["e"]["utilization"] >= 1000.0, "a joint with no capacity is infinitely overloaded, not NaN")
	T.truthy(not is_nan(r6["e"]["utilization"]), "no NaN")
	var r7 := StructureSolver.analyze({}, [])
	T.eq(r7.size(), 0, "empty structure is fine")
	var r8 := StructureSolver.analyze(
		{"A": {"mass": 50.0, "supported": true}, "B": {"mass": 2.0, "supported": false}, "C": {"mass": 2.0, "supported": false}},
		[{"id": "ab", "a": "A", "b": "B", "capacity_n": 500.0}, {"id": "bc", "a": "B", "b": "C", "capacity_n": 500.0}, {"id": "ca", "a": "C", "b": "A", "capacity_n": 500.0}])
	T.near(r8["ab"]["load_n"], 0.0, 1e-9, "a loop keeps every piece supported through the other path")
	var r9 := StructureSolver.analyze(
		{"A": {"mass": 50.0, "supported": true}, "B": {"mass": 10.0, "supported": false, "rest_mass": 25.0}},
		[{"id": "e", "a": "A", "b": "B", "capacity_n": 1000.0}])
	T.near(r9["e"]["load_n"], 35.0 * g, 1e-6, "weight resting on a hanging piece loads its joint too")
