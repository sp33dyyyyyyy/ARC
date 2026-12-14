class_name ArmsModels
extends RefCounted
## Procedural models for the extra guns, melee weapons and the flashlight.
## Same convention as Models: real-world scale in metres, grip at the origin,
## barrel/blade pointing down -Z. Guns carry a "muzzle" marker, melee weapons a "tip"
## marker. Moving parts use the node names the viewmodel animates: "slide" (kicks back
## along +Z on fire, base position zero) and, for pistols only, "mag".

static func _m(parent: Node3D, name: String, pos: Vector3) -> Marker3D:
	var mk := Marker3D.new()
	mk.name = name
	mk.position = pos
	parent.add_child(mk)
	return mk

static func _b(p: Node3D, size: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return MeshKit.add(p, MeshKit.box(size), mat, pos, rot)

## Cylinder lying along the Z axis.
static func _z(p: Node3D, r: float, len_: float, mat: Material, pos: Vector3, seg: int = 14) -> MeshInstance3D:
	return MeshKit.add(p, MeshKit.cyl(r, r, len_, seg), mat, pos, Vector3(90, 0, 0))

static func _grip(root: Node3D, mat: Material, tilt: float = -16.0, w: float = 0.03, h: float = 0.1) -> void:
	_b(root, Vector3(w, h, 0.045), mat, Vector3(0, -h * 0.45, 0.014), Vector3(tilt, 0, 0))
	_b(root, Vector3(0.009, 0.006, 0.05), Mats.m("gunmetal"), Vector3(0, -0.03, -0.045))
	_b(root, Vector3(0.008, 0.032, 0.006), Mats.m("gunmetal"), Vector3(0, -0.014, -0.066), Vector3(-10, 0, 0))

# ------------------------------------------------------------------ guns

static func revolver() -> Node3D:
	var root := Node3D.new()
	root.name = "revolver"
	var gm := Mats.m("gunmetal")
	var steel := Mats.m("steel")
	var wood := Mats.m("wood_bat")
	_b(root, Vector3(0.032, 0.105, 0.048), wood, Vector3(0, -0.046, 0.016), Vector3(-18, 0, 0))
	_b(root, Vector3(0.027, 0.052, 0.1), gm, Vector3(0, 0.026, -0.03))
	# cylinder with chamber holes
	var drum := _z(root, 0.0215, 0.05, steel, Vector3(0, 0.038, -0.05), 18)
	for i in 6:
		var a := TAU * i / 6.0
		_z(drum, 0.0058, 0.052, Mats.m("eye_dark"), Vector3(cos(a) * 0.0135, 0.0, sin(a) * 0.0135), 8).rotation_degrees = Vector3.ZERO
	_z(root, 0.0095, 0.13, gm, Vector3(0, 0.046, -0.15))
	_z(root, 0.0042, 0.11, steel, Vector3(0, 0.024, -0.14), 8)
	_b(root, Vector3(0.006, 0.012, 0.006), steel, Vector3(0, 0.06, -0.208))
	_b(root, Vector3(0.008, 0.012, 0.012), gm, Vector3(0, 0.062, 0.016))
	var hammer := Node3D.new(); hammer.name = "hammer"; root.add_child(hammer)
	_b(hammer, Vector3(0.007, 0.02, 0.01), steel, Vector3(0, 0.066, 0.032), Vector3(30, 0, 0))
	_b(root, Vector3(0.008, 0.005, 0.05), gm, Vector3(0, -0.026, -0.03))
	_b(root, Vector3(0.006, 0.02, 0.006), steel, Vector3(0, -0.012, -0.012), Vector3(10, 0, 0))
	_m(root, "muzzle", Vector3(0, 0.046, -0.218))
	_m(root, "eject", Vector3(0.02, 0.04, -0.04))
	return root

static func smg() -> Node3D:
	var root := Node3D.new()
	root.name = "smg"
	var poly := Mats.m("polymer")
	var gm := Mats.m("gunmetal")
	var steel := Mats.m("steel")
	_grip(root, poly, -12.0)
	_b(root, Vector3(0.042, 0.054, 0.23), gm, Vector3(0, 0.03, -0.09))
	_b(root, Vector3(0.03, 0.01, 0.2), poly, Vector3(0, 0.062, -0.09))
	_z(root, 0.0125, 0.1, gm, Vector3(0, 0.032, -0.255))
	for i in 4:
		_b(root, Vector3(0.028, 0.004, 0.006), poly, Vector3(0, 0.032 + 0.0, -0.215 - i * 0.02)).visible = false
	_z(root, 0.007, 0.03, steel, Vector3(0, 0.032, -0.318), 10)
	_b(root, Vector3(0.026, 0.14, 0.032), gm, Vector3(0, -0.095, -0.06), Vector3(4, 0, 0)).name = "clip"
	_b(root, Vector3(0.036, 0.008, 0.044), poly, Vector3(0, -0.165, -0.057))
	var bolt := Node3D.new(); bolt.name = "slide"; root.add_child(bolt)
	_b(bolt, Vector3(0.012, 0.012, 0.03), steel, Vector3(0.024, 0.045, -0.04))
	# folding wire stock
	_b(root, Vector3(0.006, 0.006, 0.16), steel, Vector3(0.016, 0.04, 0.115))
	_b(root, Vector3(0.006, 0.006, 0.16), steel, Vector3(-0.016, 0.04, 0.115))
	_b(root, Vector3(0.04, 0.05, 0.012), poly, Vector3(0, 0.035, 0.2))
	_b(root, Vector3(0.006, 0.014, 0.006), steel, Vector3(0, 0.073, -0.19))
	_b(root, Vector3(0.016, 0.01, 0.01), gm, Vector3(0, 0.07, 0.0))
	_m(root, "muzzle", Vector3(0, 0.032, -0.335))
	_m(root, "eject", Vector3(0.025, 0.05, -0.05))
	return root

static func shotgun() -> Node3D:
	var root := Node3D.new()
	root.name = "shotgun"
	var wood := Mats.m("wood_bat")
	var gm := Mats.m("gunmetal")
	var steel := Mats.m("steel")
	_grip(root, wood, -14.0, 0.032, 0.095)
	_b(root, Vector3(0.042, 0.062, 0.2), gm, Vector3(0, 0.03, -0.05))
	_b(root, Vector3(0.012, 0.004, 0.06), steel, Vector3(0.0215, 0.035, -0.06))
	_z(root, 0.0135, 0.62, gm, Vector3(0, 0.045, -0.42))
	_z(root, 0.012, 0.46, gm, Vector3(0, 0.0, -0.34))
	_b(root, Vector3(0.008, 0.01, 0.52), steel, Vector3(0, 0.0605, -0.4))
	_z(root, 0.0145, 0.012, steel, Vector3(0, 0.0, -0.575))
	_b(root, Vector3(0.006, 0.012, 0.006), steel, Vector3(0, 0.07, -0.715))
	# pump forend
	var pump := Node3D.new(); pump.name = "slide"; root.add_child(pump)
	_b(pump, Vector3(0.046, 0.04, 0.17), wood, Vector3(0, -0.008, -0.34))
	for i in 5:
		_b(pump, Vector3(0.048, 0.004, 0.006), Mats.m("rubber"), Vector3(0, -0.008, -0.285 - i * 0.025))
	# buttstock
	_b(root, Vector3(0.04, 0.085, 0.3), wood, Vector3(0, 0.0, 0.2), Vector3(-6, 0, 0))
	_b(root, Vector3(0.042, 0.1, 0.018), Mats.m("rubber"), Vector3(0, -0.012, 0.35), Vector3(-6, 0, 0))
	_m(root, "muzzle", Vector3(0, 0.045, -0.735))
	_m(root, "eject", Vector3(0.025, 0.04, -0.03))
	return root

static func rifle() -> Node3D:
	var root := Node3D.new()
	root.name = "rifle"
	var poly := Mats.m("polymer")
	var gm := Mats.m("gunmetal")
	var steel := Mats.m("steel")
	_grip(root, poly, -22.0, 0.032, 0.1)
	_b(root, Vector3(0.042, 0.07, 0.3), gm, Vector3(0, 0.035, -0.1))
	_b(root, Vector3(0.026, 0.014, 0.34), gm, Vector3(0, 0.077, -0.12))
	_b(root, Vector3(0.05, 0.052, 0.26), poly, Vector3(0, 0.032, -0.36))
	for i in 4:
		_b(root, Vector3(0.052, 0.006, 0.02), gm, Vector3(0, 0.032, -0.28 - i * 0.06)).scale = Vector3(1, 0.7, 1)
	_z(root, 0.0085, 0.22, steel, Vector3(0, 0.04, -0.58))
	_z(root, 0.0125, 0.06, gm, Vector3(0, 0.04, -0.66))
	_b(root, Vector3(0.006, 0.026, 0.008), steel, Vector3(0, 0.07, -0.56))
	_b(root, Vector3(0.016, 0.02, 0.012), steel, Vector3(0, 0.097, 0.02))
	_b(root, Vector3(0.026, 0.008, 0.01), gm, Vector3(0, 0.067, -0.01))
	var clip := Node3D.new(); clip.name = "clip"; root.add_child(clip)
	_b(clip, Vector3(0.028, 0.14, 0.05), gm, Vector3(0, -0.085, -0.1), Vector3(14, 0, 0))
	_b(clip, Vector3(0.03, 0.01, 0.054), poly, Vector3(0, -0.157, -0.115), Vector3(14, 0, 0))
	var bolt := Node3D.new(); bolt.name = "slide"; root.add_child(bolt)
	_b(bolt, Vector3(0.012, 0.014, 0.034), steel, Vector3(0.025, 0.055, -0.08))
	# collapsible stock
	_b(root, Vector3(0.03, 0.04, 0.12), gm, Vector3(0, 0.035, 0.12))
	_b(root, Vector3(0.04, 0.09, 0.14), poly, Vector3(0, 0.02, 0.24), Vector3(-4, 0, 0))
	_b(root, Vector3(0.042, 0.1, 0.012), Mats.m("rubber"), Vector3(0, 0.018, 0.315), Vector3(-4, 0, 0))
	_m(root, "muzzle", Vector3(0, 0.04, -0.695))
	_m(root, "eject", Vector3(0.025, 0.06, -0.05))
	return root

static func lever() -> Node3D:
	var root := Node3D.new()
	root.name = "lever_rifle"
	var wood := Mats.m("wood_bat")
	var gm := Mats.m("gunmetal")
	var steel := Mats.m("steel")
	_grip(root, wood, -14.0, 0.03, 0.1)
	# receiver and wooden furniture
	_b(root, Vector3(0.04, 0.07, 0.24), steel, Vector3(0, 0.03, -0.06))
	_b(root, Vector3(0.042, 0.06, 0.34), wood, Vector3(0, 0.0, -0.42))
	_b(root, Vector3(0.042, 0.09, 0.3), wood, Vector3(0, 0.005, 0.22), Vector3(-6, 0, 0))
	_b(root, Vector3(0.042, 0.1, 0.016), Mats.m("rubber"), Vector3(0, 0.0, 0.37), Vector3(-6, 0, 0))
	# barrel with tube magazine underneath
	_z(root, 0.0105, 0.62, steel, Vector3(0, 0.042, -0.56))
	_z(root, 0.0085, 0.5, gm, Vector3(0, 0.012, -0.5))
	_b(root, Vector3(0.006, 0.02, 0.008), steel, Vector3(0, 0.063, -0.84))
	_b(root, Vector3(0.016, 0.018, 0.012), steel, Vector3(0, 0.07, 0.04))
	# lever loop under the receiver
	var lever := Node3D.new(); lever.name = "slide"; root.add_child(lever)
	_b(lever, Vector3(0.012, 0.012, 0.13), gm, Vector3(0, -0.058, -0.02))
	_b(lever, Vector3(0.012, 0.05, 0.012), gm, Vector3(0, -0.035, -0.085))
	_b(lever, Vector3(0.012, 0.05, 0.012), gm, Vector3(0, -0.035, 0.045))
	_m(root, "muzzle", Vector3(0, 0.043, -0.87))
	_m(root, "eject", Vector3(0.025, 0.05, -0.04))
	return root

static func sniper() -> Node3D:
	var root := Node3D.new()
	root.name = "sniper"
	var wood := Mats.m("wood_bat")
	var gm := Mats.m("gunmetal")
	var steel := Mats.m("steel")
	_grip(root, wood, -20.0, 0.032, 0.1)
	_b(root, Vector3(0.04, 0.06, 0.26), gm, Vector3(0, 0.032, -0.08))
	# long stock with cheek rest
	_b(root, Vector3(0.042, 0.07, 0.5), wood, Vector3(0, 0.0, -0.3))
	_b(root, Vector3(0.042, 0.095, 0.3), wood, Vector3(0, 0.01, 0.2), Vector3(-5, 0, 0))
	_b(root, Vector3(0.042, 0.1, 0.018), Mats.m("rubber"), Vector3(0, 0.004, 0.36), Vector3(-5, 0, 0))
	_z(root, 0.0105, 0.62, steel, Vector3(0, 0.045, -0.62))
	_z(root, 0.014, 0.05, gm, Vector3(0, 0.045, -0.95))
	# scope
	var scope := _z(root, 0.0155, 0.26, gm, Vector3(0, 0.099, -0.1))
	_z(scope, 0.0215, 0.05, gm, Vector3(0, -0.11, 0.0))
	_z(scope, 0.02, 0.05, gm, Vector3(0, 0.11, 0.0))
	var lens := Mats.paint(Color(0.1, 0.2, 0.45), 0.05, 0.4)
	_z(root, 0.0185, 0.004, lens, Vector3(0, 0.099, -0.232))
	_z(root, 0.0135, 0.004, lens, Vector3(0, 0.099, 0.032))
	_b(root, Vector3(0.014, 0.034, 0.012), gm, Vector3(0, 0.07, -0.05))
	_b(root, Vector3(0.014, 0.034, 0.012), gm, Vector3(0, 0.07, -0.16))
	# bolt with ball handle
	var bolt := Node3D.new(); bolt.name = "slide"; root.add_child(bolt)
	_z(bolt, 0.006, 0.05, steel, Vector3(0, 0.05, 0.02), 8)
	_b(bolt, Vector3(0.05, 0.007, 0.007), steel, Vector3(0.03, 0.05, 0.04))
	MeshKit.add(bolt, MeshKit.sphere(0.0135, 10, 6), Mats.m("polymer"), Vector3(0.058, 0.05, 0.04))
	# bipod, folded
	_z(root, 0.004, 0.14, steel, Vector3(0.02, -0.025, -0.65), 6)
	_z(root, 0.004, 0.14, steel, Vector3(-0.02, -0.025, -0.65), 6)
	_m(root, "muzzle", Vector3(0, 0.045, -0.98))
	_m(root, "eject", Vector3(0.025, 0.055, -0.03))
	return root

# ------------------------------------------------------------------ melee

static func crowbar() -> Node3D:
	var root := Node3D.new()
	root.name = "crowbar"
	var mat := Mats.paint(Color(0.55, 0.08, 0.06), 0.45, 0.6)
	var steel := Mats.m("steel")
	_z(root, 0.0115, 0.7, mat, Vector3(0, 0, -0.25), 10)
	_b(root, Vector3(0.026, 0.026, 0.05), steel, Vector3(0, 0, 0.115), Vector3(0, 0, 0))
	# curved claw end
	_b(root, Vector3(0.02, 0.022, 0.12), mat, Vector3(0, 0.032, -0.62), Vector3(-28, 0, 0))
	_b(root, Vector3(0.012, 0.006, 0.05), steel, Vector3(0, 0.07, -0.66), Vector3(-45, 0, 0))
	_b(root, Vector3(0.03, 0.01, 0.05), steel, Vector3(0, -0.01, -0.605), Vector3(15, 0, 0))
	_m(root, "tip", Vector3(0, 0.03, -0.62))
	return root

static func machete() -> Node3D:
	var root := Node3D.new()
	root.name = "machete"
	MeshKit.add(root, MeshKit.capsule(0.0155, 0.13, 10), Mats.m("rubber"), Vector3(0, 0, 0.04), Vector3(90, 0, 0), Vector3(1.0, 1.0, 1.3))
	_b(root, Vector3(0.05, 0.012, 0.01), Mats.m("steel"), Vector3(0, 0, -0.03))
	var outline := PackedVector2Array([
		Vector2(0.0, -0.016), Vector2(0.3, -0.017), Vector2(0.4, -0.02), Vector2(0.46, 0.0),
		Vector2(0.43, 0.022), Vector2(0.3, 0.036), Vector2(0.0, 0.032)])
	MeshKit.add(root, MeshKit.extrude(outline, 0.004), Mats.m("blade"), Vector3(0, 0, -0.034), Vector3(0, 90, 0))
	_m(root, "tip", Vector3(0, 0, -0.48))
	return root

static func axe() -> Node3D:
	var root := Node3D.new()
	root.name = "axe"
	var wood := Mats.m("wood_bat")
	_z(root, 0.0175, 0.84, wood, Vector3(0, 0, -0.3), 10)
	_b(root, Vector3(0.036, 0.036, 0.03), Mats.m("rubber"), Vector3(0, 0, 0.1))
	var outline := PackedVector2Array([
		Vector2(0.0, -0.032), Vector2(0.05, -0.036), Vector2(0.11, -0.085), Vector2(0.17, -0.125),
		Vector2(0.185, 0.0), Vector2(0.17, 0.125), Vector2(0.11, 0.085), Vector2(0.05, 0.036), Vector2(0.0, 0.032)])
	MeshKit.add(root, MeshKit.extrude(outline, 0.03), Mats.paint(Color(0.62, 0.1, 0.08), 0.5, 0.55), Vector3(0, 0, -0.54), Vector3(0, 90, 0))
	_b(root, Vector3(0.033, 0.028, 0.045), Mats.m("steel"), Vector3(0, 0, -0.545))
	_m(root, "tip", Vector3(0, 0, -0.7))
	return root

static func sledge() -> Node3D:
	var root := Node3D.new()
	root.name = "sledge"
	var wood := Mats.m("wood_bat")
	_z(root, 0.019, 0.9, wood, Vector3(0, 0, -0.32), 10)
	_b(root, Vector3(0.04, 0.04, 0.03), Mats.m("rubber"), Vector3(0, 0, 0.1))
	_b(root, Vector3(0.2, 0.085, 0.085), Mats.m("steel"), Vector3(0, 0, -0.76))
	_b(root, Vector3(0.208, 0.07, 0.07), Mats.m("gunmetal"), Vector3(0, 0, -0.76))
	_b(root, Vector3(0.05, 0.05, 0.1), Mats.m("steel"), Vector3(0, 0, -0.76))
	_m(root, "tip", Vector3(0, 0, -0.77))
	return root

# ------------------------------------------------------------------ gear

static func flashlight() -> Node3D:
	var root := Node3D.new()
	root.name = "flashlight"
	var body := Mats.paint(Color(0.1, 0.1, 0.11), 0.4, 0.7)
	_z(root, 0.0175, 0.17, body, Vector3(0, 0, 0.0), 16)
	for i in 6:
		MeshKit.add(root, MeshKit.torus(0.0172, 0.0182, 16), Mats.m("rubber"), Vector3(0, 0, 0.03 + i * 0.012), Vector3(90, 0, 0))
	_z(root, 0.027, 0.045, body, Vector3(0, 0, -0.105), 18)
	_z(root, 0.0225, 0.004, Mats.m("glass_clear"), Vector3(0, 0, -0.1285), 18).name = "lens"
	_b(root, Vector3(0.008, 0.006, 0.02), Mats.m("steel"), Vector3(0, 0.0175, 0.01))
	var light := SpotLight3D.new()
	light.name = "light"
	light.position = Vector3(0, 0, -0.14)
	light.spot_range = 28.0
	light.spot_angle = 26.0
	light.spot_attenuation = 0.8
	light.light_energy = 4.0
	light.light_color = Color(1.0, 0.96, 0.85)
	light.shadow_enabled = false
	light.visible = false
	root.add_child(light)
	_m(root, "muzzle", Vector3(0, 0, -0.14))
	return root
