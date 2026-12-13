class_name PropModels
extends RefCounted
## Procedural models for the 0.6.0 props and hand tools. Every model is centred on its
## physics body (origin = centre of the collision shape) and matches the item's size.

static func build(id: String, size: Vector3) -> Node3D:
	var root := Node3D.new()
	match id:
		"traffic_cone": _cone(root, size)
		"fire_extinguisher": _extinguisher(root, size)
		"jerry_can": _jerry(root, size)
		"tyre": _tyre(root, size)
		"toolbox": _toolbox(root, size)
		"bucket": _bucket(root, size)
		"cardboard_box": _cardboard(root, size)
		"office_chair": _office_chair(root, size)
		"stool": _stool(root, size)
		"monitor": _monitor(root, size)
		"sandbag": _sandbag(root, size)
		"barricade": _barricade(root, size)
		"wheelie_bin": _bin(root, size)
		"anvil": _anvil(root, size)
		"dumbbell": _dumbbell(root, size)
		"kettlebell": _kettlebell(root, size)
		"bowling_ball": _bowling(root, size)
		"brick": _brick(root, size)
		"car_wreck": _car_wreck(root, size)
		"dumpster": _dumpster(root, size)
		"shipping_container": _container(root, size)
		"vending_machine": _vending(root, size)
		"park_bench": _bench(root, size)
		"generator": _generator(root, size)
		"shopping_cart": _cart(root, size)
		_:
			MeshKit.add(root, MeshKit.box(size), Mats.m("polymer"))
	return root

