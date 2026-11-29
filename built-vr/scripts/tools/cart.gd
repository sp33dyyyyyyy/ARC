class_name Cart
extends Grabbable
## A wheeled cart for carrying loads: a workshop tool cart or a hand truck (Poly Haven models). Grab it and pull: it stays
## on the ground and rolls after your hand however heavy the load on it is (the load does not count against your hand).
## Let go and it rolls to a stop, with a low-friction base so the load stays where it is.

const KINDS := {
	"tool_cart": {"model": "res://assets/models/tool_cart/tool_cart.gltf", "mass": 22.0},
	"hand_truck": {"model": "res://assets/models/hand_truck/hand_truck.gltf", "mass": 14.0},
}

var kind := ""
var _rest_y := 0.0

func setup(id: String) -> void:
	kind = id
	mass = float(KINDS[id]["mass"])
	smooth_hold = true
	linear_damp = 0.6          # wheels: it coasts to a stop
	angular_damp = 2.0
	impact_kind = &"metal"
	var pm := PhysicsMaterial.new()
	pm.friction = 0.12
	physics_material_override = pm
	var model := ToolModels.load_model(KINDS[id]["model"], Vector3.ZERO, Vector3.ONE, Vector3.ZERO)
	if model != null:
		add_child(model)
	if id == "tool_cart":
		ToolModels.collider_box(self, Vector3(1.25, 0.04, 0.74), Vector3(-0.02, 0.86, 0))       # top tray
		ToolModels.collider_box(self, Vector3(1.25, 0.04, 0.74), Vector3(-0.02, 0.24, 0))       # lower tray
		for sx in [-1, 1]:
			ToolModels.collider_box(self, Vector3(0.04, 0.07, 0.74), Vector3(-0.02 + sx * 0.62, 0.93, 0))   # end rims
		ToolModels.collider_box(self, Vector3(1.25, 0.07, 0.03), Vector3(-0.02, 0.93, -0.37))    # back rim
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				ToolModels.collider_box(self, Vector3(0.04, 0.84, 0.04), Vector3(-0.02 + sx * 0.6, 0.44, sz * 0.34))   # posts
		for sx in [-1, 1]:
			ToolModels.collider_box(self, Vector3(0.08, 0.1, 0.5), Vector3(-0.02 + sx * 0.6, 0.06, 0))              # wheel blocks
	else:
		ToolModels.collider_box(self, Vector3(0.5, 0.02, 0.3), Vector3(0, 0.06, 0.2))           # toe plate
		ToolModels.collider_box(self, Vector3(0.5, 1.1, 0.03), Vector3(0, 0.62, -0.03))         # back frame
		ToolModels.collider_box(self, Vector3(0.1, 0.2, 0.2), Vector3(0, 0.1, -0.15))
	add_to_group("carts")

func grab(hand: Node3D) -> void:
	_rest_y = global_position.y
	super.grab(hand)

# the cart stays on the ground, upright, and rolls toward the hand
func _adjust_target(pos: Vector3, basis: Basis, _dt: float) -> Array:
	var fwd := -basis.z
	fwd.y = 0.0
	if fwd.length() < 0.1:
		fwd = -global_basis.z
		fwd.y = 0.0
	var b := Basis.looking_at(fwd.normalized(), Vector3.UP)
	return [Vector3(pos.x, _rest_y, pos.z), b]
