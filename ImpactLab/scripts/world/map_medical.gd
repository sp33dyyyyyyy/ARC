class_name MapMedical
extends RefCounted
## Medical wing south of the shooting range, east of Hall B. One 3.6 m high building (x 31..79.5,
## z 31.5..67.5) with two entrances (a 3 m door from the range at x 56 and two doors from Hall B)
## and every room reachable through automatic sliding doors:
##
##   Row A (z 31.5..42)  ambulance loading bay | emergency department | observation 1 | observation 2
##   Corridor 1 (z 42..45) and the west passage (x 31..34, z 42..67.5)
##   Row B (z 45..55)    exam 1 | exam 2 | radiology | operating theatre | equipment storage
##   Corridor 2 (z 55..58)
##   Row C (z 58..67.5)  rehabilitation | recovery ward | anatomical research lab
##
## Furniture and equipment are default props (restored by "Reset environment"); a few patients are
## placed on startup by populate(). Fictional game content: simplified rooms, not a real hospital.

const X0 := 31.0
const X1 := 79.5
const Z0 := 31.5
const Z1 := 67.5
const H := 3.6               # ceiling underside

static var _wall: StandardMaterial3D
static var _floor: StandardMaterial3D
static var _floor2: StandardMaterial3D
static var _ceil: StandardMaterial3D
static var _steel: StandardMaterial3D
static var _counter: StandardMaterial3D

static func build(b: MapBuilder, f: Facility) -> void:
	b.zone = "medical"
	_wall = Mats.paint(Color(0.84, 0.87, 0.88), 0.85, 0.0)
	_floor = Mats.paint(Color(0.66, 0.72, 0.75), 0.4, 0.0)
	_floor2 = Mats.paint(Color(0.5, 0.58, 0.62), 0.4, 0.0)
	_ceil = Mats.paint(Color(0.9, 0.91, 0.92), 0.9, 0.0)
	_steel = Mats.paint(Color(0.62, 0.65, 0.68), 0.35, 0.7)
	_counter = Mats.paint(Color(0.3, 0.45, 0.58), 0.5, 0.1)
	_shell(b, f)
	_partitions(b, f)
	_floor_marks(b)
	_rooms(b, f)
	_lights(b, f)
	_signs(f)
	b.interior(Vector3(X0, 0.0, Z0), Vector3(X1, H, Z1), "indoor")

# ------------------------------------------------------------------ shell

static func _shell(b: MapBuilder, f: Facility) -> void:
	b.slab(X0, Z0, X1 + 0.5, Z1 + 0.5, 0.0, 0.6, _floor, [], {"surface": "tile", "dirt": 0.05})
	b.slab(X0, Z0, X1 + 0.5, Z1 + 0.5, H + 0.3, 0.3, _ceil, [], {"dirt": 0.0, "occluder": false})
	var th := H + 0.3
	b.wall(false, X1 + 0.25, Z0, Z1 + 0.5, 0.0, th, 0.5, _wall, [], {"dirt": 0.1})                 # east
	b.wall(true, Z1 + 0.25, X0 - 0.5, X1 + 0.5, 0.0, th, 0.5, _wall, [], {"dirt": 0.1})            # south
	b.wall(false, 30.75, 62.8, Z1 + 0.5, 0.0, th, 0.5, _wall, [], {"dirt": 0.1})                   # west (below Hall B)
	# red cross above the range entrance (range side) and inside
	b.box(Vector3(56.0, 3.6, 30.35), Vector3(0.9, 0.3, 0.06), Mats.paint(Color(0.85, 0.1, 0.1), 0.5, 0.0), {"collide": false, "dirt": 0.0})
	b.box(Vector3(56.0, 3.6, 30.35), Vector3(0.3, 0.9, 0.06), Mats.paint(Color(0.85, 0.1, 0.1), 0.5, 0.0), {"collide": false, "dirt": 0.0})
	f.sign_text("MEDICAL CENTRE", Vector3(56.0, 4.55, 30.33), 180.0, 44, Color(0.95, 0.95, 0.95))
	f.sign_text("MEDICAL CENTRE", Vector3(56.0, 3.35, 31.85), 0.0, 40, Color(0.2, 0.45, 0.65))
	# floor through the thickness of the range wall under the doorway
	b.slab(54.5, 30.5, 57.5, Z0, 0.0, 0.6, _floor, [], {"surface": "tile", "dirt": 0.05})
	# doors from the range and from Hall B (openings are cut in MapRange / MapHallB)
	f.door(Vector3(56.0, 1.5, 31.0), Vector3(3.0, 3.0, 0.25), "slide", 0.0)
	f.door(Vector3(30.5, 1.6, 36.75), Vector3(3.5, 3.2, 0.25), "slide", 90.0)
	f.door(Vector3(30.5, 1.6, 46.5), Vector3(3.0, 3.2, 0.25), "slide", 90.0)

