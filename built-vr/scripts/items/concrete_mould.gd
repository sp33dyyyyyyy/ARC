class_name ConcreteMould
extends Grabbable
## Timber formwork 800 x 500 mm inside, 120 mm deep: pour concrete in from a bucket. The concrete stays soft for the time
## its mix allows (things dropped into it sink slowly and stick) and then sets hard, fixing whatever is in it in place.
## Wet concrete is heavy; the set slab stays in the mould.

const INTERIOR := Vector2(0.8, 0.5)
const DEPTH := 0.12
const FLOOR := 0.04
const WALL := 0.04
const CAPACITY_L := 0.8 * 0.5 * 0.12 * 1000.0
const KG_PER_L := 2.4
const EMPTY_MASS := 14.0

var volume_l := 0.0
var remaining := INF
var set_total := 30.0
var mix_name := ""
var hard := false
var _fill: MeshInstance3D
var _fill_mat: StandardMaterial3D
var _label: Label3D
var _cast: Array = []        # bodies that were in the concrete when it set
var slab_bed := {}           # mortar on top of the set slab: {node, age, used}

func _init() -> void:
	super._init()
	mass = EMPTY_MASS
	smooth_hold = true
	linear_damp = 0.08
	angular_damp = 0.8
	impact_kind = &"wood"
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	physics_material_override = pm
	var wood := TimberFactory._wood_material("c16")
	var ox := INTERIOR.x * 0.5 + WALL * 0.5
	var oz := INTERIOR.y * 0.5 + WALL * 0.5
	var base_size := Vector3(INTERIOR.x + WALL * 2.0, FLOOR, INTERIOR.y + WALL * 2.0)
	ToolModels.box(self, base_size, Vector3(0, FLOOR * 0.5, 0), wood)
	ToolModels.collider_box(self, base_size, Vector3(0, FLOOR * 0.5, 0))
	var wy := FLOOR + DEPTH * 0.5 + 0.01
	for sx in [-1, 1]:
		var size := Vector3(WALL, DEPTH + 0.02, INTERIOR.y + WALL * 2.0)
		ToolModels.box(self, size, Vector3(sx * ox, wy, 0), wood)
		ToolModels.collider_box(self, size, Vector3(sx * ox, wy, 0))
	for sz in [-1, 1]:
		var size2 := Vector3(INTERIOR.x, DEPTH + 0.02, WALL)
		ToolModels.box(self, size2, Vector3(0, wy, sz * oz), wood)
		ToolModels.collider_box(self, size2, Vector3(0, wy, sz * oz))
	_fill = MeshInstance3D.new()
	_fill.mesh = BoxMesh.new()
	_fill_mat = StandardMaterial3D.new()
	_fill_mat.albedo_texture = load("res://assets/textures/masonry/mortar.jpg")
	_fill_mat.uv1_triplanar = true
	_fill_mat.uv1_scale = Vector3(2, 2, 2)
	_fill.material_override = _fill_mat
	_fill.visible = false
	add_child(_fill)
	_label = ToolModels.status_label(self, Vector3(0, 0.45, 0))
	_label.visible = true
	_label.text = "Concrete mould"
	add_to_group("concrete_moulds")

## Height of the top of the concrete in the mould's own space.
func top_local_y() -> float:
	return FLOOR + depth_m()

## Mortar on the set slab's top face: the first course of a wall bonds to it. Wet for the same 30 s as any mortar.
func bed_wet() -> bool:
	return hard and not slab_bed.is_empty() and not slab_bed["used"] and float(slab_bed["age"]) < MasonryUnit.MORTAR_WET_S

func put_bed() -> bool:
	if not hard:
		return false
	if not slab_bed.is_empty() and is_instance_valid(slab_bed["node"]):
		slab_bed["node"].queue_free()
	var node := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(INTERIOR.x * 0.96, MasonryUnit.JOINT, INTERIOR.y * 0.96)
	node.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/masonry/mortar.jpg")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(3, 3, 3)
	m.albedo_color = Color(0.45, 0.45, 0.48)
	m.roughness = 0.2
	node.material_override = m
	node.position = Vector3(0, top_local_y() + MasonryUnit.JOINT * 0.5, 0)
	add_child(node)
	slab_bed = {"node": node, "age": 0.0, "used": false}
	return true

func use_bed() -> void:
	if not slab_bed.is_empty():
		slab_bed["used"] = true

func mouth_world() -> Vector3:
	return to_global(Vector3(0, FLOOR + DEPTH + 0.1, 0))

