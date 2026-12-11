class_name MapBlockA
extends RefCounted
## Block A: three-storey brutalist concrete block on the north side of the plaza.
## West wing / central atrium / east wing, glass roof over the atrium, switchback
## stairs and bridges, a stair tower to the roof, rooftop plant and parapet.
##
## Levels: L0 y=0, L1 y=4.5, L2 y=9.0, roof y=13.5.  Interior z -52 .. -30.8.

const Y := [0.0, 4.5, 9.0]
const ZN := -52.0
const ZS := -30.8
const SLAB := 0.5

static func build(b: MapBuilder, f: Facility) -> void:
	b.zone = "blocka"
	_floors(b)
	_exterior(b, f)
	_bay_walls(b)
	_rooms(b, f)
	_atrium(b, f)
	_east_stairs(b, f)
	_roof(b, f)
	_lights(b, f)
	_props(f)
	# audio / ambience volumes
	for i in 3:
		b.interior(Vector3(-30, Y[i], ZN), Vector3(-10, Y[i] + 4.0, ZS), "indoor")
		b.interior(Vector3(10, Y[i], ZN), Vector3(30, Y[i] + 4.0, ZS), "indoor")
	b.interior(Vector3(-10, 0, ZN), Vector3(10, 13.0, ZS), "hall")

static func _floors(b: MapBuilder) -> void:
	# L0: ground slab over the sublevel, with the stairwell from tunnel T1
	b.slab(-31, -52.8, 31, -30.0, 0.0, 0.6, "floor_worn", [Rect2(-24.3, -47.6, 10.3, 3.2)])
	# L1 and L2: atrium void in the middle
	for lv in [1, 2]:
		var holes: Array = [Rect2(-8, -50, 16, 17)]
		if lv == 2:
			holes.append(Rect2(24.4, -48.3, 2.6, 7.3))      # stair 4 opening (L1 -> L2)
		b.slab(-30, -52, 30, ZS, Y[lv], SLAB, "floor_worn", holes)
	# roof slab: holes for atrium skylight and the roof stair
	b.slab(-31, -52.8, 31, -30.0, 13.5, 0.6, "floor_rough", [Rect2(-8, -50, 16, 17), Rect2(24.4, -43.5, 2.6, 8.5)], {"occluder": false})

