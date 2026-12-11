class_name MapPlaza
extends RefCounted
## The central courtyard, perimeter walls, ziggurat, ramps, test ledges, lamp
## posts and the elevated skywalk that links Block A, Hall B and the range.

const WALL_H := 9.0

static func build(b: MapBuilder, f: Facility) -> void:
	b.zone = "plaza"
	_floor(b)
	_perimeter(b, f)
	_ziggurat(b, f)
	_test_area(b, f)
	_furniture(b, f)
	_lamp_posts(b, f)
	_markings(b)
	_default_props(f)
	b.zone = "skywalk"
	_skywalk(b, f)
	f.sign_text("CONCRETE WORKS", Vector3(0, 6.6, -29.5), 0.0, 96, Color(0.85, 0.86, 0.85))

static func _floor(b: MapBuilder) -> void:
	# centre in worn smooth concrete, rest in paving; trench hole at x -22..-12 for the sublevel ramp
	b.slab(-12, -12, 12, 12, 0.0, 0.6, "floor_worn")
	b.slab(-30, -30, -12, 30, 0.0, 0.6, "paving", [Rect2(-22, -3.0, 10, 6.0)])
	b.slab(12, -30, 30, 30, 0.0, 0.6, "paving")
	b.slab(-12, -30, 12, -12, 0.0, 0.6, "paving")
	b.slab(-12, 12, 12, 30, 0.0, 0.6, "paving")

static func _perimeter(b: MapBuilder, f: Facility) -> void:
	# West retaining wall with the terrace gate (z 8..14)
	b.wall(false, -30.5, -30.0, 30.0, 0.0, WALL_H, 1.0, "wall_board",
		[{"from": 8.0, "to": 14.0, "bottom": 0.0, "top": 5.0, "kind": "door"}])
	f.door(Vector3(-29.75, 2.5, 11.0), Vector3(6.3, 5.0, 0.3), "slide", 90.0)
	# East wall with the range gate (z -3..3) and the skywalk bridge opening (z 12..15 at y 4.5..7.5)
	b.wall(false, 30.5, -30.0, 30.0, 0.0, WALL_H, 1.0, "wall_board",
		[{"from": -3.0, "to": 3.0, "bottom": 0.0, "top": 5.5, "kind": "door"},
		 {"from": 12.0, "to": 15.0, "bottom": 4.5, "top": 7.5, "kind": "gap"}])
	f.door(Vector3(29.75, 2.75, 0.0), Vector3(6.3, 5.5, 0.3), "slide", 90.0)
	# buttresses (brutalist fins) on the plaza faces
	for z in [-24.0, -16.0, -8.0, 8.0, 16.0, 24.0]:
		b.box(Vector3(-29.2, 4.5, z), Vector3(0.8, 9.0, 1.0), "wall_dark", {"dirt": 0.8})
		b.box(Vector3(29.2, 4.5, z), Vector3(0.8, 9.0, 1.0), "wall_dark", {"dirt": 0.8})
	# parapet cap on the retaining wall for a heavy silhouette
	b.box(Vector3(-30.3, WALL_H + 0.25, 0), Vector3(1.4, 0.5, 60.6), "wall_dark", {"dirt": 0.0})
	b.box(Vector3(30.3, WALL_H + 0.25, 0), Vector3(1.4, 0.5, 60.6), "wall_dark", {"dirt": 0.0})

static func _ziggurat(b: MapBuilder, f: Facility) -> void:
	# Tier 1: 18 x 18, top 1.2.  Tier 2: 10 x 10, top 2.4.  Stairs south, ramps east/west.
	b.box(Vector3(0, 0.6, -6), Vector3(18, 1.2, 18), "wall_panel", {"dirt": 0.5})
	b.box(Vector3(0, 1.8, -6), Vector3(10, 1.2, 10), "wall_panel", {"dirt": 0.2})
	b.stairs(Vector3(0, 0, 5.0), 0.0, 4.0, 1.2, "floor_worn", {"rails": false, "side_mat": "wall_panel"})
	b.stairs(Vector3(0, 1.2, 0.96), 0.0, 3.0, 1.2, "floor_worn", {"rails": false, "side_mat": "wall_panel"})
	b.ramp(Vector3(-17.5, 0, -6), Vector3(-9, 1.2, -6), 5.0, 0.4, "floor_worn")
	b.ramp(Vector3(17.5, 0, -6), Vector3(9, 1.2, -6), 5.0, 0.4, "floor_worn")
	# a sign and a few props on the top tier
	f.sign_text("TEST PLATFORM", Vector3(0, 2.9, 0.2), 0.0, 40, Color(0.9, 0.9, 0.88))