func depth_m() -> float:
	return volume_l / 1000.0 / (INTERIOR.x * INTERIOR.y)

## Pours `litres` in. The concrete starts to set now and is soft for `remaining_s` seconds (`total_s` is the mix's full time,
## used for the colour). If a quicker mix is added later the whole slab follows it. Returns the litres taken.
func add(litres: float, remaining_s: float, total_s: float, name: String) -> float:
	if hard or litres <= 0.0:
		return 0.0
	var taken := minf(litres, CAPACITY_L - volume_l)
	if taken <= 0.0:
		return 0.0
	if volume_l <= 0.0:
		remaining = remaining_s
		set_total = total_s
		mix_name = name
	else:
		if remaining_s < remaining:       # a second batch makes the whole pour set when the quicker one would
			remaining = remaining_s
			set_total = total_s
	volume_l += taken
	mass = EMPTY_MASS + volume_l * KG_PER_L
	_update_fill()
	return taken

func _update_fill() -> void:
	var h := maxf(depth_m(), 0.002)
	(_fill.mesh as BoxMesh).size = Vector3(INTERIOR.x, h, INTERIOR.y)
	_fill.position = Vector3(0, FLOOR + h * 0.5, 0)
	_fill.visible = volume_l > 0.0
	var soft := clampf(remaining / set_total, 0.0, 1.0) if remaining != INF else 1.0
	_fill_mat.albedo_color = Color(0.5, 0.5, 0.52).lerp(Color(1.0, 1.0, 1.0), 1.0 - soft)
	_fill_mat.roughness = lerpf(0.95, 0.15, soft)
	if hard:
		_label.text = "Concrete: SET (%d L)%s" % [roundi(volume_l), ", reinforced" if is_reinforced() else ""]
		_label.modulate = Color(0.85, 0.85, 0.85)
	elif volume_l > 0.0:
		_label.text = "%s: soft for %d s" % [mix_name, ceili(remaining)]
		_label.modulate = Color(0.4, 1.0, 0.4).lerp(Color(1.0, 0.45, 0.1), 1.0 - soft)
	else:
		_label.text = "Concrete mould"
		_label.modulate = Color(1.0, 0.6, 0.15)

## Lets the concrete age by `seconds` (it sets when its time is up).
func advance(seconds: float) -> void:
	if hard or volume_l <= 0.0:
		return
	remaining = maxf(remaining - seconds, 0.0)
	if remaining <= 0.0:
		_set_hard()
	_update_fill()

func _fill_region_bodies() -> Array:
	var h := maxf(depth_m(), 0.01)
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(INTERIOR.x - 0.01, h, INTERIOR.y - 0.01)
	q.shape = box
	q.transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(0, FLOOR + h * 0.5, 0))
	q.collision_mask = 0xFFFFF
	q.exclude = [get_rid()]
	var out: Array = []
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 16):
		var g := hit["collider"] as Grabbable
		if g != null and g != self and is_instance_valid(g) and g.is_inside_tree() and not g.is_held() and not (g in out):
			out.append(g)
	return out

func _set_hard() -> void:
	hard = true
	for g in _fill_region_bodies():
		Snap._join(self, g)          # whatever is in the concrete is now part of it
		g.set_meta("rooted", true)   # and cannot be picked out again
		_cast.append(g)
	_update_fill()
	Sfx.play_at(&"clunk", global_position, 0.9, 0.55)
	Sfx.play_at(&"thud", global_position, 0.6, 0.7)

func cast_count() -> int:
	return _cast.size()

## How many reinforcing bars were in the concrete when it set.
func rebar_count() -> int:
	var n := 0
	for g in _cast:
		if is_instance_valid(g) and g.is_in_group("rebar"):
			n += 1
	return n

func is_reinforced() -> bool:
	return rebar_count() >= 2

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if not slab_bed.is_empty() and is_instance_valid(slab_bed["node"]):
		slab_bed["age"] = float(slab_bed["age"]) + dt
		var t := clampf(float(slab_bed["age"]) / MasonryUnit.MORTAR_WET_S, 0.0, 1.0)
		((slab_bed["node"] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(0.45, 0.45, 0.48).lerp(Color(0.92, 0.92, 0.9), t)
	if volume_l <= 0.0 or hard:
		return
	advance(dt)
	if hard:
		return
	# soft concrete is thick: anything in it is slowed and sinks gently
	for g in _fill_region_bodies():
		g.apply_central_force(-g.linear_velocity * g.mass * 6.0)
		g.angular_velocity *= 0.9
