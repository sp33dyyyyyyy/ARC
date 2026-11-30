class_name PaintTin
extends Grabbable
## An open 5 litre tin of paint. Dip the roller's sleeve into the paint to load it (about 20 dips to a tin). It is a
## real open container, so the roller can reach in. Colours: white, red, blue, green, yellow, black.

const RADIUS := 0.1
const HEIGHT := 0.17
const DIP_COST := 0.05
const FULL_MASS := 5.5
const EMPTY_MASS := 0.6

var colour_id := "white"
var level := 1.0
var _paint: MeshInstance3D
var _label: Label3D

static func build(id: String) -> PaintTin:
	if not Paint.COLOURS.has(id) or not ObjectBudget.try_acquire():
		return null
	var t := PaintTin.new()
	t.setup(id)
	t.tree_exiting.connect(ObjectBudget.release, CONNECT_ONE_SHOT)
	return t

func setup(id: String) -> void:
	colour_id = id
	smooth_hold = true
	linear_damp = 0.08
	angular_damp = 0.8
	impact_kind = &"metal"
	add_to_group("paint_tins")
	set_meta("paint_colour", id)
	var tin := ToolModels.material(Color(0.72, 0.74, 0.77), 0.85, 0.4)
	var body := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = RADIUS
	bm.bottom_radius = RADIUS
	bm.height = HEIGHT
	bm.cap_top = false
	body.mesh = bm
	body.material_override = tin
	body.position = Vector3(0, HEIGHT * 0.5, 0)
	add_child(body)
	var label := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = RADIUS + 0.0008
	lm.bottom_radius = RADIUS + 0.0008
	lm.height = 0.07
	lm.cap_top = false
	lm.cap_bottom = false
	label.mesh = lm
	label.material_override = ToolModels.material(Paint.COLOURS[id], 0.0, 0.6)
	label.position = Vector3(0, HEIGHT * 0.45, 0)
	add_child(label)
	var rim := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = RADIUS - 0.003
	rm.outer_radius = RADIUS + 0.004
	rim.mesh = rm
	rim.material_override = tin
	rim.position = Vector3(0, HEIGHT, 0)
	rim.scale = Vector3(1, 0.5, 1)
	add_child(rim)
	var bale := MeshInstance3D.new()          # the wire bale handle: a thin ring standing on the rim
	var bt := TorusMesh.new()
	bt.inner_radius = RADIUS - 0.0012
	bt.outer_radius = RADIUS + 0.0012
	bt.rings = 24
	bt.ring_segments = 6
	bale.mesh = bt
	bale.material_override = tin
	bale.rotation_degrees = Vector3(90, 0, 0)
	bale.position = Vector3(0, HEIGHT, 0)
	bale.scale = Vector3(1, 1, 0.9)
	add_child(bale)
	for side in [-1, 1]:                       # the ears the bale hooks into
		ToolModels.box(self, Vector3(0.012, 0.012, 0.006), Vector3(side * (RADIUS + 0.004), HEIGHT - 0.01, 0), tin)
	_paint = MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = RADIUS - 0.006
	pm.bottom_radius = RADIUS - 0.006
	pm.height = 0.004
	_paint.mesh = pm
	var wet := ToolModels.material(Paint.COLOURS[id], 0.0, 0.25)
	_paint.material_override = wet
	add_child(_paint)
	ToolModels.open_container_collider(self, RADIUS, HEIGHT, 0.008)
	_label = ToolModels.status_label(self, Vector3(0, HEIGHT + 0.12, 0))
	set_level(1.0)

func set_level(v: float) -> void:
	level = clampf(v, 0.0, 1.0)
	mass = EMPTY_MASS + (FULL_MASS - EMPTY_MASS) * level
	_paint.visible = level > 0.02
	_paint.position = Vector3(0, 0.03 + (HEIGHT - 0.045) * level, 0)
	_label.text = "%s paint  %d%%" % [colour_id.capitalize(), roundi(level * 100.0)]

## Height of the paint surface in the tin's local space.
func surface_local_y() -> float:
	return _paint.position.y + 0.002

## The roller's sleeve centre dipped in: takes a dip of paint if there is any.
func dip() -> bool:
	if level <= 0.01:
		return false
	set_level(level - DIP_COST)
	return true

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	_label.visible = is_held()
