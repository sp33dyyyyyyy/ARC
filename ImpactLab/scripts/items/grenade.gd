class_name Grenade
extends RigidBody3D
## A thrown grenade. "frag" explodes after its fuse (see Explosion); "smoke" pops after a
## short fuse and pours out a cosmetic smoke cloud for a while (it does not block NPC sight).

const FRAG_FUSE := 3.0
const SMOKE_FUSE := 1.4
const SMOKE_TIME := 22.0

var grenade_kind := "frag"
var fuse := FRAG_FUSE
var radius := 7.0
var detonated := false
var smoke_left := 0.0
var _smoke: CPUParticles3D
var _bounce_cd := 0.0

static func create(kind_: String) -> Grenade:
	var g := Grenade.new()
	g.grenade_kind = kind_
	g.fuse = SMOKE_FUSE if kind_ == "smoke" else FRAG_FUSE
	g.name = "%s_grenade" % kind_
	g.mass = 0.45
	g.collision_layer = Layers.DEBRIS
	g.collision_mask = Layers.WORLD_ALL | Layers.PROP | Layers.NPC | Layers.RAGDOLL
	g.contact_monitor = true
	g.max_contacts_reported = 3
	g.continuous_cd = true
	g.can_sleep = false
	var pm := PhysicsMaterial.new()
	pm.friction = 0.7
	pm.bounce = 0.3
	g.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.045
	cs.shape = sh
	g.add_child(cs)
	var model := Models.grenade_body(kind_)
	model.name = "model"
	g.add_child(model)
	return g

func _ready() -> void:
	body_entered.connect(_on_body)
	Sfx.play3d("grenade_pin", global_position, -4.0)

func _on_body(_b: Node) -> void:
	if _bounce_cd > 0.0 or detonated:
		return
	if linear_velocity.length() > 1.5:
		_bounce_cd = 0.15
		Sfx.impact("metal", global_position, 3.0)

func _physics_process(delta: float) -> void:
	_bounce_cd = maxf(0.0, _bounce_cd - delta)
	if detonated:
		if grenade_kind == "smoke":
			smoke_left -= delta
			if smoke_left <= 0.0:
				if _smoke and is_instance_valid(_smoke):
					_smoke.emitting = false
				if smoke_left < -6.0:
					queue_free()
		return
	fuse -= delta
	if fuse <= 0.0:
		detonate()

func detonate() -> void:
	if detonated:
		return
	detonated = true
	if grenade_kind == "smoke":
		smoke_left = SMOKE_TIME
		freeze = true
		Sfx.play3d("smoke_hiss", global_position, 0.0)
		_start_smoke()
		var model := get_node_or_null("model") as Node3D
		if model:
			model.visible = false
		Game.emit_noise(global_position, 12.0, "crash", null)
	else:
		Explosion.detonate(global_position, radius)
		queue_free()

func _start_smoke() -> void:
	_smoke = CPUParticles3D.new()
	_smoke.amount = 70
	_smoke.lifetime = 7.0
	_smoke.direction = Vector3.UP
	_smoke.spread = 70.0
	_smoke.initial_velocity_min = 0.6
	_smoke.initial_velocity_max = 2.2
	_smoke.gravity = Vector3(0, 0.25, 0)
	_smoke.damping_min = 0.4
	_smoke.damping_max = 0.9
	_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_smoke.emission_sphere_radius = 0.3
	var sm := SphereMesh.new()
	sm.radius = 0.6
	sm.height = 1.2
	sm.radial_segments = 8
	sm.rings = 4
	_smoke.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.74, 0.76, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	_smoke.material_override = m
	_smoke.scale_amount_min = 1.2
	_smoke.scale_amount_max = 2.6
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(1, 1.6))
	_smoke.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(0.8, 0.82, 0.84, 0.0))
	grad.set_color(1, Color(0.6, 0.62, 0.64, 0.0))
	grad.add_point(0.15, Color(0.75, 0.77, 0.79, 0.6))
	grad.add_point(0.7, Color(0.68, 0.7, 0.72, 0.4))
	_smoke.color_ramp = grad
	add_child(_smoke)
	_smoke.emitting = true
