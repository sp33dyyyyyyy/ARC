class_name Openings
extends RefCounted
## Doors and windows to fill the openings you frame. Each is a real timber slab (so it can be nailed or screwed into
## the jack studs, sawn and planed like any other piece) dressed with a door's panels and lever handle, or a window's
## frame, glazing bars and glass. A door is 726 x 2040 mm, a window 1200 x 1200 mm.
## (Cut one and the pieces are plain wood: the dressing stays with the original piece.)

const DOOR_MM := Vector2(726.0, 2040.0)
const DOOR_THICK_MM := 35.0
const WINDOW_MM := Vector2(1200.0, 1200.0)
const WINDOW_THICK_MM := 68.0

static func door() -> Grabbable:
	var g := TimberFactory.sheet("mdf", DOOR_THICK_MM, DOOR_MM)
	if g == null:
		return null
	g.mass = 22.0                                    # a hollow-core door, not solid board
	g.set_meta("opening", "door")
	var paint := ShapeKit.plastic(Color(0.93, 0.92, 0.88))
	var dark := ShapeKit.plastic(Color(0.84, 0.83, 0.79))
	var steel := ShapeKit.steel()
	var base := _base_mesh(g)
	if base != null:
		base.material_override = paint
	var top := DOOR_THICK_MM / 2000.0
	# four raised panels on the face: two across, two along
	for i in 2:
		for j in 2:
			ToolModels.box(g, Vector3(0.28, 0.004, 0.84), Vector3(-0.16 + float(i) * 0.32, top + 0.002, -0.48 + float(j) * 0.96), dark)
	# a lever handle and its plate on the side the door opens
	ToolModels.box(g, Vector3(0.04, 0.003, 0.15), Vector3(0.29, top + 0.0015, 0.0), steel)
	ToolModels.box(g, Vector3(0.018, 0.02, 0.12), Vector3(0.29, top + 0.012, 0.04), steel)
	# three hinges on the other edge
	for z in [-0.75, 0.0, 0.75]:
		ToolModels.box(g, Vector3(0.012, 0.036, 0.09), Vector3(-0.366, 0.0, z), steel)
	return g

static func window() -> Grabbable:
	var g := TimberFactory.sheet("plywood", WINDOW_THICK_MM, WINDOW_MM)
	if g == null:
		return null
	g.mass = 18.0
	g.set_meta("opening", "window")
	var base := _base_mesh(g)
	if base != null:
		base.visible = false
	var white := ShapeKit.plastic(Color(0.95, 0.95, 0.93))
	var t := WINDOW_THICK_MM / 1000.0
	var w := WINDOW_MM.x / 1000.0
	var h := WINDOW_MM.y / 1000.0
	var bar := 0.07
	# the frame: four bars
	ToolModels.box(g, Vector3(w, t, bar), Vector3(0, 0, h * 0.5 - bar * 0.5), white)
	ToolModels.box(g, Vector3(w, t, bar), Vector3(0, 0, -h * 0.5 + bar * 0.5), white)
	ToolModels.box(g, Vector3(bar, t, h - 2.0 * bar), Vector3(w * 0.5 - bar * 0.5, 0, 0), white)
	ToolModels.box(g, Vector3(bar, t, h - 2.0 * bar), Vector3(-w * 0.5 + bar * 0.5, 0, 0), white)
	# a transom bar and a mullion across the middle
	ToolModels.box(g, Vector3(0.04, t * 0.8, h - 2.0 * bar), Vector3(0, 0, 0), white)
	ToolModels.box(g, Vector3(w - 2.0 * bar, t * 0.8, 0.04), Vector3(0, 0, 0), white)
	# the glass
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.62, 0.78, 0.88, 0.28)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.05
	glass_mat.metallic = 0.1
	var glass := ToolModels.box(g, Vector3(w - 2.0 * bar, 0.006, h - 2.0 * bar), Vector3.ZERO, glass_mat)
	glass.name = "Glass"
	return g

static func _base_mesh(g: Grabbable) -> MeshInstance3D:
	for c in g.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh:
			return c as MeshInstance3D
	return null
