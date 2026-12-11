class_name MapSublevel
extends RefCounted
## Underground level (floor top y = -6): entry ramp from the plaza, the large
## experiment room R1 (with skylights from the west terrace above), concrete
## tunnels T1 (to Block A), T2 (to Hall B) and T3 (to the range bunker), plus
## three storage rooms. Also builds the west terrace roof of R1.

const FY := -6.0           # floor top
const CH := 5.4            # clear height (ceiling underside at y = -0.6)
const WT := 0.5            # tunnel wall thickness

static func build(b: MapBuilder, f: Facility) -> void:
	b.zone = "sublevel"
	_fillers(b)
	_entry(b, f)
	_r1(b, f)
	_tunnels(b, f)
	_rooms(b, f)
	_stairs_up(b, f)
	b.interior(Vector3(-65, FY, -50), Vector3(55, -0.5, 50), "tunnel")
	b.zone = "terrace"
	_terrace(b, f)

## strips closing the 1 m gaps under the plaza's side walls
static func _fillers(b: MapBuilder) -> void:
	b.slab(-31, -30.5, -30, 30.5, 0.0, 0.6, "wall_dark")
	b.slab(30, -30.5, 31, 30.5, 0.0, 0.6, "wall_dark")

## room outline helper: walls on the border of the rectangle with openings per side
static func _walls(b: MapBuilder, x0: float, z0: float, x1: float, z1: float, ops: Dictionary, thick: float = WT, mat: String = "wall_board") -> void:
	var base := FY - 0.6
	var h := CH + 0.6
	b.wall(true, z0, x0 - thick * 0.5, x1 + thick * 0.5, base, h, thick, mat, ops.get("n", []), {"occluder": false})
	b.wall(true, z1, x0 - thick * 0.5, x1 + thick * 0.5, base, h, thick, mat, ops.get("s", []), {"occluder": false})
	b.wall(false, x0, z0 + thick * 0.5, z1 - thick * 0.5, base, h, thick, mat, ops.get("w", []), {"occluder": false})
	b.wall(false, x1, z0 + thick * 0.5, z1 - thick * 0.5, base, h, thick, mat, ops.get("e", []), {"occluder": false})

static func _op(a: float, b_: float, top: float = 3.2) -> Dictionary:
	return {"from": a, "to": b_, "bottom": 0.0, "top": top, "kind": "door"}

static func _floor(b: MapBuilder, x0: float, z0: float, x1: float, z1: float, mat: String = "floor_worn") -> void:
	b.slab(x0, z0, x1, z1, FY, 0.6, mat, [], {"dirt": 0.3})

static func _entry(b: MapBuilder, f: Facility) -> void:
	# ramp trench: plaza hole x -22..-12, z -3..3. 6 m wide ramp descending west.
	b.ramp(Vector3(-28, FY, 0), Vector3(-12, 0.0, 0), 6.0, 0.5, "floor_worn", {"surface": "concrete"})
	# floor under the foot of the ramp and the connecting corridor
	_floor(b, -34, -3.3, -28, 3.3)
	b.wall(true, -3.3, -34, -12, FY - 0.6, 6.6, 0.5, "wall_board", [], {"occluder": false})
	b.wall(true, 3.3, -34, -12, FY - 0.6, 6.6, 0.5, "wall_board", [], {"occluder": false})
	# ceiling over the corridor west of the plaza (terrace slab handles x < -31)
	# rails around the plaza hole
	b.rail(Vector3(-22, 0, -3), Vector3(-12, 0, -3))
	b.rail(Vector3(-22, 0, 3), Vector3(-12, 0, 3))
	b.rail(Vector3(-22, 0, -3), Vector3(-22, 0, 3))
	f.sign_text("SUBLEVEL  >", Vector3(-12.2, 2.0, -3.4), 0.0, 40)
	f.add_light(Vector3(-20, -2.0, 0), 9.0, 1.2)
	f.add_light(Vector3(-30, -3.0, 0), 9.0, 1.2)
	b.box(Vector3(-24, -1.0, 0), Vector3(0.1, 0.08, 4.0), f.tube_mat, {"collide": false})
	b.box(Vector3(-30, -0.8, 0), Vector3(0.1, 0.08, 4.0), f.tube_mat, {"collide": false})

