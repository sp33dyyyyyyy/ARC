class_name Models
extends RefCounted
## Detailed procedural models for every item. Real-world scale (metres).
## Weapons and hand equipment point down -Z with the grip at the origin.
## If ItemDB lists a "model" path and that file exists, it is used instead,
## so premade assets can be dropped in without code changes.

static func build(id: String) -> Node3D:
	var def := ItemDB.get_def(id)
	var path: String = def.get("model", "")
	if path != "" and ResourceLoader.exists(path):
		var ps = load(path)
		if ps is PackedScene:
			var inst: Node3D = ps.instantiate()
			inst.name = id
			return inst
	match id:
		"pistol": return pistol()
		"knife": return knife()
		"bat": return bat()
		"heal_inj", "recovery_inj", "stab_inj": return syringe(def.get("color", Color.WHITE))
		"medkit": return medkit()
		"bandage": return bandage()
		"physgun": return device(Color(0.3, 0.75, 1.0))
		"remover": return device(Color(1.0, 0.25, 0.2))
		"ropetool", "rope": return rope_coil()
		"revolver": return ArmsModels.revolver()
		"smg": return ArmsModels.smg()
		"shotgun": return ArmsModels.shotgun()
		"rifle": return ArmsModels.rifle()
		"sniper": return ArmsModels.sniper()
		"lever_rifle": return ArmsModels.lever()
		"crowbar": return ArmsModels.crowbar()
		"machete": return ArmsModels.machete()
		"axe": return ArmsModels.axe()
		"sledge": return ArmsModels.sledge()
		"flashlight": return ArmsModels.flashlight()
		"frag_grenade": return grenade_body("frag", true)
		"smoke_grenade": return grenade_body("smoke", true)
		"hammer": return PropModels.hammer()
		"wrench": return PropModels.wrench()
		"pipe": return PropModels.pipe()
	if MedActions.EQUIPMENT.has(id):
		return MedModels.handheld(id)
	var n := Node3D.new()
	MeshKit.add(n, MeshKit.box(Vector3(0.05, 0.05, 0.05)), Mats.m("polymer"))
	return n

