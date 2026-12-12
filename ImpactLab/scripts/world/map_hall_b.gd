class_name MapHallB
extends RefCounted
## Hall B: a 62 x 32 m industrial hall south of the plaza. Catwalks along both side
## walls, a storage mezzanine over four storage rooms, a central physics test zone
## (ramps, a drop platform, a gantry with rope anchors), a roof reached by an outside
## stair, and the W1 door onto the skywalk.

const ZN := 30.8
const ZS := 62.0
const H := 11.0

static func build(b: MapBuilder, f: Facility) -> void:
	b.zone = "hallb"
	_shell(b, f)
	_catwalks(b, f)
	_storage(b, f)
	_physics_zone(b, f)
	_roof_stair(b, f)
	_lights(b, f)
	_props(f)
	b.interior(Vector3(-30, 0, ZN), Vector3(30, H, ZS), "hall")

static func _shell(b: MapBuilder, f: Facility) -> void:
	# floor with the stairwell down to tunnel T2
	b.slab(-31, 30.0, 31, 62.8, 0.0, 0.6, "floor_worn", [Rect2(-24.3, 44.2, 10.3, 3.6)])
	# north wall (z 30..30.8): roller doors for vehicles + the W1 door onto the skywalk
	b.wall(true, 30.4, -31.0, 31.0, 0.0, H, 0.8, "wall_board",
		[{"from": -14.0, "to": -6.0, "bottom": 0.0, "top": 4.4, "kind": "door"},
		 {"from": 6.0, "to": 14.0, "bottom": 0.0, "top": 4.4, "kind": "door"},
		 {"from": 26.0, "to": 29.0, "bottom": 4.5, "top": 7.3, "kind": "door"},
		 {"from": -28.0, "to": -22.0, "bottom": 6.2, "top": 8.8, "kind": "window"},
		 {"from": 16.0, "to": 24.0, "bottom": 6.2, "top": 8.8, "kind": "window"}])
	f.door(Vector3(-10.0, 2.2, 30.0), Vector3(8.2, 4.4, 0.25), "roller", 0.0)
	f.door(Vector3(10.0, 2.2, 30.0), Vector3(8.2, 4.4, 0.25), "roller", 0.0)
	f.door(Vector3(27.5, 5.9, 30.0), Vector3(3.2, 2.8, 0.25), "slide", 0.0)
	# south, west, east walls
	b.wall(true, 62.4, -31.0, 31.0, 0.0, H, 0.8, "wall_board", [{"from": -3.0, "to": 3.0, "bottom": 0.0, "top": 3.6, "kind": "door"}])
	b.wall(false, -30.5, 30.0, 62.8, 0.0, H, 1.0, "wall_board",
		[{"from": 36.0, "to": 44.0, "bottom": 6.0, "top": 9.0, "kind": "window"}, {"from": 50.0, "to": 58.0, "bottom": 6.0, "top": 9.0, "kind": "window"}])
	b.wall(false, 30.5, 30.0, 62.8, 0.0, H, 1.0, "wall_board",
		[{"from": 35.0, "to": 38.5, "bottom": 0.0, "top": 3.2, "kind": "door"}, {"from": 45.0, "to": 48.0, "bottom": 0.0, "top": 3.2, "kind": "door"},
		 {"from": 39.5, "to": 44.0, "bottom": 6.0, "top": 9.0, "kind": "window"}, {"from": 50.0, "to": 58.0, "bottom": 6.0, "top": 9.0, "kind": "window"}])
	f.door(Vector3(0, 1.8, 62.0), Vector3(5.2, 3.6, 0.25), "slide", 0.0)
	# the south door used to open onto nothing (a walk straight out of it fell out of the world):
	# a small walled service yard now lies behind it
	b.slab(-9.0, 62.8, 9.0, 71.0, 0.0, 0.6, "paving")
	b.wall(false, -9.0, 62.8, 71.2, 0.0, 3.5, 0.5, "wall_dark", [], {"dirt": 0.3})
	b.wall(false, 9.0, 62.8, 71.2, 0.0, 3.5, 0.5, "wall_dark", [], {"dirt": 0.3})
	b.wall(true, 71.0, -9.25, 9.25, 0.0, 3.5, 0.5, "wall_dark", [], {"dirt": 0.3})
	# structural columns down both sides + roof beams
	for z in [36.0, 46.0, 56.0]:
		for sx in [-1.0, 1.0]:
			b.box(Vector3(sx * 24.5, H * 0.5, z), Vector3(1.0, H, 1.0), "wall_dark", {"dirt": 0.6, "occluder": false})
	for z in [36.0, 46.0, 56.0]:
		b.box(Vector3(0, H - 0.6, z), Vector3(62.0, 0.6, 0.7), "wall_dark", {"collide": false, "dirt": 0.0})
	# roof
	b.slab(-31, 30.0, 31, 62.8, H, 0.5, "corrugated", [], {"surface": "metal", "dirt": 0.0, "occluder": false})
	# roof parapet (gap over the stair landing in the NW corner)
	b.wall(true, 62.6, -31.0, 31.0, H, 1.1, 0.4, "wall_dark", [], {"dirt": 0.0})
	b.wall(true, 30.25, -28.5, 31.0, H, 1.1, 0.4, "wall_dark", [], {"dirt": 0.0})
	b.wall(false, -31.0, 30.0, 62.8, H, 1.1, 0.4, "wall_dark", [], {"dirt": 0.0})
	b.wall(false, 31.0, 30.0, 62.8, H, 1.1, 0.4, "wall_dark", [], {"dirt": 0.0})
	# rooftop: vents and a water tank for cover
	b.box(Vector3(10, H + 1.0, 50), Vector3(6, 2.0, 3), "corrugated", {"surface": "metal"})
	b.box(Vector3(-12, H + 1.0, 42), Vector3(4, 2.0, 4), "rust_metal", {"surface": "metal"})
	b.box(Vector3(20, H + 0.6, 38), Vector3(1.0, 1.2, 8), "wall_dark", {"dirt": 0.0})
	f.lamp_model("security_light", Vector3(0, H + 3.0, 46), 0.0, true, 16.0, 2.0, 2.0)
	b.box(Vector3(0, H + 1.5, 46), Vector3(0.2, 3.0, 0.2), "wall_dark", {"dirt": 0.0})
	f.sign_text("HALL B", Vector3(0, 9.4, 29.5), 0.0, 90, Color(0.85, 0.86, 0.85))