static func _exterior(b: MapBuilder, f: Facility) -> void:
	# --- south facade (z -30.4), thick 0.8, with level openings
	for lv in 3:
		var y0: float = Y[lv]
		var h := 4.0 if lv < 2 else 3.9
		var ops: Array = []
		if lv == 0:
			ops = [{"from": -24.0, "to": -17.0, "bottom": 0.0, "top": 3.4, "kind": "door"},
				{"from": 17.0, "to": 24.0, "bottom": 0.0, "top": 3.4, "kind": "door"},
				{"from": -2.5, "to": 2.5, "bottom": 0.0, "top": 3.6, "kind": "door"},
				{"from": -29.0, "to": -26.0, "bottom": 1.2, "top": 3.2, "kind": "window"},
				{"from": 26.0, "to": 29.0, "bottom": 1.2, "top": 3.2, "kind": "window"},
				{"from": -14.0, "to": -11.0, "bottom": 1.2, "top": 3.2, "kind": "window"},
				{"from": 11.0, "to": 14.0, "bottom": 1.2, "top": 3.2, "kind": "window"}]
		elif lv == 1:
			ops = [{"from": 26.0, "to": 29.0, "bottom": 0.0, "top": 3.2, "kind": "door"},
				{"from": -28.0, "to": -22.0, "bottom": 0.9, "top": 3.4, "kind": "window"},
				{"from": -20.0, "to": -14.0, "bottom": 0.9, "top": 3.4, "kind": "window"},
				{"from": -7.0, "to": 7.0, "bottom": 0.9, "top": 3.6, "kind": "window"},
				{"from": 14.0, "to": 20.0, "bottom": 0.9, "top": 3.4, "kind": "window"},
				{"from": 22.0, "to": 24.0, "bottom": 0.9, "top": 3.4, "kind": "window"}]
		else:
			ops = [{"from": -28.0, "to": -12.0, "bottom": 1.0, "top": 3.2, "kind": "window"},
				{"from": 12.0, "to": 28.0, "bottom": 1.0, "top": 3.2, "kind": "window"},
				{"from": -7.0, "to": 7.0, "bottom": 1.0, "top": 3.2, "kind": "window"}]
		b.wall(true, -30.4, -31.0, 31.0, y0, h, 0.8, "wall_board", ops)
	# entrance doors (sliding) on the plaza-facing side of the facade
	f.door(Vector3(-20.5, 1.7, -30.0), Vector3(7.3, 3.4, 0.25), "slide", 0.0)
	f.door(Vector3(20.5, 1.7, -30.0), Vector3(7.3, 3.4, 0.25), "slide", 0.0)
	f.door(Vector3(0, 1.8, -30.0), Vector3(5.3, 3.6, 0.25), "roller", 0.0)
	# slab edges / spandrels between levels (heavy horizontal bands)
	for lv in [1, 2]:
		b.box(Vector3(0, Y[lv] + 0.0, -30.35), Vector3(62.0, 0.5, 1.0), "wall_dark", {"dirt": 0.0, "tint": 0.03})
	b.box(Vector3(0, 13.65, -30.4), Vector3(62.0, 0.4, 1.0), "wall_dark", {"dirt": 0.0})
	# brise-soleil fins projecting 1.2 m from the facade
	for i in range(-5, 6):
		var x := i * 5.2
		if absf(x) < 3.3 and absf(x) > 0.0:
			continue
		b.box(Vector3(x, 6.75, -31.0), Vector3(0.6, 13.5, 1.2), "wall_board", {"dirt": 0.9})
	# north, west, east walls
	for lv in 3:
		var y0: float = Y[lv]
		var h := 4.0 if lv < 2 else 3.9
		b.wall(true, -52.4, -31.0, 31.0, y0, h, 0.8, "wall_board",
			[{"from": -20.0, "to": -14.0, "bottom": 2.6, "top": 3.6, "kind": "window"}, {"from": 14.0, "to": 20.0, "bottom": 2.6, "top": 3.6, "kind": "window"}] if lv > 0 else [])
		b.wall(false, -30.5, ZN, ZS, y0, h, 1.0, "wall_board", [])
		b.wall(false, 30.5, ZN, ZS, y0, h, 1.0, "wall_board", [])
	# corner pylons
	for sx in [-1.0, 1.0]:
		b.box(Vector3(sx * 30.6, 6.75, -30.5), Vector3(1.6, 13.5, 1.6), "wall_dark", {"dirt": 0.8})
		b.box(Vector3(sx * 30.6, 6.75, -52.3), Vector3(1.6, 13.5, 1.6), "wall_dark", {"dirt": 0.8})
	f.sign_text("BLOCK A", Vector3(-20.5, 3.9, -31.5), 0.0, 40)
	f.sign_text("BLOCK A", Vector3(20.5, 3.9, -31.5), 0.0, 40)

static func _bay_walls(b: MapBuilder) -> void:
	for sx in [-10.0, 10.0]:
		for lv in 3:
			var y0: float = Y[lv]
			var h := 4.0 if lv < 2 else 3.9
			var ops: Array = []
			match lv:
				0: ops = [{"from": -40.0, "to": -36.0, "bottom": 0.0, "top": 3.2, "kind": "door"}, {"from": -49.0, "to": -46.0, "bottom": 0.0, "top": 3.2, "kind": "door"}]
				1: ops = [{"from": -45.5, "to": -41.5, "bottom": 0.0, "top": 3.2, "kind": "door"}] if sx < 0.0 else [{"from": -45.0, "to": -41.0, "bottom": 0.0, "top": 3.2, "kind": "door"}, {"from": -36.0, "to": -33.0, "bottom": 0.0, "top": 3.2, "kind": "door"}]
				2: ops = [{"from": -37.0, "to": -34.0, "bottom": 0.0, "top": 3.2, "kind": "door"}]
			b.wall(false, sx, ZN, ZS, y0, h, 0.5, "wall_panel", ops)

