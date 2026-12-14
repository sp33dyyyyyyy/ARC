class_name MapStreet
extends RefCounted
## Harbour Street: a second area, reached through a transit gate in the plaza. A 20 m street
## with a two-storey clinic (interior stairs, ward, beds), a warehouse with a mezzanine,
## an apartment block with an outside stairway, barriers, wrecks and parked cars to use as
## cover, and lamp posts. Everything sits at z -125 to -215, north of the plaza.

const X0 := -45.0
const X1 := 45.0
const Z0 := -215.0     # north end
const Z1 := -125.0     # south end (the gate side)
const GATE_POS := Vector3(0.0, 0.0, -128.0)
const ARRIVE := Vector3(0.0, 0.15, -132.0)

static func build(b: MapBuilder, f: Facility) -> void:
	b.zone = "street"
	_ground(b, f)
	_clinic(b, f)
	_warehouse(b, f)
	_apartments(b, f)
	_cover(b, f)
	_lights(b, f)
	_gates(f)

static func _ground(b: MapBuilder, f: Facility) -> void:
	b.slab(X0, Z0, X1, Z1, 0.0, 0.6, "asphalt", [], {"surface": "asphalt", "dirt": 0.3})
	# kerbs and pavements both sides
	for z in [-188.5, -151.5]:
		b.box(Vector3(0, 0.07, z), Vector3(90.0, 0.14, 0.3), "wall_dark", {"dirt": 0.2})
	b.slab(X0, -190.0, X1, -188.5, 0.14, 0.14, "paving", [], {"surface": "concrete"})
	b.slab(X0, -151.5, X1, -150.0, 0.14, 0.14, "paving", [], {"surface": "concrete"})
	# centre line dashes
	for i in 18:
		b.box(Vector3(-42.0 + i * 5.0, 0.006, -170.0), Vector3(2.4, 0.012, 0.18), "wall_dark", {"collide": false, "dirt": 0.0, "tint": 0.0})
	# perimeter
	b.wall(true, Z0, X0, X1, 0.0, 7.0, 1.0, "wall_board", [], {"dirt": 0.7})
	b.wall(true, Z1, X0, X1, 0.0, 7.0, 1.0, "wall_board", [], {"dirt": 0.7})
	b.wall(false, X0, Z0, Z1, 0.0, 7.0, 1.0, "wall_board", [], {"dirt": 0.7})
	b.wall(false, X1, Z0, Z1, 0.0, 7.0, 1.0, "wall_board", [], {"dirt": 0.7})
	f.sign_text("HARBOUR STREET", Vector3(0, 5.6, Z1 - 0.6), 0.0, 90, Color(0.9, 0.85, 0.5))

## Two-storey clinic: x -42..-14, z -210..-190. Door on the street side, stairs inside, a ward below.
static func _clinic(b: MapBuilder, f: Facility) -> void:
	var x0 := -42.0
	var x1 := -14.0
	var z0 := -210.0
	var z1 := -190.0
	var fl := 3.4
	b.slab(x0, z0, x1, z1, 0.02, 0.06, "floor_worn", [], {"surface": "tile", "dirt": 0.1})
	b.wall(true, z1, x0, x1, 0.0, 7.0, 0.4, "wall_board", [{"from": -30.0, "to": -27.0, "bottom": 0.0, "top": 2.6, "kind": "door"},
		{"from": -24.0, "to": -21.0, "bottom": 1.0, "top": 2.4, "kind": "window"}, {"from": -38.0, "to": -35.0, "bottom": 4.4, "top": 5.8, "kind": "window"}], {"dirt": 0.4})
	b.wall(true, z0, x0, x1, 0.0, 7.0, 0.4, "wall_board", [], {"dirt": 0.4})
	b.wall(false, x0, z0, z1, 0.0, 7.0, 0.4, "wall_board", [], {"dirt": 0.4})
	b.wall(false, x1, z0, z1, 0.0, 7.0, 0.4, "wall_board", [], {"dirt": 0.4})
	# first-floor deck with a stairwell hole over the flight
	var top := b.stairs(Vector3(-39.5, 0.0, -192.0), 0.0, 2.2, fl, "diamond_plate", {"rails": true})
	b.slab(x0, z0, x1, z1, fl, 0.3, "floor_worn", [Rect2(-40.7, top.z, 2.4, -192.0 - top.z)], {"surface": "tile", "dirt": 0.1})
	b.slab(x0, z0, x1, z1, 7.0, 0.3, "wall_dark", [], {"dirt": 0.2})
	b.interior(Vector3(x0, 0, z0), Vector3(x1, 7.0, z1), "indoor")
	# a partition and a counter
	b.wall(false, -26.0, -206.0, -196.0, 0.0, 3.1, 0.2, "wall_board", [{"from": -203.0, "to": -200.0, "bottom": 0.0, "top": 2.4}], {"dirt": 0.2})
	b.box(Vector3(-20.0, 0.55, -192.8), Vector3(5.0, 1.1, 0.7), "wall_dark", {"dirt": 0.2})
	for i in 4:
		f.tube(Vector3(-36.0 + i * 7.0, 3.05, -200.0), 3.0, true, true, 9.0, 1.2)
		f.tube(Vector3(-36.0 + i * 7.0, 6.65, -200.0), 3.0, true, i % 2 == 0, 9.0, 1.0)
	f.sign_text("HARBOUR CLINIC", Vector3(-28.5, 3.2, z1 + 0.25), 0.0, 40)
	f.dp("hospital_bed", -33.0, 0.5, -204.0, 90.0)
	f.dp("hospital_bed", -33.0, 0.5, -199.0, 90.0)
	f.dp("patient_monitor", -35.5, 0.5, -201.5, 90.0)
	f.dp("medical_bag", -17.0, 1.15, -192.8, 0.0)
	f.dp("exam_couch", -19.0, 0.5, -205.0, 0.0)
	f.dp("defib_cart", -16.0, 0.5, -197.0, 270.0)
	f.dp("oxygen_cylinder", -16.0, 0.5, -200.5, 0.0)
	f.dp("hospital_bed", -33.0, fl + 0.5, -204.0, 90.0)
	f.dp("medical_bag", -20.0, fl + 0.4, -200.0, 0.0)

