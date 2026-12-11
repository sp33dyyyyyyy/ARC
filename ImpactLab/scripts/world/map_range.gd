class_name MapRange
extends RefCounted
## Shooting range east of the plaza: six lanes with paper/steel/plate/popper targets at
## 10/20/30 m, firing-line counters, a canopy walkway reached from the skywalk bridge,
## and the underground bunker's stairwell.

const X0 := 31.0
const X1 := 79.5
const LANES := [-20.0, -12.0, -4.0, 4.0, 12.0, 20.0]

static func build(b: MapBuilder, f: Facility) -> void:
	b.zone = "range"
	_ground_and_walls(b, f)
	_firing_line(b, f)
	_canopy(b, f)
	_targets(b, f)
	_bunker(b, f)
	_lights(b, f)

static func _ground_and_walls(b: MapBuilder, f: Facility) -> void:
	# ground slab; hole for the bunker stairwell (x 52..59.3, z 14.4..17.6)
	b.slab(X0, -30.5, X1, 30.5, 0.0, 0.6, "asphalt", [Rect2(52.0, 14.4, 7.3, 3.2)], {"surface": "gravel", "dirt": 0.2})
	# lane surface bands (concrete pads at the firing line)
	b.slab(X0, -26, 41, 26, 0.02, 0.05, "floor_worn", [], {"collide": false, "dirt": 0.0})
	# perimeter 9 m walls
	b.wall(true, -31.0, X0 - 0.5, X1 + 0.5, 0.0, 9.0, 1.0, "wall_board", [], {"dirt": 0.7})
	# the south wall has a 3 m doorway into the medical wing (x 54.5..57.5)
	b.wall(true, 31.0, X0 - 0.5, X1 + 0.5, 0.0, 9.0, 1.0, "wall_board", [{"from": 54.5, "to": 57.5, "bottom": 0.0, "top": 3.0, "kind": "door"}], {"dirt": 0.7})
	b.wall(false, 80.0, -31.5, 31.5, 0.0, 9.0, 1.0, "wall_board", [], {"dirt": 0.7})
	b.box(Vector3(55, 9.25, -31.0), Vector3(49.0, 0.5, 1.4), "wall_dark", {"dirt": 0.0})
	b.box(Vector3(55, 9.25, 31.0), Vector3(49.0, 0.5, 1.4), "wall_dark", {"dirt": 0.0})
	b.box(Vector3(80.0, 9.25, 0), Vector3(1.4, 0.5, 63.0), "wall_dark", {"dirt": 0.0})
	# buttress fins
	for x in [40.0, 52.0, 64.0, 76.0]:
		b.box(Vector3(x, 4.5, -30.2), Vector3(1.0, 9.0, 0.8), "wall_dark", {"dirt": 0.8})
		b.box(Vector3(x, 4.5, 30.2), Vector3(1.0, 9.0, 0.8), "wall_dark", {"dirt": 0.8})
	# backstop: sloped earth/concrete berm in front of the end wall
	b.box(Vector3(77.5, 1.5, 0), Vector3(3.0, 3.0, 61.0), "wall_dark", {"dirt": 0.4})
	b.ramp(Vector3(72.0, 0, 0), Vector3(76.0, 3.0, 0), 61.0, 0.3, "wall_dark")
	f.sign_text("RANGE  -  EAR PROTECTION ADVISED", Vector3(31.6, 5.2, 0.0), 270.0, 40)

static func _firing_line(b: MapBuilder, f: Facility) -> void:
	# counters (1.1 m) with a small lip, lane dividers (1.8 m, x 38..45)
	for z in LANES:
		b.box(Vector3(39.0, 0.55, z), Vector3(0.6, 1.1, 3.4), "wall_dark", {"dirt": 0.3})
		b.box(Vector3(39.0, 1.12, z), Vector3(0.9, 0.05, 3.8), "wall_dark", {"dirt": 0.0, "collide": false})
	for i in 7:
		var z := -24.0 + i * 8.0
		b.box(Vector3(41.5, 0.9, z), Vector3(7.0, 1.8, 0.3), "wall_board", {"dirt": 0.5})
	# distance stripes
	for x in [48.0, 58.0, 68.0]:
		b.box(Vector3(x, 0.03, 0), Vector3(0.2, 0.01, 52.0), Mats.paint(Color(0.85, 0.85, 0.8), 0.9, 0.0), {"collide": false, "dirt": 0.0, "tint": 0.0})
	for i in 3:
		f.sign_text("%d M" % (10 * (i + 1)), Vector3([48.0, 58.0, 68.0][i], 4.0, -30.4), 0.0, 60)
		f.sign_text("%d M" % (10 * (i + 1)), Vector3([48.0, 58.0, 68.0][i], 4.0, 30.4), 180.0, 60)

