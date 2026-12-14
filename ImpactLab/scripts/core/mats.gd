class_name Mats
extends RefCounted
## Physically based materials built from procedural noise textures.
## All materials are cached and shared, which keeps draw calls and memory low on mobile.

static var _cache: Dictionary = {}

static func m(name: String) -> BaseMaterial3D:
	if _cache.has(name):
		return _cache[name]
	var mat := _build(name)
	_cache[name] = mat
	return mat

## ------------------------------------------------------------------ photo-based PBR (Poly Haven, CC0)
## Texture sets live in res://assets/textures/<set>/{albedo,normal,orm}.jpg.
## "m" is the real-world size in metres that one texture tile covers.
const PBR := {
	"wall_board": {"m": 3.0, "rough": 1.0, "tint": Color(0.95, 0.95, 0.95)},
	"wall_panel": {"m": 3.2, "rough": 1.0, "tint": Color(0.9, 0.9, 0.9)},
	"wall_dark": {"m": 2.6, "rough": 1.0, "tint": Color(0.85, 0.85, 0.87)},
	"floor_worn": {"m": 3.0, "rough": 1.0, "tint": Color(0.82, 0.82, 0.83)},
	"floor_rough": {"m": 2.5, "rough": 1.0, "tint": Color(0.78, 0.78, 0.8)},
	"paving": {"m": 2.4, "rough": 1.0, "tint": Color(0.8, 0.8, 0.82)},
	"asphalt": {"m": 2.5, "rough": 1.0, "tint": Color(0.7, 0.7, 0.72)},
	"diamond_plate": {"m": 1.2, "rough": 1.0, "tint": Color(0.75, 0.75, 0.78)},
	"corrugated": {"m": 1.6, "rough": 1.0, "tint": Color(0.72, 0.72, 0.74)},
	"shutter": {"m": 1.6, "rough": 1.0, "tint": Color(0.7, 0.7, 0.72)},
	"rust_metal": {"m": 1.6, "rough": 1.0, "tint": Color(0.7, 0.7, 0.72)},
}

static func meters_per_tile(name: String) -> float:
	return float(PBR.get(name, {"m": 2.0})["m"])

## Map material: photo textures + per-vertex colour (baked dirt / variation).
static func pbr(name: String, vertex_colors: bool = true) -> BaseMaterial3D:
	var key := "pbr_%s_%s" % [name, vertex_colors]
	if _cache.has(key):
		return _cache[key]
	var info: Dictionary = PBR[name]
	var base := "res://assets/textures/%s/" % name
	var mat := ORMMaterial3D.new()
	mat.albedo_texture = load(base + "albedo.jpg")
	mat.albedo_color = info["tint"]
	mat.normal_enabled = true
	mat.normal_texture = load(base + "normal.jpg")
	mat.orm_texture = load(base + "orm.jpg")
	mat.roughness = float(info["rough"])
	mat.vertex_color_use_as_albedo = vertex_colors
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if name in ["diamond_plate", "corrugated", "shutter", "rust_metal"]:
		mat.metallic = 1.0
	_cache[key] = mat
	return mat