static func _catwalks(b: MapBuilder, f: Facility) -> void:
	var y := 4.5
	# east catwalk joins the skywalk door; west catwalk mirrors it
	b.slab(26.5, ZN, 30, 61.5, y, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})
	b.slab(-30, ZN, -26, 61.5, y, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})
	# stairs up (north-bound) with a landing that joins each catwalk
	b.stairs(Vector3(25.2, 0, 46.0), 0.0, 2.0, y, "diamond_plate", {"rails": true})
	b.slab(24.0, 37.4, 26.5, 39.6, y, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})
	b.stairs(Vector3(-25.2, 0, 46.0), 0.0, 2.0, y, "diamond_plate", {"rails": true})
	b.slab(-26.5, 37.4, -24.0, 39.6, y, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})
	# rails on the inner edges
	b.rail(Vector3(26.5, y, ZN + 0.2), Vector3(26.5, y, 37.4))
	b.rail(Vector3(26.5, y, 39.6), Vector3(26.5, y, 52.0))
	b.rail(Vector3(24.0, y, 37.4), Vector3(24.0, y, 39.6))
	b.rail(Vector3(24.0, y, 37.4), Vector3(26.5, y, 37.4))
	b.rail(Vector3(-26.0, y, ZN + 0.2), Vector3(-26.0, y, 37.4))
	b.rail(Vector3(-26.0, y, 39.6), Vector3(-26.0, y, 52.0))
	b.rail(Vector3(-24.0, y, 37.4), Vector3(-26.0, y, 37.4))
	b.rail(Vector3(-24.0, y, 37.4), Vector3(-24.0, y, 39.6))
	# the stair tops land on the catwalk, so the landing outer edges stay open there
	f.sign_text("CATWALK  ->  SKYWALK", Vector3(28.5, 6.2, ZN + 0.2), 0.0, 30)
	for z in [36.0, 46.0, 56.0]:
		b.box(Vector3(28.2, y - 0.9, z), Vector3(0.5, 0.9, 0.5), "wall_dark", {"collide": false, "dirt": 0.0})
		b.box(Vector3(-28.2, y - 0.9, z), Vector3(0.5, 0.9, 0.5), "wall_dark", {"collide": false, "dirt": 0.0})

