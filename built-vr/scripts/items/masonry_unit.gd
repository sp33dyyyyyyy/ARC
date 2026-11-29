class_name MasonryUnit
extends Grabbable
## A brick or an aircrete block. Dry-stacked it just sits. Lay it on a bed of mortar (trowel it onto the unit below)
## and it snaps into the course (running bond, 10 mm joint) and is bonded to the unit below until you pick it up.
## Bricks cannot be sawn or nailed; aircrete blocks can be sawn.

const SPECS := {
	"brick": {"size": Vector3(0.215, 0.065, 0.1025), "material": "brick", "texture": "brick_face.jpg", "cuttable": false, "uv": Vector3(4.0, 8.0, 4.0)},
	"aircrete_block": {"size": Vector3(0.44, 0.215, 0.1), "material": "aircrete", "texture": "block_face.jpg", "cuttable": true, "uv": Vector3(2.0, 2.0, 2.0)},
}
const JOINT := 0.01          # mortar joint thickness
const BED_REACH := 0.08

var unit_id := ""
var has_bed := false         # a fresh bed of mortar on the top face
var _bed: MeshInstance3D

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

## Lays a bed of mortar on the top face (a thin grey slab that shows until a unit is set on it).
func put_bed() -> void:
	if has_bed:
		return
	has_bed = true
	var size := size_m()
	_bed = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x * 0.98, JOINT, size.z * 0.98)
	_bed.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/masonry/mortar.jpg")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(3, 3, 3)
	m.roughness = 1.0
	_bed.material_override = m
	_bed.position = Vector3(0, size.y * 0.5 + JOINT * 0.5, 0)
	add_child(_bed)

## The bed has been used: it stays as the joint under the unit that was laid on it.
func use_bed() -> void:
	has_bed = false
