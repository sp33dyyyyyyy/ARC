class_name BitItem
extends Grabbable
## A loose drill bit or driver bit. Local frame: tip toward -Z, shank toward +Z, centred.
## Touch the chuck of a power drill with the shank end to load it; grip the chuck with your free hand to take it out.

const SPECS := {
	"bit_twist_3": {"id": "bit_twist_3", "kind": "twist", "diameter_mm": 3.0, "length_mm": 70.0, "name": "Drill bit 3 mm"},
	"bit_twist_4": {"id": "bit_twist_4", "kind": "twist", "diameter_mm": 4.0, "length_mm": 75.0, "name": "Drill bit 4 mm"},
	"bit_twist_6": {"id": "bit_twist_6", "kind": "twist", "diameter_mm": 6.0, "length_mm": 90.0, "name": "Drill bit 6 mm"},
	"bit_twist_8": {"id": "bit_twist_8", "kind": "twist", "diameter_mm": 8.0, "length_mm": 100.0, "name": "Drill bit 8 mm"},
	"bit_twist_10": {"id": "bit_twist_10", "kind": "twist", "diameter_mm": 10.0, "length_mm": 120.0, "name": "Drill bit 10 mm"},
	"bit_ph2": {"id": "bit_ph2", "kind": "driver", "drive": "ph", "diameter_mm": 6.0, "length_mm": 55.0, "name": "Phillips PH2 driver bit"},
	"bit_hex": {"id": "bit_hex", "kind": "driver", "drive": "hex", "diameter_mm": 13.0, "length_mm": 60.0, "name": "Hex socket driver bit"},
}

var spec: Dictionary
var wear := 0.0               # 0 new .. 1 finished; a stone sharpens twist bits

static func build(id: String) -> BitItem:
	if not SPECS.has(id) or not ObjectBudget.try_acquire():
		return null
	var b := BitItem.new()
	b.setup(SPECS[id])
	b.tree_exiting.connect(ObjectBudget.release, CONNECT_ONE_SHOT)
	return b

func setup(s: Dictionary) -> void:
	spec = s
	mass = 0.03
	add_child(model(s))
	var thick := maxf(float(s["diameter_mm"]) / 1000.0, 0.012)
	ToolModels.collider_box(self, Vector3(thick, thick, float(s["length_mm"]) / 1000.0), Vector3.ZERO)
	add_to_group("bits")
	if s["kind"] == "twist":
		add_to_group("sharpenable")

## Visual only (also used while the bit is in the chuck): centred, tip toward -Z.
static func model(s: Dictionary) -> Node3D:
	var root := Node3D.new()
	var len := float(s["length_mm"]) / 1000.0
	var r := float(s["diameter_mm"]) / 2000.0
	var steel := ToolModels.material(Color(0.7, 0.72, 0.76), 0.9, 0.3)
	var dark := ToolModels.material(Color(0.25, 0.26, 0.3), 0.8, 0.4)
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = len
	shaft.mesh = cm
	shaft.material_override = steel if s["kind"] == "twist" else dark
	shaft.rotation_degrees = Vector3(90, 0, 0)
	root.add_child(shaft)
	if s["kind"] == "twist":
		for i in 4:   # a few flute bands so a spinning bit reads as a drill bit
			var band := ToolModels.box(root, Vector3(r * 2.2, r * 2.2, 0.004), Vector3(0, 0, -len * 0.5 + 0.008 + i * 0.012), dark)
			band.rotation_degrees.z = i * 30.0
	elif s.get("drive", "ph") == "hex":   # a socket: a fat hex nose on a thinner shank
		var nose := MeshInstance3D.new()
		var nm := CylinderMesh.new()
		nm.top_radius = r
		nm.bottom_radius = r
		nm.radial_segments = 6
		nm.height = 0.022
		nose.mesh = nm
		nose.material_override = steel
		nose.rotation_degrees = Vector3(90, 0, 0)
		nose.position = Vector3(0, 0, -len * 0.5 + 0.011)
		root.add_child(nose)
		shaft.mesh.set("top_radius", 0.0045)
		shaft.mesh.set("bottom_radius", 0.0045)
	else:
		ToolModels.box(root, Vector3(r * 2.0, 0.0012, 0.006), Vector3(0, 0, -len * 0.5 + 0.003), steel)
		ToolModels.box(root, Vector3(0.0012, r * 2.0, 0.006), Vector3(0, 0, -len * 0.5 + 0.003), steel)
	return root

func sharpen_point() -> Vector3:
	return to_global(Vector3(0, 0, -float(spec["length_mm"]) / 2000.0))

func sharpen(amount: float) -> float:
	if spec["kind"] != "twist":
		return 0.0
	var before := wear
	wear = maxf(wear - amount, 0.0)
	return before - wear

func shank_world() -> Vector3:
	return to_global(Vector3(0, 0, float(spec["length_mm"]) / 2000.0))

func axis_world() -> Vector3:
	return -global_basis.z.normalized()