static func _r1(b: MapBuilder, f: Facility) -> void:
	# room x -64..-34.5, z -20..20; interior walls thick 1.0
	_floor(b, -64.5, -20.5, -34, 20.5)
	var ops := {
		"e": [_op(-3.0, 3.0, 3.4), _op(-16.0, -13.0), _op(13.0, 16.0)],
	}
	_walls(b, -64.5, -20.5, -34.5, 20.5, ops, 1.0)
	# pillars carry the terrace above
	for x in [-58.0, -49.0, -41.0]:
		for z in [-12.0, 0.0, 12.0]:
			if x == -49.0 and z == 0.0:
				continue
			b.pillar(Vector2(x, z), FY, -0.6, 1.0, "wall_dark")
	# floor markings
	for z in [-8.0, 8.0]:
		b.box(Vector3(-49.0, FY + 0.007, z), Vector3(28.0, 0.012, 0.15), Mats.paint(Color(0.75, 0.75, 0.2), 0.8, 0.0), {"collide": false, "dirt": 0.0, "tint": 0.0})
	b.box(Vector3(-49.0, FY + 0.007, 0.0), Vector3(0.15, 0.012, 38.0), Mats.paint(Color(0.75, 0.75, 0.2), 0.8, 0.0), {"collide": false, "dirt": 0.0, "tint": 0.0})
	# wall-mounted cage lamps and tubes
	for x in [-60.0, -52.0, -45.0, -38.0]:
		for z in [-17.0, 17.0]:
			f.lamp_model("industrial_wall_lamp", Vector3(x, FY + 3.6, z + (0.55 if z < 0 else -0.55)), 0.0 if z < 0 else 180.0, true, 11.0, 1.6, 1.0)
	for x in [-55.0, -45.0]:
		for z in [-6.0, 6.0]:
			f.tube(Vector3(x, -1.0, z), 5.0, true, true, 11.0, 1.3)
	f.sign_text("EXPERIMENT ROOM R1", Vector3(-34.3, FY + 3.4, -8.0), 90.0, 40)
	f.sign_text("T1 > BLOCK A", Vector3(-34.3, FY + 2.7, -14.5), 90.0, 24)
	f.sign_text("T2 > HALL B   T3 > RANGE", Vector3(-34.3, FY + 2.7, 14.5), 90.0, 24)
	# default test props
	f.dp("crate", -60.0, FY + 0.4, -16.0, 12.0)
	f.dp("crate", -60.0, FY + 0.4, -14.8, 40.0)
	f.dp("barrel", -60.0, FY + 0.45, 16.0)
	f.dp("barrel", -59.0, FY + 0.45, 16.4)
	f.dp("cinder", -44.0, FY + 0.1, 0.0)
	f.dp("cinder", -44.0, FY + 0.3, 0.0, 30.0)
	f.dp("ball", -52.0, FY + 0.3, 3.0)
	f.dp("table", -38.0, FY + 0.43, 16.0, 90.0)
	f.dp("chair", -38.0, FY + 0.47, 14.8, 90.0)
	b.interior(Vector3(-64, FY, -20), Vector3(-34, 0, 20), "tunnel")

static func _tunnels(b: MapBuilder, f: Facility) -> void:
	# Corridor along z 13..16 from R1 to the range bunker (T3), junction with T2 at x -27..-24
	_floor(b, -34, 13, 34, 16)
	_walls(b, -34, 13, 34, 16, {
		"n": [_op(-1.0, 1.0)],                       # S2 door
		"s": [_op(-27.0, -24.0), _op(0.0, 3.0)],      # T2 junction and S3 door
		"e": [_op(13.0, 16.0)],
	})
	# T1 corridor (north) along z -16..-13 and leg to Block A
	_floor(b, -34, -16, -27, -13)
	_walls(b, -34, -16, -27, -13, {"w": [_op(-16.0, -13.0)], "e": [_op(-16.0, -13.0)]})
	# vertical legs, x -27..-24
	_floor(b, -27, -47.5, -24, -13)
	_walls(b, -27, -47.5, -24, -13, {
		"n": [],
		"s": [],
		"w": [_op(-16.0, -13.0)],
		"e": [_op(-47.5, -44.5, 3.0), _op(-37.0, -34.0)],   # stair to Block A and S1 door
	})
	_floor(b, -27, 16, -24, 47.4)
	_walls(b, -27, 16, -24, 47.4, {"n": [_op(-27.0, -24.0)], "e": [_op(44.6, 47.4, 3.0)]})
	# the legs join the horizontal corridors: cut matching openings so they connect
	# (T1 leg meets the T1 corridor at z -16..-13, x -27..-24)
	for x in [-30.0, -20.0, -8.0, 8.0, 20.0, 30.0]:
		f.tube(Vector3(x, -1.1, 14.5), 4.0, true, true, 9.0, 1.1)
	for z in [-40.0, -22.0, 22.0, 40.0]:
		f.tube(Vector3(-25.5, -1.1, z), 3.0, false, true, 9.0, 1.1)
	f.tube(Vector3(-30.0, -1.1, -14.5), 4.0, true, true, 9.0, 1.1)
	f.sign_text("T3 > RANGE", Vector3(-24.2, FY + 2.7, 15.9), 270.0, 22)
	b.interior(Vector3(-34, FY, 13), Vector3(34, 0, 16), "tunnel")