## Industrial emissive fixture (fluorescent tube / lamp face).
static func emissive(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var key := "emit_%s_%.1f" % [color.to_html(false), energy]
	if _cache.has(key):
		return _cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cache[key] = mat
	return mat

## Painted / coloured variants share one material per colour.
static func paint(color: Color, rough: float = 0.55, metallic: float = 0.3) -> StandardMaterial3D:
	var key := "paint_%s_%.2f_%.2f" % [color.to_html(false), rough, metallic]
	if _cache.has(key):
		return _cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = metallic
	mat.normal_enabled = true
	mat.normal_texture = _normal_tex(0.08, 0.6, 7)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache[key] = mat
	return mat

static func fabric(color: Color) -> StandardMaterial3D:
	var key := "fabric_" + color.to_html(false)
	if _cache.has(key):
		return _cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	mat.normal_enabled = true
	mat.normal_texture = _normal_tex(0.35, 0.5, 11)
	mat.uv1_scale = Vector3(3, 3, 3)
	_cache[key] = mat
	return mat

static func skin(color: Color) -> StandardMaterial3D:
	var key := "skin_" + color.to_html(false)
	if _cache.has(key):
		return _cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.62
	mat.rim_enabled = true
	mat.rim = 0.25
	mat.rim_tint = 0.7
	mat.normal_enabled = true
	mat.normal_texture = _normal_tex(0.5, 0.15, 21)
	_cache[key] = mat
	return mat

static func liquid(color: Color) -> StandardMaterial3D:
	var key := "liquid_" + color.to_html(false)
	if _cache.has(key):
		return _cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.4
	mat.roughness = 0.1
	_cache[key] = mat
	return mat

static func _albedo_tex(c1: Color, c2: Color, freq: float, seed_v: int, octaves: int = 4) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = freq
	n.fractal_octaves = octaves
	var g := Gradient.new()
	g.set_color(0, c1)
	g.set_color(1, c2)
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	t.color_ramp = g
	t.generate_mipmaps = true
	return t

static func _normal_tex(freq: float, strength: float, seed_v: int) -> NoiseTexture2D:
	var key := "nrm_%.3f_%.2f_%d" % [freq, strength, seed_v]
	if _cache.has(key):
		return _cache[key]
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = freq
	n.fractal_octaves = 3
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = strength * 8.0
	t.noise = n
	t.generate_mipmaps = true
	_cache[key] = t
	return t

static func _build(name: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.normal_enabled = true
	match name:
		"concrete_wall":
			mat.albedo_texture = _albedo_tex(Color(0.46, 0.46, 0.45), Color(0.62, 0.61, 0.59), 0.02, 3, 5)
			mat.normal_texture = _normal_tex(0.06, 0.5, 4)
			mat.roughness = 0.92
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
		"concrete_floor":
			mat.albedo_texture = _albedo_tex(Color(0.33, 0.33, 0.33), Color(0.47, 0.46, 0.45), 0.015, 5, 5)
			mat.normal_texture = _normal_tex(0.05, 0.25, 6)
			mat.roughness = 0.55
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3(0.2, 0.2, 0.2)
		"concrete_dark":
			mat.albedo_texture = _albedo_tex(Color(0.22, 0.22, 0.23), Color(0.34, 0.34, 0.35), 0.02, 9, 5)
			mat.normal_texture = _normal_tex(0.06, 0.5, 4)
			mat.roughness = 0.9
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3(0.3, 0.3, 0.3)
		"asphalt":
			mat.albedo_texture = _albedo_tex(Color(0.08, 0.08, 0.085), Color(0.2, 0.2, 0.2), 0.12, 12, 3)
			mat.normal_texture = _normal_tex(0.25, 0.7, 13)
			mat.roughness = 0.95
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3(0.3, 0.3, 0.3)
		"grass":
			mat.albedo_texture = _albedo_tex(Color(0.12, 0.22, 0.07), Color(0.26, 0.38, 0.12), 0.05, 14, 5)
			mat.normal_texture = _normal_tex(0.3, 0.6, 15)
			mat.roughness = 1.0
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3(0.2, 0.2, 0.2)
		"metal_grate":
			mat.albedo_texture = _albedo_tex(Color(0.16, 0.17, 0.18), Color(0.3, 0.3, 0.31), 0.08, 16, 3)
			mat.normal_texture = _normal_tex(0.4, 0.9, 17)
			mat.metallic = 0.85
			mat.roughness = 0.5
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
		"steel":
			mat.albedo_color = Color(0.62, 0.63, 0.65)
			mat.metallic = 1.0
			mat.roughness = 0.32
			mat.normal_texture = _normal_tex(0.5, 0.08, 18)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"blade":
			mat.albedo_color = Color(0.78, 0.79, 0.8)
			mat.metallic = 1.0
			mat.roughness = 0.18
			mat.normal_texture = _normal_tex(0.9, 0.05, 19)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"gunmetal":
			mat.albedo_color = Color(0.09, 0.09, 0.1)
			mat.metallic = 0.9
			mat.roughness = 0.42
			mat.normal_texture = _normal_tex(0.6, 0.12, 20)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"polymer":
			mat.albedo_color = Color(0.06, 0.06, 0.065)
			mat.metallic = 0.0
			mat.roughness = 0.72
			mat.normal_texture = _normal_tex(1.2, 0.35, 22)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"rubber":
			mat.albedo_color = Color(0.04, 0.04, 0.04)
			mat.roughness = 0.96
			mat.normal_texture = _normal_tex(1.5, 0.4, 23)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"wood_light":
			mat.albedo_texture = _albedo_tex(Color(0.46, 0.32, 0.18), Color(0.66, 0.5, 0.31), 0.04, 24, 4)
			mat.normal_texture = _normal_tex(0.08, 0.35, 25)
			mat.roughness = 0.8
			mat.uv1_scale = Vector3(1, 4, 1)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"wood_bat":
			mat.albedo_texture = _albedo_tex(Color(0.68, 0.52, 0.33), Color(0.84, 0.7, 0.5), 0.03, 26, 3)
			mat.normal_texture = _normal_tex(0.1, 0.12, 27)
			mat.roughness = 0.45
			mat.clearcoat_enabled = true
			mat.clearcoat = 0.5
			mat.uv1_scale = Vector3(6, 1, 1)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"wood_dark":
			mat.albedo_texture = _albedo_tex(Color(0.17, 0.1, 0.06), Color(0.3, 0.19, 0.11), 0.05, 28, 4)
			mat.normal_texture = _normal_tex(0.08, 0.25, 29)
			mat.roughness = 0.6
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"glass":
			mat.albedo_color = Color(0.75, 0.85, 0.9, 0.18)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.metallic = 0.3
			mat.roughness = 0.04
			mat.normal_enabled = false
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"glass_clear":
			mat.albedo_color = Color(0.9, 0.95, 1.0, 0.25)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 0.05
			mat.normal_enabled = false
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"plastic_white":
			mat.albedo_color = Color(0.9, 0.9, 0.88)
			mat.roughness = 0.4
			mat.normal_texture = _normal_tex(0.8, 0.05, 30)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"plastic_red":
			mat.albedo_color = Color(0.7, 0.05, 0.05)
			mat.roughness = 0.45
			mat.normal_texture = _normal_tex(0.8, 0.05, 30)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"bandage":
			mat.albedo_color = Color(0.93, 0.92, 0.86)
			mat.roughness = 1.0
			mat.normal_texture = _normal_tex(2.0, 0.6, 31)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"hazard":
			mat.albedo_color = Color(0.95, 0.72, 0.05)
			mat.roughness = 0.7
			mat.normal_texture = _normal_tex(0.2, 0.2, 32)
		"line_white":
			mat.albedo_color = Color(0.85, 0.85, 0.82)
			mat.roughness = 0.75
			mat.normal_enabled = false
		"light_panel":
			mat.albedo_color = Color(1, 1, 1)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.97, 0.9)
			mat.emission_energy_multiplier = 3.0
			mat.normal_enabled = false
		"eye_white":
			mat.albedo_color = Color(0.95, 0.95, 0.93)
			mat.roughness = 0.2
			mat.normal_enabled = false
		"eye_dark":
			mat.albedo_color = Color(0.05, 0.04, 0.03)
			mat.roughness = 0.1
			mat.normal_enabled = false
		"eye_highlight":
			mat.albedo_color = Color(1, 1, 1)
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.normal_enabled = false
		"mouth":
			mat.albedo_color = Color(0.25, 0.06, 0.06)
			mat.roughness = 0.6
			mat.normal_enabled = false
		"wound":
			mat.albedo_color = Color(0.32, 0.01, 0.02)
			mat.roughness = 0.25
			mat.normal_enabled = false
		"dummy":
			mat.albedo_color = Color(0.85, 0.66, 0.2)
			mat.roughness = 0.5
			mat.normal_texture = _normal_tex(0.6, 0.1, 33)
		"dummy_joint":
			mat.albedo_color = Color(0.1, 0.1, 0.1)
			mat.roughness = 0.6
			mat.metallic = 0.5
			mat.normal_enabled = false
		"flash":
			mat.albedo_color = Color(1.0, 0.8, 0.4)
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			mat.normal_enabled = false
		"spark":
			mat.albedo_color = Color(1.0, 0.75, 0.35)
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.normal_enabled = false
		"dust":
			mat.albedo_color = Color(0.6, 0.58, 0.55, 0.5)
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			mat.normal_enabled = false
		"highlight":
			mat.albedo_color = Color(1, 1, 1, 0.12)
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.cull_mode = BaseMaterial3D.CULL_FRONT
			mat.normal_enabled = false
		_:
			mat.albedo_color = Color(0.5, 0.5, 0.5)
			mat.roughness = 0.7
			mat.normal_enabled = false
	return mat