static func _b(p: Node3D, s: Vector3, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return MeshKit.add(p, MeshKit.box(s), mat, pos, rot)

static func _c(p: Node3D, rt: float, rb: float, h: float, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, seg: int = 20) -> MeshInstance3D:
	return MeshKit.add(p, MeshKit.cyl(rt, rb, h, seg), mat, pos, rot)

# ------------------------------------------------------------------ props

static func _cone(r: Node3D, s: Vector3) -> void:
	var h := s.y
	var orange := Mats.paint(Color(0.95, 0.32, 0.05), 0.45, 0.0)
	var white := Mats.paint(Color(0.92, 0.92, 0.9), 0.45, 0.0)
	_b(r, Vector3(s.x, h * 0.05, s.x), orange, Vector3(0, -h * 0.5 + h * 0.025, 0))
	_c(r, h * 0.018 + 0.015, s.x * 0.45, h * 0.92, orange, Vector3(0, h * 0.0 + h * 0.025, 0), Vector3.ZERO, 20)
	_c(r, 0.052, 0.075, h * 0.2, white, Vector3(0, h * 0.04, 0), Vector3.ZERO, 20)

static func _extinguisher(r: Node3D, s: Vector3) -> void:
	var red := Mats.paint(Color(0.78, 0.06, 0.05), 0.35, 0.5)
	var h := s.y
	var rad := s.x * 0.5
	_c(r, rad, rad, h * 0.72, red, Vector3(0, -h * 0.1, 0))
	MeshKit.add(r, MeshKit.sphere(rad, 14, 6), red, Vector3(0, h * 0.26, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
	_c(r, rad * 0.45, rad * 0.55, h * 0.08, Mats.m("steel"), Vector3(0, h * 0.4, 0))
	_b(r, Vector3(0.06, 0.012, 0.03), Mats.m("gunmetal"), Vector3(0.025, h * 0.44, 0))
	_b(r, Vector3(0.05, 0.012, 0.025), Mats.m("gunmetal"), Vector3(-0.02, h * 0.425, 0), Vector3(0, 0, 12))
	_b(r, Vector3(rad * 1.6, h * 0.16, 0.004), Mats.m("plastic_white"), Vector3(0, -h * 0.12, rad + 0.001))
	_c(r, 0.008, 0.008, 0.18, Mats.m("rubber"), Vector3(-rad * 0.9, h * 0.27, 0.0), Vector3(0, 0, 60), 8)
	var gauge := MeshKit.add(r, MeshKit.cyl(0.016, 0.016, 0.008, 12), Mats.m("plastic_white"), Vector3(0, h * 0.33, rad * 0.9), Vector3(90, 0, 0))
	gauge.name = "gauge"

static func _jerry(r: Node3D, s: Vector3) -> void:
	var m := Mats.paint(Color(0.75, 0.12, 0.08), 0.5, 0.1)
	_b(r, s, m)
	for i in 3:
		_b(r, Vector3(s.x * 0.9, 0.012, s.z + 0.006), m, Vector3(0, -s.y * 0.3 + i * s.y * 0.3, 0))
	_b(r, Vector3(s.x * 0.5, 0.04, s.z * 0.8), m, Vector3(-s.x * 0.1, s.y * 0.5 + 0.015, 0))
	_c(r, 0.02, 0.02, 0.04, Mats.paint(Color(0.1, 0.1, 0.1), 0.5, 0.0), Vector3(s.x * 0.32, s.y * 0.5 + 0.02, 0), Vector3.ZERO, 10)

static func _tyre(r: Node3D, s: Vector3) -> void:
	var rub := Mats.m("rubber")
	var rad := s.x * 0.5
	var tw := s.y
	MeshKit.add(r, MeshKit.torus(rad - tw * 0.55, rad, 28), rub, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.9, 1))
	_c(r, rad - tw * 0.55, rad - tw * 0.55, tw * 0.9, rub, Vector3.ZERO, Vector3.ZERO, 28)
	_c(r, rad * 0.6, rad * 0.6, tw * 0.5, Mats.paint(Color(0.55, 0.57, 0.6), 0.35, 0.9), Vector3(0, tw * 0.15, 0), Vector3.ZERO, 20)
	for i in 5:
		var a := TAU * i / 5.0
		_c(r, 0.012, 0.012, 0.01, Mats.m("steel"), Vector3(cos(a) * rad * 0.28, tw * 0.42, sin(a) * rad * 0.28), Vector3.ZERO, 8)

static func _toolbox(r: Node3D, s: Vector3) -> void:
	var red := Mats.paint(Color(0.7, 0.08, 0.06), 0.4, 0.5)
	_b(r, Vector3(s.x, s.y * 0.7, s.z), red, Vector3(0, -s.y * 0.15, 0))
	_b(r, Vector3(s.x * 0.98, s.y * 0.3, s.z * 0.98), red, Vector3(0, s.y * 0.35, 0))
	_b(r, Vector3(s.x * 0.5, 0.012, 0.012), Mats.m("steel"), Vector3(0, s.y * 0.5 + 0.02, 0))
	_b(r, Vector3(0.012, 0.03, 0.012), Mats.m("steel"), Vector3(-s.x * 0.25, s.y * 0.5 + 0.01, 0))
	_b(r, Vector3(0.012, 0.03, 0.012), Mats.m("steel"), Vector3(s.x * 0.25, s.y * 0.5 + 0.01, 0))
	_b(r, Vector3(0.035, 0.03, 0.006), Mats.m("steel"), Vector3(0, s.y * 0.15, s.z * 0.5 + 0.003))

static func _bucket(r: Node3D, s: Vector3) -> void:
	var m := Mats.paint(Color(0.15, 0.4, 0.8), 0.5, 0.0)
	_c(r, s.x * 0.5, s.x * 0.4, s.y, m, Vector3.ZERO, Vector3.ZERO, 22)
	MeshKit.add(r, MeshKit.torus(s.x * 0.48, s.x * 0.52, 22), m, Vector3(0, s.y * 0.5, 0))
	MeshKit.add(r, MeshKit.torus(s.x * 0.45, s.x * 0.5, 22), m, Vector3(0, -s.y * 0.1, 0)).scale = Vector3(1, 0.5, 1)
	MeshKit.add(r, MeshKit.torus(s.x * 0.5 - 0.004, s.x * 0.5, 18), Mats.m("steel"), Vector3(0, s.y * 0.5 + 0.0, 0), Vector3(0, 0, 90)).scale = Vector3(1, 1, 0.2)

static func _cardboard(r: Node3D, s: Vector3) -> void:
	var card := Mats.paint(Color(0.62, 0.46, 0.26), 0.95, 0.0)
	_b(r, s, card)
	_b(r, Vector3(s.x * 0.12, s.y + 0.004, s.z + 0.004), Mats.paint(Color(0.72, 0.62, 0.42), 0.9, 0.0), Vector3(0, 0, 0))
	_b(r, Vector3(s.x + 0.004, 0.006, s.z * 0.22), Mats.paint(Color(0.72, 0.62, 0.42), 0.9, 0.0), Vector3(0, s.y * 0.5 + 0.001, 0))
	_b(r, Vector3(0.12, 0.06, 0.002), Mats.m("plastic_white"), Vector3(s.x * 0.22, s.y * 0.05, s.z * 0.5 + 0.001))

static func _office_chair(r: Node3D, s: Vector3) -> void:
	var black := Mats.paint(Color(0.07, 0.07, 0.08), 0.8, 0.0)
	var steel := Mats.m("steel")
	var seat_y := -s.y * 0.02
	_b(r, Vector3(s.x * 0.78, 0.08, s.z * 0.78), black, Vector3(0, seat_y, 0))
	_b(r, Vector3(s.x * 0.72, 0.5, 0.07), black, Vector3(0, seat_y + 0.3, s.z * 0.38), Vector3(-6, 0, 0))
	_b(r, Vector3(s.x * 0.5, 0.1, 0.05), black, Vector3(0, seat_y + 0.6, s.z * 0.4), Vector3(-6, 0, 0))
	_c(r, 0.025, 0.025, 0.3, steel, Vector3(0, seat_y - 0.19, 0), Vector3.ZERO, 10)
	for sx in [-1.0, 1.0]:
		_b(r, Vector3(0.035, 0.03, 0.22), black, Vector3(sx * s.x * 0.4, seat_y + 0.16, 0.02))
		_b(r, Vector3(0.035, 0.18, 0.035), black, Vector3(sx * s.x * 0.4, seat_y + 0.07, 0.1))
	for i in 5:
		var a := TAU * i / 5.0
		var arm := _b(r, Vector3(0.04, 0.03, s.x * 0.5), black, Vector3(sin(a) * s.x * 0.25, -s.y * 0.5 + 0.07, cos(a) * s.x * 0.25))
		arm.rotation.y = a
		_c(r, 0.025, 0.025, 0.03, black, Vector3(sin(a) * s.x * 0.5, -s.y * 0.5 + 0.025, cos(a) * s.x * 0.5), Vector3(90, 0, 0), 8)

static func _stool(r: Node3D, s: Vector3) -> void:
	var wood := Mats.m("wood_light")
	var rad := s.x * 0.5
	_c(r, rad, rad, 0.04, wood, Vector3(0, s.y * 0.5 - 0.02, 0), Vector3.ZERO, 22)
	for i in 3:
		var a := TAU * i / 3.0 + 0.3
		var leg := _c(r, 0.016, 0.012, s.y, wood, Vector3(sin(a) * rad * 0.62, 0, cos(a) * rad * 0.62), Vector3.ZERO, 8)
		leg.rotation = Vector3(cos(a) * 0.1, 0, -sin(a) * 0.1)
	MeshKit.add(r, MeshKit.torus(rad * 0.5, rad * 0.55, 18), wood, Vector3(0, -s.y * 0.2, 0))

static func _monitor(r: Node3D, s: Vector3) -> void:
	var plastic := Mats.paint(Color(0.1, 0.1, 0.11), 0.5, 0.1)
	var sy := s.y
	_b(r, Vector3(s.x, sy * 0.68, 0.035), plastic, Vector3(0, sy * 0.16, 0.0))
	var scr := Mats.paint(Color(0.02, 0.03, 0.05), 0.08, 0.3)
	_b(r, Vector3(s.x * 0.94, sy * 0.6, 0.004), scr, Vector3(0, sy * 0.16, -0.018))
	_b(r, Vector3(0.05, sy * 0.28, 0.03), plastic, Vector3(0, -sy * 0.2, 0.01))
	_b(r, Vector3(s.x * 0.38, 0.018, s.z * 0.7), plastic, Vector3(0, -sy * 0.5 + 0.009, 0.0))
	MeshKit.add(r, MeshKit.sphere(0.004, 6, 3), Mats.emissive(Color(0.2, 1.0, 0.3), 2.0), Vector3(s.x * 0.4, -sy * 0.14, -0.019))

static func _sandbag(r: Node3D, s: Vector3) -> void:
	var cloth := Mats.fabric(Color(0.62, 0.55, 0.38))
	MeshKit.add(r, MeshKit.sphere(0.5, 14, 8), cloth, Vector3.ZERO, Vector3.ZERO, Vector3(s.x, s.y * 1.1, s.z))
	var tie := Mats.fabric(Color(0.45, 0.4, 0.28))
	_b(r, Vector3(s.x * 0.6, 0.012, 0.006), tie, Vector3(0, s.y * 0.3, s.z * 0.5 - 0.01))
	_c(r, 0.018, 0.03, 0.06, tie, Vector3(s.x * 0.5, s.y * 0.05, 0), Vector3(0, 0, 90), 8)
	_c(r, 0.018, 0.03, 0.06, tie, Vector3(-s.x * 0.5, s.y * 0.05, 0), Vector3(0, 0, -90), 8)

static func _barricade(r: Node3D, s: Vector3) -> void:
	var steel := Mats.paint(Color(0.9, 0.9, 0.88), 0.45, 0.5)
	var red := Mats.paint(Color(0.85, 0.1, 0.08), 0.45, 0.2)
	for sx in [-1.0, 1.0]:
		_b(r, Vector3(0.05, s.y, 0.06), steel, Vector3(sx * s.x * 0.45, 0, 0))
		_b(r, Vector3(0.05, 0.05, s.z), steel, Vector3(sx * s.x * 0.45, -s.y * 0.5 + 0.025, 0))
		var foot := _b(r, Vector3(0.05, 0.05, s.z * 0.9), steel, Vector3(sx * s.x * 0.45, -s.y * 0.5 + 0.025, 0))
		foot.rotation.y = 0.0
	for i in 3:
		var y := s.y * 0.35 - i * s.y * 0.26
		_b(r, Vector3(s.x * 0.94, s.y * 0.2, 0.025), steel, Vector3(0, y, 0))
		for k in 7:
			var st := _b(r, Vector3(s.x * 0.06, s.y * 0.2 + 0.002, 0.03), red, Vector3(-s.x * 0.4 + k * s.x * 0.135, y, 0))
			st.rotation_degrees = Vector3(0, 0, 40)

static func _bin(r: Node3D, s: Vector3) -> void:
	var green := Mats.paint(Color(0.08, 0.3, 0.14), 0.55, 0.0)
	var dark := Mats.paint(Color(0.06, 0.2, 0.1), 0.6, 0.0)
	_b(r, Vector3(s.x, s.y * 0.86, s.z), green, Vector3(0, -s.y * 0.07, 0))
	_b(r, Vector3(s.x * 1.04, s.y * 0.1, s.z * 1.04), dark, Vector3(0, s.y * 0.43, 0))
	_b(r, Vector3(s.x * 0.8, 0.03, 0.04), dark, Vector3(0, s.y * 0.5 + 0.015, -s.z * 0.2))
	for sx in [-1.0, 1.0]:
		_c(r, 0.07, 0.07, 0.05, Mats.m("rubber"), Vector3(sx * s.x * 0.42, -s.y * 0.5 + 0.07, s.z * 0.38), Vector3(0, 0, 90), 12)
	_b(r, Vector3(s.x * 0.3, 0.1, 0.004), Mats.m("plastic_white"), Vector3(0, s.y * 0.1, s.z * 0.5 + 0.002))

static func _anvil(r: Node3D, s: Vector3) -> void:
	var iron := Mats.paint(Color(0.16, 0.16, 0.18), 0.45, 0.9)
	_b(r, Vector3(s.x * 0.55, s.y * 0.3, s.z * 0.9), iron, Vector3(0, -s.y * 0.35, 0))
	_b(r, Vector3(s.x * 0.35, s.y * 0.35, s.z * 0.6), iron, Vector3(0, -s.y * 0.05, 0))
	_b(r, Vector3(s.x * 0.9, s.y * 0.3, s.z), iron, Vector3(-s.x * 0.05, s.y * 0.33, 0))
	var horn := _c(r, 0.0, s.z * 0.5, s.x * 0.3, iron, Vector3(s.x * 0.5 + 0.05, s.y * 0.33, 0), Vector3(0, 0, -90), 14)
	horn.rotation_degrees = Vector3(0, 0, 90)
	_b(r, Vector3(s.x * 0.2, 0.01, s.z * 0.2), Mats.m("steel"), Vector3(-s.x * 0.33, s.y * 0.485, 0))

static func _dumbbell(r: Node3D, s: Vector3) -> void:
	var iron := Mats.paint(Color(0.1, 0.1, 0.11), 0.5, 0.8)
	_c(r, 0.015, 0.015, s.x * 0.75, Mats.m("steel"), Vector3.ZERO, Vector3(0, 0, 90), 12)
	for sx in [-1.0, 1.0]:
		_c(r, s.y * 0.5, s.y * 0.5, s.x * 0.12, iron, Vector3(sx * s.x * 0.34, 0, 0), Vector3(0, 0, 90), 6)
		_c(r, s.y * 0.38, s.y * 0.38, s.x * 0.08, iron, Vector3(sx * s.x * 0.44, 0, 0), Vector3(0, 0, 90), 6)

static func _kettlebell(r: Node3D, s: Vector3) -> void:
	var iron := Mats.paint(Color(0.05, 0.05, 0.06), 0.45, 0.85)
	MeshKit.add(r, MeshKit.sphere(0.5, 18, 10), iron, Vector3(0, -s.y * 0.15, 0), Vector3.ZERO, Vector3(s.x * 0.95, s.y * 0.62, s.x * 0.95))
	MeshKit.add(r, MeshKit.torus(s.x * 0.28, s.x * 0.36, 16), iron, Vector3(0, s.y * 0.28, 0), Vector3(90, 0, 0), Vector3(1.0, 1.0, 1.4))
	_c(r, s.x * 0.34, s.x * 0.4, s.y * 0.06, iron, Vector3(0, -s.y * 0.47, 0), Vector3.ZERO, 18)
	MeshKit.add(r, MeshKit.torus(s.x * 0.2, s.x * 0.24, 14), Mats.paint(Color(0.55, 0.1, 0.08), 0.5, 0.2), Vector3(0, -s.y * 0.12, s.x * 0.3), Vector3(90, 0, 0), Vector3(1, 0.3, 1))

static func _bowling(r: Node3D, s: Vector3) -> void:
	var m := Mats.paint(Color(0.05, 0.12, 0.45), 0.1, 0.2)
	MeshKit.add(r, MeshKit.sphere(s.x * 0.5, 20, 12), m)
	for p in [Vector3(0.0, 0.46, 0.3), Vector3(-0.1, 0.4, 0.45), Vector3(0.1, 0.4, 0.45)]:
		var d: Vector3 = (p as Vector3).normalized()
		var hole := MeshKit.add(r, MeshKit.cyl(s.x * 0.07, s.x * 0.07, s.x * 0.12, 8), Mats.m("eye_dark"), d * s.x * 0.5)
		hole.look_at_from_position(d * s.x * 0.5, Vector3.ZERO, Vector3.UP)
		hole.rotate_object_local(Vector3.RIGHT, deg_to_rad(90))

static func _brick(r: Node3D, s: Vector3) -> void:
	var m := Mats.paint(Color(0.55, 0.22, 0.14), 0.95, 0.0)
	_b(r, s, m)
	for i in 2:
		_b(r, Vector3(s.x * 0.5, 0.004, s.z * 0.5), Mats.paint(Color(0.45, 0.17, 0.1), 0.98, 0.0), Vector3((i - 0.5) * s.x * 0.5, s.y * 0.5 + 0.0005, 0))

# ------------------------------------------------------------------ hand tools (melee, grip at origin, head along -Z)

# ------------------------------------------------------------------ large props (0.8.0)

static func _car_wreck(r: Node3D, s: Vector3) -> void:
	var paint := Mats.paint(Color(0.45, 0.1, 0.08), 0.5, 0.55)
	var rust := Mats.paint(Color(0.3, 0.17, 0.1), 0.85, 0.5)
	var glass := Mats.paint(Color(0.12, 0.16, 0.18), 0.1, 0.0)
	var rubber := Mats.m("rubber")
	var bt := -s.y * 0.5
	_b(r, Vector3(s.x, s.y * 0.34, s.z * 0.96), paint, Vector3(0, bt + s.y * 0.38, 0))              # body
	_b(r, Vector3(s.x * 0.5, s.y * 0.28, s.z * 0.86), paint, Vector3(-s.x * 0.04, bt + s.y * 0.7, 0))  # cabin
	_b(r, Vector3(s.x * 0.5 + 0.01, s.y * 0.18, s.z * 0.88), glass, Vector3(-s.x * 0.04, bt + s.y * 0.7, 0))
	_b(r, Vector3(s.x * 0.28, 0.05, s.z * 0.9), rust, Vector3(s.x * 0.34, bt + s.y * 0.57, 0), Vector3(0, 0, -6))  # crumpled bonnet
	_b(r, Vector3(s.x * 0.1, s.y * 0.3, s.z * 0.8), rust, Vector3(s.x * 0.5, bt + s.y * 0.4, 0))     # smashed front
	_b(r, Vector3(0.06, s.y * 0.1, s.z * 0.85), Mats.m("steel"), Vector3(-s.x * 0.5, bt + s.y * 0.25, 0))  # bumper
	for sx in [-0.31, 0.33]:
		for sz in [-1.0, 1.0]:
			_c(r, s.y * 0.2, s.y * 0.2, 0.22, rubber, Vector3(s.x * sx, bt + s.y * 0.2, sz * s.z * 0.46), Vector3(90, 0, 0), 14)
			_c(r, s.y * 0.1, s.y * 0.1, 0.23, Mats.m("steel"), Vector3(s.x * sx, bt + s.y * 0.2, sz * s.z * 0.46), Vector3(90, 0, 0), 10)
	for sz in [-1.0, 1.0]:
		_b(r, Vector3(0.18, 0.1, 0.02), Mats.emissive(Color(0.6, 0.05, 0.03), 0.3), Vector3(-s.x * 0.5, bt + s.y * 0.45, sz * s.z * 0.35))
		_b(r, Vector3(s.x * 0.04, s.y * 0.18, 0.2), Mats.m("steel"), Vector3(s.x * 0.5, bt + s.y * 0.5, sz * s.z * 0.3), Vector3(0, 0, 10))
	_b(r, Vector3(s.x * 0.22, 0.01, s.z * 0.5), rust, Vector3(-s.x * 0.2, bt + s.y * 0.88 + 0.01, 0))    # rusted roof patch

static func _dumpster(r: Node3D, s: Vector3) -> void:
	var green := Mats.paint(Color(0.1, 0.32, 0.18), 0.6, 0.45)
	var dark := Mats.paint(Color(0.05, 0.15, 0.09), 0.7, 0.4)
	_b(r, Vector3(s.x, s.y * 0.72, s.z), green, Vector3(0, -s.y * 0.12, 0))
	_b(r, Vector3(s.x * 1.02, s.y * 0.06, s.z * 1.05), dark, Vector3(0, s.y * 0.26, 0))
	for sx in [-1.0, 1.0]:
		_b(r, Vector3(s.x * 0.48, s.y * 0.05, s.z * 0.5), dark, Vector3(sx * s.x * 0.25, s.y * 0.32, -s.z * 0.2), Vector3(-14, 0, 0))   # lid halves
	for k in 5:
		_b(r, Vector3(0.025, s.y * 0.62, 0.012), dark, Vector3(-s.x * 0.4 + k * s.x * 0.2, -s.y * 0.12, s.z * 0.5 + 0.006))   # ribs
	for sx in [-1.0, 1.0]:
		_c(r, 0.07, 0.07, 0.05, Mats.m("rubber"), Vector3(sx * s.x * 0.4, -s.y * 0.5 + 0.07, s.z * 0.4), Vector3(0, 0, 90), 12)
		_b(r, Vector3(0.08, s.y * 0.1, s.z * 0.85), Mats.m("steel"), Vector3(sx * s.x * 0.5, -s.y * 0.5 + 0.1, 0))
	_b(r, Vector3(s.x * 0.2, s.y * 0.1, 0.004), Mats.m("plastic_white"), Vector3(s.x * 0.2, s.y * 0.08, s.z * 0.5 + 0.003))

static func _container(r: Node3D, s: Vector3) -> void:
	var blue := Mats.paint(Color(0.12, 0.28, 0.5), 0.6, 0.55)
	var dark := Mats.paint(Color(0.08, 0.17, 0.3), 0.7, 0.55)
	_b(r, s * Vector3(1.0, 0.94, 0.98), blue, Vector3(0, 0, 0))
	for k in 24:
		_b(r, Vector3(0.05, s.y * 0.86, 0.045), dark, Vector3(-s.x * 0.48 + k * s.x * 0.0417, 0, s.z * 0.49), Vector3.ZERO)       # corrugation, both long sides
		_b(r, Vector3(0.05, s.y * 0.86, 0.045), dark, Vector3(-s.x * 0.48 + k * s.x * 0.0417, 0, -s.z * 0.49), Vector3.ZERO)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			_b(r, Vector3(0.16, 0.16, s.z), Mats.m("steel"), Vector3(sx * (s.x * 0.5 - 0.08), sy * (s.y * 0.5 - 0.08), 0))      # corner castings
	for sy in [-1.0, 1.0]:
		_b(r, Vector3(s.x, 0.1, 0.1), dark, Vector3(0, sy * (s.y * 0.5 - 0.05), s.z * 0.5 - 0.05))
		_b(r, Vector3(s.x, 0.1, 0.1), dark, Vector3(0, sy * (s.y * 0.5 - 0.05), -s.z * 0.5 + 0.05))
	for sx in [-1.0, 1.0]:                                                       # double doors on one end
		_b(r, Vector3(0.03, s.y * 0.86, s.z * 0.47), blue, Vector3(s.x * 0.5 + 0.015, 0, sx * s.z * 0.235))
		for k in 2:
			_b(r, Vector3(0.05, s.y * 0.8, 0.025), Mats.m("steel"), Vector3(s.x * 0.5 + 0.04, 0, sx * s.z * (0.12 + k * 0.16)))
	_b(r, Vector3(0.9, 0.3, 0.004), Mats.m("plastic_white"), Vector3(-s.x * 0.28, s.y * 0.15, s.z * 0.5 + 0.004))

static func _vending(r: Node3D, s: Vector3) -> void:
	var red := Mats.paint(Color(0.75, 0.08, 0.06), 0.35, 0.3)
	var dark := Mats.paint(Color(0.07, 0.07, 0.08), 0.4, 0.3)
	_b(r, s, red)
	_b(r, Vector3(s.x * 0.72, s.y * 0.58, 0.02), Mats.paint(Color(0.1, 0.14, 0.17), 0.1, 0.0), Vector3(-s.x * 0.08, s.y * 0.1, s.z * 0.5 + 0.01))  # glass
	for row in 4:
		for col in 3:
			var hue := Color.from_hsv(randf(), 0.7, 0.9)
			_b(r, Vector3(s.x * 0.16, s.y * 0.06, 0.03), Mats.paint(hue, 0.4, 0.0), Vector3(-s.x * 0.28 + col * s.x * 0.2, s.y * 0.28 - row * s.y * 0.14, s.z * 0.5 - 0.1))
	_b(r, Vector3(s.x * 0.2, s.y * 0.38, 0.03), dark, Vector3(s.x * 0.37, s.y * 0.15, s.z * 0.5 + 0.015))                       # keypad panel
	_b(r, Vector3(s.x * 0.12, 0.04, 0.02), Mats.emissive(Color(0.3, 1.0, 0.4), 1.2), Vector3(s.x * 0.37, s.y * 0.3, s.z * 0.5 + 0.03))
	_b(r, Vector3(s.x * 0.7, s.y * 0.1, 0.05), dark, Vector3(0, -s.y * 0.36, s.z * 0.5 + 0.02))                                  # collection flap
	_b(r, Vector3(s.x * 0.9, s.y * 0.06, 0.03), Mats.emissive(Color(1, 1, 1), 1.0), Vector3(0, s.y * 0.44, s.z * 0.5 + 0.02))

static func _bench(r: Node3D, s: Vector3) -> void:
	var wood := Mats.m("wood_light")
	var iron := Mats.paint(Color(0.1, 0.1, 0.11), 0.5, 0.85)
	for k in 4:
		_b(r, Vector3(s.x, 0.03, 0.09), wood, Vector3(0, -s.y * 0.1, -s.z * 0.45 + k * 0.1 + s.z * 0.25))
	for k in 3:
		_b(r, Vector3(s.x, 0.09, 0.025), wood, Vector3(0, s.y * 0.18 + k * 0.13, -s.z * 0.46), Vector3(-12, 0, 0))
	for sx in [-1.0, 1.0]:
		_b(r, Vector3(0.04, s.y * 0.55, 0.04), iron, Vector3(sx * s.x * 0.44, -s.y * 0.22, s.z * 0.3))
		_b(r, Vector3(0.04, s.y * 0.55, 0.04), iron, Vector3(sx * s.x * 0.44, -s.y * 0.22, -s.z * 0.2))
		_b(r, Vector3(0.04, s.y * 0.8, 0.04), iron, Vector3(sx * s.x * 0.44, s.y * 0.05, -s.z * 0.46), Vector3(-12, 0, 0))
		_b(r, Vector3(0.04, 0.04, s.z * 0.8), iron, Vector3(sx * s.x * 0.44, -s.y * 0.1 - 0.03, 0.05))

static func _generator(r: Node3D, s: Vector3) -> void:
	var yellow := Mats.paint(Color(0.9, 0.7, 0.05), 0.45, 0.3)
	var dark := Mats.paint(Color(0.1, 0.1, 0.11), 0.5, 0.6)
	_b(r, Vector3(s.x * 0.96, s.y * 0.1, s.z * 0.9), dark, Vector3(0, -s.y * 0.45, 0))
	for sx in [-1.0, 1.0]:                                                       # roll cage
		for sz in [-1.0, 1.0]:
			_c(r, 0.016, 0.016, s.y * 0.92, dark, Vector3(sx * s.x * 0.48, 0, sz * s.z * 0.46), Vector3.ZERO, 8)
		_c(r, 0.016, 0.016, s.z * 0.92, dark, Vector3(sx * s.x * 0.48, s.y * 0.46, 0), Vector3(90, 0, 0), 8)
	_b(r, Vector3(s.x * 0.64, s.y * 0.7, s.z * 0.8), yellow, Vector3(-s.x * 0.12, -s.y * 0.02, 0))
	_c(r, 0.09, 0.09, s.z * 0.5, dark, Vector3(s.x * 0.3, s.y * 0.0, 0), Vector3(90, 0, 0), 12)
	_b(r, Vector3(0.14, 0.1, 0.02), Mats.m("plastic_white"), Vector3(-s.x * 0.2, s.y * 0.18, s.z * 0.4 + 0.01))
	_c(r, 0.04, 0.04, 0.03, Mats.m("steel"), Vector3(-s.x * 0.12, s.y * 0.36, 0.0), Vector3.ZERO, 10)
	for k in 3:
		_c(r, 0.02, 0.02, 0.01, Mats.m("rubber"), Vector3(s.x * 0.0 + k * 0.07, -s.y * 0.1, s.z * 0.4 + 0.01), Vector3(90, 0, 0), 8)

static func _cart(r: Node3D, s: Vector3) -> void:
	var steel := Mats.m("steel")
	var red := Mats.paint(Color(0.75, 0.1, 0.08), 0.5, 0.2)
	_b(r, Vector3(s.x, 0.015, s.z * 0.8), steel, Vector3(0, -s.y * 0.2, s.z * 0.04))
	for k in 6:
		_b(r, Vector3(s.x, 0.01, 0.01), steel, Vector3(0, -s.y * 0.2 + k * 0.07 + 0.03, s.z * 0.44))
		_b(r, Vector3(s.x, 0.01, 0.01), steel, Vector3(0, -s.y * 0.2 + k * 0.07 + 0.03, -s.z * 0.36))
	for sx in [-1.0, 1.0]:
		for k in 5:
			_b(r, Vector3(0.01, 0.01, s.z * 0.8), steel, Vector3(sx * s.x * 0.5, -s.y * 0.2 + 0.05 + k * 0.08, s.z * 0.04))
		_b(r, Vector3(0.015, 0.015, s.z * 0.8), steel, Vector3(sx * s.x * 0.5, s.y * 0.2, s.z * 0.04))
		_b(r, Vector3(0.015, s.y * 0.25, 0.015), steel, Vector3(sx * s.x * 0.5, s.y * 0.35, -s.z * 0.4))
		for sz in [-1.0, 1.0]:
			_c(r, 0.035, 0.035, 0.02, Mats.m("rubber"), Vector3(sx * s.x * 0.4, -s.y * 0.46, sz * s.z * 0.36), Vector3(0, 0, 90), 10)
	_b(r, Vector3(s.x, 0.03, 0.03), red, Vector3(0, s.y * 0.48, -s.z * 0.4))

static func hammer() -> Node3D:
	var root := Node3D.new()
	root.name = "hammer"
	var wood := Mats.m("wood_bat")
	MeshKit.add(root, MeshKit.cyl(0.015, 0.013, 0.34, 10), wood, Vector3(0, 0, -0.1), Vector3(90, 0, 0))
	_b(root, Vector3(0.03, 0.03, 0.02), Mats.m("rubber"), Vector3(0, 0, 0.07))
	_b(root, Vector3(0.034, 0.04, 0.12), Mats.m("steel"), Vector3(0, 0.0, -0.27))
	_b(root, Vector3(0.034, 0.034, 0.045), Mats.m("gunmetal"), Vector3(0, 0, -0.205))
	_b(root, Vector3(0.012, 0.03, 0.07), Mats.m("steel"), Vector3(0, -0.005, -0.34), Vector3(0, 0, 0))
	Models._marker(root, "tip", Vector3(0, 0, -0.3))
	return root

static func wrench() -> Node3D:
	var root := Node3D.new()
	root.name = "wrench"
	var steel := Mats.m("steel")
	_b(root, Vector3(0.016, 0.012, 0.3), steel, Vector3(0, 0, -0.08))
	MeshKit.add(root, MeshKit.torus(0.014, 0.026, 6), steel, Vector3(0, 0, -0.245), Vector3(90, 0, 0)).scale = Vector3(1, 1.4, 1)
	_b(root, Vector3(0.012, 0.012, 0.035), Mats.m("blade"), Vector3(0.018, 0, -0.268))
	MeshKit.add(root, MeshKit.torus(0.012, 0.02, 6), steel, Vector3(0, 0, 0.075), Vector3(90, 0, 0))
	Models._marker(root, "tip", Vector3(0, 0, -0.27))
	return root

static func pipe() -> Node3D:
	var root := Node3D.new()
	root.name = "pipe"
	var iron := Mats.paint(Color(0.35, 0.34, 0.33), 0.55, 0.85)
	MeshKit.add(root, MeshKit.cyl(0.0165, 0.0165, 0.72, 12), iron, Vector3(0, 0, -0.26), Vector3(90, 0, 0))
	MeshKit.add(root, MeshKit.torus(0.0165, 0.0225, 12), iron, Vector3(0, 0, -0.62), Vector3(90, 0, 0))
	MeshKit.add(root, MeshKit.torus(0.0165, 0.0225, 12), iron, Vector3(0, 0, 0.1), Vector3(90, 0, 0))
	MeshKit.add(root, MeshKit.cyl(0.0185, 0.0185, 0.2, 12), Mats.m("rubber"), Vector3(0, 0, 0.0), Vector3(90, 0, 0))
	Models._marker(root, "tip", Vector3(0, 0, -0.62))
	return root
