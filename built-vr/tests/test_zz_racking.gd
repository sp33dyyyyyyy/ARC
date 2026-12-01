extends RefCounted
## (Named test_zz_ so it runs last: its joint-heavy frames leave Jolt in a state that nudges the marginal 1.5 m/s case in test_saw_speed.)
## Racking: a nailed frame with square corners is a linkage and leans over when pushed; a diagonal brace (or sheathing)
## makes it stiff. Real joints, real nails, real physics.

var _tree: SceneTree

func _wait(n: int) -> void:
	for i in n:
		await _tree.physics_frame

func _ground() -> StaticBody3D:
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(60, 1, 60)
	cs.shape = b
	cs.position.y = -0.5
	g.add_child(cs)
	g.collision_layer = 5
	_tree.root.add_child(g)
	return g

func _board(at: Vector3, basis: Basis, len_mm: float) -> Grabbable:
	var b := TimberFactory.build("c16", "4x2", len_mm)
	_tree.root.add_child(b)
	b.global_transform = Transform3D(basis, at)
	return b

func _nails(mgr: StructureManager, host: Grabbable, other: Grabbable, entries: Array, id: int) -> StructureManager.Conn:
	var recs: Array = []
	for e in entries:
		var n := Embedded.create(FastenerSpec.get_spec("nail_75"), host, e[0], e[1])
		n.depth_mm = 75.0
		n.other = other
		recs.append(n)
	var c := StructureManager.Conn.new()
	c.id = id
	c.a = host
	c.b = other
	c.fasteners = recs
	mgr.conns.append(c)
	mgr._rebuild_joint(c)
	return c