static func _door_x(b: MapBuilder, f: Facility, fixed_z: float, x0: float, x1: float, h: float = 2.7) -> Dictionary:
	f.door(Vector3((x0 + x1) * 0.5, h * 0.5, fixed_z), Vector3(x1 - x0, h, 0.2), "slide", 0.0)
	return {"from": x0, "to": x1, "bottom": 0.0, "top": h, "kind": "door"}

static func _door_z(b: MapBuilder, f: Facility, fixed_x: float, z0: float, z1: float, h: float = 2.7) -> Dictionary:
	f.door(Vector3(fixed_x, h * 0.5, (z0 + z1) * 0.5), Vector3(z1 - z0, h, 0.2), "slide", 90.0)
	return {"from": z0, "to": z1, "bottom": 0.0, "top": h, "kind": "door"}

static func _win(a: float, b2: float) -> Dictionary:
	return {"from": a, "to": b2, "bottom": 1.0, "top": 2.5, "kind": "window"}

static func _partitions(b: MapBuilder, f: Facility) -> void:
	var t := 0.25
	# ---- z = 42: Row A / corridor 1
	var o42: Array = []
	o42.append(_door_x(b, f, 42.0, 40.0, 42.4))                    # ambulance bay
	o42.append(_door_x(b, f, 42.0, 54.0, 57.0, 2.8))               # emergency (wide)
	o42.append(_door_x(b, f, 42.0, 62.0, 64.4))
	o42.append(_door_x(b, f, 42.0, 69.0, 70.4))                    # observation 1
	o42.append(_door_x(b, f, 42.0, 75.5, 76.9))                    # observation 2
	b.wall(true, 42.0, X0, X1, 0.0, H, t, _wall, o42)
	# ---- z = 45: corridor 1 / Row B
	var o45: Array = []
	o45.append(_door_x(b, f, 45.0, 37.0, 38.4))                    # exam 1
	o45.append(_door_x(b, f, 45.0, 45.0, 46.4))                    # exam 2
	o45.append(_door_x(b, f, 45.0, 54.0, 56.4, 2.8))               # radiology
	o45.append(_door_x(b, f, 45.0, 64.0, 66.4, 2.8))               # operating theatre
	o45.append(_door_x(b, f, 45.0, 74.0, 75.4))                    # storage
	b.wall(true, 45.0, X0 + 3.0, X1, 0.0, H, t, _wall, o45)
	# ---- z = 55: Row B / corridor 2 (second doors for radiology and theatre)
	var o55: Array = []
	o55.append(_door_x(b, f, 55.0, 53.0, 55.4))
	o55.append(_door_x(b, f, 55.0, 63.5, 65.9))
	b.wall(true, 55.0, X0 + 3.0, X1, 0.0, H, t, _wall, o55)
	# ---- z = 58: corridor 2 / Row C
	var o58: Array = []
	o58.append(_door_x(b, f, 58.0, 38.0, 40.4))                    # rehabilitation
	o58.append(_door_x(b, f, 58.0, 54.0, 57.0, 2.8))               # recovery ward
	o58.append(_door_x(b, f, 58.0, 70.0, 72.4))                    # anatomy lab
	b.wall(true, 58.0, X0 + 3.0, X1, 0.0, H, t, _wall, o58)
	# ---- Row A: bay | ED | obs 1 | obs 2 (walls along z)
	b.wall(false, 45.0, Z0, 42.0, 0.0, H, t, _wall, [_door_z(b, f, 45.0, 35.0, 37.4)])
	b.wall(false, 67.0, Z0, 42.0, 0.0, H, t, _wall, [_win(33.0, 36.5)])
	b.wall(false, 73.0, Z0, 42.0, 0.0, H, t, _wall, [])
	# ---- Row B partitions + west boundary of rooms
	for x in [34.0, 42.0, 50.0, 61.0, 71.0]:
		b.wall(false, x, 45.0, 55.0, 0.0, H, t, _wall, [])
	# ---- Row C
	b.wall(false, 34.0, 58.0, Z1, 0.0, H, t, _wall, [])
	b.wall(false, 48.0, 58.0, Z1, 0.0, H, t, _wall, [])
	b.wall(false, 64.0, 58.0, Z1, 0.0, H, t, _wall, [_win(60.0, 63.5)])