## A hand grenade. Held models point down -Z with the body in the palm; the thrown one is
## the same without the offset. The body node is named "body" so the smoke grenade can hide it.
static func grenade_body(kind_: String, held: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "frag_grenade" if kind_ == "frag" else "smoke_grenade"
	var body := Node3D.new()
	body.name = "body"
	root.add_child(body)
	if held:
		body.position = Vector3(0, 0.0, -0.03)
	if kind_ == "frag":
		var green := Mats.paint(Color(0.22, 0.27, 0.15), 0.55, 0.35)
		MeshKit.add(body, MeshKit.sphere(0.036, 14, 8), green, Vector3.ZERO, Vector3.ZERO, Vector3(1, 1.2, 1))
		# the segmented ridges of a pineapple body
		for i in 3:
			MeshKit.add(body, MeshKit.cyl(0.0372, 0.0372, 0.003, 14), Mats.paint(Color(0.15, 0.19, 0.1), 0.6, 0.3), Vector3(0, -0.02 + i * 0.02, 0))
		MeshKit.add(body, MeshKit.cyl(0.012, 0.014, 0.016, 10), Mats.m("steel"), Vector3(0, 0.046, 0))
		var spoon := MeshKit.add(body, MeshKit.box(Vector3(0.012, 0.075, 0.004)), Mats.m("steel"), Vector3(0.034, 0.012, 0), Vector3(0, 0, -6))
		spoon.name = "spoon"
		var ring := MeshKit.add(body, MeshKit.cyl(0.011, 0.011, 0.002, 12), Mats.m("steel"), Vector3(-0.02, 0.058, 0), Vector3(90, 0, 0))
		ring.name = "pin"
	else:
		var grey := Mats.paint(Color(0.45, 0.47, 0.5), 0.5, 0.45)
		MeshKit.add(body, MeshKit.cyl(0.027, 0.027, 0.115, 16), grey, Vector3.ZERO)
		MeshKit.add(body, MeshKit.cyl(0.0275, 0.0275, 0.016, 16), Mats.paint(Color(0.85, 0.85, 0.82), 0.5, 0.2), Vector3(0, 0.02, 0))
		MeshKit.add(body, MeshKit.cyl(0.02, 0.026, 0.014, 16), Mats.m("gunmetal"), Vector3(0, 0.063, 0))
		MeshKit.add(body, MeshKit.box(Vector3(0.012, 0.07, 0.004)), Mats.m("steel"), Vector3(0.03, 0.012, 0))
	return root

static func _marker(parent: Node3D, name: String, pos: Vector3) -> Marker3D:
	var mk := Marker3D.new()
	mk.name = name
	mk.position = pos
	parent.add_child(mk)
	return mk

# ------------------------------------------------------------------ weapons

static func pistol() -> Node3D:
	var root := Node3D.new()
	root.name = "pistol"
	var poly := Mats.m("polymer")
	var gm := Mats.m("gunmetal")
	var steel := Mats.m("steel")
	# Frame and dust cover
	MeshKit.add(root, MeshKit.box(Vector3(0.03, 0.028, 0.165)), poly, Vector3(0, 0.012, -0.062))
	for i in 3:
		MeshKit.add(root, MeshKit.box(Vector3(0.026, 0.004, 0.008)), poly, Vector3(0, -0.004, -0.1 - i * 0.016))
	# Grip, angled like a real polymer pistol, with stippled texture from the normal map
	var grip := MeshKit.add(root, MeshKit.box(Vector3(0.03, 0.112, 0.052)), poly, Vector3(0, -0.044, 0.012), Vector3(-16, 0, 0))
	MeshKit.add(grip, MeshKit.box(Vector3(0.032, 0.07, 0.03)), Mats.m("rubber"), Vector3(0, 0.0, 0.006))
	MeshKit.add(grip, MeshKit.cyl(0.016, 0.016, 0.1, 12), poly, Vector3(0, 0.002, 0.018))
	# Beavertail
	MeshKit.add(root, MeshKit.box(Vector3(0.028, 0.012, 0.03)), poly, Vector3(0, 0.014, 0.034), Vector3(12, 0, 0))
	# Trigger guard
	MeshKit.add(root, MeshKit.box(Vector3(0.009, 0.006, 0.052)), poly, Vector3(0, -0.026, -0.04))
	MeshKit.add(root, MeshKit.box(Vector3(0.009, 0.034, 0.007)), poly, Vector3(0, -0.011, -0.066), Vector3(-10, 0, 0))
	var trig := Node3D.new(); trig.name = "trigger"; trig.position = Vector3(0, -0.002, -0.036); root.add_child(trig)
	MeshKit.add(trig, MeshKit.box(Vector3(0.006, 0.022, 0.006)), steel, Vector3(0, -0.01, 0), Vector3(12, 0, 0))
	# Slide (moves on fire / reload)
	var slide := Node3D.new(); slide.name = "slide"; root.add_child(slide)
	MeshKit.add(slide, MeshKit.box(Vector3(0.029, 0.031, 0.192)), gm, Vector3(0, 0.042, -0.066))
	MeshKit.add(slide, MeshKit.box(Vector3(0.022, 0.006, 0.188)), gm, Vector3(0, 0.059, -0.066))
	for i in 7:
		MeshKit.add(slide, MeshKit.box(Vector3(0.0305, 0.022, 0.0022)), Mats.m("polymer"), Vector3(0, 0.042, 0.012 + i * 0.0045))
	MeshKit.add(slide, MeshKit.box(Vector3(0.002, 0.014, 0.032)), Mats.m("eye_dark"), Vector3(0.0148, 0.047, -0.03))
	MeshKit.add(slide, MeshKit.box(Vector3(0.006, 0.008, 0.006)), steel, Vector3(0, 0.066, -0.152))
	MeshKit.add(slide, MeshKit.box(Vector3(0.007, 0.009, 0.008)), gm, Vector3(-0.008, 0.066, 0.02))
	MeshKit.add(slide, MeshKit.box(Vector3(0.007, 0.009, 0.008)), gm, Vector3(0.008, 0.066, 0.02))
	MeshKit.add(slide, MeshKit.sphere(0.0015, 6, 3), Mats.m("plastic_white"), Vector3(0, 0.071, -0.152))
	# Barrel crown
	MeshKit.add(root, MeshKit.cyl(0.0068, 0.0068, 0.012, 14), steel, Vector3(0, 0.041, -0.161), Vector3(90, 0, 0))
	MeshKit.add(root, MeshKit.cyl(0.0045, 0.0045, 0.013, 10), Mats.m("eye_dark"), Vector3(0, 0.041, -0.162), Vector3(90, 0, 0))
	# Slide stop and takedown lever
	MeshKit.add(root, MeshKit.box(Vector3(0.003, 0.006, 0.026)), steel, Vector3(-0.0165, 0.02, -0.03))
	MeshKit.add(root, MeshKit.box(Vector3(0.003, 0.005, 0.01)), steel, Vector3(-0.0165, 0.02, -0.06))
	# Magazine (removable during reload)
	var mag := Node3D.new(); mag.name = "mag"; mag.position = Vector3(0, -0.044, 0.012); mag.rotation_degrees = Vector3(-16, 0, 0); root.add_child(mag)
	MeshKit.add(mag, MeshKit.box(Vector3(0.022, 0.104, 0.032)), gm, Vector3(0, 0.0, 0.0))
	MeshKit.add(mag, MeshKit.box(Vector3(0.034, 0.009, 0.054)), poly, Vector3(0, -0.06, 0.002))
	MeshKit.add(mag, MeshKit.box(Vector3(0.008, 0.006, 0.01)), Mats.paint(Color(0.75, 0.55, 0.2), 0.3, 0.9), Vector3(0, 0.054, -0.006))
	_marker(root, "muzzle", Vector3(0, 0.041, -0.17))
	_marker(root, "eject", Vector3(0.02, 0.05, -0.03))
	return root

static func knife() -> Node3D:
	var root := Node3D.new()
	root.name = "knife"
	var handle := MeshKit.add(root, MeshKit.capsule(0.0145, 0.12, 12), Mats.m("rubber"), Vector3(0, 0, 0.035), Vector3(90, 0, 0), Vector3(1.0, 1.0, 1.25))
	for i in 4:
		MeshKit.add(handle, MeshKit.torus(0.0135, 0.0155, 12), Mats.m("polymer"), Vector3(0, -0.035 + i * 0.022, 0))
	MeshKit.add(root, MeshKit.box(Vector3(0.056, 0.014, 0.008)), Mats.m("steel"), Vector3(0, 0, -0.027))
	MeshKit.add(root, MeshKit.cyl(0.012, 0.015, 0.012, 12), Mats.m("steel"), Vector3(0, 0, 0.098), Vector3(90, 0, 0))
	var outline := PackedVector2Array([
		Vector2(0.0, -0.014), Vector2(0.12, -0.0135), Vector2(0.152, -0.007), Vector2(0.172, 0.004),
		Vector2(0.142, 0.012), Vector2(0.11, 0.016), Vector2(0.0, 0.016)])
	var blade := MeshKit.add(root, MeshKit.extrude(outline, 0.0038), Mats.m("blade"), Vector3(0, 0, -0.031), Vector3(0, 90, 0))
	# Fuller groove and edge bevel strips for detail
	MeshKit.add(blade, MeshKit.box(Vector3(0.09, 0.003, 0.0042)), Mats.m("gunmetal"), Vector3(0.055, 0.007, 0))
	MeshKit.add(blade, MeshKit.box(Vector3(0.125, 0.004, 0.0012)), Mats.m("steel"), Vector3(0.062, -0.0115, 0.0022))
	MeshKit.add(blade, MeshKit.box(Vector3(0.125, 0.004, 0.0012)), Mats.m("steel"), Vector3(0.062, -0.0115, -0.0022))
	_marker(root, "tip", Vector3(0, 0, -0.2))
	return root

static func bat() -> Node3D:
	var root := Node3D.new()
	root.name = "bat"
	var prof := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.029, 0.002), Vector2(0.031, 0.008), Vector2(0.029, 0.016), Vector2(0.014, 0.027),
		Vector2(0.0125, 0.08), Vector2(0.0128, 0.28), Vector2(0.016, 0.4), Vector2(0.025, 0.54), Vector2(0.032, 0.65),
		Vector2(0.0335, 0.79), Vector2(0.031, 0.825), Vector2(0.022, 0.837), Vector2(0.0, 0.84)])
	var body := MeshKit.add(root, MeshKit.lathe(prof, 22), Mats.m("wood_bat"), Vector3(0, 0, 0.1), Vector3(-90, 0, 0))
	# Grip tape
	var tape := PackedVector2Array([Vector2(0.0136, 0.03), Vector2(0.0138, 0.25)])
	MeshKit.add(body, MeshKit.lathe(tape, 18), Mats.m("rubber"))
	# Brand band (generic, unbranded)
	var band := PackedVector2Array([Vector2(0.0297, 0.6), Vector2(0.0318, 0.64)])
	MeshKit.add(body, MeshKit.lathe(band, 22), Mats.paint(Color(0.08, 0.08, 0.08), 0.5, 0.0))
	_marker(root, "tip", Vector3(0, 0, -0.62))
	return root

