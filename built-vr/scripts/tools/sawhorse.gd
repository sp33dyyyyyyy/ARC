class_name Sawhorse
extends Grabbable
## Trestle, 750 mm high on four splayed legs. Visual: the 'Wood Stand' model from the CC0 Low Poly Construction pack (assets/models/low_poly_construction). Origin on the floor.

const HEIGHT := 0.75
const SPLAY_DEG := 14.0

const MODEL := "res://assets/models/low_poly_construction/wood_stand.glb"
const MODEL_HEIGHT := 1.428        # the model's own height, scaled to HEIGHT
const MODEL_FLOOR := -0.780        # the model's lowest point (it is centred on its middle)

func _init() -> void:
	super._init()
	mass = 9.0
	smooth_hold = true
	linear_damp = 0.08
	angular_damp = 0.8
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	physics_material_override = pm
	var s := HEIGHT / MODEL_HEIGHT
	var model := ToolModels.load_model(MODEL, Vector3.ZERO, Vector3.ONE * s, Vector3(0, -MODEL_FLOOR * s, 0))
	if model == null:
		_primitive_visual()
		return
	add_child(model)
	_colliders_from(model)

# Top beam as one box, each leg as its own convex hull (a single hull would fill the space between the legs).
func _colliders_from(model: Node3D) -> void:
	var legs := {}
	var top_lo := HEIGHT
	var top_pts := PackedVector3Array()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D()
		var n: Node = mi
		while n != model and n != null:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		for v in (mi as MeshInstance3D).mesh.get_faces():
			var p: Vector3 = xf * v
			if p.y > HEIGHT - 0.1:
				top_pts.append(p)
				top_lo = minf(top_lo, p.y)
			else:
				var key := Vector2i(1 if p.x > 0.0 else -1, 1 if p.z > 0.0 else -1)
				if not legs.has(key):
					legs[key] = PackedVector3Array()
				legs[key].append(p)
	var top_box := AABB(top_pts[0], Vector3.ZERO)
	for p in top_pts:
		top_box = top_box.expand(p)
	ToolModels.collider_box(self, top_box.size, top_box.get_center())
	for key in legs:
		var cs := CollisionShape3D.new()
		var shape := ConvexPolygonShape3D.new()
		shape.points = legs[key]
		cs.shape = shape
		add_child(cs)

func _primitive_visual() -> void:
	var wood := TimberFactory._wood_material("c16")
	var top := ToolModels.box(self, Vector3(0.9, 0.09, 0.09), Vector3(0, HEIGHT - 0.045, 0), wood)
	ToolModels.collider_box(self, Vector3(0.9, 0.09, 0.09), top.position)
	var leg_len := (HEIGHT - 0.09) / cos(deg_to_rad(SPLAY_DEG))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var leg := Node3D.new()
			leg.position = Vector3(sx * 0.36, (HEIGHT - 0.09) * 0.5, sz * 0.12)
			leg.rotation_degrees = Vector3(-sz * SPLAY_DEG, 0, 0)
			add_child(leg)
			ToolModels.box(leg, Vector3(0.06, leg_len, 0.045), Vector3.ZERO, wood)
			var cs := ToolModels.collider_box(self, Vector3(0.06, leg_len, 0.045), leg.position)
			cs.rotation = leg.rotation
	ToolModels.box(self, Vector3(0.72, 0.04, 0.02), Vector3(0, 0.3, 0), wood)   # cross brace