static func _floor_marks(b: MapBuilder) -> void:
	# coloured wayfinding lines on the corridor floors
	var m_red := Mats.paint(Color(0.8, 0.15, 0.15), 0.6, 0.0)
	var m_blue := Mats.paint(Color(0.15, 0.4, 0.75), 0.6, 0.0)
	var m_green := Mats.paint(Color(0.15, 0.6, 0.35), 0.6, 0.0)
	b.box(Vector3(56.0, 0.012, 36.75), Vector3(0.18, 0.01, 10.5), m_red, {"collide": false, "dirt": 0.0, "tint": 0.0})
	b.box(Vector3(55.2, 0.012, 43.5), Vector3(20.0, 0.01, 0.18), m_blue, {"collide": false, "dirt": 0.0, "tint": 0.0})
	b.box(Vector3(55.2, 0.012, 56.5), Vector3(20.0, 0.01, 0.18), m_green, {"collide": false, "dirt": 0.0, "tint": 0.0})
	b.box(Vector3(32.5, 0.012, 50.0), Vector3(0.18, 0.01, 16.0), m_blue, {"collide": false, "dirt": 0.0, "tint": 0.0})
	# darker floor in corridors
	b.box(Vector3((X0 + X1) * 0.5, 0.008, 43.5), Vector3(X1 - X0, 0.01, 3.0), _floor2, {"collide": false, "dirt": 0.0, "tint": 0.0})
	b.box(Vector3((X0 + X1) * 0.5, 0.008, 56.5), Vector3(X1 - X0, 0.01, 3.0), _floor2, {"collide": false, "dirt": 0.0, "tint": 0.0})
	b.box(Vector3(32.5, 0.008, 55.0), Vector3(3.0, 0.01, 25.0), _floor2, {"collide": false, "dirt": 0.0, "tint": 0.0})

# ------------------------------------------------------------------ room contents

static func _rooms(b: MapBuilder, f: Facility) -> void:
	_bay(b, f)
	_emergency(b, f)
	_observation(b, f)
	_exam(b, f)
	_radiology(b, f)
	_theatre(b, f)
	_storage(b, f)
	_rehab(b, f)
	_ward(b, f)
	_lab(b, f)

static func _p(f: Facility, id: String, x: float, z: float, yaw: float = 0.0) -> void:
	var def := ItemDB.get_def(id)
	var h := 0.5
	if def.has("box"):
		h = (def["box"] as Vector3).y * 0.5
	elif def.has("cyl"):
		h = float(def["cyl"][1]) * 0.5
	f.dp(id, x, h + 0.04, z, yaw)

static func _bay(b: MapBuilder, f: Facility) -> void:
	# parked ambulance (static): body, cab, stripe, lights, wheels
	var white := Mats.paint(Color(0.93, 0.94, 0.95), 0.4, 0.2)
	var red := Mats.paint(Color(0.8, 0.1, 0.1), 0.5, 0.0)
	var glass := Mats.paint(Color(0.15, 0.2, 0.25), 0.1, 0.5)
	b.box(Vector3(34.5, 1.45, 40.35), Vector3(5.2, 1.9, 2.3), white, {"surface": "metal"})
	b.box(Vector3(38.1, 1.1, 40.35), Vector3(2.0, 1.3, 2.3), white, {"surface": "metal"})
	b.box(Vector3(38.7, 1.55, 40.35), Vector3(1.0, 0.6, 2.0), glass, {"collide": false})
	b.box(Vector3(34.5, 1.2, 39.18), Vector3(5.2, 0.28, 0.04), red, {"collide": false, "dirt": 0.0})
	b.box(Vector3(34.5, 1.2, 41.52), Vector3(5.2, 0.28, 0.04), red, {"collide": false, "dirt": 0.0})
	b.box(Vector3(35.0, 2.5, 40.35), Vector3(0.5, 0.12, 1.6), Mats.emissive(Color(0.2, 0.4, 1.0), 2.0), {"collide": false})
	for wx in [33.0, 37.4]:
		for wz in [39.2, 41.5]:
			b.box(Vector3(wx, 0.4, wz), Vector3(0.8, 0.8, 0.3), Mats.paint(Color(0.07, 0.07, 0.08), 0.8, 0.0), {"collide": false})
	_p(f, "stretcher", 34.0, 34.0, 0.0)
	_p(f, "stretcher", 35.2, 34.0, 0.0)
	_p(f, "wheelchair", 33.0, 38.6, 90.0)
	_p(f, "oxygen_cylinder", 32.0, 33.0)
	_p(f, "oxygen_cylinder", 32.5, 33.0)
	_p(f, "medical_bag", 33.2, 32.4)
	_p(f, "supply_trolley", 43.5, 33.0, 180.0)
	b.box(Vector3(38.0, 0.01, 35.0), Vector3(12.0, 0.01, 0.12), Mats.paint(Color(0.9, 0.8, 0.1), 0.6, 0.0), {"collide": false, "dirt": 0.0, "tint": 0.0})