## Warehouse x 14..42, z -212..-190, with a mezzanine along the back and a loading door.
static func _warehouse(b: MapBuilder, f: Facility) -> void:
	var x0 := 14.0
	var x1 := 42.0
	var z0 := -212.0
	var z1 := -190.0
	b.slab(x0, z0, x1, z1, 0.02, 0.06, "floor_worn", [], {"surface": "concrete", "dirt": 0.5})
	b.wall(true, z1, x0, x1, 0.0, 6.5, 0.4, "wall_dark", [{"from": 24.0, "to": 31.0, "bottom": 0.0, "top": 4.4, "kind": "door"},
		{"from": 17.0, "to": 20.0, "bottom": 1.2, "top": 2.6, "kind": "window"}], {"dirt": 0.6})
	b.wall(true, z0, x0, x1, 0.0, 6.5, 0.4, "wall_dark", [], {"dirt": 0.6})
	b.wall(false, x0, z0, z1, 0.0, 6.5, 0.4, "wall_dark", [], {"dirt": 0.6})
	b.wall(false, x1, z0, z1, 0.0, 6.5, 0.4, "wall_dark", [], {"dirt": 0.6})
	b.slab(x0, z0, x1, z1, 6.5, 0.3, "wall_dark", [], {"dirt": 0.2})
	b.interior(Vector3(x0, 0, z0), Vector3(x1, 6.5, z1), "indoor")
	# mezzanine, 3.2 m up, along the back wall
	var top := b.stairs(Vector3(40.0, 0.0, -203.5), 90.0, 1.8, 3.2, "diamond_plate", {"rails": true})
	b.slab(x0, z0, top.x, -202.4, 3.2, 0.3, "diamond_plate", [], {"surface": "metal", "dirt": 0.2})
	for x in [18.0, 26.0, 32.0]:
		b.pillar(Vector2(x, -203.0), 0.0, 3.05, 0.4, "wall_dark")
	b.rail(Vector3(x0 + 0.3, 3.2, -202.4), Vector3(top.x - 1.2, 3.2, -202.4), 1.0, true)
	for i in 3:
		f.tube(Vector3(20.0 + i * 8.0, 6.2, -200.0), 4.0, true, true, 12.0, 1.5)
	f.sign_text("HARBOUR FREIGHT", Vector3(27.5, 5.2, z1 + 0.3), 0.0, 52)
	for i in 5:
		f.dp("crate", 18.0 + i * 2.2, 0.4, -194.0, i * 13.0)
	f.dp("crate", 18.9, 1.2, -194.0, 5.0)
	f.dp("barrel", 38.0, 0.45, -196.0)
	f.dp("barrel", 38.9, 0.45, -196.4)
	f.dp("shopping_cart", 30.0, 0.5, -200.0, 40.0)
	f.dp("generator", 40.0, 0.5, -209.0, 180.0)
	f.dp("crate", 20.0, 3.6, -208.0, 20.0)
	f.dp("crate_small", 24.0, 3.6, -208.0, 5.0)