static func _storage(b: MapBuilder, f: Facility) -> void:
	var y := 4.5
	# mezzanine slab joins both catwalks (z 52..61.5), four rooms below with sliding doors facing north
	b.slab(-30, 52.0, 30, 61.5, y, 0.5, "floor_rough", [], {"surface": "concrete", "dirt": 0.0})
	b.rail(Vector3(-26.0, y, 52.0), Vector3(26.5, y, 52.0))
	# divider walls below the mezzanine
	for x in [-14.5, 0.0, 14.5]:
		b.wall(false, x, 52.0, 62.0, 0.0, 4.0, 0.4, "wall_panel", [], {"dirt": 0.5})
	b.wall(true, 52.2, -30.0, 30.0, 0.0, 4.0, 0.4, "wall_panel",
		[{"from": -25.0, "to": -22.0, "bottom": 0.0, "top": 2.8, "kind": "door"},
		 {"from": -10.0, "to": -7.0, "bottom": 0.0, "top": 2.8, "kind": "door"},
		 {"from": 4.0, "to": 7.0, "bottom": 0.0, "top": 2.8, "kind": "door"},
		 {"from": 19.0, "to": 22.0, "bottom": 0.0, "top": 2.8, "kind": "door"}])
	for x in [-23.5, -8.5, 5.5, 20.5]:
		f.door(Vector3(x, 1.4, 52.0), Vector3(3.2, 2.8, 0.2), "slide", 0.0)
	b.interior(Vector3(-30, 0, 52), Vector3(30, 4.0, 62), "indoor")
	# shelving racks in every room
	for rx in [-22.0, -7.0, 7.0, 22.0]:
		for z in [56.0, 59.0]:
			b.box(Vector3(rx - 3.5, 1.0, z), Vector3(0.5, 2.0, 2.6), "rust_metal", {"surface": "metal"})
			b.box(Vector3(rx + 3.5, 1.0, z), Vector3(0.5, 2.0, 2.6), "rust_metal", {"surface": "metal"})
	for rx in [-22.0, -7.0, 7.0, 22.0]:
		f.add_light(Vector3(rx, 3.6, 57.0), 7.0, 1.1)
		b.box(Vector3(rx, 3.9, 57.0), Vector3(2.4, 0.06, 0.2), f.tube_mat, {"collide": false})
	# storage props
	f.dp("crate", -22.0, 0.4, 57.0, 8.0)
	f.dp("crate", -22.0, 1.2, 57.0, 20.0)
	f.dp("barrel", -7.5, 0.45, 56.0)
	f.dp("barrel", -6.5, 0.45, 57.0)
	f.dp("crate_small", 7.0, 0.22, 57.0, 15.0)
	f.dp("crate_small", 7.7, 0.22, 57.0, 55.0)
	f.dp("table", 22.0, 0.43, 56.5, 0.0)