static func _emergency(b: MapBuilder, f: Facility) -> void:
	# reception counter and waiting chairs
	b.box(Vector3(50.0, 0.55, 36.5), Vector3(6.0, 1.1, 0.7), _counter, {"surface": "metal"})
	b.box(Vector3(50.0, 1.12, 36.5), Vector3(6.2, 0.05, 0.9), Mats.paint(Color(0.9, 0.9, 0.9), 0.4, 0.0), {"collide": false, "dirt": 0.0})
	for i in 4:
		_p(f, "waiting_chair", 47.0 + i * 1.0, 33.2, 180.0)
	# trauma bays
	for bx in [59.0, 62.0, 65.0]:
		_p(f, "hospital_bed", bx, 35.8, 0.0)
		_p(f, "patient_monitor", bx, 33.2, 0.0)
	_p(f, "privacy_screen", 60.5, 36.0, 90.0)
	_p(f, "privacy_screen", 63.5, 36.0, 90.0)
	_p(f, "defib_cart", 66.2, 39.8, 180.0)
	_p(f, "oxygen_cylinder", 66.2, 41.3)
	_p(f, "oxygen_cylinder", 65.6, 41.3)
	_p(f, "iv_stand", 57.9, 35.5)
	_p(f, "supply_trolley", 60.0, 40.5, 180.0)
	_p(f, "medical_cabinet", 50.0, 41.6, 0.0)
	_p(f, "stretcher", 47.5, 39.0, 0.0)
	_p(f, "wheelchair", 49.5, 39.5, 180.0)
	_p(f, "crutches", 52.5, 41.6)
	_p(f, "ultrasound_cart", 58.5, 41.0, 180.0)

static func _observation(b: MapBuilder, f: Facility) -> void:
	for cx in [70.0, 76.2]:
		_p(f, "hospital_bed", cx, 35.5, 0.0)
		_p(f, "patient_monitor", cx - 1.0, 33.3, 0.0)
		_p(f, "bedside_cabinet", cx + 0.9, 33.0, 0.0)
		_p(f, "waiting_chair", cx + 1.5, 38.0, 180.0)
		_p(f, "iv_stand", cx - 0.9, 36.5)
	_p(f, "wheelchair", 69.0, 40.5, 0.0)

static func _exam(b: MapBuilder, f: Facility) -> void:
	# exam 1 (x 34..42)
	_p(f, "exam_couch", 37.5, 50.0, 0.0)
	_p(f, "patient_monitor", 35.4, 48.5, 0.0)
	_p(f, "ecg_station", 35.4, 51.8, 0.0)
	_p(f, "medical_cabinet", 40.8, 54.6, 0.0)
	_p(f, "waiting_chair", 40.0, 47.0, 180.0)
	_p(f, "medical_bag", 40.0, 51.0)
	# exam 2 (x 42..50)
	_p(f, "exam_couch", 45.5, 50.0, 0.0)
	_p(f, "privacy_screen", 43.4, 50.0, 90.0)
	_p(f, "supply_trolley", 48.5, 47.5, 180.0)
	_p(f, "ultrasound_cart", 48.7, 52.0, 180.0)
	_p(f, "medical_cabinet", 46.0, 54.6, 0.0)
	_p(f, "bedside_cabinet", 43.0, 53.8, 0.0)

