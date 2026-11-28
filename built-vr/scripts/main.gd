extends Node3D
## Entry scene. Task 2 (hello-XR): minimal rig + floor to prove the Quest pipeline.

func _ready() -> void:
	var xr_ok := XRBootstrap.try_start(XRServer.find_interface("OpenXR"))
	print("BUILT VR starting. XR active: ", xr_ok)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.sky_material = ProceduralSkyMaterial.new()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	add_child(sun)

	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.45, 0.2)
	mesh.material_override = mat
	ground.add_child(mesh)
	add_child(ground)

	var origin := XROrigin3D.new()
	var cam := XRCamera3D.new()
	cam.position.y = 1.6
	origin.add_child(cam)
	for side in ["left_hand", "right_hand"]:
		var c := XRController3D.new()
		c.tracker = side
		origin.add_child(c)
	add_child(origin)