static func _rooms(b: MapBuilder, f: Facility) -> void:
	# S1: east of leg north, under Block A
	_floor(b, -23.5, -41.0, -15.0, -30.0)
	_walls(b, -23.5, -41.0, -15.0, -30.0, {"w": [_op(-37.0, -34.0)]})
	# S2: north of T3 under the plaza
	_floor(b, -5.0, 2.5, 5.0, 13.0)
	_walls(b, -5.0, 2.5, 5.0, 13.0, {"s": [_op(-1.0, 1.0)]})
	# S3: south of T3
	_floor(b, 0.0, 16.0, 10.0, 26.0)
	_walls(b, 0.0, 16.0, 10.0, 26.0, {"n": [_op(0.0, 3.0)]})
	for r: Rect2 in [Rect2(-23.5, -41.0, 8.5, 11.0), Rect2(-5.0, 2.5, 10.0, 10.5), Rect2(0.0, 16.0, 10.0, 10.0)]:
		var c: Vector2 = r.get_center()
		f.tube(Vector3(c.x, -1.1, c.y), 3.0, true, true, 8.0, 1.2)
		b.interior(Vector3(r.position.x, FY, r.position.y), Vector3(r.end.x, 0, r.end.y), "tunnel")
		# shelving
		for sgn: float in [-1.0, 1.0]:
			b.box(Vector3(c.x + sgn * (r.size.x * 0.5 - 0.8), FY + 1.0, c.y), Vector3(0.6, 2.0, r.size.y - 3.0), "rust_metal", {"surface": "metal"})
	f.dp("crate", -19.0, FY + 0.4, -36.0, 10.0)
	f.dp("crate", 0.0, FY + 0.4, 8.0, 30.0)
	f.dp("barrel", 5.0, FY + 0.45, 21.0)
	f.dp("barrel", 6.0, FY + 0.45, 21.5)
	f.dp("crate_small", 0.0, FY + 0.22, 6.0, 5.0)
	f.sign_text("STORAGE S1", Vector3(-23.2, FY + 2.7, -35.5), 270.0, 22)
	f.sign_text("STORAGE S2", Vector3(0, FY + 2.7, 13.2), 0.0, 22)
	f.sign_text("STORAGE S3", Vector3(1.5, FY + 2.7, 16.2), 180.0, 22)

static func _stairs_up(b: MapBuilder, f: Facility) -> void:
	# --- to Block A (hole x -24.3..-14, z -47.6..-44.4): east-bound
	b.stairs(Vector3(-24.0, FY, -46.0), 270.0, 2.8, 6.0, "floor_worn", {"rails": false, "side_mat": "wall_dark"})
	b.wall(true, -47.8, -24.0, -13.9, FY - 0.6, 6.6, 0.4, "wall_board", [], {"occluder": false})
	b.wall(true, -44.2, -24.0, -13.9, FY - 0.6, 6.6, 0.4, "wall_board", [], {"occluder": false})
	b.wall(false, -13.9, -47.8, -44.2, FY - 0.6, 6.6, 0.4, "wall_board", [], {"occluder": false})
	b.rail(Vector3(-24.3, 0, -47.6), Vector3(-14.2, 0, -47.6))
	b.rail(Vector3(-24.3, 0, -44.4), Vector3(-14.2, 0, -44.4))
	b.rail(Vector3(-24.3, 0, -47.6), Vector3(-24.3, 0, -44.4))
	f.sign_text("TO BLOCK A", Vector3(-24.0, FY + 2.8, -47.6), 0.0, 22)
	# --- to Hall B (hole x -24.3..-14, z 44.2..47.8): east-bound
	b.stairs(Vector3(-24.0, FY, 46.0), 270.0, 2.8, 6.0, "floor_worn", {"rails": false, "side_mat": "wall_dark"})
	b.wall(true, 44.2, -24.0, -13.9, FY - 0.6, 6.6, 0.4, "wall_board", [], {"occluder": false})
	b.wall(true, 47.8, -24.0, -13.9, FY - 0.6, 6.6, 0.4, "wall_board", [], {"occluder": false})
	b.wall(false, -13.9, 44.2, 47.8, FY - 0.6, 6.6, 0.4, "wall_board", [], {"occluder": false})
	b.rail(Vector3(-24.3, 0, 44.4), Vector3(-14.2, 0, 44.4))
	b.rail(Vector3(-24.3, 0, 47.6), Vector3(-14.2, 0, 47.6))
	b.rail(Vector3(-24.3, 0, 44.4), Vector3(-24.3, 0, 47.6))
	f.sign_text("TO HALL B", Vector3(-24.0, FY + 2.8, 44.2), 180.0, 22)