static func _radiology(b: MapBuilder, f: Facility) -> void:
	# x 50..61: X-ray machine, stretcher, shielded control booth
	_p(f, "xray_machine", 59.0, 49.5, 90.0)
	_p(f, "stretcher", 57.0, 51.2, 0.0)
	_p(f, "ultrasound_cart", 59.8, 47.5, 180.0)
	_p(f, "medical_cabinet", 60.2, 54.6, 0.0)
	_p(f, "patient_monitor", 52.0, 53.0, 0.0)
	var lead := Mats.paint(Color(0.35, 0.37, 0.4), 0.5, 0.6)
	b.box(Vector3(51.0, 1.0, 47.5), Vector3(0.12, 2.0, 2.5), lead, {})
	b.box(Vector3(51.0, 2.35, 48.7), Vector3(0.1, 0.8, 1.0), Mats.paint(Color(0.3, 0.6, 0.4, 0.5), 0.1, 0.0), {"collide": false})

static func _theatre(b: MapBuilder, f: Facility) -> void:
	# x 61..71: operating table under a lamp
	_p(f, "operating_table", 66.0, 50.0, 0.0)
	_p(f, "patient_monitor", 63.6, 49.0, 0.0)
	_p(f, "defib_cart", 68.6, 52.5, 180.0)
	_p(f, "iv_stand", 63.4, 52.2)
	_p(f, "iv_stand", 68.2, 48.0)
	_p(f, "supply_trolley", 68.8, 47.0, 180.0)
	_p(f, "oxygen_cylinder", 62.2, 47.6)
	_p(f, "oxygen_cylinder", 62.7, 47.6)
	_p(f, "medical_cabinet", 70.2, 54.6, 0.0)
	var lamp := Mats.emissive(Color(1.0, 0.97, 0.9), 3.2)
	b.box(Vector3(66.0, 3.45, 50.0), Vector3(1.6, 0.1, 1.6), lamp, {"collide": false})
	b.box(Vector3(66.0, 3.55, 50.0), Vector3(0.2, 0.2, 0.2), _steel, {"collide": false})

static func _storage(b: MapBuilder, f: Facility) -> void:
	# x 71..79.5: shelving, wheelchairs, stretchers, oxygen
	var shelf := Mats.paint(Color(0.35, 0.38, 0.42), 0.5, 0.6)
	for z in [47.0, 50.0, 53.0]:
		for y in [0.4, 0.95, 1.5, 2.05]:
			b.box(Vector3(79.0, y, z), Vector3(0.7, 0.04, 2.0), shelf, {"collide": y < 0.5})
		b.box(Vector3(79.0, 1.1, z - 1.0), Vector3(0.7, 2.2, 0.04), shelf, {"collide": false})
	b.box(Vector3(79.3, 1.1, 50.0), Vector3(0.04, 2.2, 8.0), shelf, {"collide": false})
	b.box(Vector3(79.0, 0.55, 47.0), Vector3(0.5, 0.35, 1.4), Mats.paint(Color(0.85, 0.85, 0.82), 0.7, 0.0), {"collide": false})
	b.box(Vector3(79.0, 1.1, 50.0), Vector3(0.5, 0.35, 1.4), Mats.paint(Color(0.3, 0.55, 0.8), 0.7, 0.0), {"collide": false})
	b.box(Vector3(79.0, 1.65, 53.0), Vector3(0.5, 0.35, 1.4), Mats.paint(Color(0.85, 0.85, 0.82), 0.7, 0.0), {"collide": false})
	_p(f, "wheelchair", 73.0, 53.5, 180.0)
	_p(f, "wheelchair", 74.2, 53.5, 180.0)
	_p(f, "stretcher", 72.2, 49.5, 0.0)
	_p(f, "stretcher", 73.4, 49.5, 0.0)
	_p(f, "oxygen_cylinder", 75.5, 54.0)
	_p(f, "oxygen_cylinder", 76.0, 54.0)
	_p(f, "oxygen_cylinder", 76.5, 54.0)
	_p(f, "crutches", 77.0, 54.4)
	_p(f, "walker_frame", 75.0, 52.0, 0.0)
	_p(f, "medical_bag", 75.5, 47.5)
	_p(f, "medical_bag", 76.2, 47.5)
	_p(f, "supply_trolley", 77.0, 47.2, 0.0)
	_p(f, "iv_stand", 77.5, 49.5)
	_p(f, "iv_stand", 78.0, 49.5)

