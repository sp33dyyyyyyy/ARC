class_name Workbench
extends Grabbable
## Joiner's bench: 1800 x 700 x 900 mm, thick top, lower shelf, rails, and a CC0 bench vice (Poly Haven)
## on the front-left. Origin is on the floor under the centre. Very heavy: it stays where you put it.

const TOP_Y := 0.90

func _init() -> void:
	super._init()
	mass = 80.0
	smooth_hold = true
	linear_damp = 0.08
	angular_damp = 0.8
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	physics_material_override = pm
	var top_mat := TimberFactory._wood_material("c24")
	var leg_mat := TimberFactory._wood_material("c16")
	_part(Vector3(1.8, 0.06, 0.7), Vector3(0, TOP_Y - 0.03, 0), top_mat)                 # top
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_part(Vector3(0.08, TOP_Y - 0.06, 0.08), Vector3(sx * 0.82, (TOP_Y - 0.06) * 0.5, sz * 0.29), leg_mat)
	_part(Vector3(1.64, 0.03, 0.58), Vector3(0, 0.26, 0), leg_mat)                        # lower shelf
	for sz in [-1, 1]:
		_visual(Vector3(1.66, 0.1, 0.03), Vector3(0, TOP_Y - 0.11, sz * 0.29), leg_mat)    # long rails
	for sx in [-1, 1]:
		_visual(Vector3(0.03, 0.1, 0.5), Vector3(sx * 0.82, TOP_Y - 0.11, 0), leg_mat)     # short rails
	var vice := ToolModels.load_model("res://assets/models/bench_vice_01/bench_vice_01.gltf",
		Vector3(0, 0, 0), Vector3(1, 1, 1), Vector3(-0.62, TOP_Y + 0.03, 0.2))
	if vice != null:
		add_child(vice)

# visual + collision
func _part(size: Vector3, pos: Vector3, mat: Material) -> void:
	_visual(size, pos, mat)
	ToolModels.collider_box(self, size, pos)

func _visual(size: Vector3, pos: Vector3, mat: Material) -> void:
	ToolModels.box(self, size, pos, mat)