# ------------------------------------------------------------------ medical

static func syringe(color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "syringe"
	var body := Node3D.new(); body.rotation_degrees = Vector3(90, 0, 0); root.add_child(body)
	# Rotating +90 degrees about X maps local -Y to -Z, so the needle (at -Y) points forward.
	MeshKit.add(body, MeshKit.cyl(0.011, 0.011, 0.095, 16), Mats.m("glass_clear"), Vector3(0, 0.0, 0))
	MeshKit.add(body, MeshKit.cyl(0.0094, 0.0094, 0.062, 14), Mats.liquid(color), Vector3(0, -0.014, 0))
	MeshKit.add(body, MeshKit.cyl(0.0116, 0.0116, 0.018, 16), Mats.paint(color.darkened(0.3), 0.6, 0.0), Vector3(0, 0.012, 0))
	MeshKit.add(body, MeshKit.box(Vector3(0.04, 0.004, 0.014)), Mats.m("plastic_white"), Vector3(0, 0.05, 0))
	var plunger := Node3D.new(); plunger.name = "plunger"; body.add_child(plunger)
	MeshKit.add(plunger, MeshKit.cyl(0.0032, 0.0032, 0.07, 8), Mats.m("plastic_white"), Vector3(0, 0.07, 0))
	MeshKit.add(plunger, MeshKit.cyl(0.011, 0.011, 0.004, 14), Mats.m("plastic_white"), Vector3(0, 0.106, 0))
	MeshKit.add(plunger, MeshKit.cyl(0.0092, 0.0092, 0.006, 14), Mats.m("rubber"), Vector3(0, 0.034, 0))
	MeshKit.add(body, MeshKit.cyl(0.004, 0.006, 0.012, 10), Mats.m("plastic_white"), Vector3(0, -0.053, 0))
	MeshKit.add(body, MeshKit.cyl(0.0007, 0.0007, 0.034, 6), Mats.m("steel"), Vector3(0, -0.076, 0))
	_marker(root, "tip", Vector3(0, 0, -0.095))
	return root

static func medkit() -> Node3D:
	var root := Node3D.new()
	root.name = "medkit"
	MeshKit.add(root, MeshKit.box(Vector3(0.3, 0.2, 0.09)), Mats.m("plastic_red"), Vector3(0, 0, 0))
	MeshKit.add(root, MeshKit.box(Vector3(0.306, 0.012, 0.096)), Mats.paint(Color(0.45, 0.02, 0.02), 0.5, 0.0), Vector3(0, 0.03, 0))
	MeshKit.add(root, MeshKit.box(Vector3(0.11, 0.032, 0.004)), Mats.m("plastic_white"), Vector3(0, -0.02, 0.046))
	MeshKit.add(root, MeshKit.box(Vector3(0.032, 0.11, 0.004)), Mats.m("plastic_white"), Vector3(0, -0.02, 0.046))
	MeshKit.add(root, MeshKit.box(Vector3(0.12, 0.016, 0.026)), Mats.m("rubber"), Vector3(0, 0.122, 0))
	MeshKit.add(root, MeshKit.box(Vector3(0.012, 0.03, 0.02)), Mats.m("rubber"), Vector3(-0.055, 0.108, 0))
	MeshKit.add(root, MeshKit.box(Vector3(0.012, 0.03, 0.02)), Mats.m("rubber"), Vector3(0.055, 0.108, 0))
	for x in [-0.1, 0.1]:
		MeshKit.add(root, MeshKit.box(Vector3(0.03, 0.022, 0.01)), Mats.m("steel"), Vector3(x, 0.03, 0.048))
	return root

static func bandage() -> Node3D:
	var root := Node3D.new()
	root.name = "bandage"
	MeshKit.add(root, MeshKit.cyl(0.04, 0.04, 0.075, 20), Mats.m("bandage"), Vector3.ZERO, Vector3(0, 0, 90))
	MeshKit.add(root, MeshKit.cyl(0.012, 0.012, 0.077, 12), Mats.paint(Color(0.85, 0.8, 0.7), 0.9, 0.0), Vector3.ZERO, Vector3(0, 0, 90))
	MeshKit.add(root, MeshKit.box(Vector3(0.075, 0.002, 0.07)), Mats.m("bandage"), Vector3(0, -0.04, -0.03), Vector3(-15, 0, 0))
	return root

# ------------------------------------------------------------------ tools

static func device(glow: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "device"
	var body_mat := Mats.paint(Color(0.16, 0.17, 0.19), 0.45, 0.6)
	MeshKit.add(root, MeshKit.box(Vector3(0.055, 0.06, 0.2)), body_mat, Vector3(0, 0.03, -0.06))
	MeshKit.add(root, MeshKit.box(Vector3(0.045, 0.02, 0.16)), Mats.m("polymer"), Vector3(0, 0.068, -0.05))
	MeshKit.add(root, MeshKit.box(Vector3(0.034, 0.11, 0.045)), Mats.m("polymer"), Vector3(0, -0.04, 0.02), Vector3(-14, 0, 0))
	MeshKit.add(root, MeshKit.cyl(0.03, 0.03, 0.03, 18), body_mat, Vector3(0, 0.03, -0.17), Vector3(90, 0, 0))
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = glow
	glow_mat.emission_enabled = true
	glow_mat.emission = glow
	glow_mat.emission_energy_multiplier = 2.5
	MeshKit.add(root, MeshKit.torus(0.022, 0.028, 18), glow_mat, Vector3(0, 0.03, -0.186), Vector3(90, 0, 0))
	MeshKit.add(root, MeshKit.sphere(0.012, 12, 6), glow_mat, Vector3(0, 0.03, -0.19))
	for i in 3:
		var a := TAU * i / 3.0
		var p := Vector3(cos(a) * 0.03, 0.03 + sin(a) * 0.03, -0.205)
		MeshKit.add(root, MeshKit.box(Vector3(0.008, 0.008, 0.05)), Mats.m("steel"), p)
	MeshKit.add(root, MeshKit.box(Vector3(0.002, 0.012, 0.1)), glow_mat, Vector3(0.0285, 0.035, -0.05))
	_marker(root, "muzzle", Vector3(0, 0.03, -0.23))
	return root

static func rope_coil() -> Node3D:
	var root := Node3D.new()
	root.name = "rope"
	var rope_mat := Mats.fabric(Color(0.55, 0.45, 0.3))
	for i in 4:
		MeshKit.add(root, MeshKit.torus(0.045 - i * 0.003, 0.058 - i * 0.003, 16), rope_mat, Vector3(0, 0, -0.04 + i * 0.012), Vector3(90, 0, 0))
	MeshKit.add(root, MeshKit.torus(0.008, 0.016, 10), Mats.m("steel"), Vector3(0, -0.07, -0.02))
	_marker(root, "muzzle", Vector3(0, 0, -0.1))
	return root

# ------------------------------------------------------------------ props (visual only; Prop adds collision)

static func crate(size: Vector3) -> Node3D:
	var root := Node3D.new()
	var w := Mats.m("wood_light")
	var trim := Mats.m("wood_dark")
	MeshKit.add(root, MeshKit.box(size * 0.97), w)
	var h := size * 0.5
	var t := minf(size.x, minf(size.y, size.z)) * 0.09
	# 12 edge trims
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			MeshKit.add(root, MeshKit.box(Vector3(t, size.y, t)), trim, Vector3(sx * (h.x - t * 0.5), 0, sz * (h.z - t * 0.5)))
	for sy in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			MeshKit.add(root, MeshKit.box(Vector3(size.x, t, t)), trim, Vector3(0, sy * (h.y - t * 0.5), sz * (h.z - t * 0.5)))
		for sx in [-1.0, 1.0]:
			MeshKit.add(root, MeshKit.box(Vector3(t, t, size.z)), trim, Vector3(sx * (h.x - t * 0.5), sy * (h.y - t * 0.5), 0))
	# Diagonal braces on front/back
	var diag := Vector2(size.x, size.y).length() * 0.95
	var ang := rad_to_deg(atan2(size.y, size.x))
	for sz in [-1.0, 1.0]:
		MeshKit.add(root, MeshKit.box(Vector3(diag, t * 0.9, t * 0.5)), trim, Vector3(0, 0, sz * (h.z + t * 0.1)), Vector3(0, 0, ang))
	# Slat gaps (dark lines) on sides
	for k in 3:
		var y := -h.y + size.y * (k + 1) / 4.0
		for sx in [-1.0, 1.0]:
			MeshKit.add(root, MeshKit.box(Vector3(0.004, 0.006, size.z * 0.95)), Mats.m("eye_dark"), Vector3(sx * h.x * 0.975, y, 0))
	return root

static func barrel(color: Color) -> Node3D:
	var root := Node3D.new()
	var r := 0.29
	var prof := PackedVector2Array([
		Vector2(0.0, -0.44), Vector2(r - 0.01, -0.44), Vector2(r, -0.43), Vector2(r, -0.3), Vector2(r + 0.012, -0.29),
		Vector2(r + 0.012, -0.27), Vector2(r, -0.26), Vector2(r, 0.26), Vector2(r + 0.012, 0.27), Vector2(r + 0.012, 0.29),
		Vector2(r, 0.3), Vector2(r, 0.43), Vector2(r - 0.01, 0.44), Vector2(0.0, 0.44)])
	MeshKit.add(root, MeshKit.lathe(prof, 24), Mats.paint(color, 0.5, 0.65))
	MeshKit.add(root, MeshKit.torus(r - 0.02, r + 0.004, 24), Mats.m("steel"), Vector3(0, 0.44, 0))
	MeshKit.add(root, MeshKit.cyl(0.03, 0.03, 0.02, 12), Mats.m("steel"), Vector3(0.15, 0.445, 0.05))
	return root

static func chair() -> Node3D:
	var root := Node3D.new()
	var steel := Mats.m("steel")
	var seat := Mats.paint(Color(0.12, 0.13, 0.15), 0.6, 0.1)
	MeshKit.add(root, MeshKit.box(Vector3(0.44, 0.04, 0.42)), seat, Vector3(0, 0.0, 0))
	MeshKit.add(root, MeshKit.box(Vector3(0.42, 0.34, 0.035)), seat, Vector3(0, 0.3, 0.2), Vector3(-6, 0, 0))
	for sx in [-0.19, 0.19]:
		for sz in [-0.18, 0.18]:
			MeshKit.add(root, MeshKit.cyl(0.012, 0.012, 0.44, 8), steel, Vector3(sx, -0.24, sz))
		MeshKit.add(root, MeshKit.cyl(0.011, 0.011, 0.42, 8), steel, Vector3(sx, 0.2, 0.205), Vector3(-6, 0, 0))
	MeshKit.add(root, MeshKit.cyl(0.008, 0.008, 0.38, 8), steel, Vector3(0, -0.35, -0.18), Vector3(0, 0, 90))
	MeshKit.add(root, MeshKit.cyl(0.008, 0.008, 0.38, 8), steel, Vector3(0, -0.35, 0.18), Vector3(0, 0, 90))
	return root

static func table() -> Node3D:
	var root := Node3D.new()
	MeshKit.add(root, MeshKit.box(Vector3(1.4, 0.045, 0.8)), Mats.m("wood_dark"), Vector3(0, 0.36, 0))
	MeshKit.add(root, MeshKit.box(Vector3(1.3, 0.08, 0.7)), Mats.paint(Color(0.1, 0.1, 0.1), 0.5, 0.5), Vector3(0, 0.3, 0))
	for sx in [-0.64, 0.64]:
		for sz in [-0.34, 0.34]:
			MeshKit.add(root, MeshKit.box(Vector3(0.05, 0.72, 0.05)), Mats.m("steel"), Vector3(sx, -0.03, sz))
	return root

static func glass_pane() -> Node3D:
	var root := Node3D.new()
	var alu := Mats.paint(Color(0.7, 0.72, 0.75), 0.35, 0.9)
	MeshKit.add(root, MeshKit.box(Vector3(1.2, 1.6, 0.012)), Mats.m("glass"))
	MeshKit.add(root, MeshKit.box(Vector3(1.26, 0.04, 0.05)), alu, Vector3(0, 0.82, 0))
	MeshKit.add(root, MeshKit.box(Vector3(1.26, 0.04, 0.05)), alu, Vector3(0, -0.82, 0))
	MeshKit.add(root, MeshKit.box(Vector3(0.04, 1.6, 0.05)), alu, Vector3(0.62, 0, 0))
	MeshKit.add(root, MeshKit.box(Vector3(0.04, 1.6, 0.05)), alu, Vector3(-0.62, 0, 0))
	MeshKit.add(root, MeshKit.box(Vector3(0.6, 0.06, 0.4)), alu, Vector3(0, -0.85, 0))
	return root

static func cinder() -> Node3D:
	var root := Node3D.new()
	MeshKit.add(root, MeshKit.box(Vector3(0.39, 0.19, 0.19)), Mats.m("concrete_dark"))
	for x in [-0.09, 0.09]:
		MeshKit.add(root, MeshKit.box(Vector3(0.12, 0.192, 0.11)), Mats.m("eye_dark"), Vector3(x, 0, 0))
	return root

static func ball() -> Node3D:
	var root := Node3D.new()
	MeshKit.add(root, MeshKit.sphere(0.15, 24, 12), Mats.paint(Color(0.85, 0.12, 0.1), 0.35, 0.0))
	MeshKit.add(root, MeshKit.torus(0.148, 0.152, 24), Mats.paint(Color(0.95, 0.95, 0.95), 0.35, 0.0))
	return root

static func plank() -> Node3D:
	var root := Node3D.new()
	MeshKit.add(root, MeshKit.box(Vector3(0.25, 0.04, 2.0)), Mats.m("wood_light"))
	return root
