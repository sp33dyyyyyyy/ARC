class_name Trowel
extends Grabbable
## Brick trowel (Poly Haven model). Trigger with the blade in a mortar bucket loads it; trigger with the blade just
## above the top face of a brick or block lays a bed of mortar there. Local frame: the blade points toward -Z.

const BLADE_LOCAL := Vector3(0, -0.06, -0.20)
const REACH := 0.1

var loaded := false
var last_status := ""
var _blob: MeshInstance3D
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
	_blob = ToolModels.box(self, Vector3(0.07, 0.016, 0.1), Vector3(0, -0.044, -0.2), _mortar_material())    # mortar on the blade
	_blob.visible = false
	_label = ToolModels.status_label(self, Vector3(0, 0.12, 0.0))

static func _mortar_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/masonry/mortar.jpg")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(6, 6, 6)
	m.albedo_color = Color(0.5, 0.5, 0.53)
	m.roughness = 0.25
	return m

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
					_blob.visible = true
					last_status = "Loaded"
					Sfx.play_at(&"squish", point, 0.7, 1.0)
					return "loaded"
				last_status = "The bucket is empty"
				return "nothing"
		last_status = "Dip the blade in a mortar bucket"
		return "nothing"
	var best: MasonryUnit = null
	var best_f := -1
	var best_d := INF
	for n in get_tree().get_nodes_in_group("masonry"):
		var u := n as MasonryUnit
		if u == null or not is_instance_valid(u) or not u.is_inside_tree():
			continue
		var f := u.face_near(point, REACH * 0.6)
		if f >= 0:
			var d := (point - (u.global_position + u.global_basis * u.face_centre_local(f))).length()
			if d < best_d:
				best_d = d
				best = u
				best_f = f
	for n in get_tree().get_nodes_in_group("concrete_moulds") if best == null else []:
		var m := n as ConcreteMould
		if m == null or not is_instance_valid(m) or not m.is_inside_tree() or not m.hard:
			continue
		var l := m.to_local(point)
		if absf(l.x) < ConcreteMould.INTERIOR.x * 0.5 + 0.03 and absf(l.z) < ConcreteMould.INTERIOR.y * 0.5 + 0.03 and l.y > m.top_local_y() - 0.015 and l.y < m.top_local_y() + REACH * 0.6:
			if m.bed_wet():
				last_status = "The slab already has wet mortar"
				return "nothing"
			m.put_bed()
			loaded = false
			_blob.visible = false
			last_status = "Mortar laid on the slab - it starts drying now"
			Sfx.play_at(&"squish", point, 0.6, 1.2)
			return "laid"
	if best != null:
		if best.bed_wet(best_f):
			last_status = "That face already has wet mortar"
			return "nothing"
		best.put_bed(best_f)
		loaded = false
		_blob.visible = false
		last_status = "Mortar laid - it starts drying now"
		Sfx.play_at(&"scrape", point, 0.6, 1.0)
		Sfx.play_at(&"squish", point, 0.5, 1.2)
		return "laid"
	last_status = "Hold the blade against a face of a brick or block"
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
