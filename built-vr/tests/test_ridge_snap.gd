extends RefCounted
## Rafters meeting a ridge board: with a ridge above and across from the plate, the rafter's pitch comes from where
## the ridge is (not from the nearest standard pitch).

func _bar(at: Vector3, basis: Basis, len_mm: float, frozen := true) -> Grabbable:
	var b := TimberFactory.build("c16", "4x2", len_mm)
	b.gravity_scale = 0.0
	b.global_transform = Transform3D(basis, at)
	b.freeze = frozen
	Engine.get_main_loop().root.add_child(b)
	return b

func run() -> void:
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Settings.set_value("frame_snap", true)
	Settings.set_value("frame_spacing_mm", 400.0)
	var org := Vector3(300, 0, 0)
	# a plate along z (the wall top) at x = 0, and a ridge board along z 1.5 m across and 0.9 m higher
	var plate := _bar(org + Vector3(0, 2.4, 0), Basis.IDENTITY, 3000.0)
	var ridge := _bar(org + Vector3(1.5, 3.38, 0), Basis.IDENTITY, 3000.0)
	var expect := rad_to_deg(atan2(3.38 - 2.4485, 1.5 - 0.0235))        # from the plate's top to the ridge's near face
	T.truthy(absf(expect - 32.25) < 0.5, "(the geometry gives about %f degrees: between the standard 30 and 35)" % expect)
	# a rafter held roughly at that slope, its heel just above the plate
	var tilt := deg_to_rad(33.0)
	var dir := Vector3(cos(tilt), sin(tilt), 0.0)
	var rafter_basis := FramingSnap.basis_from(2, dir, 1, Vector3(-sin(tilt), cos(tilt), 0.0))
	var heel := org + Vector3(0.01, 2.4485 + 0.03, 0.4)
	var rafter := _bar(heel + dir * 1.0, rafter_basis, 2000.0, false)
	T.near(rafter.global_basis.z.y, sin(tilt), 0.01, "(the rafter starts tilted up)")
	T.eq(FramingSnap.try_snap(rafter), true, "a rafter let go with its heel on the plate and a ridge above it snaps")
	var pitch := rad_to_deg(asin(clampf(rafter.global_basis.z.y, -1.0, 1.0)))
	T.truthy(absf(pitch - expect) < 0.6, "to the pitch the ridge sets (%f degrees, ridge gives %f)" % [pitch, expect])
	T.truthy(absf(pitch - 30.0) > 0.4 and absf(pitch - 35.0) > 0.4, "not to a standard pitch (%f)" % pitch)

	# without the ridge it rounds to a standard pitch as before
	ridge.global_position += Vector3(0, 0, 50.0)            # move the ridge away
	var r2 := _bar(org + Vector3(0.01, 2.4485 + 0.03, -0.7) + dir, rafter_basis, 2000.0, false)
	T.eq(FramingSnap.try_snap(r2), true, "still snaps with no ridge")
	var p2 := rad_to_deg(asin(clampf(r2.global_basis.z.y, -1.0, 1.0)))
	T.truthy(absf(p2 - 35.0) < 0.2 or absf(p2 - 30.0) < 0.2, "to a standard pitch (%f)" % p2)

	for p in [plate, ridge, rafter, r2]:
		p.free()
