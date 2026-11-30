class_name MasonryUnit
extends Grabbable
## A brick or an aircrete block. Dry-stacked it just sits. Trowel mortar onto any face (the top for a bed joint, an end
## or side for a perpend) and put the next unit against it: it snaps into place with a 10 mm joint and is bonded.
## The mortar only works while it is wet: it starts drying the moment it touches the brick (30 s).
## Bricks cannot be sawn or nailed; aircrete blocks can be sawn.

const SPECS := {
	"brick": {"size": Vector3(0.215, 0.065, 0.1025), "material": "brick", "texture": "brick_face.jpg", "cuttable": false, "uv": Vector3(4.0, 8.0, 4.0)},
	"aircrete_block": {"size": Vector3(0.44, 0.215, 0.1), "material": "aircrete", "texture": "block_face.jpg", "cuttable": true, "uv": Vector3(2.0, 2.0, 2.0)},
}
const JOINT := 0.01          # mortar joint thickness
const MORTAR_WET_S := 30.0   # how long a bed of mortar stays workable once it is on the brick
const BED_REACH := 0.08
const DIP_COST := 0.04          # of a bucket: dipping a face in takes about a trowelful
const DIP_COOLDOWN := 1.2
const NEAR_FOR_HINT := 0.45     # a unit let go this close to other masonry says why it did not bond

var unit_id := ""
var beds: Dictionary = {}    # face (0 +X, 1 -X, 2 +Y top, 3 -Y, 4 +Z, 5 -Z) -> {node, age, used}
var _ghost: MeshInstance3D
var _hint: Label3D
var _hint_left := 0.0
var _dip_cool := 0.0
var _ghost_tick := 0

func setup(id: String) -> void:
	unit_id = id
	var spec: Dictionary = SPECS[id]
	var size: Vector3 = spec["size"]
	var mat_id: String = spec["material"]
	mass = ItemDB.piece_mass_kg(mat_id, size * 1000.0)
	smooth_hold = true
	linear_damp = 0.08
	angular_damp = 0.8
	impact_kind = &"brick"
	physics_material_override = PhysicsMats.for_material(mat_id)
	var mi := ToolModels.box(self, size, Vector3.ZERO, _material(spec))
	mi.name = "Body"
	ToolModels.collider_box(self, size, Vector3.ZERO)
	var solid := ConvexSolid.from_box(size)
	set_meta("solid", solid)
	set_meta("material_id", mat_id)
	add_to_group("masonry")
	if spec["cuttable"]:
		add_to_group("cuttable")

static var _mats: Dictionary = {}

static func _material(spec: Dictionary) -> StandardMaterial3D:
	var key: String = spec["texture"]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/masonry/" + key)
	m.uv1_triplanar = true
	m.uv1_scale = spec["uv"]
	m.roughness = 0.95
	_mats[key] = m
	return m

func size_m() -> Vector3:
	return SPECS[unit_id]["size"]

# ---------------------------------------------------------------- faces and mortar
static func face_axis(face: int) -> int:
	return face / 2

static func face_sign(face: int) -> float:
	return 1.0 if face % 2 == 0 else -1.0

## Outward normal of a face in the unit's own space.
static func face_normal_local(face: int) -> Vector3:
	var n := Vector3.ZERO
	n[face_axis(face)] = face_sign(face)
	return n

func face_centre_local(face: int) -> Vector3:
	return face_normal_local(face) * (size_m()[face_axis(face)] * 0.5)

## The face a point (world) is just outside of, or -1. Searches faces within `reach` metres of the surface.
func face_near(world_point: Vector3, reach: float) -> int:
	var l := global_basis.inverse() * (world_point - global_position)
	var h := size_m() * 0.5
	var best := -1
	var best_d := INF
	for f in 6:
		var a := face_axis(f)
		var out := face_sign(f) * l[a] - h[a]
		if out < -0.012 or out > reach:
			continue
		var inside := true
		for k in 3:
			if k != a and absf(l[k]) > h[k] + 0.02:
				inside = false
		if inside and absf(out) < best_d:
			best_d = absf(out)
			best = f
	return best

func has_bed_on(face: int) -> bool:
	return beds.has(face)

## A bed that is still wet and unused: a unit set against it will bond.
func bed_wet(face: int) -> bool:
	return beds.has(face) and not beds[face]["used"] and float(beds[face]["age"]) < MORTAR_WET_S

func bed_dry(face: int) -> bool:
	return beds.has(face) and not beds[face]["used"] and float(beds[face]["age"]) >= MORTAR_WET_S

func wet_faces() -> Array:
	var out: Array = []
	for f in beds:
		if bed_wet(f):
			out.append(f)
	return out

