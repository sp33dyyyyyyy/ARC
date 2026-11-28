extends RefCounted

func _shape_size(g: Grabbable) -> Vector3:
	for c in g.get_children():
		if c is CollisionShape3D:
			return c.shape.size
	return Vector3.ZERO

func run() -> void:
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var t := TimberFactory.build("c16", "4x2", 2400.0)
	T.truthy(t != null, "c16 4x2 builds")
	T.near(t.mass, 4.17, 0.05, "2.4 m C16 4x2 mass")
	var s := _shape_size(t)
	T.near(s.x, 0.047, 0.0001, "thickness metres")
	T.near(s.y, 0.100, 0.0001, "width metres")
	T.near(s.z, 2.4, 0.0001, "length metres")
	t.free()

	var tiny := TimberFactory.build("c16", "4x2", 0.0)
	T.near(_shape_size(tiny).z, 0.05, 0.0001, "zero length clamps to 50 mm")
	tiny.free()
	var huge := TimberFactory.build("c16", "4x2", 99999.0)
	T.near(_shape_size(huge).z, 6.0, 0.0001, "oversize clamps to 6 m")
	huge.free()
	T.eq(TimberFactory.build("c16", "9x9", 1000.0), null, "unknown nominal size returns null")

	ObjectBudget.reset()
	ObjectBudget.limit = 1
	var first := TimberFactory.build("cls", "2x2", 1000.0)
	T.truthy(first != null, "first within budget")
	T.eq(TimberFactory.build("cls", "2x2", 1000.0), null, "second refused when budget full")
	first.free()
	ObjectBudget.reset()
	ObjectBudget.limit = 300

	var ply := TimberFactory.sheet("plywood", 18)
	T.near(ply.mass, 32.1, 0.2, "18 mm plywood sheet mass")
	var ps := _shape_size(ply)
	T.near(ps.x, 2.44, 0.0001, "sheet length")
	T.near(ps.y, 0.018, 0.0001, "sheet thickness")
	T.near(ps.z, 1.22, 0.0001, "sheet width")
	ply.free()
	T.eq(TimberFactory.sheet("glass", 18), null, "unknown sheet material returns null")
	ObjectBudget.reset()
