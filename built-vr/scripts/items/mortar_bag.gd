class_name MortarBag
extends Grabbable
## 25 kg bag of dry mortar mix (Poly Haven cement bag model). Tip it over a mortar bucket to fill it: four buckets to a bag.

const FULL_MASS := 25.0
const POUR_REACH := 0.4

var charges := 4
var _label: Label3D
var _pour_cool := 0.0

func _init() -> void:
	super._init()
	smooth_hold = true
	linear_damp = 0.1
	angular_damp = 0.9
	impact_kind = &"soft"
	mass = FULL_MASS
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	physics_material_override = pm
	var model := ToolModels.load_model("res://assets/models/cement_bag/cement_bag.gltf", Vector3.ZERO, Vector3.ONE, Vector3.ZERO)
	if model != null:
		add_child(model)
		ToolModels.hull_collider(self, model)
	else:
		ToolModels.box(self, Vector3(0.46, 0.18, 0.7), Vector3(0, 0.09, 0), ToolModels.material(Color(0.8, 0.65, 0.4)))
		ToolModels.collider_box(self, Vector3(0.46, 0.18, 0.7), Vector3(0, 0.09, 0))
	_label = ToolModels.status_label(self, Vector3(0, 0.35, 0))
	add_to_group("mortar_bags")

## Tips the bag into `bucket`. Returns true if it filled.
func pour_into(bucket: MortarBucket) -> bool:
	if charges <= 0 or bucket.level >= 0.99:
		return false
	bucket.set_level(1.0)
	charges -= 1
	mass = 0.3 + (FULL_MASS - 0.3) * float(charges) / 4.0
	Sfx.play_at(&"squish", bucket.mouth_world(), 0.8, 0.8)
	return true

func is_tipped() -> bool:
	return global_basis.y.y < 0.3        # on its side or upside down

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	_pour_cool = maxf(_pour_cool - dt, 0.0)
	if is_held() and is_tipped() and _pour_cool <= 0.0 and charges > 0:
		for n in get_tree().get_nodes_in_group("mortar_buckets"):
			var b := n as MortarBucket
			if b != null and is_instance_valid(b) and b.mouth_world().distance_to(global_position) <= POUR_REACH:
				if pour_into(b):
					_pour_cool = 1.0
					if holders[0].has_method("pulse"):
						holders[0].pulse(0.5, 0.2)
					break
	_label.visible = is_held()
	_label.text = "Mortar mix: %s" % ("empty" if charges <= 0 else "%d bucket%s left" % [charges, "" if charges == 1 else "s"])
