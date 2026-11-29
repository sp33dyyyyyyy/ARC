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

var unit_id := ""
var beds: Dictionary = {}    # face (0 +X, 1 -X, 2 +Y top, 3 -Y, 4 +Z, 5 -Z) -> {node, age, used}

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
	var pm := PhysicsMaterial.new()
	pm.friction = float(MaterialDB.get_material(mat_id).get("friction_static", 0.6))
	physics_material_override = pm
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

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	for f in beds:
		var bed: Dictionary = beds[f]
		bed["age"] = float(bed["age"]) + dt
		var t := clampf(float(bed["age"]) / MORTAR_WET_S, 0.0, 1.0)
		var m := (bed["node"] as MeshInstance3D).material_override as StandardMaterial3D
		m.albedo_color = Color(0.45, 0.45, 0.48).lerp(Color(0.92, 0.92, 0.9), t)    # dark and wet -> pale and dry
		m.roughness = lerpf(0.2, 0.95, t)
