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
	var def := ItemDB.get_def(id)
	var p: Prop
	if def.has("device"):
		p = (load("res://scripts/medical/med_prop.gd") as GDScript).new() as Prop
	else:
		p = Prop.new()
	p.item_id = id
	p.name = id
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

## Object-space triplanar PBR material so the texture does not stretch on resized boxes.
static func tri_material(pbr_name: String) -> BaseMaterial3D:
	var key := "prop_tri_" + pbr_name
	if Mats._cache.has(key):
		return Mats._cache[key]
	var mat := Mats.pbr(pbr_name, false).duplicate() as BaseMaterial3D
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE / Mats.meters_per_tile(pbr_name)
	Mats._cache[key] = mat
	return mat

## Builds shapes and visuals from the item definition ("box" / "cyl" + "pbr" or "visual").
func _build_data(def: Dictionary) -> Node3D:
	var vis := Node3D.new()
	var model_id: String = str(def.get("visual", ""))
	if def.has("sphere"):
		var sr: float = def["sphere"]
		_size = Vector3.ONE * sr * 2.0
		var sp := SphereShape3D.new()
		sp.radius = sr
		_shape(sp)
	elif def.has("box"):
		_size = def["box"]
		_boxs(_size)
	elif def.has("cyl"):
		var cd: Array = def["cyl"]
		_size = Vector3(cd[0] * 2.0, cd[1], cd[0] * 2.0)
		var c := CylinderShape3D.new()
		c.radius = cd[0]
		c.height = cd[1]
		_shape(c)
	var m: Node3D = ModelLib.make(model_id, _size, Vector3(0.5, 0.5, 0.5)) if model_id != "" and ModelLib.exists(model_id) else null
	if def.has("proc"):
		vis.add_child(PropModels.build(str(def["proc"]), _size))
	elif m:
		vis.add_child(m)
	elif def.has("cyl"):
		MeshKit.add(vis, MeshKit.cyl(_size.x * 0.5, _size.x * 0.5, _size.y), tri_material(str(def.get("pbr", "rust_metal"))))
	else:
		MeshKit.add(vis, MeshKit.box(_size), tri_material(str(def.get("pbr", "wall_board"))))
	if def.get("light", false):
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.95, 0.85)
		l.omni_range = 9.0
		l.light_energy = 1.6
		l.shadow_enabled = false
		l.position = Vector3(0, _size.y * 0.35, 0.1)
		vis.add_child(l)
	return vis

func _build(id: String) -> void:
	var vis: Node3D
	var def := ItemDB.get_def(id)
	if def.has("box") or def.has("cyl") or def.has("sphere"):
		vis = _build_data(def)
		vis.name = "Visual"
		add_child(vis)
		set_meta("surface", surface)
		return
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
			if ModelLib.exists("barrel_03") and randf() < 0.6:
				var bm: Node3D = ModelLib.make("barrel_03", _size)
				if bm:
					vis.free()  # the procedural stand-in was never in the tree; drop it instead of orphaning it
					vis = Node3D.new()
					vis.add_child(bm)
			var c := CylinderShape3D.new(); c.radius = 0.3; c.height = 0.88; _shape(c)
		"chair":
			_size = Vector3(0.44, 0.9, 0.44)
			vis = Models.chair()
			if ModelLib.exists("painted_wooden_chair_01"):
				var cm: Node3D = ModelLib.make("painted_wooden_chair_01", _size)
				if cm:
					vis.free()  # the procedural stand-in was never in the tree; drop it instead of orphaning it
					vis = Node3D.new()
					vis.add_child(cm)
			_boxs(Vector3(0.44, 0.06, 0.42))
			_boxs(Vector3(0.42, 0.36, 0.05), Vector3(0, 0.3, 0.2))
			_boxs(Vector3(0.42, 0.44, 0.4), Vector3(0, -0.24, 0))
		"table":
			_size = Vector3(1.4, 0.78, 0.8)
			vis = Models.table()
			if ModelLib.exists("painted_wooden_table"):
				var tm: Node3D = ModelLib.make("painted_wooden_table", _size)
				if tm:
					vis.free()  # the procedural stand-in was never in the tree; drop it instead of orphaning it
					vis = Node3D.new()
					vis.add_child(tm)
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
	if freeze or sleeping:
		# nothing to detect while asleep or frozen (many hospital props sit still all session)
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