static func _rooms(b: MapBuilder, f: Facility) -> void:
	# --- west wing
	# L0 storage hall: four columns
	for x in [-25.0, -15.0]:
		for z in [-47.0, -37.0]:
			b.pillar(Vector2(x, z), 0.0, 4.0, 0.9)
	# L1 offices: partition with door
	b.wall(true, -41.0, -30.0, -10.0, 4.5, 4.0, 0.3, "wall_panel", [{"from": -22.0, "to": -19.0, "bottom": 0.0, "top": 2.5, "kind": "door"}])
	b.wall(false, -20.0, -52.0, -41.0, 4.5, 4.0, 0.3, "wall_panel", [{"from": -47.0, "to": -44.0, "bottom": 0.0, "top": 2.5, "kind": "door"}])
	# L2: one large empty test chamber (kept clear), with two pillars
	for z in [-47.0, -36.0]:
		b.pillar(Vector2(-20.0, z), 9.0, 12.9, 0.9)
	# --- east wing
	# L0: big empty experimentation room, four columns
	for x in [15.0, 25.0]:
		for z in [-47.0, -37.0]:
			b.pillar(Vector2(x, z), 0.0, 4.0, 0.9)
	# L1: corridor along the facade with two rooms behind
	b.wall(true, -38.0, 10.0, 24.0, 4.5, 4.0, 0.3, "wall_panel",
		[{"from": 13.0, "to": 15.5, "bottom": 0.0, "top": 2.5, "kind": "door"}, {"from": 19.0, "to": 21.5, "bottom": 0.0, "top": 2.5, "kind": "door"}])
	b.wall(false, 20.0, -52.0, -38.0, 4.5, 4.0, 0.3, "wall_panel", [{"from": -47.0, "to": -44.0, "bottom": 0.0, "top": 2.5, "kind": "door"}])
	# L2: partition with door and a range-control style window
	b.wall(true, -40.0, 10.0, 24.0, 9.0, 3.9, 0.3, "wall_panel", [{"from": 14.0, "to": 17.0, "bottom": 0.0, "top": 2.5, "kind": "door"}, {"from": 19.0, "to": 22.0, "bottom": 1.0, "top": 2.6, "kind": "window"}])