## A wall frame standing in the xy plane (normal z): bottom plate fixed, two studs, top plate. Optionally a brace from
## the bottom plate up to the right-hand stud.
func _frame(mgr: StructureManager, origin: Vector3, braced: bool, rot := Basis.IDENTITY, sheeted := false) -> Dictionary:
	var plate_basis := Basis(Vector3.UP, PI * 0.5) * Basis(Vector3(0, 0, 1), PI * 0.5)     # long along x, thin along y
	var stud_basis := Basis(Vector3.RIGHT, -PI * 0.5)                                      # long along y, thin along x
	plate_basis = rot * plate_basis
	stud_basis = rot * stud_basis
	var bottom := _board(origin + rot * Vector3(0, 0.0235, 0), plate_basis, 1100.0)
	bottom.freeze = rot == Basis.IDENTITY
	var left := _board(origin + rot * Vector3(-0.5, 0.047 + 0.4, 0), stud_basis, 800.0)
	var right := _board(origin + rot * Vector3(0.5, 0.047 + 0.4, 0), stud_basis, 800.0)
	var top := _board(origin + rot * Vector3(0, 0.047 + 0.8 + 0.0235, 0), plate_basis, 1100.0)
	var out := {"bottom": bottom, "left": left, "right": right, "top": top, "conns": []}
	# nails go from a plate's face into the stud end: local x is the plate's thin axis, pointing along world y
	for pair in [[bottom, left, -0.5, -1.0], [bottom, right, 0.5, -1.0], [top, left, -0.5, 1.0], [top, right, 0.5, 1.0]]:
		var host: Grabbable = pair[0]
		var stud: Grabbable = pair[1]
		var face := pair[3] as float                   # +1: nailing down from the top plate's upper face, -1: up from the bottom plate's lower face
		var entries: Array = []
		for dz in [-0.02, 0.02]:
			entries.append([Vector3(0.0235 * face, dz, pair[2] as float), Vector3(-face, 0, 0)])
		out["conns"].append(_nails(mgr, host, stud, entries, 800 + out["conns"].size()))
	if braced:
		var n1 := Vector3(-0.45, 0.0235, 0)
		var n2 := Vector3(0.5, 0.047 + 0.6, 0)
		var d := (n2 - n1).normalized()
		var brace_basis := rot * Basis(Vector3(0, 0, 1), d.cross(Vector3(0, 0, 1)), d)
		var len_m := (n2 - n1).length() + 0.3
		var brace := _board(origin + rot * ((n1 + n2) * 0.5 + Vector3(0, 0, 0.0485 + 0.0235)), brace_basis, len_m * 1000.0)
		brace.gravity_scale = 1.0
		out["brace"] = brace
		var half := (n2 - n1).length() * 0.5
		for end in [[bottom, -half], [right, half]]:
			var entries: Array = []
			for off in [-0.02, 0.02]:
				entries.append([Vector3(0.0235, off, float(end[1]) + (0.02 if end[1] < 0.0 else -0.02) * 0.0), Vector3(-1, 0, 0)])
			out["conns"].append(_nails(mgr, brace, end[0], entries, 820 + out["conns"].size()))
	if sheeted:
		var sheet := TimberFactory.sheet("plywood", 18.0, Vector2(1200, 900))
		_tree.root.add_child(sheet)
		var d := BoardGeo.dims(sheet)
		var t_i: int = d["T"]
		var l_i: int = d["L"]
		var sheet_basis := rot * BoardGeo.basis_from(t_i, Vector3(0, 0, 1), l_i, Vector3.RIGHT)
		var centre := Vector3(0, 0.447, 0.0485 + 0.009)
		sheet.global_transform = Transform3D(sheet_basis, origin + rot * centre - sheet_basis * (d["c"] as Vector3))
		out["sheet"] = sheet
		# nails from the sheet's outer face into each member behind it
		var members := {"left": [Vector2(-0.5, 0.2), Vector2(-0.5, 0.45), Vector2(-0.5, 0.7)], "right": [Vector2(0.5, 0.2), Vector2(0.5, 0.45), Vector2(0.5, 0.7)],
			"bottom": [Vector2(-0.2, 0.0235), Vector2(0.2, 0.0235)], "top": [Vector2(-0.2, 0.8705), Vector2(0.2, 0.8705)]}
		for name in members:
			var entries: Array = []
			for pt in members[name]:
				var world_pt := origin + rot * Vector3((pt as Vector2).x, (pt as Vector2).y, 0.0485 + 0.018)
				var entry_l := sheet.to_local(world_pt)
				var axis_l := -(BoardGeo.unit(t_i)) * 1.0
				entries.append([entry_l, axis_l])
			out["conns"].append(_nails(mgr, sheet, out[name], entries, 840 + out["conns"].size()))
	return out

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Embedded.registry.clear()
	var prev_mgr := StructureManager.instance
	var mgr := StructureManager.new()
	_tree.root.add_child(mgr)
	var ground := _ground()

	# ---------------- which joints are pins
	var a := _board(Vector3(30, 1, 0), Basis.IDENTITY, 600.0)
	var b := _board(Vector3(30.3, 1, 0.2), Basis(Vector3.UP, PI * 0.5), 600.0)
	var c := _board(Vector3(30, 1, 5), Basis.IDENTITY, 600.0)
	a.gravity_scale = 0.0
	b.gravity_scale = 0.0
	c.gravity_scale = 0.0
	T.truthy(StructureManager.pin_normal(a, b, Vector3(0, 0, 1)) != Vector3.ZERO, "two boards at right angles nailed end-on are a pinned butt joint")
	T.eq(StructureManager.pin_normal(a, b, Vector3(0, 1, 0)), Vector3.ZERO, "but nailed face to face (a lap) they are not")
	T.eq(StructureManager.pin_normal(a, c, Vector3(0, 0, 1)), Vector3.ZERO, "and two parallel boards are not")
	for p in [a, b, c]:
		p.free()

	# ---------------- the numbers
	var rec_n := Embedded.new()
	rec_n.spec = FastenerSpec.get_spec("nail_75")
	var rec_s := Embedded.new()
	rec_s.spec = FastenerSpec.get_spec("screw_5x60")
	var fake := StructureManager.Conn.new()
	fake.fasteners = [rec_n]
	var nail_rack := mgr._rack_per_conn(fake)
	fake.fasteners = [rec_s]
	var screw_rack := mgr._rack_per_conn(fake)
	T.truthy(nail_rack > screw_rack and screw_rack > 1.0, "nailed corners swing further than screwed ones (%f, %f degrees)" % [nail_rack, screw_rack])

	# ---------------- an unbraced frame leans over when pushed
	var f1 := _frame(mgr, Vector3(0, 0, 0), false)
	await _wait(40)
	var top1: Grabbable = f1["top"]
	var x0 := top1.global_position.x
	T.truthy((f1["conns"][0] as StructureManager.Conn).pin_axis != Vector3.ZERO, "the corners of the frame are pinned joints")
	T.truthy(absf(top1.global_position.y - (0.047 + 0.8 + 0.0235)) < 0.02, "it stands square to start with")
	top1.linear_velocity = Vector3(1.2, 0, 0)
	await _wait(120)
	var shift1 := top1.global_position.x - x0
	T.truthy(shift1 > 0.18, "pushed at the top, an unbraced frame racks over (%f m)" % shift1)

	# ---------------- the same frame with a diagonal brace stays square
	var f2 := _frame(mgr, Vector3(10, 0, 0), true)
	await _wait(40)
	var top2: Grabbable = f2["top"]
	var x2 := top2.global_position.x
	top2.linear_velocity = Vector3(1.2, 0, 0)
	await _wait(120)
	var shift2 := top2.global_position.x - x2
	T.truthy(shift2 < 0.06, "with a diagonal brace it hardly moves (%f m)" % shift2)
	T.truthy(shift2 < shift1 * 0.4, "far less than the unbraced one (%f against %f)" % [shift2, shift1])

	# ---------------- the same frame with a sheet of plywood nailed over it
	var f3 := _frame(mgr, Vector3(0, 0, 60), false, Basis.IDENTITY, true)
	await _wait(40)
	var top3: Grabbable = f3["top"]
	var x3 := top3.global_position.x
	T.truthy(is_instance_valid((f3["conns"][4] as StructureManager.Conn).joint), "the sheet is joined to the frame")
	T.eq((f3["conns"][4] as StructureManager.Conn).pin_axis, Vector3.ZERO, "and its joints are rigid, not pinned")
	top3.linear_velocity = Vector3(1.2, 0, 0)
	await _wait(120)
	var shift3 := top3.global_position.x - x3
	T.truthy(shift3 < 0.06, "plywood nailed over the frame keeps it square when pushed (%f m)" % shift3)
	T.truthy(shift3 < shift1 * 0.4, "far less than the bare frame (%f against %f)" % [shift3, shift1])

	# ---------------- stood up with the winch: unbraced it falls over when nudged, braced it stays
	var lay := Basis(Vector3.RIGHT, -PI * 0.5)         # lays a frame drawn in the xy plane flat in xz, its top towards -z
	for braced in [false, true]:
		var off := Vector3(30 if braced else 20, 0.0485, 0)
		var f := _frame(mgr, off, braced, lay)
		var w: Winch = ToolFactory.build("winch")
		w.freeze = true
		w.global_position = off + Vector3(3.0, 0, 0)
		_tree.root.add_child(w)
		await _wait(5)
		w.rate_deg_s = 60.0
		var hk := w.hook
		var topb: Grabbable = f["top"]
		hk.global_position = topb.global_position
		hk._try_clip()
		T.eq(hk.is_clipped(), true, "the hook clips on the top plate (braced %s)" % braced)
		var guard := 0
		while not w.holding and guard < 600:
			w.run(1, 1.0 / 60.0)
			await _wait(1)
			guard += 1
		hk.unclip()
		await _wait(3)
		T.truthy(w.raised, "the winch stands the frame up (braced %s, %d frames, %s)" % [braced, guard, w.last_status])
		var joints_ok := true
		for cc in f["conns"]:
			joints_ok = joints_ok and mgr.conns.has(cc) and is_instance_valid(cc.joint)
		T.truthy(joints_ok, "without breaking a joint (braced %s)" % braced)
		hk.unclip()
		await _wait(40)
		var h0 := topb.global_position.y
		T.truthy(h0 > 0.7, "it stands (top plate %f m up)" % h0)
		topb.apply_central_impulse(Vector3(3.0, 0, 0))         # a shove at the top, along the wall
		await _wait(150)
		var lean := absf(topb.global_position.x - (f["bottom"] as Grabbable).global_position.x)
		if braced:
			T.truthy(lean < 0.12, "braced, it stays standing after a shove (leaned %f m)" % lean)
		else:
			T.truthy(lean > 0.2 or topb.global_position.y < h0 - 0.2, "unbraced, it goes over (leaned %f m, dropped %f)" % [lean, h0 - topb.global_position.y])
		w.hook.free()
		w.free()
		for r in Embedded.registry.duplicate():
			r.destroy()
		for cc in mgr.conns.duplicate():
			mgr._destroy(cc)
		for k in ["bottom", "left", "right", "top", "brace", "sheet"]:
			if f.has(k) and is_instance_valid(f[k]):
				(f[k] as Grabbable).free()

	# ---------------- clean up
	for r in Embedded.registry.duplicate():
		r.destroy()
	for cc in mgr.conns.duplicate():
		mgr._destroy(cc)
	await _wait(3)
	for f in [f1, f2, f3]:
		for k in ["bottom", "left", "right", "top", "brace", "sheet"]:
			if f.has(k) and is_instance_valid(f[k]):
				(f[k] as Grabbable).free()
	ground.free()
	mgr.free()
	StructureManager.instance = prev_mgr
