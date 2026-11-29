extends RefCounted

func _aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out = xf * (n as MeshInstance3D).mesh.get_aabb()
		first = false
	for c in n.get_children():
		if c is Node3D:
			var sub := _aabb(c, xf * (c as Node3D).transform)
			if sub.size != Vector3.ZERO:
				out = sub if first else out.merge(sub)
				first = false
	return out

func _collect(n: Node, xf: Transform3D, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mesh: Mesh = (n as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			for v in mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				out.append(xf * v)
	for c in n.get_children():
		if c is Node3D:
			_collect(c, xf * (c as Node3D).transform, out)

func _model_box(tool_id: String) -> AABB:
	var t := ToolFactory.build_preview(tool_id)
	var m := t.get_node("Model")
	var box := _aabb(m, m.transform)
	t.free()
	return box

func _top_of(g: Grabbable) -> float:
	var top := 0.0
	for c in g.get_children():
		if c is CollisionShape3D:
			if c.shape is ConvexPolygonShape3D:
				for pt in (c.shape as ConvexPolygonShape3D).points:
					top = maxf(top, c.position.y + pt.y)
			else:
				top = maxf(top, c.position.y + c.shape.size.y * 0.5)
	return top

func run() -> void:
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var tree := Engine.get_main_loop() as SceneTree

	# ---- equipment
	var bench: Grabbable = ToolFactory.build("workbench")
	T.truthy(bench is Workbench, "factory builds a workbench")
	T.near(bench.mass, 80.0, 0.001, "workbench is heavy")
	T.near(_top_of(bench), 0.90, 0.001, "workbench top is 900 mm high")
	var shapes := 0
	for c in bench.get_children():
		if c is CollisionShape3D:
			shapes += 1
	T.truthy(shapes >= 6, "workbench has a top, four legs and a shelf to collide with, got %d" % shapes)
	T.eq(bench.is_in_group("cuttable"), false, "a workbench is not cuttable")
	bench.free()
	var horse: Grabbable = ToolFactory.build("sawhorse")
	T.near(horse.mass, 9.0, 0.001, "sawhorse mass")
	T.near(_top_of(horse), 0.75, 0.003, "sawhorse is 750 mm high")
	horse.free()
	ObjectBudget.reset()

	var eq := ItemDB.catalogue().filter(func(e): return e["category"] == "Equipment")
	T.eq(eq.size(), 7, "workbench, sawhorse, three test weights, tool cart and hand truck in the catalogue")
	var parent := Node3D.new()
	tree.root.add_child(parent)
	var sp := Spawner.new()
	var made := sp.spawn(ItemDB.catalogue_entry("tool:workbench"), 0.0, 3, parent, Vector3(0, 0.9, -1.0))
	T.eq(made.size(), 3, "three workbenches spawn")
	T.truthy(made[1].position.x - made[0].position.x >= 2.0, "benches spread out instead of stacking")
	T.near(made[0].position.y, 0.02, 0.001, "equipment stands on the ground")
	sp.clear_all()
	var tools := sp.spawn(ItemDB.catalogue_entry("tool:pencil"), 0.0, 3, parent, Vector3(0, 0.9, -1.0))
	T.truthy(tools[1].position.x - tools[0].position.x >= 0.3, "small tools spread out too")
	sp.clear_all()
	parent.free()

	# ---- premade models are present, imported and placed in the tool's frame
	for path in ["res://assets/models/tool_pack_1/handsaw.glb", "res://assets/models/tool_pack_1/tape_measure.glb",
			"res://assets/models/low_poly_tools/pencil02.gltf", "res://assets/models/low_poly_tools/leveling01.gltf",
			"res://assets/models/bench_vice_01/bench_vice_01.gltf"]:
		T.truthy(ToolModels.load_model(path, Vector3.ZERO, Vector3.ONE, Vector3.ZERO) != null, "model loads: " + path)

	var saw := _model_box("hand_saw")
	T.truthy(saw.size.z > 0.5 and saw.size.z < 0.62, "saw model is ~0.57 m long along z, got %f" % saw.size.z)
	T.truthy(saw.size.x < 0.06, "saw is thin across x (blade plane is x=0), got %f" % saw.size.x)
	T.truthy(saw.position.z < -0.45 and saw.position.z + saw.size.z > 0.04 and saw.position.z + saw.size.z < 0.10, "blade runs toward -z from a handle at the origin, z %f..%f" % [saw.position.z, saw.position.z + saw.size.z])
	T.truthy(absf(saw.position.y - HandSaw.TEETH_Y) < 0.004, "teeth line sits on the blade bottom, model min y=%f, teeth y=%f" % [saw.position.y, HandSaw.TEETH_Y])
	var tape := _model_box("tape")
	T.truthy(absf(tape.position.z + 0.044) < 0.008, "tape case front (blade slot) faces -z, min z=%f" % tape.position.z)
	T.truthy(tape.size.x < 0.06 and tape.size.y > 0.07, "tape case is thin across x and tall in y")
	var pencil := _model_box("pencil")
	T.truthy(absf(pencil.position.z + 0.088) < 0.006, "pencil tip is at -z, min z=%f" % pencil.position.z)
	T.truthy(absf(pencil.size.z - 0.176) < 0.01, "pencil is 176 mm long, got %f" % pencil.size.z)
	var hammer := _model_box("hammer")
	T.truthy(absf(hammer.position.z - Hammer.FACE_LOCAL.z) < 0.012, "hammer striking face is at -z, model min z=%f" % hammer.position.z)
	T.truthy(absf(hammer.end.z - Hammer.CLAW_LOCAL.z) < 0.012, "hammer claw is at +z, model max z=%f" % hammer.end.z)
	T.truthy(hammer.end.y > Hammer.FACE_LOCAL.y and hammer.position.y < 0.0, "hammer head is up the handle (+y), grip at the origin")
	var driver := _model_box("screwdriver")
	T.truthy(absf(driver.position.z + Screwdriver.TIP_OFFSET) < 0.008, "screwdriver tip is at -z, model min z=%f" % driver.position.z)
	# the chuck: the front disc of the drill model must be centred on where the bit goes
	var dp := ToolFactory.build_preview("power_drill")
	var pts: Array = []
	_collect(dp.get_node("Model"), (dp.get_node("Model") as Node3D).transform, pts)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var n_in := 0
	for p in pts:
		if p.z >= PowerDrill.BIT_ORIGIN.z - 0.002 and p.z < PowerDrill.BIT_ORIGIN.z + 0.010:   # the chuck's front 12 mm
			lo = lo.min(Vector2(p.x, p.y))
			hi = hi.max(Vector2(p.x, p.y))
			n_in += 1
	dp.free()
	T.truthy(n_in > 50, "found the chuck vertices, %d" % n_in)
	var chuck_c := (lo + hi) * 0.5
	T.truthy(absf(chuck_c.x - PowerDrill.BIT_ORIGIN.x) < 0.001, "the bit is centred on the chuck sideways, off by %f mm" % ((chuck_c.x - PowerDrill.BIT_ORIGIN.x) * 1000.0))
	T.truthy(absf(chuck_c.y - PowerDrill.BIT_ORIGIN.y) < 0.001, "and up and down, off by %f mm" % ((chuck_c.y - PowerDrill.BIT_ORIGIN.y) * 1000.0))
	var level := _model_box("spirit_level")
	T.truthy(absf(level.size.x - 0.6) < 0.01, "level is 600 mm long along x, got %f" % level.size.x)
	ObjectBudget.reset()
