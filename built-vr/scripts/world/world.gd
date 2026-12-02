class_name World
extends Node3D
## The single flat sandbox plot: grass ground, sky, adjustable sun.

const GROUND_SIZE := 200.0

var sun: DirectionalLight3D
var environment: Environment
var sky_material: ProceduralSkyMaterial

func _ready() -> void:
	_build_environment()
	_build_sun()
	_build_ground()
	set_time_of_day(float(Settings.get_value("time_of_day")))

func set_time_of_day(hour: float) -> void:
	sun.rotation_degrees = WorldClock.sun_rotation_deg(hour)
	var e := WorldClock.light_energy(hour)
	sun.light_energy = e
	environment.ambient_light_energy = lerpf(0.15, 1.0, e)
	environment.background_energy_multiplier = lerpf(0.05, 1.0, e)

func _build_environment() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.25, 0.45, 0.8)
	sky_material.sky_horizon_color = Color(0.7, 0.8, 0.9)
	sky_material.ground_horizon_color = Color(0.45, 0.5, 0.4)
	sky_material.ground_bottom_color = Color(0.2, 0.3, 0.15)
	environment.sky = Sky.new()
	environment.sky.sky_material = sky_material
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = environment
	add_child(we)

func _build_sun() -> void:
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)

func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.collision_layer = 5   # layer 1 (objects collide) + layer 3 (tools collide)
	var ground_mat := PhysicsMaterial.new()
	ground_mat.friction = 0.9
	ground_mat.bounce = PhysicsMats.GROUND_BOUNCE
	body.physics_material_override = ground_mat
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(GROUND_SIZE, 1.0, GROUND_SIZE)
	col.shape = box
	col.position.y = -0.5
	body.add_child(col)

	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(0.16, 0.30, 0.09), Color(0.34, 0.50, 0.17)])
	tex.color_ramp = ramp
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.uv1_scale = Vector3(60, 60, 1)
	mat.roughness = 0.95
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(GROUND_SIZE, GROUND_SIZE)
	mesh.mesh = plane
	mesh.material_override = mat
	body.add_child(mesh)
	add_child(body)