static func _atrium(b: MapBuilder, f: Facility) -> void:
	# Stair 1: L0 -> L1 on the west side, north-bound, then a landing and a bridge across the void
	b.stairs(Vector3(-6.1, 0, -33.5), 0.0, 2.4, 4.5, "diamond_plate", {"rails": true, "side_mat": "wall_dark"})
	b.slab(-8, -46.5, -4.2, -40.5, 4.5, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})
	b.slab(-4.2, -46.5, 4.2, -43.5, 4.5, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})     # bridge
	b.slab(4.2, -46.5, 8, -37.5, 4.5, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})
	b.rail(Vector3(-8, 4.5, -46.5), Vector3(-4.2, 4.5, -46.5))
	b.rail(Vector3(-4.2, 4.5, -46.5), Vector3(4.2, 4.5, -46.5))
	b.rail(Vector3(-4.2, 4.5, -43.5), Vector3(4.2, 4.5, -43.5))
	b.rail(Vector3(-4.2, 4.5, -43.5), Vector3(-4.2, 4.5, -40.5))
	b.rail(Vector3(4.2, 4.5, -46.5), Vector3(8, 4.5, -46.5))
	b.rail(Vector3(4.2, 4.5, -37.5), Vector3(4.2, 4.5, -43.5))
	b.rail(Vector3(-8, 4.5, -40.5), Vector3(-4.2, 4.5, -40.5))
	# open edge of the L1 floor along the atrium (north + south + west + east sides)
	b.rail(Vector3(-8, 4.5, -33), Vector3(8, 4.5, -33))
	b.rail(Vector3(-8, 4.5, -50), Vector3(8, 4.5, -50))
	b.rail(Vector3(-8, 4.5, -50), Vector3(-8, 4.5, -46.5))
	b.rail(Vector3(-8, 4.5, -40.5), Vector3(-8, 4.5, -33))
	b.rail(Vector3(8, 4.5, -50), Vector3(8, 4.5, -46.5))
	b.rail(Vector3(8, 4.5, -37.5), Vector3(8, 4.5, -33))
	# Stair 2: L1 -> L2 on the east side, south-bound
	b.stairs(Vector3(6.1, 4.5, -44.0), 180.0, 2.4, 4.5, "diamond_plate", {"rails": true, "side_mat": "wall_dark"})
	b.slab(4.2, -37.2, 8, -33, 9.0, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})
	b.slab(-8, -37.0, 4.2, -34.0, 9.0, 0.45, "diamond_plate", [], {"surface": "metal", "dirt": 0.0})      # L2 bridge
	b.rail(Vector3(-8, 9, -37), Vector3(4.2, 9, -37))
	b.rail(Vector3(-8, 9, -34), Vector3(4.2, 9, -34))
	b.rail(Vector3(4.2, 9, -37.2), Vector3(8, 9, -37.2))
	b.rail(Vector3(4.2, 9, -33), Vector3(8, 9, -33))
	b.rail(Vector3(-8, 9, -50), Vector3(8, 9, -50))
	b.rail(Vector3(-8, 9, -50), Vector3(-8, 9, -37))
	b.rail(Vector3(8, 9, -50), Vector3(8, 9, -37.2))
	# supports: two concrete columns carrying the bridge
	for x in [-1.0]:
		b.pillar(Vector2(x, -45.0), 0.0, 4.0, 0.8)
	b.pillar(Vector2(-1.0, -35.5), 0.0, 8.6, 0.8)
	# glass roof panes over the atrium
	for ix in 2:
		for iz in 2:
			f.skylight(Vector3(-4.0 + ix * 8.0, 13.45, -45.5 + iz * 8.5), Vector2(7.6, 8.1))

static func _east_stairs(b: MapBuilder, f: Facility) -> void:
	# stair 4: L1 -> L2, north-bound at x 25.7
	b.stairs(Vector3(25.7, 4.5, -41.0), 0.0, 2.4, 4.5, "diamond_plate", {"rails": true, "side_mat": "wall_dark"})
	b.rail(Vector3(24.4, 9.0, -48.3), Vector3(27.0, 9.0, -48.3))
	b.rail(Vector3(24.4, 9.0, -41.0), Vector3(27.0, 9.0, -41.0))
	# stair 3: L2 -> roof, north-bound
	b.stairs(Vector3(25.7, 9.0, -35.0), 0.0, 2.4, 4.5, "diamond_plate", {"rails": true, "side_mat": "wall_dark"})
	b.rail(Vector3(24.4, 13.5, -43.5), Vector3(27.0, 13.5, -43.5))
	b.rail(Vector3(24.4, 13.5, -35.0), Vector3(27.0, 13.5, -35.0))

