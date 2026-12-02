class_name Quality
extends RefCounted
## Low / Balanced / High graphics and simulation presets.

const PRESETS := {
	"low":      {"shadow_distance_m": 20.0, "shadow_cascades": 1, "msaa": 0, "foveation_level": 3, "render_scale": 0.8, "max_objects": 150},
	"balanced": {"shadow_distance_m": 40.0, "shadow_cascades": 2, "msaa": 2, "foveation_level": 2, "render_scale": 1.0, "max_objects": 300},
	"high":     {"shadow_distance_m": 60.0, "shadow_cascades": 4, "msaa": 4, "foveation_level": 1, "render_scale": 1.2, "max_objects": 500},
}

static func preset(name: String) -> Dictionary:
	return PRESETS.get(name, PRESETS["balanced"])

static func apply(name: String, viewport: Viewport, world: World) -> void:
	var p := preset(name)
	match int(p["msaa"]):
		0: viewport.msaa_3d = Viewport.MSAA_DISABLED
		2: viewport.msaa_3d = Viewport.MSAA_2X
		_: viewport.msaa_3d = Viewport.MSAA_4X
	if world != null and world.sun != null:
		world.sun.directional_shadow_max_distance = float(p["shadow_distance_m"])
		match int(p["shadow_cascades"]):
			1: world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			2: world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			_: world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	var xr := XRServer.find_interface("OpenXR")
	if xr is OpenXRInterface and xr.is_initialized():
		xr.foveation_level = int(p["foveation_level"])
		xr.foveation_dynamic = true
		xr.render_target_size_multiplier = float(p["render_scale"])
	ObjectBudget.limit = int(p["max_objects"])
