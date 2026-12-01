extends RefCounted
## A board laid diagonally across a standing frame lies flat on its face (a brace), and a board that only touches one
## member, or crosses at a shallow angle, does not.

func _bar(at: Vector3, basis: Basis, len_mm: float, frozen := true) -> Grabbable:
	var b := TimberFactory.build("c16", "4x2", len_mm)
	b.gravity_scale = 0.0
	b.global_transform = Transform3D(basis, at)
	b.freeze = frozen
	Engine.get_main_loop().root.add_child(b)
	return b

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Settings.set_value("frame_snap", true)
	var plate_basis := Basis(Vector3.UP, PI * 0.5) * Basis(Vector3(0, 0, 1), PI * 0.5)     # long along x, thin along y
	var stud_basis := Basis(Vector3.RIGHT, -PI * 0.5)                                      # long along y, thin along x, wide along -z
	var org := Vector3(0, 0, 200)
	var plate := _bar(org + Vector3(0, 0.0235, 0), plate_basis, 1100.0)
	var studs: Array = []
	for x in [-0.5, 0.0, 0.5]:
		studs.append(_bar(org + Vector3(x, 0.047 + 0.4, 0), stud_basis, 800.0))
	var top := _bar(org + Vector3(0, 0.047 + 0.8 + 0.0235, 0), plate_basis, 1100.0)
	var face_z := 0.0485                      # the studs' front face

	# ---- a board laid diagonally across the studs, a little off the face and tilted off it
	var d := Vector3(1.0, 0.7, 0.0).normalized()
	var brace_basis := Basis(Vector3(0, 0, 1), d.cross(Vector3(0, 0, 1)), d) * Basis(Vector3(1, 0, 0), deg_to_rad(4.0))
	var brace := _bar(org + Vector3(0.0, 0.45, face_z + 0.03), brace_basis, 1500.0, false)
	T.eq(FramingSnap.try_snap(brace), true, "a board laid diagonally across the studs snaps")
	T.near(absf(brace.global_basis.x.z), 1.0, 0.002, "lying flat: its thin side against the face")
	T.near(brace.global_position.z - org.z, face_z + 0.0235 + 0.0003, 0.002, "on the face of the studs (z %f)" % (brace.global_position.z - org.z))
	var along := brace.global_basis.z
	T.truthy(absf(along.dot(d)) > 0.99, "and it keeps its direction")

	# ---- crossing at too shallow an angle is not a brace
	var flat := _bar(org + Vector3(0.0, 0.05 + 0.2, face_z + 0.03), Basis(Vector3(0, 0, 1), Vector3(0, -1, 0).cross(Vector3(0, 0, 1)), Vector3(0, 1, 0)), 700.0, false)
	# (a vertical board lies alongside the studs: parallel, so nothing to cross)
	T.eq(FramingSnap._brace(flat, FramingSnap.dims(flat)), false, "a board that runs along the studs is not a brace")

	# ---- touching only one member is not a brace
	var lone := _bar(org + Vector3(-0.5, 0.45, face_z + 0.03), brace_basis, 300.0, false)
	T.eq(FramingSnap._brace(lone, FramingSnap.dims(lone)), false, "a short board across a single stud is not a brace")

	# ---- too far off the face
	var far := _bar(org + Vector3(0.0, 0.45, face_z + 0.25), brace_basis, 1500.0, false)
	T.eq(FramingSnap._brace(far, FramingSnap.dims(far)), false, "a board hovering well off the face does not snap")

	for p in [plate, top, brace, flat, lone, far] + studs:
		p.free()