## West terrace on top of R1: walls, skylights, gate to the plaza.
static func _terrace(b: MapBuilder, f: Facility) -> void:
	var holes: Array = []
	var cents: Array = []
	for x in [-58.0, -49.0, -40.0]:
		for z in [-12.0, 0.0, 12.0]:
			holes.append(Rect2(x - 2.4, z - 2.4, 4.8, 4.8))
			cents.append(Vector2(x, z))
	b.slab(-64.5, -22.5, -31, 22.5, 0.0, 0.6, "paving", holes)
	for c: Vector2 in cents:
		f.skylight(Vector3(c.x, -0.03, c.y), Vector2(4.8, 4.8))
	# walls
	b.wall(false, -64.5, -23.0, 23.0, -6.6, 15.6, 1.0, "wall_board", [], {"dirt": 0.7})
	b.wall(true, -23.0, -64.0, -31.0, 0.0, 9.0, 1.0, "wall_board", [], {"dirt": 0.7})
	b.wall(true, 23.0, -64.0, -31.0, 0.0, 9.0, 1.0, "wall_board", [], {"dirt": 0.7})
	b.box(Vector3(-64.4, 9.25, 0), Vector3(1.4, 0.5, 47.0), "wall_dark", {"dirt": 0.0})
	b.box(Vector3(-47.5, 9.25, -23.0), Vector3(34.0, 0.5, 1.4), "wall_dark", {"dirt": 0.0})
	b.box(Vector3(-47.5, 9.25, 23.0), Vector3(34.0, 0.5, 1.4), "wall_dark", {"dirt": 0.0})
	# buttress fins on the terrace walls
	for x in [-60.0, -52.0, -44.0, -36.0]:
		b.box(Vector3(x, 4.5, -22.2), Vector3(1.0, 9.0, 0.8), "wall_dark", {"dirt": 0.8})
		b.box(Vector3(x, 4.5, 22.2), Vector3(1.0, 9.0, 0.8), "wall_dark", {"dirt": 0.8})
	# raised planters and benches so there is something to climb on
	for p in [Vector3(-56, 0, -18), Vector3(-44, 0, 18), Vector3(-36, 0, -18)]:
		b.box(p + Vector3(0, 0.45, 0), Vector3(3.0, 0.9, 1.6), "wall_board", {"dirt": 0.4})
	for p in [Vector3(-61, 0, -6), Vector3(-61, 0, 6)]:
		b.box(p + Vector3(0, 0.3, 0), Vector3(1.2, 0.6, 5.0), "wall_dark", {"dirt": 0.4})
	for p in [Vector2(-62, -20), Vector2(-62, 20), Vector2(-34, -20), Vector2(-34, 20)]:
		b.box(Vector3(p.x, 3.5, p.y), Vector3(0.3, 7.0, 0.3), "wall_dark", {"dirt": 0.4})
		f.lamp_model("security_light", Vector3(p.x, 6.9, p.y), 45.0, true, 18.0, 2.0, 2.2)
	f.sign_text("TERRACE  -  MIND THE SKYLIGHTS", Vector3(-31.6, 3.5, 11.0), 90.0, 30)
	f.dp("crate", -46.0, 0.4, 19.0, 10.0)
	f.dp("barrel", -62.0, 0.45, 0.0)
