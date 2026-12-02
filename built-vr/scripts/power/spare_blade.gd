class_name SpareBlade
extends Grabbable
## A saw blade you can hold. New ones are sharp; a blade taken off a saw keeps its wear. Touch it to a powered
## saw's blade (circular, jigsaw or mitre) while holding it to swap blades.

const KINDS := {
	"circular": {"name": "Circular saw blade 190 mm", "radius": 0.095},
	"jigsaw": {"name": "Jigsaw blade", "radius": 0.0},
	"mitre": {"name": "Mitre saw blade 250 mm", "radius": 0.125},
}

var kind := "circular"
var wear := 0.0
var _mat: StandardMaterial3D
var _label: Label3D

static func build(blade_kind: String) -> SpareBlade:
	if not KINDS.has(blade_kind) or not ObjectBudget.try_acquire():
		return null
	var b := SpareBlade.new()
	b.setup(blade_kind)
	b.tree_exiting.connect(ObjectBudget.release, CONNECT_ONE_SHOT)
	return b

func setup(blade_kind: String) -> void:
	kind = blade_kind
	mass = 0.25 if kind != "jigsaw" else 0.02
	impact_kind = &"metal"
	add_to_group("spare_blades")
	set_meta("blade_kind", kind)
	_mat = ToolModels.material(Color(0.78, 0.8, 0.84), 0.55, 0.5)
	var r: float = KINDS[kind]["radius"]
	if kind == "jigsaw":
		ToolModels.box(self, Vector3(0.0015, 0.1, 0.007), Vector3(0, -0.05, 0), _mat)
		ToolModels.box(self, Vector3(0.0015, 0.018, 0.016), Vector3(0, 0.009, 0), ToolModels.material(Color(0.2, 0.2, 0.22)))
		ToolModels.collider_box(self, Vector3(0.01, 0.12, 0.02), Vector3(0, -0.04, 0))
	else:
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.002
		disc.mesh = cm
		disc.material_override = _mat
		add_child(disc)
		var hub := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.016
		hm.bottom_radius = 0.016
		hm.height = 0.004
		hub.mesh = hm
		hub.material_override = ToolModels.material(Color(0.25, 0.25, 0.28))
		add_child(hub)
		ToolModels.collider_box(self, Vector3(r * 2.0, 0.01, r * 2.0), Vector3.ZERO)
	_label = ToolModels.status_label(self, Vector3(0, 0.12, 0))
	set_wear(0.0)

func set_wear(w: float) -> void:
	wear = clampf(w, 0.0, 1.0)
	if _mat != null:
		_mat.albedo_color = Color(0.78, 0.8, 0.84).lerp(Color(0.38, 0.33, 0.28), wear)
	if _label != null:
		_label.text = "%s\n%d%% sharp" % [KINDS[kind]["name"], roundi((1.0 - wear) * 100.0)]

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if _label != null:
		_label.visible = is_held()