static func _test_area(b: MapBuilder, f: Facility) -> void:
	# NE quadrant: launch ramp, ledge platform, graded ledges and a drop wall
	b.box(Vector3(22, 1.0, -18), Vector3(8, 2.0, 6), "wall_panel", {"dirt": 0.5})            # ledge platform top y=2
	b.ramp(Vector3(12, 0, -18), Vector3(18, 2.0, -18), 4.0, 0.4, "floor_worn")                # 18.4 deg ramp up
	b.stairs(Vector3(22, 0, -12), 0.0, 3.0, 2.0, "floor_worn", {"rails": false, "side_mat": "wall_panel"})
	b.rail(Vector3(18, 2.0, -21), Vector3(26, 2.0, -21), 1.0)
	b.rail(Vector3(26, 2.0, -21), Vector3(26, 2.0, -15), 1.0)
	b.rail(Vector3(18, 2.0, -15), Vector3(19.0, 2.0, -15), 1.0)
	# graded ledges (accessible, jump-able)
	for i in 4:
		b.box(Vector3(10 + i * 2.2, 0.2 + i * 0.2, -9.5), Vector3(2.0, 0.4 + i * 0.4, 3.0), "wall_dark", {"dirt": 0.4})
	# freestanding tall slabs forming a maze in the NW quadrant
	b.box(Vector3(-22, 2.0, -22), Vector3(10, 4.0, 0.7), "wall_board", {"dirt": 0.8})
	b.box(Vector3(-16.5, 2.0, -16), Vector3(0.7, 4.0, 11), "wall_board", {"dirt": 0.8})
	b.box(Vector3(-24, 2.0, -12), Vector3(8, 4.0, 0.7), "wall_board", {"dirt": 0.8})
	b.box(Vector3(-11, 1.5, -22), Vector3(0.7, 3.0, 8), "wall_board", {"dirt": 0.8})
	# a half-pipe style bowl: two ramps facing each other in the SW
	b.ramp(Vector3(-26, 0, 20), Vector3(-20, 1.6, 20), 6.0, 0.4, "floor_worn")
	b.ramp(Vector3(-14, 0, 20), Vector3(-20, 1.6, 20), 6.0, 0.4, "floor_worn")

static func _furniture(b: MapBuilder, f: Facility) -> void:
	# concrete benches and planters
	for p in [Vector3(-8, 0, 16), Vector3(8, 0, 16), Vector3(-8, 0, 26), Vector3(8, 0, 26), Vector3(-26, 0, -26), Vector3(26, 0, -4)]:
		b.box(p + Vector3(0, 0.25, 0), Vector3(3.2, 0.5, 0.7), "wall_dark", {"dirt": 0.3})
	for p in [Vector3(-18, 0, 5), Vector3(18, 0, 6), Vector3(-6, 0, 10), Vector3(6, 0, 10)]:
		b.box(p + Vector3(0, 0.45, 0), Vector3(2.2, 0.9, 2.2), "wall_board", {"dirt": 0.4})
		b.box(p + Vector3(0, 0.92, 0), Vector3(1.8, 0.06, 1.8), "floor_rough", {"collide": false, "dirt": 0.0})
	# jersey-style barriers across the south approach
	for x in [-14.0, -10.0, 10.0, 14.0]:
		b.box(Vector3(x, 0.4, 19), Vector3(3.0, 0.8, 0.5), "wall_dark", {"dirt": 0.5})
	# drainage grates
	for z in [-26.0, 0.0, 26.0]:
		b.box(Vector3(-27.5, 0.01, z), Vector3(0.6, 0.02, 4.0), "diamond_plate", {"collide": false, "dirt": 0.0, "surface": "metal"})

static func _lamp_posts(b: MapBuilder, f: Facility) -> void:
	for p in [Vector2(-24, -24), Vector2(24, -24), Vector2(-24, 24), Vector2(24, 24), Vector2(0, -26), Vector2(0, 26), Vector2(-24, 0), Vector2(24, 0)]:
		b.box(Vector3(p.x, 3.5, p.y), Vector3(0.3, 7.0, 0.3), "wall_dark", {"dirt": 0.4})
		b.box(Vector3(p.x, 0.15, p.y), Vector3(0.7, 0.3, 0.7), "wall_dark", {"dirt": 0.2})
		f.lamp_model("security_light", Vector3(p.x, 6.9, p.y), 0.0, true, 18.0, 2.2, 2.2)

