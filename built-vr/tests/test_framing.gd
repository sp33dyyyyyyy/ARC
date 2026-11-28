extends RefCounted
## Framing snap: studs, rafters and sheathing line up on release and are held by a temporary tack.

const HAND_SRC := "extends Node3D\nfunc trigger_value() -> float:\n\treturn 0.0\nfunc pulse(_a, _b) -> void:\n\tpass\nfunc reverse_pressed() -> bool:\n\treturn false\n"

func _bar(at: Vector3, basis: Basis, len_mm: float, frozen := false) -> Grabbable:
	var b := TimberFactory.build("c16", "4x2", len_mm)    # 47 x 97 mm, grain along local z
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
	Settings.set_value("frame_spacing_mm", 400.0)

	# ---- the geometry helpers
	var d := FramingSnap.dims(TimberFactory.build("c16", "4x2", 1000.0))
	T.eq([d["L"], d["W"], d["T"]], [2, 1, 0], "a 4x2: long along z, wide along y, thin along x")
	T.truthy(FramingSnap.is_bar(d) and not FramingSnap.is_sheet(d), "it is a bar")
	var sd := FramingSnap.dims(TimberFactory.sheet("plywood", 18.0, Vector2(1200, 600)))
	T.truthy(FramingSnap.is_sheet(sd) and not FramingSnap.is_bar(sd), "plywood is a sheet")
	var bs := FramingSnap.basis_from(2, Vector3.RIGHT, 1, Vector3.UP)
	T.truthy(bs.z.is_equal_approx(Vector3.RIGHT) and bs.y.is_equal_approx(Vector3.UP) and bs.determinant() > 0.99, "a rotation from two axes is proper")
	T.near(FramingSnap._spaced(0.9, 0.047, 2.4), 0.047 * 0.5 + 0.8, 1e-6, "positions snap to the spacing from the plate's start")
	T.near(FramingSnap._spaced(2.37, 0.047, 2.4), 2.4 - 0.047 * 0.5, 1e-6, "and flush to the far end when close to it")

	# ---- a stud between plates
	var tw := ItemDB.timber_actual_mm("c16", "4x2") / 1000.0
	var ph := tw.y          # 4x2 is tw.x thick, tw.y wide
	var plate := _bar(Vector3(0, ph * 0.5, 0), Basis.IDENTITY, 2400.0, true)        # along z from -1.2 to 1.2, top at y = ph
	var stud_basis := Basis(Vector3.RIGHT, PI * 0.5)                               # long axis now vertical
	var stud := _bar(Vector3(0.012, ph + 0.30 + 0.03, 0.55), stud_basis, 600.0)
	T.eq(FramingSnap.try_snap(stud), true, "a stud let go with its end near a plate snaps")
	T.near(absf(stud.global_basis.z.y), 1.0, 0.001, "standing upright")
	T.near(stud.global_position.y, ph + 0.30 + 0.0003, 0.001, "its end sits on the plate, y %f" % stud.global_position.y)
	T.near(stud.global_position.x, 0.0, 0.001, "centred across the plate")
	var rel_z := stud.global_position.z + 1.2
	var along := tw.x if absf(stud.global_basis.x.z) > 0.5 else tw.y
	var off := fposmod(rel_z - along * 0.5, 0.4)
	T.truthy(off < 0.003 or off > 0.397 or absf(rel_z - (2.4 - along * 0.5)) < 0.003, "at a multiple of 400 mm from the end (or flush with the far end): z %f" % rel_z)
	T.eq(Snap.locked_count(stud), 1, "a temporary tack holds it")
	for i in 40:
		await tree.physics_frame
	T.near(stud.global_position.y, ph + 0.30, 0.01, "and it stays up under gravity")
	Snap.unlock_pair(plate, stud)
	T.eq(Snap.locked_count(stud), 0, "a real joint (or unlock_pair) removes the tack")
	stud.free()

	# ---- not near, or not crossways, or switched off: nothing happens
	var far := _bar(Vector3(0.0, 0.7, 0.55), stud_basis, 600.0)       # end 25 cm clear of the plate
	T.eq(FramingSnap.try_snap(far), false, "too far away to snap")
	far.free()
	var along_bar := _bar(Vector3(0.0, ph + tw.x * 0.5 + 0.01, 0.0), Basis.IDENTITY, 600.0)   # lying along the plate: not a stud
	T.eq(FramingSnap.try_snap(along_bar), false, "parallel to the plate is not a stud")
	along_bar.free()
	Settings.set_value("frame_snap", false)
	var off_stud := _bar(Vector3(0.012, ph + 0.30 + 0.03, 0.55), stud_basis, 600.0)
	T.eq(FramingSnap.try_snap(off_stud), false, "with the setting off nothing snaps")
	off_stud.free()
	Settings.set_value("frame_snap", true)

	# ---- grabbing frees the tack
	var s2 := _bar(Vector3(0.0, ph + 0.30 + 0.02, -0.5), stud_basis, 600.0)
	FramingSnap.try_snap(s2)
	T.eq(Snap.locked_count(s2), 1, "tacked")
	var hs := GDScript.new()
	hs.source_code = HAND_SRC
	hs.reload()
	var hand: Node3D = hs.new()
	tree.root.add_child(hand)
	s2.grab(hand)
	T.eq(Snap.locked_count(s2), 0, "picking it up pulls the tack")
	s2.release(hand)
	hand.free()
	s2.free()

	# ---- a rafter on a plate
	var top_plate := _bar(Vector3(0, 2.4, 0), Basis.IDENTITY, 2400.0, true)       
	var pitch_in := deg_to_rad(33.0)
	var rafter_basis := FramingSnap.basis_from(2, Vector3(cos(pitch_in), sin(pitch_in), 0), 1, Vector3(-sin(pitch_in), cos(pitch_in), 0))
	var rafter := _bar(Vector3(0.0, 0, 0.0), rafter_basis, 2000.0)
	var low_end := Vector3(0.02, 2.4 + ph * 0.5 + 0.04, 0.41)
	rafter.global_position = low_end + rafter_basis.z * -1.0    # local -z end is the lower one? place the centre 1 m up the slope
	rafter.global_position = low_end + Vector3(cos(pitch_in), sin(pitch_in), 0) * 1.0
	T.eq(FramingSnap.try_snap(rafter), true, "a rafter with its foot near the plate snaps")
	var tilt := rad_to_deg(asin(absf(rafter.global_basis.z.y)))
	T.near(tilt, 35.0, 0.2, "to the nearest standard pitch (33 -> 35 degrees), got %f" % tilt)
	T.near(absf(rafter.global_basis.z.z), 0.0, 0.01, "square to the plate")
	T.eq(Snap.locked_count(rafter), 1, "and tacked")
	rafter.free()
	top_plate.free()

	# ---- sheathing on a stud wall
	var studs: Array = []
	for i in 3:
		studs.append(_bar(Vector3(0, 0.5, -0.4 + 0.4 * i), Basis(Vector3.RIGHT, PI * 0.5), 1000.0, true))
	var sheet := TimberFactory.sheet("plywood", 18.0, Vector2(1200, 600))        # 1.2 x 18 mm x 0.6
	sheet.gravity_scale = 0.0
	sheet.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(tw.x * 0.5 + 0.009 + 0.02, 0.5, 0.0))   # long edge vertical, 2 cm off the studs
	tree.root.add_child(sheet)
	T.eq(FramingSnap.try_snap(sheet), true, "a sheet let go in front of a stud snaps to it")
	T.near(sheet.global_position.x, tw.x * 0.5 + 0.0003 + 0.009, 0.001, "touching the stud's face, x %f" % sheet.global_position.x)
	T.near(absf(sheet.global_basis.y.x), 1.0, 0.001, "lying flat against the frame")
	T.eq(Snap.locked_count(sheet), 1, "and tacked")
	sheet.free()
	for s in studs:
		s.free()
	plate.free()
	ObjectBudget.reset()
