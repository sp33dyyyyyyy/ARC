class_name ConcreteBucket
extends Grabbable
## A bucket of freshly mixed concrete (Poly Haven tub model). The mix starts setting the moment it is made, and how long it
## stays soft depends on which one you took: rapid-set 15 s, fast-set 20 s, standard 30 s, slow-set 40 s. Tip it over a
## concrete mould to pour before it sets; a bucket that sets is a solid lump. Local frame: origin on the floor under the middle.

const MIXES := {
	"concrete_15": {"set_s": 15.0, "name": "Rapid-set"},
	"concrete_20": {"set_s": 20.0, "name": "Fast-set"},
	"concrete_30": {"set_s": 30.0, "name": "Standard"},
	"concrete_40": {"set_s": 40.0, "name": "Slow-set"},
}
const CAPACITY_L := 15.0
const EMPTY_MASS := 4.0
const KG_PER_L := 2.4
const POUR_L_PER_S := 9.0
const POUR_REACH := 0.55
const MOUTH_LOCAL := Vector3(0, 0.33, 0)

var mix_id := ""
var mix_name := ""
var set_s := 30.0
var remaining := 30.0      # seconds until it sets
var level := 1.0           # 0 .. 1 of CAPACITY_L
var hardened := false
var _fill: MeshInstance3D
var _fill_mat: StandardMaterial3D
var _label: Label3D
var _pour_sound := 0.0

func setup(id: String) -> void:
	mix_id = id
	var spec: Dictionary = MIXES[id]
	set_s = float(spec["set_s"])
	mix_name = String(spec["name"])
	remaining = set_s
	smooth_hold = true
	linear_damp = 0.08
	angular_damp = 0.8
	impact_kind = &"wood"
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	physics_material_override = pm
	var model := ToolModels.load_model("res://assets/models/wooden_bucket_02/wooden_bucket_02.gltf", Vector3.ZERO, Vector3.ONE, Vector3.ZERO)
	if model != null:
		add_child(model)
		ToolModels.hull_collider(self, model)
	else:
		ToolModels.box(self, Vector3(0.6, 0.35, 0.6), Vector3(0, 0.175, 0), ToolModels.material(Color(0.5, 0.35, 0.2)))
		ToolModels.collider_box(self, Vector3(0.6, 0.35, 0.6), Vector3(0, 0.175, 0))
	_fill = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.27
	cm.bottom_radius = 0.27
	cm.height = 0.01
	_fill.mesh = cm
	_fill_mat = StandardMaterial3D.new()
	_fill_mat.albedo_texture = load("res://assets/textures/masonry/mortar.jpg")
	_fill_mat.uv1_triplanar = true
	_fill_mat.uv1_scale = Vector3(2, 2, 2)
	_fill.material_override = _fill_mat
	add_child(_fill)
	_label = ToolModels.status_label(self, Vector3(0, 0.75, 0))
	_label.visible = true
	add_to_group("concrete_buckets")
	set_level(1.0)
	_update_look()

func set_level(v: float) -> void:
	level = clampf(v, 0.0, 1.0)
	mass = EMPTY_MASS + CAPACITY_L * KG_PER_L * level
	_fill.visible = level > 0.02
	_fill.position = Vector3(0, 0.1 + 0.15 * level, 0)

func mouth_world() -> Vector3:
	return to_global(MOUTH_LOCAL)

func is_tipped() -> bool:
	return global_basis.y.y < 0.35

## Lets the mix age by `seconds`. It sets when its time is up.
func advance(seconds: float) -> void:
	if hardened or level <= 0.0:
		return
	remaining = maxf(remaining - seconds, 0.0)
	if remaining <= 0.0:
		hardened = true
		Sfx.play_at(&"clunk", global_position, 0.7, 0.6)
	_update_look()

func _update_look() -> void:
	var soft := clampf(remaining / set_s, 0.0, 1.0)
	_fill_mat.albedo_color = Color(0.45, 0.45, 0.47).lerp(Color(1.0, 1.0, 1.0), 1.0 - soft)
	_fill_mat.roughness = lerpf(0.9, 0.2, soft)
	if hardened:
		_label.text = "%s - SET SOLID" % mix_name
		_label.modulate = Color(1.0, 0.25, 0.2)
	elif level <= 0.0:
		_label.text = "empty"
		_label.modulate = Color(0.8, 0.8, 0.8)
	else:
		_label.text = "%s: soft for %d s" % [mix_name, ceili(remaining)]
		_label.modulate = Color(0.4, 1.0, 0.4).lerp(Color(1.0, 0.45, 0.1), 1.0 - soft)

## Pours up to `litres` into `mould`. Returns how many went in (0 if the mix has set or the mould is full or set).
func pour_into(mould: ConcreteMould, litres: float) -> float:
	if hardened or level <= 0.0:
		return 0.0
	var taken := mould.add(minf(litres, level * CAPACITY_L), remaining, set_s, mix_name)
	set_level(level - taken / CAPACITY_L)
	_update_look()
	return taken

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	advance(dt)
	_pour_sound = maxf(_pour_sound - dt, 0.0)
	if is_held() and is_tipped() and not hardened and level > 0.0:
		for n in get_tree().get_nodes_in_group("concrete_moulds"):
			var m := n as ConcreteMould
			if m != null and is_instance_valid(m) and m.mouth_world().distance_to(global_position) <= POUR_REACH:
				var got := pour_into(m, POUR_L_PER_S * dt)
				if got > 0.0 and _pour_sound <= 0.0:
					_pour_sound = 0.35
					Sfx.play_at(&"squish", m.mouth_world(), 0.7, randf_range(0.8, 1.0))
					if holders[0].has_method("pulse"):
						holders[0].pulse(0.3, 0.1)
				break
