class_name TimberFactory
extends RefCounted
## Builds grabbable timber and sheet pieces from the data files. Every piece takes one
## ObjectBudget slot, released when the piece leaves the scene tree.

const MIN_LENGTH_MM := 50.0
const MAX_LENGTH_MM := 6000.0
const MIN_THICKNESS_MM := 1.0
const MAX_THICKNESS_MM := 150.0

static var _materials: Dictionary = {}

## Timber bar: x = thickness, y = width, z = length (grain runs along z).
static func build(grade: String, nominal: String, length_mm: float) -> Grabbable:
	var tw := ItemDB.timber_actual_mm(grade, nominal)
	var material_id := ItemDB.timber_material(grade)
	if tw == Vector2.ZERO or material_id.is_empty():
		return null
	var len := clampf(length_mm, MIN_LENGTH_MM, MAX_LENGTH_MM)
	return _make(material_id, Vector3(tw.x, tw.y, len))

## Sheet laying flat: x = length, y = thickness, z = width.
static func sheet(sheet_id: String, thickness_mm: float, size_mm: Vector2 = Vector2.ZERO) -> Grabbable:
	var material_id := ItemDB.sheet_material(sheet_id)
	if material_id.is_empty():
		return null
	var sz := size_mm if size_mm != Vector2.ZERO else ItemDB.sheet_size_mm(sheet_id)
	var t := clampf(thickness_mm, MIN_THICKNESS_MM, MAX_THICKNESS_MM)
	return _make(material_id, Vector3(sz.x, t, sz.y))

static func _make(material_id: String, size_mm: Vector3) -> Grabbable:
	if not ObjectBudget.try_acquire():
		return null
	var m := MaterialDB.get_material(material_id)
	var size_m := size_mm / 1000.0
	var g := Grabbable.new()
	g.mass = ItemDB.piece_mass_kg(material_id, size_mm)
	g.smooth_hold = true     # boards glide to the hand instead of snapping to it
	var soft := material_id == "wool" or material_id == "pir"
	g.walkable = not soft    # lay boards and sheets down as a floor and stand on them (insulation is too soft)
	if soft:
		g.impact_kind = &"soft"
	g.linear_damp = 0.08
	g.angular_damp = 0.8
	var pm := PhysicsMaterial.new()
	pm.friction = float(m.get("friction_static", 0.5)) * 0.85   # slides a little easier along the ground
	g.physics_material_override = pm
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size_m
	shape.shape = box
	g.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size_m
	mesh.mesh = bm
	mesh.material_override = _wood_material(material_id)
	g.add_child(mesh)
	g.set_meta("material_id", material_id)
	g.add_to_group("cuttable")
	g.tree_exiting.connect(ObjectBudget.release, CONNECT_ONE_SHOT)
	return g

# Triplanar noise stretched along the length axis gives believable grain without custom shaders.
static func _wood_material(material_id: String) -> StandardMaterial3D:
	if _materials.has(material_id):
		return _materials[material_id]
	if material_id == "log":
		var bm := StandardMaterial3D.new()
		bm.albedo_texture = load("res://assets/models/low_poly_tree/bark.png")
		bm.uv1_triplanar = true
		bm.uv1_scale = Vector3(2.0, 2.0, 2.0)
		bm.roughness = 0.95
		_materials[material_id] = bm
		return bm
	if material_id == "wool" or material_id == "pir":
		var im := StandardMaterial3D.new()
		im.roughness = 1.0
		if material_id == "wool":
			im.albedo_texture = load("res://assets/textures/masonry/wool.jpg")
			im.uv1_triplanar = true
			im.uv1_scale = Vector3(3.0, 3.0, 3.0)
		else:
			im.albedo_color = Color(0.93, 0.62, 0.28)     # PIR board: orange-pink foam
		_materials[material_id] = im
		return im
	var light := Color(0.78, 0.62, 0.40)
	var dark := Color(0.55, 0.40, 0.22)
	match material_id:
		"plywood":
			light = Color(0.80, 0.66, 0.45); dark = Color(0.62, 0.47, 0.28)
		"osb":
			light = Color(0.72, 0.55, 0.30); dark = Color(0.50, 0.36, 0.18)
		"mdf":
			light = Color(0.60, 0.46, 0.32); dark = Color(0.54, 0.41, 0.28)
		"c24":
			light = Color(0.76, 0.58, 0.36); dark = Color(0.52, 0.37, 0.20)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([dark, light])
	tex.color_ramp = ramp
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(6.0, 6.0, 0.8)
	mat.roughness = 0.75
	_materials[material_id] = mat
	return mat

static var _cut_materials: Dictionary = {}

## Freshly cut wood: paler, matte, no grain pattern.
static func cut_material(material_id: String) -> StandardMaterial3D:
	if _cut_materials.has(material_id):
		return _cut_materials[material_id]
	var base := _wood_material(material_id)
	if material_id == "log":      # the cut end of a log is pale wood, not bark
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Color(0.85, 0.7, 0.48)
		lm.roughness = 0.9
		_cut_materials[material_id] = lm
		return lm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.72, 0.5) if material_id != "mdf" else Color(0.7, 0.58, 0.42)
	if material_id == "wool" or material_id == "pir":
		mat.albedo_color = Color(1, 0.93, 0.7) if material_id == "wool" else Color(0.98, 0.78, 0.5)
	mat.roughness = 0.9
	mat.albedo_texture = base.albedo_texture
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(6.0, 6.0, 6.0)
	_cut_materials[material_id] = mat
	return mat
