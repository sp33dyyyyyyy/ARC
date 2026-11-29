class_name Trowel
extends Grabbable
## Brick trowel (Poly Haven model). Trigger with the blade in a mortar bucket loads it; trigger with the blade just
## above the top face of a brick or block lays a bed of mortar there. Local frame: the blade points toward -Z.

const BLADE_LOCAL := Vector3(0, -0.06, -0.20)
const REACH := 0.1

var loaded := false
var last_status := ""
var _trig_prev := false
var _label: Label3D

func _init() -> void:
	super._init()
	mass = 0.4
	impact_kind = &"tool"
	var model := ToolModels.load_model("res://assets/models/trowel_01/trowel_01.gltf", Vector3(0, 180, 0), Vector3.ONE, Vector3(0, -0.03, -0.06))
	if model != null:
		add_child(model)
	else:
		ToolModels.box(self, Vector3(0.1, 0.005, 0.15), Vector3(0, -0.06, -0.17), ToolModels.material(Color(0.6, 0.62, 0.65), 0.9, 0.3))
	ToolModels.collider_box(self, Vector3(0.03, 0.03, 0.14), Vector3(0, 0.0, 0.0))
	ToolModels.collider_box(self, Vector3(0.1, 0.012, 0.15), Vector3(0, -0.06, -0.19))
	_label = ToolModels.status_label(self, Vector3(0, 0.12, 0.0))

func blade_world() -> Vector3:
	return to_global(BLADE_LOCAL)

## One trigger click with the blade at `point`. Returns "loaded", "laid" or "nothing".
func click(point: Vector3) -> String:
	if not loaded:
		for n in get_tree().get_nodes_in_group("mortar_buckets"):
			var b := n as MortarBucket
			if b != null and is_instance_valid(b) and b.is_inside_tree() and _in_bucket(b, point):
				if b.take_load():
					loaded = true
					last_status = "Loaded"
					Sfx.play_at(&"squish", point, 0.7, 1.0)
					return "loaded"
				last_status = "The bucket is empty"
				return "nothing"
		last_status = "Dip the blade in a mortar bucket"
		return "nothing"
	for n in get_tree().get_nodes_in_group("masonry"):
		var u := n as MasonryUnit
		if u == null or not is_instance_valid(u) or u.has_bed or not u.is_inside_tree():
			continue
		var l := u.global_basis.inverse() * (point - u.global_position)
		var s := u.size_m()
		if absf(l.x) <= s.x * 0.5 + 0.02 and absf(l.z) <= s.z * 0.5 + 0.02 and l.y >= s.y * 0.5 - 0.01 and l.y <= s.y * 0.5 + REACH * 0.5:
			u.put_bed()
			loaded = false
			last_status = "Mortar laid"
			Sfx.play_at(&"scrape", point, 0.6, 1.0)
			Sfx.play_at(&"squish", point, 0.5, 1.2)
			return "laid"
	last_status = "Hold the blade just over the top of a brick"
	return "nothing"

func _in_bucket(b: MortarBucket, point: Vector3) -> bool:
	var l := b.global_basis.inverse() * (point - b.global_position)
	return Vector2(l.x, l.z).length() < 0.19 and l.y > 0.1 and l.y < 0.5

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if not is_held():
		_trig_prev = false
		_label.visible = false
		return
	var hand := holders[0]
	var pressed: bool = hand.has_method("trigger_value") and hand.trigger_value() > 0.8
	if pressed and not _trig_prev:
		click(blade_world())
		if hand.has_method("pulse"):
			hand.pulse(0.4, 0.05)
	_trig_prev = pressed
	_label.visible = true
	_label.text = ("Mortar on the blade" if loaded else "Blade clean") + ("\n" + last_status if last_status != "" else "")
