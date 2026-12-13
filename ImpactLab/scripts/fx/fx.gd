class_name Fx
extends Node3D
## Pooled particle effects: muzzle flashes, sparks, dust, removal puffs and shell casings.

var _sparks: Array[CPUParticles3D] = []
var _dust: Array[CPUParticles3D] = []
var _si := 0
var _di := 0
var _flash_light: OmniLight3D
var _flash_quad: MeshInstance3D
var _flash_t := 0.0
var _casings: Array[RigidBody3D] = []
var _ci := 0

func _ready() -> void:
	name = "Fx"
	for i in 6:
		_sparks.append(_make_sparks())
		_dust.append(_make_dust())
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.75, 0.4)
	_flash_light.omni_range = 6.0
	_flash_light.light_energy = 0.0
	add_child(_flash_light)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.22, 0.22)
	_flash_quad = MeshInstance3D.new()
	_flash_quad.mesh = qm
	_flash_quad.material_override = Mats.m("flash")
	_flash_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_quad.visible = false
	add_child(_flash_quad)
	for i in 14:
		var c := RigidBody3D.new()
		c.mass = 0.02
		c.collision_layer = Layers.DEBRIS
		c.collision_mask = Layers.WORLD_ALL | Layers.PROP
		c.continuous_cd = true
		c.set_meta("surface", "metal")
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.0045
		cyl.height = 0.019
		cs.shape = cyl
		c.add_child(cs)
		MeshKit.add(c, MeshKit.cyl(0.0045, 0.0045, 0.019, 8), Mats.paint(Color(0.75, 0.55, 0.2), 0.3, 0.95))
		c.freeze = true
		c.visible = false
		c.contact_monitor = true
		c.max_contacts_reported = 1
		c.body_entered.connect(_on_casing_hit.bind(c))
		add_child(c)
		_casings.append(c)

func _on_casing_hit(_body: Node, c: RigidBody3D) -> void:
	if c.linear_velocity.length() > 1.0:
		Sfx.play3d("casing", c.global_position, -16.0)

func _make_sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 14
	p.lifetime = 0.35
	p.explosiveness = 0.95
	p.direction = Vector3(0, 0, 1)
	p.spread = 40.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var m := MeshKit.box(Vector3(0.006, 0.006, 0.04))
	m.material = Mats.m("spark")
	p.mesh = m
	p.particle_flag_align_y = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

func _make_dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 10
	p.lifetime = 0.9
	p.explosiveness = 0.9
	p.direction = Vector3(0, 1, 0)
	p.spread = 60.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.2
	p.gravity = Vector3(0, 0.2, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 1.4))
	p.scale_amount_curve = curve
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.55))
	g.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = g
	var qm := QuadMesh.new()
	qm.size = Vector2(0.25, 0.25)
	var mat := Mats.m("dust").duplicate() as StandardMaterial3D
	mat.vertex_color_use_as_albedo = true
	qm.material = mat
	p.mesh = qm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

func _process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= Game.real_delta(delta)
		if _flash_t <= 0.0:
			_flash_light.light_energy = 0.0
			_flash_quad.visible = false

func muzzle_flash(pos: Vector3, dir: Vector3, scale_f: float = 1.0) -> void:
	var reduce: bool = Settings.g("reduce_flashes", false)
	_flash_light.global_position = pos + dir * 0.05
	_flash_light.light_energy = (0.6 if reduce else 2.5) * scale_f
	_flash_t = 0.05
	if not reduce:
		_flash_quad.global_position = pos + dir * 0.06
		_flash_quad.rotation = Vector3(0, 0, randf() * TAU)
		_flash_quad.scale = Vector3.ONE * scale_f
		_flash_quad.visible = true

func sparks(pos: Vector3, normal: Vector3) -> void:
	var p := _sparks[_si]
	_si = (_si + 1) % _sparks.size()
	p.global_position = pos
	var n := normal.normalized()
	if absf(n.dot(Vector3.UP)) > 0.99:
		p.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0 * signf(n.y)), pos)
	else:
		p.look_at_from_position(pos, pos - n, Vector3.UP)
	p.restart()
	p.emitting = true

func dust(pos: Vector3, scale_f: float = 1.0) -> void:
	var p := _dust[_di]
	_di = (_di + 1) % _dust.size()
	p.global_position = pos
	p.scale = Vector3.ONE * scale_f
	p.restart()
	p.emitting = true

func puff(pos: Vector3) -> void:
	dust(pos, 2.0)

func eject_casing(pos: Vector3, right: Vector3, up: Vector3) -> void:
	var c := _casings[_ci]
	_ci = (_ci + 1) % _casings.size()
	c.freeze = false
	c.visible = true
	c.global_position = pos
	c.rotation = Vector3(randf() * PI, randf() * PI, 0)
	c.linear_velocity = right * randf_range(1.5, 2.5) + up * randf_range(1.0, 2.0)
	c.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))

func clear() -> void:
	for c in _casings:
		c.freeze = true
		c.visible = false