## Apartment block south of the street (x -38..-10, z -150..-132): outside stairs to a balcony.
static func _apartments(b: MapBuilder, f: Facility) -> void:
	var x0 := -38.0
	var x1 := -10.0
	var z0 := -150.0
	var z1 := -134.0
	b.slab(x0, z0, x1, z1, 0.02, 0.06, "floor_worn", [], {"surface": "tile", "dirt": 0.3})
	b.wall(true, z0, x0, x1, 0.0, 9.5, 0.4, "wall_board", [{"from": -26.0, "to": -23.0, "bottom": 0.0, "top": 2.5, "kind": "door"},
		{"from": -34.0, "to": -31.0, "bottom": 1.0, "top": 2.4, "kind": "window"}, {"from": -17.0, "to": -14.0, "bottom": 1.0, "top": 2.4, "kind": "window"}], {"dirt": 0.5})
	b.wall(true, z1, x0, x1, 0.0, 9.5, 0.4, "wall_board", [], {"dirt": 0.5})
	b.wall(false, x0, z1, z0, 0.0, 9.5, 0.4, "wall_board", [], {"dirt": 0.5})
	b.wall(false, x1, z1, z0, 0.0, 9.5, 0.4, "wall_board", [{"from": -146.0, "to": -143.0, "bottom": 3.4, "top": 5.9, "kind": "door"}], {"dirt": 0.5})
	b.slab(x0, z1, x1, z0, 3.4, 0.3, "floor_worn", [], {"surface": "tile", "dirt": 0.2})
	b.slab(x0, z1, x1, z0, 9.5, 0.3, "wall_dark", [], {"dirt": 0.2})
	b.interior(Vector3(x0, 0, z1), Vector3(x1, 9.5, z0), "indoor")
	# outside stairway on the east side, up to a landing at the first-floor door
	var top := b.stairs(Vector3(-5.0, 0.0, -134.5), 0.0, 1.6, 3.4, "diamond_plate", {"rails": true})
	b.slab(-9.8, -148.5, -3.0, -139.2, 3.4, 0.25, "diamond_plate", [], {"surface": "metal"})
	b.rail(Vector3(-3.0, 3.4, -148.5), Vector3(-3.0, 3.4, -140.6), 1.0, true)
	b.rail(Vector3(-9.8, 3.4, -148.6), Vector3(-3.0, 3.4, -148.6), 1.0, true)
	f.sign_text("HARBOUR APARTMENTS", Vector3(-24.0, 5.0, z0 - 0.25), 180.0, 40)
	f.dp("office_chair", -30.0, 0.4, -140.0, 0.0)
	f.dp("table", -22.0, 0.43, -141.0, 0.0)
	f.dp("chair", -22.0, 0.47, -139.8, 180.0)

## Cover in the street: jersey barriers, low walls and the big props.
static func _cover(b: MapBuilder, f: Facility) -> void:
	for p in [Vector3(-8.0, 0.0, -166.0), Vector3(2.0, 0.0, -174.0), Vector3(12.0, 0.0, -167.0), Vector3(22.0, 0.0, -173.0), Vector3(-20.0, 0.0, -175.0)]:
		b.box(p + Vector3(0, 0.5, 0), Vector3(3.0, 1.0, 0.7), "wall_board", {"dirt": 0.5, "rot": Vector3(0, 8.0 * sin(p.x), 0)})
		b.box(p + Vector3(0, 0.15, 0), Vector3(3.2, 0.3, 1.1), "wall_dark", {"dirt": 0.5, "rot": Vector3(0, 8.0 * sin(p.x), 0)})
	# a low wall pocket on the north pavement and a planter row
	b.wall(false, 6.0, -189.0, -181.0, 0.0, 1.2, 0.4, "wall_board", [], {"dirt": 0.4})
	b.wall(true, -181.0, 6.0, 14.0, 0.0, 1.2, 0.4, "wall_board", [], {"dirt": 0.4})
	for x in [-6.0, 0.0, 6.0]:
		b.box(Vector3(x, 0.4, -152.8), Vector3(1.6, 0.8, 0.7), "wall_dark", {"dirt": 0.4})
	f.dp("car_wreck", -14.0, 0.8, -165.0, 20.0)
	f.dp("car_wreck", 30.0, 0.8, -176.0, 170.0)
	f.dp("dumpster", 10.0, 0.7, -186.0, 0.0)
	f.dp("dumpster", -1.0, 0.7, -187.0, 8.0)
	f.dp("shipping_container", 38.0, 1.3, -160.0, 90.0)
	f.dp("vending_machine", -12.0, 0.9, -151.2, 180.0)
	f.dp("park_bench", 14.0, 0.45, -152.5, 0.0)
	f.dp("park_bench", -3.0, 0.45, -188.7, 180.0)
	f.dp("barrel", 24.0, 0.45, -184.0)
	f.dp("crate", 25.5, 0.4, -184.6, 12.0)

static func _lights(b: MapBuilder, f: Facility) -> void:
	for x in [-36.0, -18.0, 0.0, 18.0, 36.0]:
		for z in [-187.5, -152.5]:
			b.box(Vector3(x, 2.5, z), Vector3(0.18, 5.0, 0.18), "wall_dark", {"dirt": 0.3})
			f.add_light(Vector3(x, 5.0, z), 16.0, 1.9, Color(1.0, 0.88, 0.65))
			b.box(Vector3(x, 5.05, z), Vector3(0.5, 0.12, 0.3), f.tube_mat, {"collide": false})

static func _gates(f: Facility) -> void:
	var out := TransitGate.create("Return to Concrete Works", Vector3(10.0, 0.15, 22.5), 0.0, 0.0)
	out.position = GATE_POS + Vector3(0, 0, 0)
	f.add_child(out)
	var go := TransitGate.create("Travel to Harbour Street", ARRIVE, 0.0, 0.0)
	go.position = Vector3(10.0, 0.0, 25.0)
	f.add_child(go)
