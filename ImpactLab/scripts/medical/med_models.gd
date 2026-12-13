class_name MedModels
extends RefCounted
## Procedural models for medical devices and hospital furniture (no imported assets).
## Each builder returns a Node3D whose origin is the centre of the item's physics box, front
## facing -Z. Screens are MeshInstance3D nodes named "screen" so MedDevice can draw on them.

static func _mat(c: Color, rough: float = 0.5, metal: float = 0.0) -> StandardMaterial3D:
	return Mats.paint(c, rough, metal)

static func _white() -> StandardMaterial3D:
	return _mat(Color(0.9, 0.92, 0.93), 0.4, 0.0)

static func _steel() -> BaseMaterial3D:
	return Mats.m("steel")

static func _grey() -> StandardMaterial3D:
	return _mat(Color(0.3, 0.32, 0.35), 0.5, 0.4)

static func _b(p: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return MeshKit.add(p, MeshKit.box(size), mat, pos, rot)

static func _c(p: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, seg: int = 14) -> MeshInstance3D:
	return MeshKit.add(p, MeshKit.cyl(r, r, h, seg), mat, pos, rot)

static func _wheels(p: Node3D, xs: float, zs: float, r: float = 0.06) -> void:
	for sx in [-xs, xs]:
		for sz in [-zs, zs]:
			_c(p, r, 0.04, Vector3(sx, r, sz), Mats.m("rubber"), Vector3(0, 0, 90), 12)

## A flat screen quad facing -Z, with a material the device can re-texture.
static func screen(parent: Node3D, size: Vector2, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.name = "screen"
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.03, 0.05, 0.04)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = Vector3(0, 180, 0)       # quad faces +Z by default
	parent.add_child(mi)
	return mi

## Builds the model for a device id. `size` is the physics box; origin = box centre.
static func build(device: String, size: Vector3, def: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var f := Node3D.new()          # feet-origin frame
	f.position = Vector3(0, -size.y * 0.5, 0)
	root.add_child(f)
	match device:
		"monitor": _monitor(f, size)
		"ecg": _ecg(f, size)
		"xray": _xray(f, size)
		"us_cart": _us_cart(f, size)
		"defib": _defib(f, size)
		"bag": _bag(f, size, str(def.get("name", "")))
		"iv": _iv(f, size)
		"oxygen": _oxygen(f, size)
		"bed": _bed(f, size)
		"couch": _couch(f, size)
		"table": _op_table(f, size)
		"cabinet_small": _cabinet_small(f, size)
		"screen": _screen(f, size)
		"chair": _chair(f, size)
		"stretcher": _stretcher(f, size)
		"wheelchair": _wheelchair(f, size)
		"crutches": _crutches(f, size)
		"walker": _walker(f, size)
		"rehab": _rehab(f, size, str(def.get("name", "")))
		"anatomy": pass
		_: _b(f, size, Vector3(0, size.y * 0.5, 0), _white())
	return root

# ------------------------------------------------------------------ diagnostics

static func _monitor(f: Node3D, s: Vector3) -> void:
	var grey := _grey()
	for i in 5:
		var a := float(i) / 5.0 * TAU
		_b(f, Vector3(0.05, 0.03, 0.28), Vector3(sin(a) * 0.14, 0.05, cos(a) * 0.14), grey, Vector3(0, rad_to_deg(a), 0))
		_c(f, 0.025, 0.03, Vector3(sin(a) * 0.27, 0.025, cos(a) * 0.27), Mats.m("rubber"))
	_c(f, 0.025, 1.2, Vector3(0, 0.62, 0), _steel())
	_b(f, Vector3(0.5, 0.36, 0.08), Vector3(0, 1.36, 0), _mat(Color(0.12, 0.13, 0.15), 0.5, 0.2))
	screen(f, Vector2(0.44, 0.3), Vector3(0, 1.36, -0.042))
	_b(f, Vector3(0.12, 0.06, 0.05), Vector3(0.18, 1.57, 0), _mat(Color(0.8, 0.1, 0.1), 0.4))

static func _ecg(f: Node3D, s: Vector3) -> void:
	_b(f, Vector3(0.5, 0.74, 0.46), Vector3(0, 0.45, 0), _white())
	for sx in [-0.2, 0.2]:
		for sz in [-0.17, 0.17]:
			_c(f, 0.04, 0.05, Vector3(sx, 0.04, sz), Mats.m("rubber"))
	_b(f, Vector3(0.5, 0.05, 0.4), Vector3(0, 0.84, 0), _grey())
	_b(f, Vector3(0.46, 0.34, 0.06), Vector3(0, 1.04, 0.1), _mat(Color(0.12, 0.13, 0.15), 0.5, 0.2), Vector3(-10, 0, 0))
	screen(f, Vector2(0.4, 0.26), Vector3(0, 1.04, 0.067)).rotation_degrees = Vector3(-10, 180, 0)
	for i in 6:
		_c(f, 0.012, 0.02, Vector3(-0.1 + i * 0.04, 0.88, -0.1), _mat(Color(0.8 if i < 3 else 0.1, 0.3, 0.2), 0.5), Vector3(90, 0, 0))

static func _xray(f: Node3D, s: Vector3) -> void:
	var w := _white()
	_b(f, Vector3(0.9, 0.2, 0.9), Vector3(0, 0.12, 0), _grey())
	_wheels(f, 0.38, 0.38, 0.08)
	_b(f, Vector3(0.28, 1.5, 0.28), Vector3(0, 0.95, 0.2), w)
	_b(f, Vector3(0.12, 0.12, 0.9), Vector3(0, 1.75, -0.2), w)
	_b(f, Vector3(0.34, 0.3, 0.34), Vector3(0, 1.65, -0.64), _mat(Color(0.2, 0.22, 0.25), 0.4, 0.4))
	_b(f, Vector3(0.28, 0.02, 0.28), Vector3(0, 1.49, -0.64), _mat(Color(0.5, 0.55, 0.6), 0.3, 0.6))
	_b(f, Vector3(0.22, 0.14, 0.04), Vector3(0, 1.32, 0.35), _mat(Color(0.1, 0.12, 0.14)))
	_b(f, Vector3(0.26, 0.08, 0.04), Vector3(0, 1.62, 0.36), _mat(Color(0.9, 0.7, 0.1), 0.5))

static func _us_cart(f: Node3D, s: Vector3) -> void:
	_b(f, Vector3(0.52, 0.12, 0.7), Vector3(0, 0.14, 0), _grey())
	_wheels(f, 0.22, 0.28, 0.065)
	_b(f, Vector3(0.12, 0.8, 0.12), Vector3(0, 0.6, 0.22), _white())
	_b(f, Vector3(0.48, 0.34, 0.1), Vector3(0, 1.2, 0.1), _mat(Color(0.1, 0.11, 0.13), 0.4, 0.2), Vector3(-12, 0, 0))
	screen(f, Vector2(0.42, 0.28), Vector3(0, 1.2, 0.04)).rotation_degrees = Vector3(-12, 180, 0)
	_b(f, Vector3(0.5, 0.05, 0.3), Vector3(0, 0.88, -0.05), _white())
	_c(f, 0.012, 0.18, Vector3(0.23, 0.82, -0.12), _mat(Color(0.2, 0.2, 0.22)), Vector3(70, 0, 0))

static func _defib(f: Node3D, s: Vector3) -> void:
	_b(f, Vector3(0.52, 0.6, 0.46), Vector3(0, 0.45, 0), _mat(Color(0.75, 0.1, 0.08), 0.5))
	_wheels(f, 0.22, 0.18, 0.07)
	_b(f, Vector3(0.44, 0.28, 0.3), Vector3(0, 0.88, 0.02), _mat(Color(0.88, 0.88, 0.85), 0.45))
	screen(f, Vector2(0.28, 0.18), Vector3(0, 0.9, -0.14))
	_b(f, Vector3(0.12, 0.08, 0.02), Vector3(0.14, 0.78, -0.145), _mat(Color(0.95, 0.75, 0.1), 0.4))
	for sx in [-0.14, 0.14]:
		_b(f, Vector3(0.1, 0.08, 0.07), Vector3(sx, 0.45, -0.25), _grey())

static func _bag(f: Node3D, s: Vector3, nm: String) -> void:
	if s.y > 1.5:                         # cabinet
		_b(f, s, Vector3(0, s.y * 0.5, 0), _mat(Color(0.82, 0.85, 0.86), 0.45, 0.3))
		_b(f, Vector3(s.x - 0.1, s.y - 0.5, 0.02), Vector3(0, s.y * 0.55, -s.z * 0.5 - 0.005), Mats.m("glass_clear"))
		for i in 4:
			_b(f, Vector3(s.x - 0.12, 0.02, s.z - 0.08), Vector3(0, 0.45 + i * 0.4, 0), _steel())
			for j in 3:
				_b(f, Vector3(0.14, 0.12, 0.1), Vector3(-0.28 + j * 0.28, 0.52 + i * 0.4, -0.04), _mat(Color(0.9 - j * 0.2, 0.2 + j * 0.2, 0.2), 0.6))
	elif s.y > 0.6:                       # trolley
		for i in 2:
			_b(f, Vector3(s.x, 0.04, s.z), Vector3(0, 0.25 + i * 0.5, 0), _steel())
		for sx in [-s.x * 0.5 + 0.03, s.x * 0.5 - 0.03]:
			for sz in [-s.z * 0.5 + 0.03, s.z * 0.5 - 0.03]:
				_c(f, 0.015, 0.8, Vector3(sx, 0.45, sz), _steel())
		_wheels(f, s.x * 0.5 - 0.05, s.z * 0.5 - 0.05, 0.05)
		_b(f, Vector3(0.3, 0.14, 0.2), Vector3(-0.2, 0.34, 0), _mat(Color(0.8, 0.1, 0.08), 0.5))
		_b(f, Vector3(0.18, 0.1, 0.14), Vector3(0.15, 0.82, 0), _white())
		_b(f, Vector3(0.12, 0.05, 0.12), Vector3(0.3, 0.8, 0.04), Mats.m("bandage"))
	else:                                 # bag
		_b(f, s, Vector3(0, s.y * 0.5, 0), _mat(Color(0.12, 0.35, 0.18), 0.7))
		_b(f, Vector3(0.14, 0.12, 0.02), Vector3(0, s.y * 0.5, -s.z * 0.5 - 0.005), _white())
		_b(f, Vector3(0.04, 0.12, 0.012), Vector3(0, s.y * 0.5, -s.z * 0.5 - 0.012), _mat(Color(0.8, 0.1, 0.08), 0.5))
		_b(f, Vector3(0.12, 0.04, 0.012), Vector3(0, s.y * 0.5, -s.z * 0.5 - 0.012), _mat(Color(0.8, 0.1, 0.08), 0.5))
		MeshKit.add(f, MeshKit.torus(0.07, 0.085), Mats.m("rubber"), Vector3(0, s.y + 0.04, 0), Vector3(90, 0, 0), Vector3(1.4, 1, 1))

static func _iv(f: Node3D, s: Vector3) -> void:
	for i in 5:
		var a := float(i) / 5.0 * TAU
		_b(f, Vector3(0.04, 0.03, 0.3), Vector3(sin(a) * 0.15, 0.05, cos(a) * 0.15), _steel(), Vector3(0, rad_to_deg(a), 0))
		_c(f, 0.025, 0.04, Vector3(sin(a) * 0.29, 0.03, cos(a) * 0.29), Mats.m("rubber"))
	_c(f, 0.014, 1.85, Vector3(0, 0.98, 0), _steel())
	_b(f, Vector3(0.5, 0.02, 0.02), Vector3(0, 1.92, 0), _steel())
	for sx in [-0.2, 0.2]:
		_c(f, 0.045, 0.16, Vector3(sx, 1.79, 0), Mats.m("glass_clear"))
		_c(f, 0.036, 0.1 + (0.0 if sx < 0 else 0.03), Vector3(sx, 1.77, 0), Mats.liquid(Color(0.85, 0.9, 0.95)))
		_c(f, 0.003, 0.4, Vector3(sx, 1.5, 0), Mats.m("glass_clear"))

static func _oxygen(f: Node3D, s: Vector3) -> void:
	_c(f, 0.1, 0.75, Vector3(0, 0.45, 0), _mat(Color(0.9, 0.92, 0.94), 0.35, 0.5), Vector3.ZERO, 18)
	MeshKit.add(f, MeshKit.sphere(0.1, 18, 8), _mat(Color(0.9, 0.92, 0.94), 0.35, 0.5), Vector3(0, 0.83, 0), Vector3.ZERO, Vector3(1, 0.7, 1))
	_c(f, 0.03, 0.08, Vector3(0, 0.92, 0), _steel())
	_b(f, Vector3(0.14, 0.08, 0.06), Vector3(0, 0.95, 0), _grey())
	_c(f, 0.1, 0.12, Vector3(0, 0.1, 0), _mat(Color(0.1, 0.45, 0.2), 0.5, 0.5), Vector3.ZERO, 18)

# ------------------------------------------------------------------ furniture

static func _bed(f: Node3D, s: Vector3) -> void:
	var w := _white()
	_b(f, Vector3(0.86, 0.1, 1.95), Vector3(0, 0.38, 0), _grey())
	_b(f, Vector3(0.88, 0.14, 1.9), Vector3(0, 0.52, 0), _mat(Color(0.85, 0.9, 0.93), 0.8))          # mattress
	_b(f, Vector3(0.7, 0.04, 0.42), Vector3(0, 0.6, 0.72), w)                                        # pillow area
	_b(f, Vector3(0.92, 0.5, 0.06), Vector3(0, 0.75, 1.0), _grey())                                 # head board
	_b(f, Vector3(0.92, 0.4, 0.06), Vector3(0, 0.66, -1.0), _grey())                                # foot board
	for sz in [-0.5, 0.5]:
		_b(f, Vector3(0.03, 0.22, 0.7), Vector3(0.46, 0.7, sz), _steel())
		_b(f, Vector3(0.03, 0.22, 0.7), Vector3(-0.46, 0.7, sz), _steel())
	_b(f, Vector3(0.1, 0.25, 1.6), Vector3(0, 0.22, 0), _grey())
	_wheels(f, 0.4, 0.85, 0.075)

static func _couch(f: Node3D, s: Vector3) -> void:
	_b(f, Vector3(0.66, 0.08, 1.85), Vector3(0, 0.55, 0), _mat(Color(0.25, 0.4, 0.5), 0.8))
	_b(f, Vector3(0.66, 0.06, 0.6), Vector3(0, 0.74, 0.7), _mat(Color(0.25, 0.4, 0.5), 0.8), Vector3(-30, 0, 0))
	for sx in [-0.3, 0.3]:
		for sz in [-0.85, 0.85]:
			_c(f, 0.025, 0.55, Vector3(sx, 0.27, sz), _steel())
	_b(f, Vector3(0.6, 0.04, 1.7), Vector3(0, 0.3, 0), _steel())
	_b(f, Vector3(0.04, 0.04, 0.64), Vector3(0, 0.66, -0.96), _white())

static func _op_table(f: Node3D, s: Vector3) -> void:
	_b(f, Vector3(0.62, 0.09, 1.9), Vector3(0, 0.92, 0), _steel())
	_b(f, Vector3(0.58, 0.04, 0.5), Vector3(0, 0.97, 0.7), _mat(Color(0.3, 0.55, 0.62), 0.8))
	_b(f, Vector3(0.5, 0.04, 1.0), Vector3(0, 0.97, -0.2), _mat(Color(0.3, 0.55, 0.62), 0.8))
	_c(f, 0.09, 0.8, Vector3(0, 0.47, 0), _steel(), Vector3.ZERO, 12)
	_b(f, Vector3(0.7, 0.07, 1.2), Vector3(0, 0.05, 0), _grey())
	# overhead lamp
	_c(f, 0.012, 1.2, Vector3(0.5, 1.5, 0.0), _steel())
	_b(f, Vector3(0.6, 0.02, 0.02), Vector3(0.3, 2.1 if s.y > 1.0 else 1.9, 0), _steel())
	var lamp := MeshKit.add(f, MeshKit.cyl(0.26, 0.2, 0.08, 20), _mat(Color(0.92, 0.93, 0.93), 0.4), Vector3(0.0, 2.05, 0))
	lamp.name = "lamp"

static func _cabinet_small(f: Node3D, s: Vector3) -> void:
	_b(f, s, Vector3(0, s.y * 0.5, 0), _mat(Color(0.82, 0.85, 0.86), 0.45, 0.3))
	for i in 2:
		_b(f, Vector3(s.x - 0.06, 0.005, 0.02), Vector3(0, 0.22 + i * 0.4, -s.z * 0.5 - 0.005), _grey())
		_b(f, Vector3(0.12, 0.02, 0.02), Vector3(0, 0.34 + i * 0.35 - 0.1, -s.z * 0.5 - 0.02), _steel())

static func _screen(f: Node3D, s: Vector3) -> void:
	for i in 3:
		_b(f, Vector3(0.58, 1.5, 0.03), Vector3(-0.6 + i * 0.6, 0.95, 0), _mat(Color(0.5, 0.7, 0.75), 0.9))
		_c(f, 0.012, 1.7, Vector3(-0.9 + i * 0.6, 0.85, 0), _steel())
	_c(f, 0.012, 1.7, Vector3(0.9, 0.85, 0), _steel())

static func _chair(f: Node3D, s: Vector3) -> void:
	_b(f, Vector3(0.46, 0.05, 0.46), Vector3(0, 0.45, 0), _mat(Color(0.25, 0.45, 0.55), 0.7))
	_b(f, Vector3(0.46, 0.4, 0.04), Vector3(0, 0.7, 0.22), _mat(Color(0.25, 0.45, 0.55), 0.7))
	for sx in [-0.2, 0.2]:
		for sz in [-0.2, 0.2]:
			_c(f, 0.014, 0.45, Vector3(sx, 0.22, sz), _steel())

# ------------------------------------------------------------------ transport / rehab

static func _stretcher(f: Node3D, s: Vector3) -> void:
	_b(f, Vector3(0.6, 0.05, 1.9), Vector3(0, 0.62, 0), _mat(Color(0.2, 0.35, 0.55), 0.8))
	_b(f, Vector3(0.06, 0.06, 1.9), Vector3(0.3, 0.6, 0), _steel())
	_b(f, Vector3(0.06, 0.06, 1.9), Vector3(-0.3, 0.6, 0), _steel())
	for sx in [-0.28, 0.28]:
		for sz in [-0.8, 0.8]:
			_c(f, 0.018, 0.55, Vector3(sx, 0.3, sz), _steel())
	for sz in [-1.0, 1.0]:
		_c(f, 0.015, 0.6, Vector3(0, 0.62, sz), _steel(), Vector3(0, 0, 90))
	_wheels(f, 0.3, 0.8, 0.05)

static func _wheelchair(f: Node3D, s: Vector3) -> void:
	var blk := _mat(Color(0.1, 0.1, 0.12), 0.6)
	_b(f, Vector3(0.46, 0.05, 0.46), Vector3(0, 0.47, 0), _mat(Color(0.15, 0.2, 0.3), 0.8))
	_b(f, Vector3(0.46, 0.46, 0.04), Vector3(0, 0.73, 0.23), _mat(Color(0.15, 0.2, 0.3), 0.8))
	for sx in [-0.3, 0.3]:
		MeshKit.add(f, MeshKit.torus(0.27, 0.3, 24), blk, Vector3(sx, 0.31, 0.1), Vector3(0, 0, 90))
		_c(f, 0.2, 0.03, Vector3(sx, 0.31, 0.1), _steel(), Vector3(0, 0, 90), 16).visible = false
		_b(f, Vector3(0.03, 0.03, 0.4), Vector3(sx * 0.75, 0.62, 0.05), _steel())
		MeshKit.add(f, MeshKit.torus(0.05, 0.07, 12), blk, Vector3(sx * 0.7, 0.07, -0.38), Vector3(0, 0, 90))
		_b(f, Vector3(0.12, 0.02, 0.18), Vector3(sx * 0.5, 0.14, -0.4), _grey())
	_b(f, Vector3(0.62, 0.03, 0.03), Vector3(0, 0.95, 0.27), _steel())

static func _crutches(f: Node3D, s: Vector3) -> void:
	for i in 2:
		var x := -0.08 + i * 0.16
		_c(f, 0.012, 1.1, Vector3(x, 0.55, 0), _steel(), Vector3(0, 0, 4 - i * 8))
		_b(f, Vector3(0.12, 0.03, 0.04), Vector3(x, 1.05, 0), _grey())
		_b(f, Vector3(0.1, 0.03, 0.03), Vector3(x, 0.55, -0.04), Mats.m("rubber"))

static func _walker(f: Node3D, s: Vector3) -> void:
	for sx in [-0.26, 0.26]:
		for sz in [-0.2, 0.2]:
			_c(f, 0.012, 0.8, Vector3(sx, 0.4, sz), _steel())
		_b(f, Vector3(0.025, 0.025, 0.46), Vector3(sx, 0.82, 0), _steel())
	_b(f, Vector3(0.54, 0.02, 0.02), Vector3(0, 0.55, 0.2), _steel())
	_b(f, Vector3(0.54, 0.02, 0.02), Vector3(0, 0.55, -0.2), _steel())

static func _rehab(f: Node3D, s: Vector3, nm: String) -> void:
	if s.z > 2.5:                          # parallel bars
		for sx in [-0.4, 0.4]:
			_c(f, 0.018, 0.95, Vector3(sx, 0.47, -1.35), _steel())
			_c(f, 0.018, 0.95, Vector3(sx, 0.47, 1.35), _steel())
			_c(f, 0.02, 3.0, Vector3(sx, 0.93, 0), _steel(), Vector3(90, 0, 0))
			_b(f, Vector3(0.06, 0.03, 0.3), Vector3(sx, 0.015, -1.35), _grey())
			_b(f, Vector3(0.06, 0.03, 0.3), Vector3(sx, 0.015, 1.35), _grey())
		_b(f, Vector3(0.9, 0.02, 3.0), Vector3(0, 0.01, 0), _mat(Color(0.25, 0.3, 0.35), 0.9))
	elif s.y < 0.08:                       # mat
		_b(f, s, Vector3(0, s.y * 0.5, 0), _mat(Color(0.2, 0.45, 0.6), 0.9))
	else:                                  # balance board
		_c(f, 0.3, 0.05, Vector3(0, 0.08, 0), _mat(Color(0.8, 0.6, 0.2), 0.7), Vector3.ZERO, 24)
		MeshKit.add(f, MeshKit.sphere(0.08, 12, 6), Mats.m("rubber"), Vector3(0, 0.04, 0), Vector3.ZERO, Vector3(1, 0.6, 1))


# ------------------------------------------------------------------ handheld equipment
## Items held in the hand: pointing down -Z, grip at the origin, tip marker named "tip".

static func handheld(id: String) -> Node3D:
	var r := Node3D.new()
	r.name = id
	var white := _white()
	var dark := _mat(Color(0.1, 0.11, 0.12), 0.5, 0.2)
	var blue := _mat(Color(0.16, 0.38, 0.62), 0.5, 0.1)
	var steel := _steel()
	match id:
		"stethoscope":
			_c(r, 0.022, 0.008, Vector3(0, 0, -0.06), steel, Vector3(90, 0, 0), 18)
			_c(r, 0.014, 0.014, Vector3(0, 0, -0.052), dark, Vector3(90, 0, 0), 14)
			MeshKit.add(r, MeshKit.torus(0.07, 0.077, 20), dark, Vector3(0, 0.0, 0.02), Vector3(90, 0, 0))
			_c(r, 0.004, 0.09, Vector3(0, 0, -0.01), dark, Vector3(90, 0, 0), 6)
		"bp_cuff":
			_b(r, Vector3(0.09, 0.05, 0.22), Vector3(0, 0, -0.04), blue)
			_b(r, Vector3(0.092, 0.012, 0.06), Vector3(0, 0.03, -0.1), _mat(Color(0.8, 0.8, 0.82), 0.7))
			MeshKit.add(r, MeshKit.sphere(0.03), dark, Vector3(0.0, -0.04, 0.09))
			_c(r, 0.026, 0.012, Vector3(0.04, 0.0, 0.07), white, Vector3(90, 0, 0), 20)
		"oximeter":
			_b(r, Vector3(0.036, 0.03, 0.065), Vector3(0, 0, -0.04), white)
			_b(r, Vector3(0.036, 0.012, 0.065), Vector3(0, 0.02, -0.04), blue)
			_b(r, Vector3(0.02, 0.002, 0.025), Vector3(0, 0.0275, -0.03), _mat(Color(0.1, 0.9, 0.35), 0.3))
		"thermometer":
			_c(r, 0.007, 0.15, Vector3(0, 0, -0.03), white, Vector3(90, 0, 0), 10)
			_c(r, 0.005, 0.03, Vector3(0, 0, -0.12), steel, Vector3(90, 0, 0), 8)
			_b(r, Vector3(0.012, 0.002, 0.026), Vector3(0, 0.0072, -0.02), _mat(Color(0.2, 0.8, 0.4), 0.3))
		"ecg_kit":
			_b(r, Vector3(0.1, 0.035, 0.14), Vector3(0, 0, -0.03), dark)
			_b(r, Vector3(0.085, 0.002, 0.07), Vector3(0, 0.019, -0.045), _mat(Color(0.1, 0.5, 0.25), 0.3))
			for i in 4:
				_c(r, 0.003, 0.14, Vector3(-0.03 + i * 0.02, -0.02, 0.07), _mat([Color(0.8, 0.1, 0.1), Color(0.9, 0.8, 0.1), Color(0.1, 0.6, 0.2), Color(0.1, 0.1, 0.1)][i]), Vector3(90, 0, 0), 6)
		"ultrasound":
			_c(r, 0.016, 0.12, Vector3(0, 0, -0.01), white, Vector3(90, 0, 0), 12)
			_b(r, Vector3(0.05, 0.022, 0.03), Vector3(0, 0, -0.085), _mat(Color(0.2, 0.55, 0.75), 0.4))
			_c(r, 0.004, 0.2, Vector3(0, -0.01, 0.15), dark, Vector3(90, 0, 0), 6)
		"torch":
			_c(r, 0.014, 0.12, Vector3(0, 0, -0.02), dark, Vector3(90, 0, 0), 14)
			_c(r, 0.02, 0.02, Vector3(0, 0, -0.09), steel, Vector3(90, 0, 0), 16)
			var lens := _mat(Color(1.0, 0.97, 0.8), 0.2)
			_c(r, 0.016, 0.004, Vector3(0, 0, -0.101), lens, Vector3(90, 0, 0), 14)
		"reflex_hammer":
			_c(r, 0.009, 0.16, Vector3(0, 0, -0.02), dark, Vector3(90, 0, 0), 10)
			_b(r, Vector3(0.025, 0.045, 0.03), Vector3(0, 0, -0.11), _mat(Color(0.75, 0.15, 0.12), 0.9))
		"xray_portable":
			_b(r, Vector3(0.14, 0.2, 0.025), Vector3(0, 0.0, -0.1), _mat(Color(0.2, 0.22, 0.26), 0.4, 0.5))
			_b(r, Vector3(0.1, 0.16, 0.004), Vector3(0, 0, -0.114), _mat(Color(0.5, 0.65, 0.75), 0.3))
			_b(r, Vector3(0.03, 0.09, 0.04), Vector3(0, -0.09, 0.0), dark)
		"gauze":
			_b(r, Vector3(0.07, 0.015, 0.07), Vector3(0, 0, -0.03), white)
			_b(r, Vector3(0.072, 0.003, 0.025), Vector3(0, 0.0085, -0.03), blue)
		"dressing":
			_b(r, Vector3(0.08, 0.012, 0.1), Vector3(0, 0, -0.04), white)
			_b(r, Vector3(0.05, 0.003, 0.07), Vector3(0, 0.0075, -0.04), _mat(Color(0.93, 0.88, 0.78), 0.9))
		"splint":
			_b(r, Vector3(0.06, 0.012, 0.3), Vector3(0, 0, -0.1), _mat(Color(0.25, 0.4, 0.6), 0.7))
			for z in [-0.02, -0.12, -0.2]:
				_b(r, Vector3(0.066, 0.016, 0.03), Vector3(0, 0, z), _mat(Color(0.12, 0.12, 0.13), 0.8))
		"cast_kit":
			MeshKit.add(r, MeshKit.torus(0.05, 0.075, 18), _mat(Color(0.92, 0.9, 0.84), 0.9), Vector3(0, 0, -0.06), Vector3(90, 0, 0))
			MeshKit.add(r, MeshKit.torus(0.05, 0.075, 18), _mat(Color(0.92, 0.9, 0.84), 0.9), Vector3(0, 0.03, -0.06), Vector3(90, 0, 0))
			_b(r, Vector3(0.05, 0.012, 0.012), Vector3(0, 0, -0.14), blue)
		"fracture_exam":
			_b(r, Vector3(0.07, 0.02, 0.1), Vector3(0, 0, -0.05), _mat(Color(0.45, 0.65, 0.85), 0.7))
			for fx_i in 4:
				_b(r, Vector3(0.012, 0.014, 0.05), Vector3(-0.026 + fx_i * 0.0175, 0.002, -0.125), _mat(Color(0.45, 0.65, 0.85), 0.7))
		"collar":
			MeshKit.add(r, MeshKit.torus(0.065, 0.1, 22), _mat(Color(0.82, 0.83, 0.84), 0.6), Vector3(0, 0, -0.06), Vector3(90, 0, 0), Vector3(1, 1, 1.0))
			_b(r, Vector3(0.05, 0.05, 0.02), Vector3(0, 0, -0.158), blue)
		"oxygen_mask":
			MeshKit.add(r, MeshKit.sphere(0.055, 14, 8), _mat(Color(0.7, 0.9, 0.95), 0.25), Vector3(0, 0, -0.06), Vector3.ZERO, Vector3(1.0, 0.8, 0.9))
			_c(r, 0.01, 0.04, Vector3(0, 0, -0.11), _mat(Color(0.2, 0.7, 0.3), 0.5), Vector3(90, 0, 0), 10)
			_c(r, 0.004, 0.22, Vector3(0, -0.04, 0.08), _mat(Color(0.2, 0.7, 0.3), 0.5), Vector3(90, 0, 0), 6)
		"iv_kit":
			_b(r, Vector3(0.1, 0.16, 0.025), Vector3(0, 0, -0.06), _mat(Color(0.82, 0.9, 0.95), 0.2))
			_b(r, Vector3(0.1, 0.07, 0.02), Vector3(0, -0.04, -0.06), _mat(Color(0.5, 0.75, 0.9), 0.2))
			_c(r, 0.003, 0.14, Vector3(0, -0.12, -0.06), white, Vector3(0, 0, 0), 6)
		"cpr_hands":
			# two flat palms stacked, as on a chest
			_b(r, Vector3(0.09, 0.025, 0.11), Vector3(0, 0, -0.05), _mat(Color(0.85, 0.7, 0.58), 0.8))
			_b(r, Vector3(0.085, 0.025, 0.1), Vector3(0.01, 0.024, -0.06), _mat(Color(0.82, 0.67, 0.55), 0.8))
		"breath_mask":
			MeshKit.add(r, MeshKit.sphere(0.06, 14, 8), _mat(Color(0.75, 0.92, 0.98), 0.2), Vector3(0, 0, -0.06), Vector3.ZERO, Vector3(1.1, 0.55, 0.95))
			_c(r, 0.014, 0.04, Vector3(0, 0.03, -0.06), _mat(Color(0.15, 0.55, 0.9), 0.5), Vector3.ZERO, 10)
		"epinephrine":
			_c(r, 0.013, 0.09, Vector3(0, 0, -0.04), _mat(Color(0.95, 0.85, 0.2), 0.3), Vector3(90, 0, 0), 14)
			_c(r, 0.0085, 0.04, Vector3(0, 0, -0.105), _mat(Color(0.2, 0.2, 0.22), 0.4), Vector3(90, 0, 0), 10)
			_c(r, 0.0008, 0.03, Vector3(0, 0, -0.14), steel, Vector3(90, 0, 0), 6)
		"tourniquet":
			MeshKit.add(r, MeshKit.torus(0.045, 0.06, 18), _mat(Color(0.1, 0.1, 0.12), 0.8), Vector3(0, 0, -0.05), Vector3(90, 0, 0))
			_c(r, 0.006, 0.12, Vector3(0, 0.0, -0.05), _mat(Color(0.9, 0.5, 0.1), 0.5), Vector3(0, 0, 90), 8)
		"needle_kit":
			_b(r, Vector3(0.06, 0.04, 0.13), Vector3(0, 0, -0.04), _mat(Color(0.8, 0.82, 0.86), 0.3))
			_c(r, 0.004, 0.09, Vector3(0, 0, -0.14), steel, Vector3(90, 0, 0), 6)
		"blood_bag":
			_b(r, Vector3(0.09, 0.14, 0.03), Vector3(0, 0, -0.06), _mat(Color(0.55, 0.04, 0.06), 0.15))
			_c(r, 0.004, 0.1, Vector3(0, -0.12, -0.06), white, Vector3.ZERO, 6)
		"analgesic":
			_c(r, 0.011, 0.075, Vector3(0, 0, -0.03), _mat(Color(0.88, 0.9, 0.95), 0.2), Vector3(90, 0, 0), 14)
			_c(r, 0.0094, 0.05, Vector3(0, 0, -0.03), Mats.liquid(Color(0.9, 0.75, 0.25)), Vector3(90, 0, 0), 12)
			_c(r, 0.0008, 0.034, Vector3(0, 0, -0.085), steel, Vector3(90, 0, 0), 6)
		"aed":
			_b(r, Vector3(0.12, 0.05, 0.16), Vector3(0, 0, -0.04), _mat(Color(0.85, 0.12, 0.1), 0.5))
			_b(r, Vector3(0.07, 0.003, 0.05), Vector3(0, 0.026, -0.07), _mat(Color(0.1, 0.12, 0.1), 0.3))
			_c(r, 0.018, 0.006, Vector3(0, 0.026, 0.0), _mat(Color(1.0, 0.8, 0.1), 0.4), Vector3.ZERO, 16)
		"splint_kit":
			_b(r, Vector3(0.09, 0.05, 0.14), Vector3(0, 0, -0.04), blue)
			_c(r, 0.004, 0.2, Vector3(0.0, 0.0, -0.17), steel, Vector3(90, 0, 0), 6)
			_b(r, Vector3(0.05, 0.012, 0.012), Vector3(0, 0, -0.26), dark)
		"rehab_band":
			MeshKit.add(r, MeshKit.torus(0.05, 0.065, 18), _mat(Color(0.85, 0.5, 0.1), 0.8), Vector3(0, 0, -0.05), Vector3(90, 0, 0))
			pass
		_:
			_b(r, Vector3(0.05, 0.05, 0.05), Vector3.ZERO, white)
	var mk := Marker3D.new()
	mk.name = "tip"
	mk.position = Vector3(0, 0, -0.12)
	r.add_child(mk)
	return r