static func _rehab(b: MapBuilder, f: Facility) -> void:
	# x 34..48, z 58..67.5
	_p(f, "parallel_bars", 41.0, 62.8, 0.0)
	_p(f, "exercise_mat", 36.5, 60.5, 0.0)
	_p(f, "exercise_mat", 36.5, 63.5, 0.0)
	_p(f, "balance_board", 45.0, 60.8)
	_p(f, "walker_frame", 45.5, 64.0, 0.0)
	_p(f, "crutches", 46.5, 66.4)
	_p(f, "crutches", 47.0, 66.4)
	_p(f, "wheelchair", 35.5, 66.2, 0.0)
	_p(f, "waiting_chair", 44.0, 66.6, 0.0)
	_p(f, "supply_trolley", 39.0, 66.6, 0.0)
	# mirror along the south wall
	b.box(Vector3(41.0, 1.6, 67.2), Vector3(8.0, 1.6, 0.05), Mats.paint(Color(0.7, 0.8, 0.85), 0.05, 0.9), {"collide": false, "dirt": 0.0})
	# wall bar (stall bars)
	b.box(Vector3(34.3, 1.2, 62.8), Vector3(0.1, 2.4, 3.0), Mats.paint(Color(0.55, 0.4, 0.25), 0.7, 0.0), {"collide": false})

static func _ward(b: MapBuilder, f: Facility) -> void:
	# x 48..64, z 58..67.5: two rows of beds
	for bx in [49.8, 52.8, 58.8, 61.8]:
		_p(f, "hospital_bed", bx, 60.6, 0.0)
		_p(f, "bedside_cabinet", bx + 0.85, 59.3, 0.0)
		_p(f, "patient_monitor", bx - 0.8, 59.2, 0.0)
	for bx in [49.8, 52.8, 55.8, 58.8, 61.8]:
		_p(f, "hospital_bed", bx, 64.9, 0.0)
		_p(f, "bedside_cabinet", bx + 0.85, 66.7, 0.0)
		_p(f, "patient_monitor", bx - 0.8, 66.6, 0.0)
	_p(f, "privacy_screen", 51.3, 62.8, 0.0)
	_p(f, "privacy_screen", 60.3, 62.8, 0.0)
	_p(f, "wheelchair", 63.0, 62.5, 90.0)
	_p(f, "iv_stand", 54.5, 62.8)
	b.box(Vector3(56.0, 0.55, 62.8), Vector3(3.0, 1.1, 0.6), _counter, {"surface": "metal"})

static func _lab(b: MapBuilder, f: Facility) -> void:
	# x 64..79.5, z 58..67.5: teaching models and benches
	var ids := ["anat_skeleton", "anat_muscle", "anat_nerve", "anat_vessel", "anat_organ", "anat_joint", "anat_full"]
	for i in ids.size():
		_p(f, ids[i], 66.0 + i * 2.1, 66.4, 0.0)
	for z in [61.5, 64.0]:
		b.box(Vector3(72.0, 0.46, z), Vector3(7.0, 0.92, 1.1), _steel, {"surface": "metal"})
		b.box(Vector3(72.0, 0.94, z), Vector3(7.2, 0.05, 1.25), Mats.paint(Color(0.22, 0.25, 0.28), 0.4, 0.2), {"collide": false, "dirt": 0.0})
	_p(f, "patient_monitor", 77.8, 59.2, 0.0)
	_p(f, "ultrasound_cart", 66.0, 59.2, 180.0)
	_p(f, "medical_cabinet", 79.0, 62.0, 90.0)
	_p(f, "waiting_chair", 68.2, 62.8, 180.0)
	_p(f, "waiting_chair", 70.0, 62.8, 180.0)
	_p(f, "medical_bag", 73.0, 61.5 + 0.5)

# ------------------------------------------------------------------ lights, signs