static func _canopy(b: MapBuilder, f: Facility) -> void:
	var y := 4.5
	b.slab(X0, -23.0, 38.5, 22.0, y, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})
	for z in [-22.0, -11.0, 0.0, 11.0, 21.5]:
		b.box(Vector3(38.0, (y - 0.45) * 0.5, z), Vector3(0.7, y - 0.45, 0.7), "wall_board", {"dirt": 0.6})
	b.box(Vector3(38.0, y - 0.7, 0), Vector3(0.5, 0.5, 45.0), "wall_dark", {"dirt": 0.0, "collide": false})
	# rails on the open edges (front edge, ends, bridge side open)
	b.rail(Vector3(38.5, y, -23), Vector3(38.5, y, 22))
	b.rail(Vector3(X0, y, 22), Vector3(38.5, y, 22))
	b.rail(Vector3(X0, y, -23), Vector3(34.2, y, -23))
	b.rail(Vector3(36.0, y, -23), Vector3(38.5, y, -23))
	# stairs down to the range, north end (south-bound = dir 180), x 33.8..36.2
	b.stairs(Vector3(35.0, 0, -29.5), 180.0, 2.4, y, "diamond_plate", {"rails": true})
	b.slab(33.8, -23.0, 36.2, -22.4, y, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})
	# canopy roof (a thin awning above the firing positions)
	b.box(Vector3(35.0, y + 3.6, 0.0), Vector3(7.0, 0.25, 40.0), "wall_dark", {"collide": false, "dirt": 0.0})
	for z in [-19.0, 0.0, 19.0]:
		b.box(Vector3(38.2, y + 1.8, z), Vector3(0.25, 3.6, 0.25), "wall_dark", {"dirt": 0.0})
	f.sign_text("FIRING LINE", Vector3(38.7, 6.0, -8.0), 270.0, 36)
	for z in [-16.0, -5.0, 5.0, 16.0]:
		f.add_light(Vector3(35.0, y + 3.2, z), 9.0, 1.2)
		b.box(Vector3(35.0, y + 3.45, z), Vector3(2.0, 0.06, 0.2), f.tube_mat, {"collide": false})

static func _targets(b: MapBuilder, f: Facility) -> void:
	var kinds := ["paper", "steel", "plate", "popper", "paper", "steel"]
	var dist := [48.0, 58.0, 68.0]
	for i in 6:
		for j in 3:
			var k: String = kinds[(i + j) % 6]
			f.target(k, Vector3(dist[j], 0.0, LANES[i]), -90.0)

static func _bunker(b: MapBuilder, f: Facility) -> void:
	# underground bunker at the end of T3: x 34..52, z 6..18, stairs up at z 16
	var FY := MapSublevel.FY
	b.slab(34, 6, 52, 18, FY, 0.6, "floor_worn", [], {"dirt": 0.3})
	MapSublevel._walls(b, 34, 6, 52, 18, {"w": [MapSublevel._op(13.0, 16.0)], "e": [MapSublevel._op(14.2, 17.8, 6.0)]})
	# stairs east-bound, width 3, top at x ~ 59.3, hole x 52..61
	b.stairs(Vector3(50.0, FY, 16.0), 270.0, 3.0, 6.0, "floor_worn", {"rails": false, "side_mat": "wall_dark"})
	b.wall(true, 14.2, 50.0, 59.5, FY - 0.6, 6.6, 0.4, "wall_board", [], {"occluder": false})
	b.wall(true, 17.8, 50.0, 59.5, FY - 0.6, 6.6, 0.4, "wall_board", [], {"occluder": false})
	b.rail(Vector3(52.0, 0, 14.4), Vector3(59.3, 0, 14.4))
	b.rail(Vector3(52.0, 0, 17.6), Vector3(59.3, 0, 17.6))
	# the bunker fills the floor space east of the stair foot, so keep the stair mouth clear:
	# fill under the stair base with a box wall so props can't fall behind it
	f.add_light(Vector3(42, -1.4, 12), 11.0, 1.4)
	f.add_light(Vector3(47, -1.4, 10), 9.0, 1.0)
	b.box(Vector3(42, -1.0, 12), Vector3(5.0, 0.08, 0.2), f.tube_mat, {"collide": false})
	# bunker interior: benches and a target-control table
	b.box(Vector3(40, FY + 0.5, 8.0), Vector3(6.0, 1.0, 1.0), "wall_dark", {"dirt": 0.4})
	b.box(Vector3(44, FY + 1.0, 17.0), Vector3(4.0, 2.0, 0.8), "rust_metal", {"surface": "metal"})
	b.interior(Vector3(34, FY, 6), Vector3(52, 0, 18), "tunnel")
	f.sign_text("RANGE BUNKER", Vector3(34.3, FY + 3.4, 10.0), 90.0, 36)
	f.dp("crate", 38.0, FY + 0.4, 8.0, 12.0)
	f.dp("barrel", 50.0, FY + 0.45, 7.0)
	f.dp("table", 46.0, FY + 0.43, 8.0, 0.0)

static func _lights(b: MapBuilder, f: Facility) -> void:
	for p in [Vector2(46, -26), Vector2(46, 26), Vector2(62, -26), Vector2(62, 26), Vector2(74, -26), Vector2(74, 26)]:
		b.box(Vector3(p.x, 3.5, p.y), Vector3(0.3, 7.0, 0.3), "wall_dark", {"dirt": 0.4})
		f.lamp_model("security_light", Vector3(p.x, 6.9, p.y), 0.0, true, 22.0, 2.2, 2.2)
	f.dp("table", 36.0, 0.43, -26.0, 0.0)
	f.dp("crate_small", 36.0, 0.9, -26.0, 20.0)
	f.dp("crate", 45.0, 0.4, 27.0, 5.0)
	f.dp("barrel", 47.0, 0.45, 27.0)
