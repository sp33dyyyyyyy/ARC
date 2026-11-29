class_name Connector
extends Grabbable
## Galvanised steel connectors you nail or screw on: a joist hanger, an angle bracket, a flat restraint strap and a
## gusset plate. They are 2 mm plates with pre-punched holes, so nails go through them without splitting anything
## and join the plate to the timber behind it, and a connector nailed to two pieces carries load between them
## through the normal joint system (so a hanger can hold a floor joist without nails into its end grain).
## Nails can be driven through them, but they are not "cuttable": saws leave them alone.

const T := 0.002   # plate thickness

## parts: [centre, size] in the connector's own drawing coordinates (the origin is recentred on its centre of mass).
const SPECS := {
	"joist_hanger": {"name": "Joist hanger 47 x 100", "parts": [
		[Vector3(0, 0, 0.040), Vector3(0.0514, T, 0.080)],                           # seat
		[Vector3(-0.0257 - T * 0.5, 0.044, 0.040), Vector3(T, 0.0905, 0.080)],        # left side
		[Vector3(0.0257 + T * 0.5, 0.044, 0.040), Vector3(T, 0.0905, 0.080)],         # right side
		[Vector3(-0.0257 - T - 0.016, 0.044, T * 0.5), Vector3(0.032, 0.0905, T)],    # left wing (on the beam)
		[Vector3(0.0257 + T + 0.016, 0.044, T * 0.5), Vector3(0.032, 0.0905, T)],     # right wing
	]},
	"angle_bracket": {"name": "Angle bracket 60 x 60 x 40", "parts": [
		[Vector3(0, 0, 0.030), Vector3(0.040, T, 0.060)],
		[Vector3(0, 0.030, T * 0.5), Vector3(0.040, 0.060, T)],
	]},
	"strap_300": {"name": "Restraint strap 25 x 300", "parts": [
		[Vector3.ZERO, Vector3(0.025, T, 0.300)],
	]},
	"gusset_plate": {"name": "Gusset plate 100 x 150", "parts": [
		[Vector3.ZERO, Vector3(0.100, T, 0.150)],
	]},
}

var kind := ""
var offset := Vector3.ZERO     # drawing coordinates minus this = local coordinates

static var _mat: StandardMaterial3D

static func build(connector_kind: String) -> Connector:
	if not SPECS.has(connector_kind) or not ObjectBudget.try_acquire():
		return null
	var c := Connector.new()
	c.setup(connector_kind)
	c.tree_exiting.connect(ObjectBudget.release, CONNECT_ONE_SHOT)
	return c

func setup(connector_kind: String) -> void:
	kind = connector_kind
	var spec: Dictionary = SPECS[kind]
	# centre of mass of the drawn parts
	var total := 0.0
	var moment := Vector3.ZERO
	for p in spec["parts"]:
		var s: Vector3 = p[1]
		var v := s.x * s.y * s.z
		total += v
		moment += (p[0] as Vector3) * v
	offset = moment / total
	var solids: Array = []
	var boxes: Array = []
	for p in spec["parts"]:
		var s: Vector3 = p[1]
		var centre: Vector3 = (p[0] as Vector3) - offset
		var part := ConvexSolid.from_box(s)
		part.translate(centre)
		solids.append(part)
		boxes.append([Transform3D(Basis.IDENTITY, centre), s])
	var solid := CompoundSolid.from_parts(solids)
	set_meta("solid", solid)
	set_meta("material_id", "galv_steel")
	set_meta("connector_kind", kind)
	solid.add_collision(self)
	mass = maxf(7850.0 * total, 0.01)
	impact_kind = &"metal"
	smooth_hold = true
	linear_damp = 0.1
	angular_damp = 0.9
	var pm := PhysicsMaterial.new()
	pm.friction = 0.7
	physics_material_override = pm
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.72, 0.75, 0.78)
		_mat.metallic = 0.5
		_mat.roughness = 0.55
	ToolModels.merged_boxes(self, boxes, _mat)
	add_to_group("connectors")

## A point in drawing coordinates (as in SPECS) in world space.
func world_of(drawing_point: Vector3) -> Vector3:
	return to_global(drawing_point - offset)