static func _lights(b: MapBuilder, f: Facility) -> void:
	var y := H - 0.08
	# corridors
	for x in [40.0, 52.0, 64.0, 76.0]:
		f.tube(Vector3(x, y, 43.5), 4.0, true, x in [40.0, 64.0], 11.0, 1.2)
		f.tube(Vector3(x, y, 56.5), 4.0, true, x in [52.0, 76.0], 11.0, 1.2)
	f.tube(Vector3(32.5, y, 50.0), 4.0, false, true, 10.0, 1.1)
	f.tube(Vector3(32.5, y, 62.0), 4.0, false, false)
	# rooms
	var centres := [Vector3(38.0, y, 37.0), Vector3(51.0, y, 37.0), Vector3(61.5, y, 37.0), Vector3(70.0, y, 37.0), Vector3(76.2, y, 37.0),
		Vector3(38.0, y, 50.0), Vector3(46.0, y, 50.0), Vector3(55.5, y, 50.0), Vector3(66.0, y, 47.5), Vector3(75.0, y, 50.0),
		Vector3(41.0, y, 62.8), Vector3(56.0, y, 61.5), Vector3(56.0, y, 65.5), Vector3(72.0, y, 62.8)]
	var lit := [0, 1, 2, 5, 7, 8, 10, 11, 13]
	for i in centres.size():
		f.tube(centres[i], 3.2, true, i in lit, 10.0, 1.3)

static func _signs(f: Facility) -> void:
	# corridor 1, north face of the z=45 wall (viewed from the north: yaw 180) and south face of z=42 (yaw 0)
	var y := 2.95
	f.sign_text("AMBULANCE BAY", Vector3(41.2, y, 42.2), 0.0, 36, Color(0.95, 0.85, 0.2))
	f.sign_text("EMERGENCY", Vector3(55.5, 3.05, 42.2), 0.0, 40, Color(1.0, 0.45, 0.4))
	f.sign_text("EMERGENCY", Vector3(63.2, y, 42.2), 0.0, 32, Color(1.0, 0.45, 0.4))
	f.sign_text("OBSERVATION 1", Vector3(69.7, y, 42.2), 0.0, 28)
	f.sign_text("OBSERVATION 2", Vector3(76.2, y, 42.2), 0.0, 28)
	f.sign_text("EXAM 1", Vector3(37.7, y, 44.8), 180.0, 34)
	f.sign_text("EXAM 2", Vector3(45.7, y, 44.8), 180.0, 34)
	f.sign_text("RADIOLOGY", Vector3(55.2, 3.05, 44.8), 180.0, 38, Color(0.5, 0.75, 1.0))
	f.sign_text("OPERATING THEATRE", Vector3(65.2, 3.05, 44.8), 180.0, 30, Color(0.5, 0.75, 1.0))
	f.sign_text("STORAGE", Vector3(74.7, y, 44.8), 180.0, 30)
	f.sign_text("REHABILITATION", Vector3(39.2, y, 58.2), 0.0, 30, Color(0.5, 0.9, 0.6))
	f.sign_text("RECOVERY WARD", Vector3(55.5, 3.05, 58.2), 0.0, 34, Color(0.5, 0.9, 0.6))
	f.sign_text("ANATOMY LAB", Vector3(71.2, y, 58.2), 0.0, 32, Color(0.7, 0.8, 1.0))
	f.sign_text("RADIOLOGY / THEATRE", Vector3(54.2, y, 54.8), 0.0, 22, Color(0.5, 0.75, 1.0))
	f.sign_text("AMBULANCE BAY  >", Vector3(32.0, 2.6, 41.6), 0.0, 22, Color(0.95, 0.85, 0.2))

# ------------------------------------------------------------------ patients (startup only)

## Places a few patients on the furniture above. Called once from Facility.spawn_default_props().
static func populate(f: Facility) -> void:
	var limit := int(Settings.g("max_npcs", 10)) - 2
	var jobs := [
		["sit_up", "chest_pain", Vector3(37.5, 0.04, 50.0)],
		["sit_up", "forearm_fracture", Vector3(45.5, 0.04, 50.0)],
		["lie", "trauma", Vector3(59.0, 0.04, 35.8)],
		["stand", "healed_leg", Vector3(41.0, 0.05, 60.4)],
	]
	for j in jobs:
		if Game.npc_count() >= limit:
			break
		var xf := Transform3D(Basis(Vector3.UP, PI if j[0] == "stand" else 0.0), j[2])
		var npc := MedScenario.spawn_patient(xf, j[0], j[1])
		if npc == null or j[0] == "stand":
			continue
		var best: Node3D = null
		var best_d := 1.6
		for s in f.get_tree().get_nodes_in_group("med_seat"):
			var d := (s as Node3D).global_position.distance_to(Vector3(j[2].x, (s as Node3D).global_position.y, j[2].z))
			if d < best_d:
				best_d = d
				best = s
		if best and best.has_method("mount_patient"):
			best.call_deferred("mount_patient", npc)
