class_name Hardware
extends Grabbable
## Loose nuts and washers (M6, M8, M10). Hold one at the free end of a bolt that is all the way through the work
## and it goes on; washers first, then the nut. Tighten the nut with the ratchet or the spanner.

const SIZES := [6, 8, 10]
const AF := {6: 10.0, 8: 13.0, 10: 17.0}      # nut across flats, mm

var kind := "nut"
var size := 8
var last_status := ""

static func build(hardware_kind: String, size_mm: int) -> Hardware:
	if not (hardware_kind in ["nut", "washer"]) or not (size_mm in SIZES) or not ObjectBudget.try_acquire():
		return null
	var h := Hardware.new()
	h.setup(hardware_kind, size_mm)
	h.tree_exiting.connect(ObjectBudget.release, CONNECT_ONE_SHOT)
	return h

func setup(hardware_kind: String, size_mm: int) -> void:
	kind = hardware_kind
	size = size_mm
	mass = 0.01 + size * 0.0015
	impact_kind = &"metal"
	add_to_group("hardware")
	set_meta("hardware_kind", kind)
	set_meta("hardware_size", size)
	var steel := ToolModels.material(Color(0.6, 0.62, 0.66), 0.9, 0.35)
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	var thick := 0.0016
	if kind == "washer":
		cm.top_radius = size / 1000.0
		cm.bottom_radius = size / 1000.0
	else:
		cm.radial_segments = 6
		cm.top_radius = float(AF[size]) / 1000.0 / 1.7321
		cm.bottom_radius = cm.top_radius
		thick = size * 0.0008
	cm.height = thick
	m.mesh = cm
	m.material_override = steel
	add_child(m)
	var bore := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = size / 2000.0
	bm.bottom_radius = size / 2000.0
	bm.height = thick * 1.05
	bore.mesh = bm
	bore.material_override = ToolModels.material(Color(0.08, 0.08, 0.1))
	add_child(bore)
	var r := cm.top_radius
	ToolModels.collider_box(self, Vector3(r * 2.0, maxf(thick, 0.004), r * 2.0), Vector3.ZERO)

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if linear_velocity.length() > 2.0:
		return
	var rec := Bolts.nearest_end(global_position, Bolts.FIT_REACH)
	if rec == null:
		return
	var why := Bolts.fit(rec, kind, float(size))
	if why != "":
		last_status = why
		if Safety.instance != null and is_held():
			Safety.instance.say(why)
		return
	Sfx.play_at(&"click", global_position, 0.5, 1.5)
	for h in holders.duplicate():
		release(h)
	var p := get_parent()
	if p != null:
		p.remove_child(self)
	queue_free()
