class_name FastenerItem
extends Grabbable
## A loose nail or screw you can pick up. Local frame: tip toward -Z, head toward +Z, centred.

var spec: Dictionary

static func build(spec_id: String) -> FastenerItem:
	var spec := FastenerSpec.get_spec(spec_id)
	if spec.is_empty() or not ObjectBudget.try_acquire():
		return null
	var f := FastenerItem.new()
	f.setup(spec)
	f.tree_exiting.connect(ObjectBudget.release, CONNECT_ONE_SHOT)
	return f

func setup(s: Dictionary) -> void:
	spec = s
	mass = maxf(float(s["mass_g"]) / 1000.0, 0.001)
	var len := float(s["length_mm"]) / 1000.0
	add_child(FastenerModel.build(s))
	var thick := maxf(float(s["head_mm"]) / 1000.0, 0.008)
	ToolModels.collider_box(self, Vector3(thick, thick, len), Vector3.ZERO)
	add_to_group("fasteners_loose")
	set_meta("fastener_id", s["id"])

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if spec.get("kind", "") == "bolt":
		Bolts.try_insert(self)

func length_m() -> float:
	return float(spec["length_mm"]) / 1000.0

func tip_world() -> Vector3:
	return to_global(Vector3(0, 0, -length_m() * 0.5))

func head_world() -> Vector3:
	return to_global(Vector3(0, 0, length_m() * 0.5))

## Direction from head to tip, in world space.
func axis_world() -> Vector3:
	return -global_basis.z.normalized()
