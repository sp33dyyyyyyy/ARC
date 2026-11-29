class_name FellableTree
extends Grabbable
## A standing pine (CC0 low-poly model: crown mesh and bark texture; the trunk is built here so it can be cut).
## It is rooted: it cannot be picked up, but any saw can cut its trunk. When the trunk is cut through, the stump stays
## in the ground and the rest, crown and all, falls. Chainsaws do it fastest.

const TRUNK_RADIUS := 0.13
const TRUNK_HEIGHT := 5.6
const CROWN_MASS := 90.0
const CROWN_MESH := "res://assets/models/low_poly_tree/tree.obj"

static var _crown_cache: Dictionary = {}

func setup(scale_f: float) -> void:
	var s := scale_f
	var solid := ConvexSolid.from_prism(TRUNK_RADIUS * s, TRUNK_HEIGHT * s, 12)
	set_meta("solid", solid)
	set_meta("material_id", "log")
	set_meta("rooted", true)
	set_meta("root_local", Vector3(0, 0.02, 0))
	add_to_group("cuttable")
	impact_kind = &"wood"
	smooth_hold = false
	linear_damp = 0.05
	angular_damp = 0.6
	var density := float(MaterialDB.get_material("log").get("density_kg_m3", 600.0))
	mass = density * solid.volume()
	var pm := PhysicsMaterial.new()
	pm.friction = 0.7
	physics_material_override = pm
	var mi := MeshInstance3D.new()
	mi.mesh = solid.to_mesh(TimberFactory._wood_material("log"), TimberFactory.cut_material("log"))
	add_child(mi)
	solid.add_collision(self)
	var crown := _crown(s)
	if not crown.is_empty():
		Crown.attach(self, crown, Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), Vector3.ZERO))
	anchor_here()

## The crown parts of the model (the leaf surface), as a Crown dictionary at scale 1.
static func _crown(s: float) -> Dictionary:
	if _crown_cache.has("data"):
		var d: Dictionary = (_crown_cache["data"] as Dictionary).duplicate()
		d["mass"] = CROWN_MASS * s * s * s
		return d
	var mesh = load(CROWN_MESH)
	if mesh == null:
		return {}
	var leaf_idx := -1
	var best_top := -INF
	for i in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(i)
		var top := -INF
		for v in arrays[Mesh.ARRAY_VERTEX]:
			top = maxf(top, v.y)
		if top > best_top:
			best_top = top
			leaf_idx = i
	if leaf_idx < 0:
		return {}
	var arrays: Array = mesh.surface_get_arrays(leaf_idx)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var pts := {}
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for v in arrays[Mesh.ARRAY_VERTEX]:
		pts[Vector3i((v * 20.0).round())] = v
		lo = lo.min(v)
		hi = hi.max(v)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/models/low_poly_tree/leaves.png")
	mat.albedo_color = Color(1.1, 1.1, 1.1)
	mat.roughness = 0.9
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(1.0, 1.0, 1.0)
	var data := Crown.make(am, PackedVector3Array(pts.values()), (lo + hi) * 0.5, CROWN_MASS, mat)
	_crown_cache["data"] = data
	var out: Dictionary = data.duplicate()
	out["mass"] = CROWN_MASS * s * s * s
	return out
