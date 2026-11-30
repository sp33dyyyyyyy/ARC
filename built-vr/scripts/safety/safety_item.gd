class_name SafetyItem
extends Grabbable
## A piece of safety kit you can pick up. Bring it to your head (gloves: to your other hand) to put it on; reach up
## to your head with an empty hand and grip to take the last piece off again. Models: helmet, goggles and ear
## defenders are from the CC0 "Low Poly Construction" pack; the gloves are Poly Haven "Garden Gloves 01" (CC0); the dust mask is built here.

const MODELS := {
	"helmet": {"path": "res://assets/models/low_poly_construction/helmet.glb", "scale": 0.33, "rot": Vector3.ZERO, "lift": 0.108, "box": Vector3(0.30, 0.15, 0.27)},
	"goggles": {"path": "res://assets/models/low_poly_construction/goggles.glb", "scale": 0.27, "rot": Vector3(0, 90, 0), "lift": 0.127, "box": Vector3(0.16, 0.075, 0.10)},
	"ear": {"path": "res://assets/models/low_poly_construction/headphones.glb", "scale": 0.34, "rot": Vector3(0, 90, 0), "lift": 0.348, "box": Vector3(0.20, 0.20, 0.08)},
}
const WEAR_REACH := 0.24
const GLOVE_REACH := 0.15

var kind := ""

static func build(safety_kind: String) -> SafetyItem:
	if not (safety_kind in Safety.KINDS) or not ObjectBudget.try_acquire():
		return null
	var it := SafetyItem.new()
	it.setup(safety_kind)
	it.tree_exiting.connect(ObjectBudget.release, CONNECT_ONE_SHOT)
	return it

func setup(safety_kind: String) -> void:
	kind = safety_kind
	mass = 0.4 if kind == "helmet" else 0.15
	impact_kind = &"tool"
	set_meta("safety_kind", kind)
	add_to_group("safety_items")
	var box := Vector3(0.2, 0.1, 0.1)
	if MODELS.has(kind):
		var m: Dictionary = MODELS[kind]
		var s: float = m["scale"]
		var model := ToolModels.load_model(m["path"], m["rot"], Vector3.ONE * s, Vector3(0, float(m["lift"]) * s, 0))
		if model != null:
			add_child(model)
		box = m["box"]
	elif kind == "mask":
		_build_mask()
		box = Vector3(0.14, 0.10, 0.08)
	else:
		var gm := ToolModels.load_model("res://assets/models/garden_gloves_01/garden_gloves_01.gltf", Vector3.ZERO, Vector3.ONE * 0.8, Vector3.ZERO)
		if gm != null:      # Poly Haven "Garden Gloves 01" (CC0): a pair lying flat
			add_child(gm)
			box = Vector3(0.19, 0.05, 0.25)
		else:
			_build_gloves()
			box = Vector3(0.20, 0.05, 0.13)
	ToolModels.collider_box(self, box, Vector3(0, box.y * 0.5, 0))

func _build_mask() -> void:
	var white := ToolModels.material(Color(0.93, 0.94, 0.95), 0.0, 0.9)
	var strap := ToolModels.material(Color(0.2, 0.2, 0.22), 0.0, 0.9)
	var cup := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	cup.mesh = sm
	cup.material_override = white
	cup.scale = Vector3(1.0, 0.7, 0.55)
	cup.position = Vector3(0, 0.05, 0)
	add_child(cup)
	ToolModels.box(self, Vector3(0.002, 0.002, 0.2), Vector3(0.07, 0.06, -0.08), strap)
	ToolModels.box(self, Vector3(0.002, 0.002, 0.2), Vector3(-0.07, 0.06, -0.08), strap)
	ToolModels.box(self, Vector3(0.016, 0.02, 0.004), Vector3(0, 0.05, 0.04), strap)    # the exhale valve

func _build_gloves() -> void:
	var leather := ToolModels.material(Color(0.78, 0.55, 0.22), 0.0, 0.9)
	var cuff := ToolModels.material(Color(0.15, 0.2, 0.55), 0.0, 0.9)
	for side in [-1, 1]:
		var x: float = side * 0.055
		ToolModels.box(self, Vector3(0.075, 0.03, 0.10), Vector3(x, 0.02, 0.0), leather)       # palm and fingers
		ToolModels.box(self, Vector3(0.022, 0.026, 0.05), Vector3(x + side * 0.045, 0.02, 0.01), leather)   # thumb
		ToolModels.box(self, Vector3(0.07, 0.034, 0.04), Vector3(x, 0.02, 0.07), cuff)         # cuff

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if is_held():
		_try_wear()

func _try_wear() -> void:
	var safety := Safety.instance
	if safety == null or safety.worn.get(kind, false):
		return
	var put := false
	if kind == "gloves":
		for o in get_tree().get_nodes_in_group("hands"):
			if o in holders:
				continue
			if (o as Node3D).global_position.distance_to(global_position) < GLOVE_REACH:
				put = true
				break
	else:
		var head := safety.head_position()
		put = head != Vector3.INF and global_position.distance_to(head + Vector3(0, 0.03, 0)) < WEAR_REACH
	if not put:
		return
	if safety.put_on(kind):
		Sfx.play_at(&"clunk", global_position, 0.5, 1.6)
		for h in holders.duplicate():
			release(h)
		var p := get_parent()
		if p != null:
			p.remove_child(self)
		queue_free()
