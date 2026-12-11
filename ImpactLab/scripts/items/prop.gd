class_name Prop
extends RigidBody3D
## Dynamic physics prop with surface type, impact sounds, damage to NPCs and breaking.

var item_id := ""
var surface := "concrete"
var break_force := 0.0
var hp := 100.0
var broken := false
var _last_vel := Vector3.ZERO
var _impact_cd := 0.0
var _size := Vector3.ONE

static func create(id: String) -> Prop:
	var p := Prop.new()
	p.item_id = id
	p.name = id
	var def := ItemDB.get_def(id)
	p.mass = float(def.get("mass", 10.0))
	p.surface = str(def.get("surface", "concrete"))
	p.break_force = float(def.get("break_force", 0.0))
	p.hp = 60.0 if p.break_force > 0.0 else 1000.0
	p.collision_layer = Layers.PROP
	p.collision_mask = Layers.WORLD_ALL | Layers.PLAYER | Layers.NPC | Layers.PROP | Layers.RAGDOLL | Layers.DEBRIS
	p.contact_monitor = true
	p.max_contacts_reported = 4
	p.continuous_cd = true
	p.can_sleep = true
	var pm := PhysicsMaterial.new()
	match p.surface:
		"metal": pm.friction = 0.45; pm.bounce = 0.08
		"wood": pm.friction = 0.7; pm.bounce = 0.05
		"glass": pm.friction = 0.35; pm.bounce = 0.02
		"plastic": pm.friction = 0.8; pm.bounce = 0.75
		_: pm.friction = 0.85; pm.bounce = 0.02
	p.physics_material_override = pm
	p.add_to_group("spawnable")
	p.add_to_group("sim_body")
	p.add_to_group("prop")
	p._build(id)
	p.body_entered.connect(p._on_body_entered)
	return p

func _shape(s: Shape3D, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = s
	cs.position = pos
	cs.rotation_degrees = rot_deg
	add_child(cs)

func _boxs(size: Vector3, pos: Vector3 = Vector3.ZERO) -> void:
	var b := BoxShape3D.new()
	b.size = size
	_shape(b, pos)

func _build(id: String) -> void:
	var vis: Node3D
	match id:
		"crate":
			_size = Vector3(0.8, 0.8, 0.8)
			vis = Models.crate(_size); _boxs(_size)
		"crate_small":
			_size = Vector3(0.5, 0.42, 0.5)
			vis = Models.crate(_size); _boxs(_size)
		"barrel":
			_size = Vector3(0.6, 0.88, 0.6)
			var colors := [Color(0.1, 0.25, 0.55), Color(0.6, 0.1, 0.08), Color(0.12, 0.35, 0.15), Color(0.25, 0.25, 0.27)]
			vis = Models.barrel(colors[randi() % colors.size()])
			var c := CylinderShape3D.new(); c.radius = 0.3; c.height = 0.88; _shape(c)
		"chair":
			_size = Vector3(0.44, 0.9, 0.44)
			vis = Models.chair()
			_boxs(Vector3(0.44, 0.06, 0.42))
			_boxs(Vector3(0.42, 0.36, 0.05), Vector3(0, 0.3, 0.2))
			_boxs(Vector3(0.42, 0.44, 0.4), Vector3(0, -0.24, 0))
		"table":
			_size = Vector3(1.4, 0.78, 0.8)
			vis = Models.table()
			_boxs(Vector3(1.4, 0.1, 0.8), Vector3(0, 0.34, 0))
			for sx in [-0.64, 0.64]:
				for sz in [-0.34, 0.34]:
					_boxs(Vector3(0.06, 0.7, 0.06), Vector3(sx, -0.04, sz))
		"glass_pane":
			_size = Vector3(1.2, 1.7, 0.4)
			vis = Models.glass_pane()
			_boxs(Vector3(1.24, 1.64, 0.05))
			_boxs(Vector3(0.6, 0.06, 0.4), Vector3(0, -0.85, 0))
		"cinder":
			_size = Vector3(0.39, 0.19, 0.19)
			vis = Models.cinder(); _boxs(_size)
		"ball":
			_size = Vector3(0.3, 0.3, 0.3)
			vis = Models.ball()
			var sp := SphereShape3D.new(); sp.radius = 0.15; _shape(sp)
		"plank":
			_size = Vector3(0.25, 0.04, 2.0)
			vis = Models.plank(); _boxs(_size)
		_:
			_size = Vector3(0.5, 0.5, 0.5)
			vis = Node3D.new()
			MeshKit.add(vis, MeshKit.box(_size), Mats.m("concrete_wall"))
			_boxs(_size)
	vis.name = "Visual"
	add_child(vis)
	set_meta("surface", surface)

func half_height() -> float:
	return _size.y * 0.5

func _physics_process(delta: float) -> void:
	if freeze:
		_last_vel = Vector3.ZERO
		return
	_impact_cd -= delta
	var dv := (_last_vel - linear_velocity).length()
	if dv > 2.2 and _impact_cd <= 0.0:
		_impact_cd = 0.08
		Sfx.impact(surface, global_position, dv)
		if break_force > 0.0 and dv * mass > break_force:
			shatter(_last_vel)
			return
		if dv > 6.0 and Game.fx:
			Game.fx.dust(global_position - Vector3(0, half_height(), 0), 0.6)
	_last_vel = linear_velocity

func _on_body_entered(body: Node) -> void:
	var speed := _last_vel.length()
	if speed < 3.5:
		return
	var energy := 0.5 * mass * speed * speed
	if body.has_method("prop_hit"):
		body.prop_hit(self, _last_vel, energy)
	elif body is RagdollPart:
		(body as RagdollPart).external_hit(_last_vel, energy, global_position)

## Called by weapons.
func apply_hit(point: Vector3, dir: Vector3, impulse: float, damage: float, kind: String = "bullet") -> void:
	if freeze and not has_meta("fz"):
		return
	sleeping = false
	apply_impulse(dir.normalized() * impulse, point - global_position)
	Sfx.impact(surface, point, 6.0 + impulse * 0.3)
	if break_force > 0.0:
		hp -= damage * (1.6 if kind == "blunt" else 1.0)
		if surface == "glass" or hp <= 0.0:
			shatter(dir * 4.0)

func shatter(vel: Vector3) -> void:
	if broken:
		return
	broken = true
	if surface == "glass":
		Debris.glass_shards(global_transform, Vector3(1.2, 1.6, 0.01), vel)
		Sfx.play3d("glass_break", global_position, 2.0)
		Debris.planks(global_transform.translated_local(Vector3(0, -0.85, 0)), Vector3(0.6, 0.06, 0.4), vel, 1, Mats.paint(Color(0.7, 0.72, 0.75), 0.35, 0.9))
	else:
		Debris.planks(global_transform, _size, vel, 7, Mats.m("wood_light"))
		Sfx.play3d("crate_break", global_position, 0.0)
		if Game.fx:
			Game.fx.dust(global_position, 1.0)
	Game.emit_noise(global_position, 15.0, "crash", self)
	if Game.selected == self:
		Game.selected = null
	queue_free()