## Lays a bed of mortar on `face` (replacing any dried one). It is wet for MORTAR_WET_S from now.
func put_bed(face: int = 2) -> void:
	if bed_wet(face):
		return
	remove_bed(face)
	var size := size_m()
	var a := face_axis(face)
	var slab := Vector3(size.x * 0.98, size.y * 0.98, size.z * 0.98)
	slab[a] = JOINT
	var node := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = slab
	node.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/masonry/mortar.jpg")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(3, 3, 3)
	m.albedo_color = Color(0.45, 0.45, 0.48)      # dark and wet
	m.roughness = 0.2
	node.material_override = m
	node.position = face_normal_local(face) * (size[a] * 0.5 + JOINT * 0.5)
	add_child(node)
	beds[face] = {"node": node, "age": 0.0, "used": false}

func remove_bed(face: int) -> void:
	if beds.has(face):
		if is_instance_valid(beds[face]["node"]):
			beds[face]["node"].queue_free()
		beds.erase(face)

## The bed has been used: it stays as the joint between the units.
func use_bed(face: int) -> void:
	if beds.has(face):
		beds[face]["used"] = true

## The face whose outward normal points most along `dir` (world), and how well (cosine).
func face_toward(dir: Vector3) -> Array:
	var l := global_basis.inverse() * dir.normalized()
	var best_f := 0
	var best := -2.0
	for f in 6:
		var d := face_normal_local(f).dot(l)
		if d > best:
			best = d
			best_f = f
	return [best_f, best]

## A short message floating above the unit for a few seconds.
func hint(text: String, seconds := 3.0) -> void:
	if _hint == null:
		_hint = ToolModels.status_label(self, Vector3(0, 0.12, 0))
	_hint.text = text
	_hint.visible = true
	_hint_left = seconds
	FlightLog.log("masonry: " + text)

## Called when this unit was let go near other masonry and did not bond: says what is missing.
func explain_not_laid() -> void:
	var near := false
	var dried := bed_dry_any()
	for n in get_tree().get_nodes_in_group("masonry"):
		var o := n as MasonryUnit
		if o == null or o == self or not is_instance_valid(o) or not o.is_inside_tree():
			continue
		if o.global_position.distance_to(global_position) <= NEAR_FOR_HINT:
			near = true
			if o.bed_dry_any():
				dried = true
	if not near:
		return
	if dried:
		hint("That mortar has dried: trowel on fresh mortar")
	else:
		hint("No wet mortar here: trowel some on, or dip the brick in the bucket")

func bed_dry_any() -> bool:
	for f in beds:
		if bed_dry(f):
			return true
	return false

## A held unit whose base is lowered into a mortar bucket picks up a bed on that face (about a trowelful of the bucket).
## Returns the face that got mortar, or -1.
func dip_step() -> int:
	if _dip_cool > 0.0 or not is_held():
		return -1
	var down := face_toward(Vector3.DOWN)
	if float(down[1]) < 0.75:
		return -1
	var face: int = down[0]
	var centre := global_position + global_basis * face_centre_local(face)
	for n in get_tree().get_nodes_in_group("mortar_buckets"):
		var b := n as MortarBucket
		if b == null or not is_instance_valid(b) or not b.is_inside_tree() or b.level <= 0.04:
			continue
		var l := b.to_local(centre)
		var surface := 0.1 + 0.19 * b.level
		if Vector2(l.x, l.z).length() < 0.15 and l.y > 0.1 and l.y < surface + 0.03:
			if not bed_wet(face):
				put_bed(face)
			b.set_level(b.level - DIP_COST)
			_dip_cool = DIP_COOLDOWN
			Sfx.play_at(&"squish", centre, 0.7, 1.0)
			hint("Mortar on the base: set it down on the wall within 30 s", 2.5)
			return face
	return -1

func _update_ghost() -> void:
	var pose = MasonryBond.preview(self) if is_held() else null
	if pose == null:
		if _ghost != null:
			_ghost.visible = false
		return
	if _ghost == null:
		_ghost = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size_m()
		_ghost.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.3, 1.0, 0.4, 0.35)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ghost.material_override = m
		_ghost.top_level = true
		_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ghost)
	_ghost.visible = true
	_ghost.global_transform = pose

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	_dip_cool = maxf(_dip_cool - dt, 0.0)
	if _hint != null:
		_hint_left = maxf(_hint_left - dt, 0.0)
		if _hint_left <= 0.0:
			_hint.visible = false
	if is_held():
		dip_step()
		_ghost_tick += 1
		if _ghost_tick % 3 == 0:
			_update_ghost()
	elif _ghost != null and _ghost.visible:
		_ghost.visible = false
	for f in beds:
		var bed: Dictionary = beds[f]
		bed["age"] = float(bed["age"]) + dt
		var t := clampf(float(bed["age"]) / MORTAR_WET_S, 0.0, 1.0)
		var m := (bed["node"] as MeshInstance3D).material_override as StandardMaterial3D
		m.albedo_color = Color(0.45, 0.45, 0.48).lerp(Color(0.92, 0.92, 0.9), t)    # dark and wet -> pale and dry
		m.roughness = lerpf(0.2, 0.95, t)
