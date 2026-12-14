class_name TransitGate
extends StaticBody3D
## A lit archway that carries the player between Concrete Works and Harbour Street.
## Interact to travel. Both ends hold a destination point.

var label_text := "Travel"
var dest := Vector3.ZERO
var dest_yaw := 0.0

static func create(text: String, to: Vector3, yaw_deg: float, gate_yaw_deg: float = 0.0) -> TransitGate:
	var g := TransitGate.new()
	g.label_text = text
	g.dest = to
	g.dest_yaw = deg_to_rad(yaw_deg)
	g.rotation_degrees = Vector3(0, gate_yaw_deg, 0)
	g.collision_layer = Layers.WORLD
	g.collision_mask = 0
	g.add_to_group("map_fixture")
	var steel := Mats.paint(Color(0.16, 0.17, 0.19), 0.5, 0.8)
	var glow := Mats.emissive(Color(0.25, 0.75, 1.0), 2.2)
	for sx in [-1.0, 1.0]:
		g._part(Vector3(0.35, 3.4, 0.35), Vector3(sx * 1.6, 1.7, 0), steel)
	g._part(Vector3(3.6, 0.4, 0.4), Vector3(0, 3.5, 0), steel)
	g._part(Vector3(2.9, 0.12, 0.12), Vector3(0, 3.2, 0.0), glow, false)
	g._part(Vector3(0.08, 3.0, 0.08), Vector3(-1.38, 1.6, 0.0), glow, false)
	g._part(Vector3(0.08, 3.0, 0.08), Vector3(1.38, 1.6, 0.0), glow, false)
	# a thin collision plate in the doorway so the aim ray can hit the gate and show the prompt
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.9, 3.0, 0.1)
	cs.shape = bs
	cs.position = Vector3(0, 1.5, 0)
	g.add_child(cs)
	return g

func _part(size: Vector3, pos: Vector3, mat: Material, collide: bool = true) -> void:
	MeshKit.add(self, MeshKit.box(size), mat, pos)
	if collide:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = pos
		add_child(cs)

func interact_label() -> String:
	return label_text

func interact() -> String:
	var pl := Game.player
	if pl == null:
		return ""
	pl.global_position = dest
	if "velocity" in pl:
		pl.velocity = Vector3.ZERO
	pl.rotation.y = dest_yaw
	Sfx.play2d("ui_click", -6.0, 0.7)
	return label_text
