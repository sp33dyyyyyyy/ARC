extends RefCounted

func run() -> void:
	T.eq(ItemDB.timber_actual_mm("cls", "4x2"), Vector2(38, 89), "CLS 4x2 actual size")
	T.eq(ItemDB.timber_actual_mm("c16", "4x2"), Vector2(47, 100), "C16 4x2 actual size")
	T.eq(ItemDB.timber_actual_mm("c16", "9x9"), Vector2.ZERO, "unknown nominal size")
	T.eq(ItemDB.timber_actual_mm("nope", "4x2"), Vector2.ZERO, "unknown grade")
	T.near(ItemDB.piece_mass_kg("c16", Vector3(47, 100, 2400)), 4.17, 0.05, "2.4 m C16 4x2 mass")
	T.near(ItemDB.piece_mass_kg("plywood", Vector3(2440, 1220, 18)), 32.1, 0.2, "18 mm ply sheet mass")
	T.eq(ItemDB.piece_mass_kg("nope", Vector3(1, 1, 1)), 0.0, "unknown material has zero mass")
	T.eq(MaterialDB.get_material("nope"), {}, "unknown material is empty dict")
	T.near(MaterialDB.get_material("c16")["density_kg_m3"], 370.0, 0.001, "C16 density")
	T.eq(ItemDB.sheet_thicknesses("plywood"), [3, 6, 9, 12, 15, 18, 22, 25], "plywood thicknesses match spec")