static func _roof(b: MapBuilder, f: Facility) -> void:
	var y := 13.5
	# parapet 1.5 m (not jumpable)
	b.wall(true, -52.3, -31.0, 31.0, y, 1.5, 0.5, "wall_dark", [], {"dirt": 0.0})
	b.wall(true, -30.25, -31.0, 31.0, y, 1.5, 0.5, "wall_dark", [], {"dirt": 0.0})
	b.wall(false, -30.75, -52.3, -30.25, y, 1.5, 0.5, "wall_dark", [], {"dirt": 0.0})
	b.wall(false, 30.75, -52.3, -30.25, y, 1.5, 0.5, "wall_dark", [], {"dirt": 0.0})
	# rooftop plant: HVAC units, vents, water tank
	for p in [Vector3(-22, 0, -46), Vector3(-14, 0, -46), Vector3(18, 0, -48)]:
		b.box(Vector3(p.x, y + 1.0, p.z), Vector3(5.0, 2.0, 3.0), "corrugated", {"surface": "metal", "dirt": 0.4})
		b.box(Vector3(p.x, y + 2.1, p.z), Vector3(4.6, 0.2, 2.6), "wall_dark", {"dirt": 0.0})
	b.box(Vector3(-22, y + 3.0, -36), Vector3(5.0, 6.0, 5.0), "rust_metal", {"surface": "metal", "dirt": 0.4})
	b.box(Vector3(-4, y + 0.6, -34), Vector3(1.2, 1.2, 8.0), "diamond_plate", {"surface": "metal"})
	# low walls creating cover on the roof
	b.box(Vector3(8, y + 0.6, -42), Vector3(0.5, 1.2, 8.0), "wall_dark", {"dirt": 0.0})
	b.box(Vector3(14, y + 0.6, -36), Vector3(6.0, 1.2, 0.5), "wall_dark", {"dirt": 0.0})
	f.lamp_model("security_light", Vector3(-28, y + 3.0, -33), 0.0, true, 14.0, 2.0, 2.0)
	f.lamp_model("security_light", Vector3(28, y + 3.0, -50), 180.0, true, 14.0, 2.0, 2.0)
	b.box(Vector3(-28, y + 1.5, -33), Vector3(0.2, 3.0, 0.2), "wall_dark", {"dirt": 0.0})
	b.box(Vector3(28, y + 1.5, -50), Vector3(0.2, 3.0, 0.2), "wall_dark", {"dirt": 0.0})
	b.zone = "blocka_roof"

static func _lights(b: MapBuilder, f: Facility) -> void:
	for lv in 3:
		var yy: float = Y[lv] + 3.85
		if lv == 2:
			yy = 12.75
		for x in [-20.0, 20.0]:
			f.tube(Vector3(x, yy, -36.0), 5.0, true, true, 10.0, 1.3)
			f.tube(Vector3(x, yy, -46.0), 5.0, true, true, 10.0, 1.3)
	# atrium hanging lamps
	f.lamp_model("hanging_industrial_lamp", Vector3(0, 11.5, -41), 0.0, true, 14.0, 2.4, 0.5)
	f.lamp_model("hanging_industrial_lamp", Vector3(0, 7.0, -41), 0.0, false, 10.0, 1.0, 0.5)
	f.lamp_model("hanging_industrial_lamp", Vector3(0, 3.7, -36), 0.0, true, 11.0, 1.6, 0.5)

static func _props(f: Facility) -> void:
	# L0 west storage: crates and barrels
	f.dp("crate", -27.0, 0.4, -44.0, 10.0)
	f.dp("crate", -27.0, 0.4, -42.9, 30.0)
	f.dp("crate", -27.0, 1.2, -43.5, 5.0)
	f.dp("crate_small", -26.5, 0.22, -39.0, 15.0)
	f.dp("barrel", -22.0, 0.45, -50.0)
	f.dp("barrel", -21.0, 0.45, -50.5)
	f.dp("barrel", -20.0, 0.45, -50.0)
	# L1 offices
	f.dp("table", -25.0, 4.93, -36.0, 0.0)
	f.dp("chair", -25.0, 4.97, -34.8, 180.0)
	f.dp("table", -16.0, 4.93, -36.0, 90.0)
	f.dp("chair", -17.2, 4.97, -36.0, 90.0)
	# east L0 test room
	f.dp("cinder", 22.0, 0.1, -44.0)
	f.dp("cinder", 22.0, 0.3, -44.0, 30.0)
	f.dp("glass_pane", 16.0, 0.88, -36.0, 90.0)