static func _markings(b: MapBuilder) -> void:
	var haz := Mats.m("hazard")
	# spawn square with hazard corners
	for sx in [-1.0, 1.0]:
		b.box(Vector3(sx * 3.0, 0.007, 22), Vector3(0.12, 0.012, 6.0), "wall_dark", {"collide": false, "dirt": 0.0, "tint": 0.0})
	b.box(Vector3(0, 0.007, 19.1), Vector3(6.1, 0.012, 0.12), "wall_dark", {"collide": false, "dirt": 0.0, "tint": 0.0})
	b.box(Vector3(0, 0.007, 24.9), Vector3(6.1, 0.012, 0.12), "wall_dark", {"collide": false, "dirt": 0.0, "tint": 0.0})
	for i in 6:
		b.box(Vector3(-27.0 + i * 0.6, 0.007, 11.0), Vector3(0.3, 0.012, 1.0), haz if i % 2 == 0 else Mats.paint(Color(0.05, 0.05, 0.05), 0.8, 0.0), {"collide": false, "dirt": 0.0, "tint": 0.0})

static func _default_props(f: Facility) -> void:
	f.dp("crate", -8.0, 0.4, 12.0, 15.0)
	f.dp("crate", -7.1, 0.4, 12.2, 40.0)
	f.dp("crate_small", -7.6, 1.0, 12.1, 5.0)
	f.dp("barrel", 8.0, 0.45, 12.0)
	f.dp("barrel", 8.9, 0.45, 12.4)
	f.dp("barrel", 8.4, 0.45, 13.3)
	f.dp("table", 14.0, 0.43, 24.0, 20.0)
	f.dp("chair", 14.0, 0.47, 25.1, 180.0)
	f.dp("cinder", 0.0, 0.1, 14.0)
	f.dp("cinder", 0.0, 0.3, 14.0, 20.0)
	f.dp("ball", 3.0, 0.2, 10.0)
	f.dp("plank", -3.0, 0.03, 12.0, 90.0)
	f.dp("glass_pane", 4.0, 0.88, 6.0)
	f.dp("glass_pane", 6.0, 0.88, 6.0)

# ------------------------------------------------------------------ skywalk

static func _skywalk(b: MapBuilder, f: Facility) -> void:
	var y := 4.5
	# main deck, 3 m wide, runs along the east side from Block A to Hall B
	b.slab(26, -30, 29, 30, y, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})
	for z in [-21.0, -10.0, 0.0, 10.0, 21.0]:
		b.box(Vector3(27.5, (y - 0.45) * 0.5, z), Vector3(0.9, y - 0.45, 0.9), "wall_board", {"dirt": 0.7})
		b.box(Vector3(27.5, y - 0.65, z), Vector3(3.0, 0.4, 0.5), "wall_dark", {"dirt": 0.0})
	# stair up from the plaza (z 12 -> 19) with a landing that joins the deck
	b.stairs(Vector3(24.2, 0, 12.0), 180.0, 2.4, y, "diamond_plate", {"rails": true, "side_mat": "wall_dark"})
	b.slab(23, 19.0, 26, 22, y, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})
	b.rail(Vector3(23, y, 19.0), Vector3(23, y, 22.0))
	b.rail(Vector3(23, y, 22.0), Vector3(26, y, 22.0))
	# edge rails (gaps at the landing on the west side and at the bridge to the range on the east)
	b.rail(Vector3(26, y, -30), Vector3(26, y, 19))
	b.rail(Vector3(26, y, 22), Vector3(26, y, 30))
	b.rail(Vector3(29, y, -30), Vector3(29, y, 12))
	b.rail(Vector3(29, y, 15), Vector3(29, y, 30))
	# bridge to the range canopy (z 12..15) through the east wall
	b.slab(29, 12, 38, 15, y, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})
	# deck lights
	for z in [-24.0, -8.0, 8.0, 24.0]:
		f.add_light(Vector3(27.5, y + 2.2, z), 9.0, 1.2)
		b.box(Vector3(27.5, y + 2.4, z), Vector3(0.15, 0.1, 0.5), f.tube_mat, {"collide": false})
		b.box(Vector3(27.5, y + 1.2, z), Vector3(0.1, 2.4, 0.1), "wall_dark", {"collide": false})
	f.sign_text("SKYWALK  A <> B", Vector3(26.2, y + 1.6, -1.0), 90.0, 36)
