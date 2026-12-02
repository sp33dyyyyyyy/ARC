class_name Sawdust
extends Node3D
## Sawdust that builds up on the floor wherever wood is cut, sanded or planed, and the broom that clears it.
## Dust is kept per 30 cm floor cell (no node per speck) and drawn as flattened cones in one MultiMesh, so a whole
## workshop of dust costs one draw call. It also throws some dust into the air (see Safety.dust_burst).

const CELL := 0.3
const UNITS_PER_M3 := 5000.0       # a 4x2 sawn through is about 0.07 of a cell
const AIR_PER_M3 := 3000.0         # share thrown into the air near your face
const MAX_CELLS := 160
const VISIBLE_AT := 0.04
const SWEEP_RATE := 1.2            # cell units a broom clears per second at working speed

static var cells := {}             # Vector2i -> amount
static var field: Sawdust

var _mm: MultiMeshInstance3D
var _dirty := false

static func reset() -> void:
	cells.clear()
	if is_instance_valid(field):
		field.queue_free()
	field = null

static func _ensure() -> bool:
	if is_instance_valid(field) and field.is_inside_tree():
		return true
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	field = Sawdust.new()
	field.name = "SawdustField"
	tree.root.add_child(field)
	return true

static func cell_of(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))

## `volume_m3` of wood has just become dust at `pos` (it falls to the floor below).
static func deposit(pos: Vector3, volume_m3: float) -> void:
	if volume_m3 <= 0.0:
		return
	Safety.dust_burst(pos, volume_m3 * AIR_PER_M3)
	var c := cell_of(pos)
	if not cells.has(c) and cells.size() >= MAX_CELLS:
		c = _nearest_cell(c)
	cells[c] = float(cells.get(c, 0.0)) + volume_m3 * UNITS_PER_M3
	if _ensure():
		field._dirty = true

static func _nearest_cell(c: Vector2i) -> Vector2i:
	var best := c
	var best_d := INF
	for k in cells:
		var d := Vector2(k - c).length_squared()
		if d < best_d:
			best_d = d
			best = k
	return best

static func total() -> float:
	var t := 0.0
	for k in cells:
		t += float(cells[k])
	return t

static func amount_at(pos: Vector3) -> float:
	return float(cells.get(cell_of(pos), 0.0))

## Dust within `radius` of `pos` (floor level) and how much of it there is.
static func near(pos: Vector3, radius: float) -> float:
	var t := 0.0
	var span := int(ceil(radius / CELL)) + 1
	var c0 := cell_of(pos)
	for dx in range(-span, span + 1):
		for dz in range(-span, span + 1):
			var k := Vector2i(c0.x + dx, c0.y + dz)
			if cells.has(k) and _centre(k).distance_to(Vector2(pos.x, pos.z)) <= radius + CELL * 0.5:
				t += float(cells[k])
	return t

static func _centre(k: Vector2i) -> Vector2:
	return Vector2((k.x + 0.5) * CELL, (k.y + 0.5) * CELL)

## A broom head at `pos` moving at `speed` m/s for `dt` seconds clears the dust under it. Returns how much was cleared.
## Sweeping stirs some of it into the air (a mask helps).
static func sweep(pos: Vector3, radius: float, speed: float, dt: float) -> float:
	if speed < 0.12 or pos.y > 0.2:
		return 0.0
	var removed := 0.0
	var span := int(ceil(radius / CELL)) + 1
	var c0 := cell_of(pos)
	var per_cell := SWEEP_RATE * clampf(speed / 0.5, 0.3, 1.5) * dt
	for dx in range(-span, span + 1):
		for dz in range(-span, span + 1):
			var k := Vector2i(c0.x + dx, c0.y + dz)
			if not cells.has(k) or _centre(k).distance_to(Vector2(pos.x, pos.z)) > radius + CELL * 0.3:
				continue
			var take := minf(float(cells[k]), per_cell)
			removed += take
			if float(cells[k]) - take <= 0.01:
				cells.erase(k)
			else:
				cells[k] = float(cells[k]) - take
	if removed > 0.0:
		Safety.dust_burst(pos + Vector3(0, 0.3, 0), removed * 0.5)
		if _ensure():
			field._dirty = true
	return removed

func _ready() -> void:
	_mm = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cone := CylinderMesh.new()
	cone.top_radius = 0.2
	cone.bottom_radius = 1.0
	cone.height = 1.0
	cone.radial_segments = 8
	cone.rings = 1
	mm.mesh = cone
	mm.instance_count = MAX_CELLS
	mm.visible_instance_count = 0
	_mm.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.70, 0.46)
	mat.roughness = 1.0
	_mm.material_override = mat
	_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mm)
	_dirty = true

func _physics_process(_dt: float) -> void:
	if _dirty:
		_dirty = false
		_redraw()

## Number of piles currently drawn (visible_instance_count), for tests.
func drawn_piles() -> int:
	return _mm.multimesh.visible_instance_count if _mm != null else 0

func _redraw() -> void:
	var mm := _mm.multimesh
	var i := 0
	for k in cells:
		var a: float = cells[k]
		if a < VISIBLE_AT or i >= MAX_CELLS:
			continue
		var r := lerpf(0.05, 0.16, clampf(sqrt(a), 0.0, 1.0))
		var h := lerpf(0.008, 0.07, clampf(a, 0.0, 1.0))
		var jx := (hash(k) % 100) / 100.0 - 0.5
		var jz := (hash(Vector2i(k.y, k.x)) % 100) / 100.0 - 0.5
		var c := _centre(k)
		var xf := Transform3D(Basis.IDENTITY.scaled(Vector3(r, h, r)), Vector3(c.x + jx * 0.1, h * 0.5, c.y + jz * 0.1))
		mm.set_instance_transform(i, xf)
		i += 1
	mm.visible_instance_count = i
