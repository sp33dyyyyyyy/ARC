class_name ShapeKit
extends RefCounted
## Builds the look of a tool from real silhouettes instead of plain boxes: a side profile (a polygon in the tool's
## Z/Y plane) is extruded across X, cylinders and tapered cylinders run along any axis. Visuals only: colliders stay
## the simple boxes each tool already has. Everything here is authored for this project (no third-party files).
## Profile points are Vector2(z, y) in the tool's local frame, going round the outline in either direction.

const AX := Vector3.AXIS_X
const AY := Vector3.AXIS_Y
const AZ := Vector3.AXIS_Z

static var _cache := {}

## A cached material, so every tool that asks for the same look shares it.
static func mat(color: Color, metallic := 0.0, rough := 0.55) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), metallic, rough]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED     # profiles are closed shapes; this keeps the winding from mattering
	_cache[key] = m
	return m

static func plastic(color: Color) -> StandardMaterial3D:
	return mat(color, 0.05, 0.45)

static func rubber(color := Color(0.09, 0.09, 0.1)) -> StandardMaterial3D:
	return mat(color, 0.0, 0.92)

static func steel(tint := Color(0.78, 0.8, 0.84)) -> StandardMaterial3D:
	return mat(tint, 0.55, 0.38)     # not fully metallic: without a bright sky to reflect, a true metal renders black

## Points on an arc round (cz, cy), angles in radians measured from +Z towards +Y.
static func arc(cz: float, cy: float, r: float, a0: float, a1: float, n := 10) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / float(n))
		out.append(Vector2(cz + cos(a) * r, cy + sin(a) * r))
	return out

## A rectangle with rounded corners as a profile.
static func rrect(cz: float, cy: float, w: float, h: float, r: float, n := 4) -> Array[Vector2]:
	r = minf(r, minf(w, h) * 0.5)
	var out: Array[Vector2] = []
	var hz := w * 0.5 - r
	var hy := h * 0.5 - r
	out.append_array(arc(cz + hz, cy + hy, r, 0.0, PI * 0.5, n))
	out.append_array(arc(cz - hz, cy + hy, r, PI * 0.5, PI, n))
	out.append_array(arc(cz - hz, cy - hy, r, PI, PI * 1.5, n))
	out.append_array(arc(cz + hz, cy - hy, r, PI * 1.5, PI * 2.0, n))
	return out

## Extrudes a profile across X from x0 to x1.
static func extrude(parent: Node3D, pts: Array[Vector2], x0: float, x1: float, material: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var poly := PackedVector2Array(pts)
	var tri := Geometry2D.triangulate_polygon(poly)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	for i in range(0, tri.size(), 3):
		for k in 3:
			var p: Vector2 = pts[tri[i + k]]
			st.add_vertex(Vector3(x0, p.y, p.x))
		for k in [2, 1, 0]:
			var p2: Vector2 = pts[tri[i + k]]
			st.add_vertex(Vector3(x1, p2.y, p2.x))
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var a0 := Vector3(x0, a.y, a.x)
		var b0 := Vector3(x0, b.y, b.x)
		var a1 := Vector3(x1, a.y, a.x)
		var b1 := Vector3(x1, b.y, b.x)
		for v in [a0, b0, b1, a0, b1, a1]:
			st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi

## A cylinder (or cone frustum) of length `length` running along `axis` (AX, AY or AZ), centred on `pos`.
static func cylinder(parent: Node3D, radius: float, length: float, axis: int, pos: Vector3, material: Material, radius2 := -1.0, segs := 20) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius if radius2 < 0.0 else radius2
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = segs
	cm.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = material
	mi.position = pos
	if axis == AX:
		mi.rotation_degrees = Vector3(0, 0, 90)
	elif axis == AZ:
		mi.rotation_degrees = Vector3(90, 0, 0)
	parent.add_child(mi)
	return mi

## A flat body panel: a rounded rectangle in profile, extruded across X.
static func panel(parent: Node3D, cz: float, cy: float, w: float, h: float, x0: float, x1: float, r: float, material: Material) -> MeshInstance3D:
	return extrude(parent, rrect(cz, cy, w, h, r), x0, x1, material)

## Thin ribs spaced along Z (a grip texture or a vent).
static func ribs(parent: Node3D, count: int, z0: float, dz: float, y: float, size: Vector3, material: Material, x := 0.0) -> void:
	for i in count:
		ToolModels.box(parent, size, Vector3(x, y, z0 + i * dz), material)
