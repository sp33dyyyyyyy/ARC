class_name PanelPointer
extends RefCounted
## Converts a controller ray into UV coordinates on a flat panel (a QuadMesh facing local +Z).

const MISS := Vector2(-1.0, -1.0)

## UV in 0..1 with (0,0) at the top-left, or MISS (parallel, behind, from behind, or outside).
static func hit_uv(ray_origin: Vector3, ray_dir: Vector3, panel_xform: Transform3D, panel_size_m: Vector2) -> Vector2:
	var n := panel_xform.basis.z.normalized()
	var denom := ray_dir.dot(n)
	if denom >= -0.000001:
		return MISS
	var t := (panel_xform.origin - ray_origin).dot(n) / denom
	if t <= 0.0:
		return MISS
	var local := panel_xform.affine_inverse() * (ray_origin + ray_dir * t)
	var uv := Vector2(local.x / panel_size_m.x + 0.5, 0.5 - local.y / panel_size_m.y)
	if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
		return MISS
	return uv
