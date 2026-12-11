class_name AmbientDust
extends CPUParticles3D
## Subtle floating dust motes that follow the player (indoors they catch the lamp light).
## Amount follows the particle quality; off in the low preset or when "Ambient dust" is disabled.

func _ready() -> void:
	name = "AmbientDust"
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emission_box_extents = Vector3(9, 3.5, 9)
	lifetime = 9.0
	direction = Vector3(0.2, 0.1, 0.1)
	spread = 180.0
	initial_velocity_min = 0.02
	initial_velocity_max = 0.12
	gravity = Vector3(0.0, -0.01, 0.0)
	scale_amount_min = 0.5
	scale_amount_max = 1.1
	local_coords = false
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.add_point(0.2, Color(0.9, 0.9, 0.88, 0.32))
	g.add_point(0.8, Color(0.9, 0.9, 0.88, 0.32))
	g.set_color(1, Color(1, 1, 1, 0.0))
	color_ramp = g
	var qm := QuadMesh.new()
	qm.size = Vector2(0.025, 0.025)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = m
	mesh = qm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.changed.connect(_apply)
	_apply()

func _apply() -> void:
	var on := bool(Settings.g("ambient_particles", true)) and not bool(Settings.g("battery_saver", false))
	var q := int(Settings.g("particles", 1))
	emitting = on
	amount = [24, 60, 110][clampi(q, 0, 2)]
	visible = on

func _process(_delta: float) -> void:
	var pl := Game.player
	if pl:
		global_position = pl.global_position + Vector3(0, 1.8, 0)