static func _physics_zone(b: MapBuilder, f: Facility) -> void:
	# launch ramp (gentle) and a landing pad
	b.ramp(Vector3(-14.0, 0.0, 38.0), Vector3(-14.0, 1.8, 33.4), 5.0, 0.4, "floor_worn")
	b.ramp(Vector3(-4.0, 0.0, 33.0), Vector3(-4.0, 1.2, 39.0), 4.0, 0.4, "floor_worn")
	# steep slide ramp (30 deg) for sliding props
	b.ramp(Vector3(5.0, 0.0, 41.0), Vector3(5.0, 2.4, 35.0), 3.5, 0.4, "diamond_plate", {"surface": "metal"})
	# drop platform with stair access
	b.box(Vector3(14.0, 1.5, 40.0), Vector3(8.0, 3.0, 6.0), "wall_panel", {"dirt": 0.4})
	b.stairs(Vector3(14.0, 0, 46.0), 0.0, 2.6, 3.0, "floor_worn", {"rails": false, "side_mat": "wall_panel"})
	b.rail(Vector3(10.0, 3.0, 43.0), Vector3(10.0, 3.0, 37.0), 1.0)
	b.rail(Vector3(18.0, 3.0, 37.0), Vector3(18.0, 3.0, 43.0), 1.0)
	b.rail(Vector3(10.0, 3.0, 37.0), Vector3(18.0, 3.0, 37.0), 1.0)
	# ledges at different heights for jump / climb tests
	for i in 5:
		b.box(Vector3(-22.0 + i * 2.6, 0.25 * (i + 1), 50.0), Vector3(2.4, 0.5 * (i + 1), 3.0), "wall_dark", {"dirt": 0.4})
	# low walls and a pit-like trough for rolling objects
	b.box(Vector3(-5.0, 0.5, 48.0), Vector3(8.0, 1.0, 0.5), "wall_dark", {"dirt": 0.3})
	b.box(Vector3(-5.0, 0.5, 51.0), Vector3(8.0, 1.0, 0.5), "wall_dark", {"dirt": 0.3})
	b.box(Vector3(-9.2, 0.5, 49.5), Vector3(0.5, 1.0, 2.5), "wall_dark", {"dirt": 0.3})
	# gantry: two cross beams at y 8 across the hall carry rope anchor rings
	for x in [-18.0, 0.0, 18.0]:
		b.box(Vector3(x, 8.0, 42.0), Vector3(0.5, 0.5, 10.0), "wall_dark", {"collide": true, "dirt": 0.0})
		for z in [38.0, 42.0, 46.0]:
			b.box(Vector3(x, 7.6, z), Vector3(0.25, 0.3, 0.25), Mats.paint(Color(0.45, 0.46, 0.48), 0.4, 0.9), {"collide": true, "dirt": 0.0})
	b.box(Vector3(-9.0, 8.4, 36.2), Vector3(0.4, 0.4, 0.4), "wall_dark", {"collide": false})
	# painted floor markings: lanes
	for x in [-18.0, -8.0, 2.0, 12.0]:
		b.box(Vector3(x, 0.007, 41.0), Vector3(0.12, 0.012, 18.0), Mats.paint(Color(0.75, 0.75, 0.2), 0.8, 0.0), {"collide": false, "dirt": 0.0, "tint": 0.0})
	f.sign_text("PHYSICS TEST ZONE", Vector3(0, 7.2, 61.5), 180.0, 48)
	# default props for testing
	f.dp("cinder", -10.0, 0.1, 40.0)
	f.dp("cinder", -10.0, 0.3, 40.0, 25.0)
	f.dp("cinder", -10.0, 0.5, 40.0, 5.0)
	f.dp("ball", -4.0, 1.5, 39.8)
	f.dp("ball", -3.0, 1.5, 40.5)
	f.dp("crate", 5.0, 2.8, 35.5, 0.0)
	f.dp("barrel", 14.0, 3.45, 39.0)
	f.dp("crate_small", 12.5, 3.2, 41.0, 20.0)
	f.dp("plank", -5.0, 0.03, 44.0, 0.0)
	f.dp("glass_pane", -2.0, 0.88, 46.0, 90.0)

static func _roof_stair(b: MapBuilder, f: Facility) -> void:
	# outside, on the plaza side of the north facade, two flights (switchback) to the roof
	b.stairs(Vector3(-28.5, 0, 28.6), 270.0, 2.0, 5.5, "diamond_plate", {"rails": true})
	b.slab(-19.9, 25.2, -17.2, 29.9, 5.5, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})
	b.rail(Vector3(-17.2, 5.5, 25.2), Vector3(-17.2, 5.5, 29.9))
	b.rail(Vector3(-19.9, 5.5, 25.2), Vector3(-17.2, 5.5, 25.2))
	b.stairs(Vector3(-19.9, 5.5, 26.2), 90.0, 2.0, 5.5, "diamond_plate", {"rails": true})
	b.slab(-31, 25.2, -28.5, 30.0, H, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})
	b.rail(Vector3(-31, H, 25.2), Vector3(-28.5, H, 25.2))
	b.rail(Vector3(-31, H, 25.2), Vector3(-31, H, 30.0))
	# supports under the landings
	b.box(Vector3(-18.5, 2.7, 25.8), Vector3(0.6, 5.4, 0.6), "wall_dark", {"dirt": 0.6})
	b.box(Vector3(-29.7, 5.4, 25.8), Vector3(0.7, 10.8, 0.7), "wall_dark", {"dirt": 0.6})
	f.sign_text("ROOF", Vector3(-24.0, 3.1, 29.6), 0.0, 26)

static func _lights(b: MapBuilder, f: Facility) -> void:
	for x in [-18.0, 0.0, 18.0]:
		for z in [36.0, 46.0, 56.0]:
			f.lamp_model("hanging_industrial_lamp", Vector3(x, H - 2.2, z), 0.0, true, 14.0, 2.0, 0.45)
	for z in [34.0, 42.0, 50.0]:
		f.tube(Vector3(-28.5, 3.8, z), 3.0, false, false)
		f.tube(Vector3(28.5, 3.8, z), 3.0, false, false)

static func _props(f: Facility) -> void:
	f.dp("barrel", 24.0, 0.45, 34.0)
	f.dp("barrel", 25.0, 0.45, 34.4)
	f.dp("crate", 24.0, 0.4, 52.0 - 4.0, 10.0)
	f.dp("chair", -2.0, 0.47, 56.0, 30.0)
