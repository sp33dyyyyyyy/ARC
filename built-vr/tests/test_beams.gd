extends RefCounted
## Beams: sag from span, load and stiffness, shown by bending the mesh; snapping past the strength; flat boards do not
## bend; insulation squashes.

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

func _block(x: float) -> StaticBody3D:         # a 20 cm high support block
	var s := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.1, 0.2, 0.4)
	cs.shape = b
	cs.position = Vector3(x, 0.1, 0)
	s.add_child(cs)
	s.collision_layer = 5
	_tree.root.add_child(s)
	return s

func _wait(n: int) -> void:
	for i in n:
		await _tree.physics_frame

## A 4x2 lying flat (47 mm thick) with its length along world X, resting on the two blocks.
func _plank(len_mm: float, x_mid := 0.0) -> Grabbable:
	var p := TimberFactory.build("c16", "4x2", len_mm)
	p.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(x_mid, 0.2 + 0.0235 + 0.001, 0))
	_tree.root.add_child(p)
	return p

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var ground := _ground()
	var b1 := _block(-1.0)
	var b2 := _block(1.0)

	# ---------------- a plank on two supports with a weight in the middle
	var plank := _plank(2400.0)
	T.truthy(plank.contact_monitor, "a long piece watches its own contacts")
	await _wait(60)
	var info := Beams.analyze(plank)
	T.truthy(info["bends"], "a 2.4 m plank across two blocks bends")
	T.truthy(absf(float(info["span"]) - 2.0) < 0.25, "the span is where it rests: %f m" % info["span"])
	var bare := float(info["deflection"])
	T.truthy(bare < 0.002, "on its own weight it hardly sags (%f mm)" % (bare * 1000.0))
	var weight := TestWeight.new()
	weight.setup(100)
	_tree.root.add_child(weight)
	weight.global_position = Vector3(0, 0.2 + 0.047 + 0.115 + 0.005, 0)
	await _wait(100)
	info = Beams.analyze(plank)
	var span: float = info["span"]
	var e_pa := 8000.0e6
	var i_m4 := 0.1 * pow(0.047, 3.0) / 12.0
	var expect := 5.0 * plank.mass * 9.81 * pow(span, 3.0) / (384.0 * e_pa * i_m4) + 100.0 * 9.81 * pow(span, 3.0) / (48.0 * e_pa * i_m4)
	T.truthy(plank.load_bodies.has(weight), "the plank knows the weight is on it")
	T.near(float(info["deflection"]), expect, expect * 0.02, "sag follows the beam formula: %f mm (expected %f)" % [float(info["deflection"]) * 1000.0, expect * 1000.0])
	T.truthy(float(info["deflection"]) > 0.015, "a 100 kg weight in the middle makes a visible sag (%f mm)" % (float(info["deflection"]) * 1000.0))
	T.truthy(float(info["ratio"]) > 0.6 and float(info["ratio"]) < 1.0, "and it is working hard but holds (%f of its strength)" % info["ratio"])
	# the mesh is bent to match
	var monitor := BeamMonitor.new()        # not in the tree: the test calls check() itself
	var broke := monitor.check(plank)
	T.eq(broke, false, "it does not snap at 100 kg")
	var mi: MeshInstance3D = null
	for c in plank.get_children():
		if c is MeshInstance3D:
			mi = c
	T.truthy(mi.mesh is ArrayMesh, "the drawn mesh was swapped for a bendable one")
	var verts: PackedVector3Array = (mi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var lo_y := INF
	var hi_y := -INF
	var mid_x_low := INF
	var end_x_low := INF
	for v in verts:
		if absf(v.z) < 0.15:       # near the middle of the length (local z is the length)
			mid_x_low = minf(mid_x_low, v.x)
		if absf(v.z) > 1.1:
			end_x_low = minf(end_x_low, v.x)
	T.truthy(mid_x_low < end_x_low - 0.012, "the middle of the drawn plank drops below its ends (%f mm lower)" % ((end_x_low - mid_x_low) * 1000.0))
	T.near(float(plank.get_meta("sag")), float(info["deflection"]), 0.0006, "and the sag is recorded")
	# take the weight off: it springs back
	weight.global_position = Vector3(0, 3, 0)
	weight.linear_velocity = Vector3.ZERO
	await _wait(40)
	monitor.check(plank)
	T.near(float(plank.get_meta("sag")), 0.0, 1e-9, "with the weight gone the plank is straight again")
	T.truthy(mi.mesh is BoxMesh, "and its original mesh is back")

	# ---------------- too much weight: it snaps
	weight.free()
	plank.free()
	for n in _tree.get_nodes_in_group("cuttable"):
		n.free()
	var plank2 := _plank(2400.0)
	var heavy := TestWeight.new()
	heavy.setup(300)
	_tree.root.add_child(heavy)
	heavy.global_position = Vector3(0, 0.2 + 0.047 + 0.168 + 0.01, 0)
	await _wait(100)
	info = Beams.analyze(plank2)
	T.truthy(float(info["ratio"]) >= 1.0, "300 kg in the middle is over the plank's strength (%f)" % info["ratio"])
	var before := _tree.get_nodes_in_group("cuttable").size()
	var snapped := monitor.check(plank2)
	T.eq(snapped, true, "the plank snaps")
	T.truthy(_tree.get_nodes_in_group("cuttable").size() >= before + 1, "into two pieces")
	T.eq(monitor.snaps, 1, "and the monitor counted it")
	heavy.free()
	for n in _tree.get_nodes_in_group("cuttable"):
		n.free()

	# ---------------- on edge it is much stiffer than flat
	var edge := TimberFactory.build("c16", "4x2", 2400.0)
	edge.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.2 + 0.05 + 0.001, 0))     # 100 mm deep
	_tree.root.add_child(edge)
	var w2 := TestWeight.new()
	w2.setup(100)
	_tree.root.add_child(w2)
	w2.global_position = Vector3(0, 0.2 + 0.1 + 0.115 + 0.01, 0)
	await _wait(100)
	var einfo := Beams.analyze(edge)
	T.truthy(einfo["bends"] and float(einfo["deflection"]) < 0.008, "on edge the same plank sags a quarter as much under 100 kg (%f mm)" % (float(einfo["deflection"]) * 1000.0))
	T.truthy(float(einfo["ratio"]) < 0.5, "and is nowhere near breaking (%f)" % einfo["ratio"])
	w2.free()
	edge.free()

	# ---------------- things that must not bend
	var flat := TimberFactory.build("c16", "4x2", 2400.0)
	flat.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(10, 0.0235 + 0.001, 0))
	_tree.root.add_child(flat)
	await _wait(60)
	T.eq(Beams.analyze(flat)["bends"], false, "a plank lying flat on the ground does not bend")
	flat.free()
	var short := TimberFactory.build("c16", "4x2", 400.0)
	short.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.2 + 0.0235 + 0.001, 0))
	_tree.root.add_child(short)
	await _wait(40)
	T.eq(Beams.analyze(short)["bends"], false, "a short piece does not bend")
	short.free()
	var held := _plank(2400.0)
	held.freeze = true
	T.eq(Beams.analyze(held)["bends"], false, "a frozen (fixed) piece is left alone")
	held.free()
	var c1 := _block(8.0)
	var c2 := _block(8.2)
	var close := TimberFactory.build("c16", "4x2", 1200.0)
	_tree.root.add_child(close)
	close.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(8.1, 0.2 + 0.0235 + 0.001, 0))
	await _wait(60)
	T.truthy(not Beams.analyze(close)["bends"], "supports only 20 cm apart (closer than a plank can sag between) are not a beam")
	close.free()
	c1.free()
	c2.free()

	# ---------------- sheets bend the thin way
	var sheet := TimberFactory.sheet("plywood", 18.0, Vector2(2400, 1200))
	sheet.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.2 + 0.009 + 0.001, 0))
	_tree.root.add_child(sheet)
	var w3 := TestWeight.new()
	w3.setup(50)
	_tree.root.add_child(w3)
	w3.global_position = Vector3(0, 0.2 + 0.018 + 0.0925 + 0.01, 0)
	await _wait(100)
	var sinfo := Beams.analyze(sheet)
	T.truthy(sinfo["bends"] and float(sinfo["deflection"]) > 0.008, "a plywood sheet across the blocks sags with 50 kg on it (%f mm) [pos %s sleeping %s supports %d bodies %d loads %d]" % [float(sinfo["deflection"]) * 1000.0, str(sheet.global_position), str(sheet.sleeping), sheet.support_points.size(), sheet.support_bodies.size(), sheet.load_bodies.size()])
	w3.free()
	sheet.free()

	# ---------------- insulation squashes
	var wool := TimberFactory.sheet("wool", 100.0, Vector2(1200, 600))
	wool.global_transform = Transform3D(Basis.IDENTITY, Vector3(20, 0.05 + 0.001, 0))
	_tree.root.add_child(wool)
	var w4 := TestWeight.new()
	w4.setup(25)
	_tree.root.add_child(w4)
	w4.global_position = Vector3(20, 0.101 + 0.0735 + 0.01, 0)
	await _wait(80)
	var strain := Beams.squash_strain(wool)
	T.truthy(strain > 0.03 and strain <= 0.5, "25 kg on mineral wool squashes it (%f)" % strain)
	monitor.check(wool)
	var mi_w: MeshInstance3D = null
	for c in wool.get_children():
		if c is MeshInstance3D:
			mi_w = c
	T.truthy(mi_w.scale.x < 1.0 or mi_w.scale.y < 1.0 or mi_w.scale.z < 1.0, "and the drawn batt is thinner")
	w4.position = Vector3(20, 4, 0)
	w4.linear_velocity = Vector3.ZERO
	await _wait(40)
	monitor.check(wool)
	T.near(float(wool.get_meta("squash")), 0.0, 0.01, "and springs back when the weight goes")
	T.near(Beams.squash_strain(TimberFactory.build("c16", "4x2", 600.0)), 0.0, 1e-9, "timber does not squash")
	w4.free()
	wool.free()
	monitor.free()
	for n in [b1, b2, ground]:
		n.free()
