class_name ToolLooks
extends RefCounted
## The look of each power tool, built from silhouettes with ShapeKit (see there). Every function draws into `p`
## using the same local frame and landmarks the tool's own script documents (the shoe underside at Y = 0, the
## nose toward -Z, and so on) and leaves colliders, blade pivots and discs to that script.

const YELLOW := Color(1.0, 0.8, 0.1)
const ORANGE := Color(1.0, 0.48, 0.1)
const RED := Color(0.8, 0.12, 0.1)
const GREEN := Color(0.1, 0.45, 0.35)

static func battery_block(p: Node3D, pts: Array[Vector2], x0: float, x1: float, tint := YELLOW) -> void:
	ShapeKit.extrude(p, pts, x0, x1, ShapeKit.plastic(Color(0.13, 0.13, 0.14)))             # the pack's body
	var cx := 0.0
	for v in pts:
		cx += v.x
	cx /= float(pts.size())
	var ymax := -1.0
	for v in pts:
		ymax = maxf(ymax, v.y)
	ShapeKit.extrude(p, ShapeKit.rrect(cx, ymax - 0.007, absf(pts[0].x - pts[1].x) * 0.96, 0.012, 0.003, 2), x0 - 0.001, x1 + 0.001, ShapeKit.plastic(tint))   # the coloured cap

## 18 V circular saw: blade plane X = 0, motor on the left (-X), shoe underside Y = 0, cutting toward -Z.
static func circular_saw(p: Node3D) -> void:
	var red := ShapeKit.plastic(RED)
	var black := ShapeKit.rubber()
	var steel := ShapeKit.steel()
	var dark := ShapeKit.plastic(Color(0.3, 0.31, 0.34))
	ShapeKit.extrude(p, ShapeKit.rrect(0.02, 0.003, 0.27, 0.006, 0.003, 2), -0.11, 0.04, steel)       # shoe plate
	ShapeKit.extrude(p, ShapeKit.rrect(-0.125, 0.012, 0.03, 0.02, 0.008, 2), -0.11, 0.04, steel)       # turned-up front lip (the "ski")
	# fixed upper blade guard: a dome over the blade, a skirt on both sides of it
	var guard := ShapeKit.arc(0.0, 0.07, 0.11, -0.28, PI + 0.28, 14)
	ShapeKit.extrude(p, guard, -0.014, 0.022, dark)
	var trim := ShapeKit.arc(0.0, 0.07, 0.113, 0.2, 1.1, 5)
	trim.append_array(ShapeKit.arc(0.0, 0.07, 0.085, 1.1, 0.2, 5))
	ShapeKit.extrude(p, trim, 0.021, 0.026, steel)                                                   # trim ring on the outside
	# gearbox between the blade and the motor
	ShapeKit.extrude(p, ShapeKit.rrect(0.0, 0.075, 0.1, 0.1, 0.04, 5), -0.05, -0.014, ShapeKit.steel(Color(0.5, 0.52, 0.56)))
	# motor can, along X, with a black end cap and cooling slots
	ShapeKit.cylinder(p, 0.047, 0.085, ShapeKit.AX, Vector3(-0.092, 0.085, -0.025), red)
	ShapeKit.cylinder(p, 0.049, 0.016, ShapeKit.AX, Vector3(-0.142, 0.085, -0.025), black)
	for i in 5:
		ToolModels.box(p, Vector3(0.005, 0.03, 0.006), Vector3(-0.1, 0.085 + 0.045, -0.06 + i * 0.016), black)
	# top D handle and rear grip, one rubber moulding
	var handle: Array[Vector2] = [Vector2(0.03, 0.12), Vector2(0.05, 0.165), Vector2(0.1, 0.175), Vector2(0.145, 0.15), Vector2(0.16, 0.1), Vector2(0.15, 0.052), Vector2(0.122, 0.052),
		Vector2(0.125, 0.098), Vector2(0.11, 0.128), Vector2(0.075, 0.138), Vector2(0.05, 0.1)]
	ShapeKit.extrude(p, handle, -0.105, -0.05, black)
	ShapeKit.extrude(p, [Vector2(0.04, 0.14), Vector2(0.06, 0.168), Vector2(0.1, 0.176), Vector2(0.14, 0.152), Vector2(0.1, 0.162), Vector2(0.06, 0.15)], -0.106, -0.049, red)
	# trigger
	ShapeKit.extrude(p, ShapeKit.rrect(0.1, 0.095, 0.014, 0.034, 0.004, 2), -0.085, -0.07, ShapeKit.plastic(Color(0.3, 0.3, 0.32)))
	# battery on the back
	battery_block(p, [Vector2(0.085, 0.078), Vector2(0.18, 0.078), Vector2(0.176, 0.027), Vector2(0.09, 0.027)], -0.105, -0.045)
	# depth lever and bevel knob
	ShapeKit.cylinder(p, 0.014, 0.014, ShapeKit.AX, Vector3(0.036, 0.125, -0.02), black)
	ShapeKit.extrude(p, ShapeKit.rrect(-0.07, 0.13, 0.05, 0.012, 0.005, 2), 0.022, 0.034, ShapeKit.plastic(Color(0.2, 0.2, 0.22)))
	# the arbor nut on the blade
	ShapeKit.cylinder(p, 0.014, 0.01, ShapeKit.AX, Vector3(0.027, 0.06, 0.0), steel)

## 18 V jigsaw: shoe underside Y = 0, teeth toward -Z, the blade hangs below the shoe.
static func jigsaw(p: Node3D) -> void:
	# a premade CC0 model (Innerscene "Curve Saw - Jigsaw"): turned round so the blade end faces -Z, centred on the shoe
	var model := ToolModels.load_model("res://assets/models/innerscene/jigsaw.glb", Vector3(0, 180, 0), Vector3.ONE, Vector3(0, 0, -0.011))
	if model != null:
		for n in model.find_children("Narrow cutting element*", "Node3D", true, false):
			(n as Node3D).visible = false          # the tool draws its own moving blade
		p.add_child(model)
		return
	var orange := ShapeKit.plastic(ORANGE)
	var black := ShapeKit.rubber()
	var steel := ShapeKit.steel()
	ShapeKit.extrude(p, ShapeKit.rrect(0.0, 0.003, 0.2, 0.006, 0.003, 2), -0.045, 0.045, steel)                       # shoe
	# body: a long barrel at the front sweeping up into the top handle
	var body: Array[Vector2] = [Vector2(-0.1, 0.012), Vector2(-0.105, 0.065), Vector2(-0.085, 0.1), Vector2(-0.04, 0.125), Vector2(0.02, 0.15), Vector2(0.08, 0.158), Vector2(0.125, 0.145),
		Vector2(0.14, 0.11), Vector2(0.13, 0.085), Vector2(0.1, 0.085), Vector2(0.1, 0.1), Vector2(0.08, 0.118), Vector2(0.03, 0.115), Vector2(0.0, 0.09), Vector2(0.06, 0.012)]
	ShapeKit.extrude(p, body, -0.034, 0.034, orange)
	var grip: Array[Vector2] = [Vector2(-0.02, 0.132), Vector2(0.02, 0.15), Vector2(0.08, 0.158), Vector2(0.125, 0.145), Vector2(0.138, 0.115), Vector2(0.125, 0.115), Vector2(0.108, 0.135), Vector2(0.07, 0.143), Vector2(0.02, 0.135)]
	ShapeKit.extrude(p, grip, -0.036, 0.036, black)                                                                   # rubber overmould
	ShapeKit.extrude(p, ShapeKit.rrect(-0.08, 0.04, 0.05, 0.05, 0.012, 3), -0.03, 0.03, ShapeKit.plastic(Color(0.15, 0.15, 0.17)))     # blade clamp housing
	ShapeKit.cylinder(p, 0.012, 0.03, ShapeKit.AY, Vector3(0.0, 0.1, -0.058), ShapeKit.plastic(Color(0.2, 0.2, 0.22)))                # orbit dial
	ShapeKit.extrude(p, ShapeKit.rrect(0.115, 0.082, 0.014, 0.04, 0.005, 2), -0.012, 0.012, ShapeKit.plastic(Color(0.3, 0.3, 0.32)))  # trigger
	battery_block(p, [Vector2(0.075, 0.087), Vector2(0.156, 0.087), Vector2(0.152, 0.04), Vector2(0.08, 0.04)], -0.03, 0.03)
	ShapeKit.extrude(p, ShapeKit.rrect(-0.03, 0.058, 0.02, 0.02, 0.005, 2), -0.016, 0.016, ShapeKit.plastic(Color(0.08, 0.08, 0.09)))  # roller guide

## 18 V impact driver: tip toward -Z, head along Z, the handle hangs down, battery at the foot.
static func impact_driver(p: Node3D) -> void:
	var orange := ShapeKit.plastic(ORANGE)
	var black := ShapeKit.rubber()
	var steel := ShapeKit.steel()
	ShapeKit.cylinder(p, 0.027, 0.11, ShapeKit.AZ, Vector3(0, 0.03, -0.03), orange)                        # motor and gearbox housing
	ShapeKit.cylinder(p, 0.029, 0.03, ShapeKit.AZ, Vector3(0, 0.03, 0.03), black)                            # rear cap
	ShapeKit.cylinder(p, 0.026, 0.035, ShapeKit.AZ, Vector3(0, 0.03, -0.1), ShapeKit.plastic(Color(0.15, 0.15, 0.17)), 0.018)   # nose cone
	ShapeKit.cylinder(p, 0.0105, 0.022, ShapeKit.AZ, Vector3(0, 0.03, -0.128), steel)                        # hex chuck
	ShapeKit.cylinder(p, 0.0045, 0.05, ShapeKit.AZ, Vector3(0, 0.03, -0.162), steel, -1.0, 6)                # the bit
	ToolModels.box(p, Vector3(0.018, 0.012, 0.014), Vector3(0, 0.0, -0.085), ShapeKit.plastic(Color(0.9, 0.9, 0.5)))  # work light
	var handle: Array[Vector2] = [Vector2(-0.018, 0.012), Vector2(0.024, 0.012), Vector2(0.034, -0.075), Vector2(-0.004, -0.075)]
	ShapeKit.extrude(p, handle, -0.019, 0.019, black)                                                         # handle, angled back
	ShapeKit.extrude(p, [Vector2(-0.018, 0.0), Vector2(0.0, 0.0), Vector2(0.0, -0.03), Vector2(-0.015, -0.03)], -0.02, 0.02, orange)
	ShapeKit.extrude(p, ShapeKit.rrect(-0.025, -0.01, 0.014, 0.03, 0.005, 2), -0.009, 0.009, ShapeKit.plastic(Color(0.3, 0.3, 0.32)))   # trigger
	battery_block(p, [Vector2(-0.025, -0.075), Vector2(0.064, -0.075), Vector2(0.06, -0.115), Vector2(-0.022, -0.115)], -0.027, 0.027)
	ToolModels.box(p, Vector3(0.012, 0.008, 0.012), Vector3(0.0, 0.058, -0.03), ShapeKit.plastic(Color(0.15, 0.15, 0.17)))   # fwd/rev switch

## 18 V angle grinder: the disc turns in the Y-Z plane at the front, motor body running back along Z.
static func angle_grinder(p: Node3D) -> void:
	var orange := ShapeKit.plastic(ORANGE)
	var black := ShapeKit.rubber()
	var steel := ShapeKit.steel(Color(0.6, 0.62, 0.66))
	ShapeKit.cylinder(p, 0.032, 0.17, ShapeKit.AZ, Vector3(0, 0.02, 0.07), orange)                         # motor barrel
	ShapeKit.cylinder(p, 0.034, 0.014, ShapeKit.AZ, Vector3(0, 0.02, 0.152), black)                          # rear grip band
	ShapeKit.cylinder(p, 0.034, 0.06, ShapeKit.AZ, Vector3(0, 0.02, 0.075), black, 0.034)                     # rubber grip
	var gear: Array[Vector2] = [Vector2(-0.1, 0.0), Vector2(-0.1, 0.05), Vector2(-0.07, 0.056), Vector2(-0.02, 0.054), Vector2(-0.01, 0.02), Vector2(-0.03, -0.012), Vector2(-0.075, -0.016)]
	ShapeKit.extrude(p, gear, -0.03, 0.03, ShapeKit.plastic(Color(0.2, 0.2, 0.22)))                         # gear head
	ShapeKit.cylinder(p, 0.012, 0.06, ShapeKit.AY, Vector3(0.0, 0.0, -0.12), steel)                          # the spindle's neck, down to the disc
	# disc guard: a half-shell round the back of the disc
	var gd := ShapeKit.arc(-0.12, -0.01, 0.075, PI * 0.5 - 0.1, PI * 1.5 + 0.1, 12)
	ShapeKit.extrude(p, gd, -0.006, 0.026, ShapeKit.plastic(Color(0.14, 0.14, 0.16)))
	ShapeKit.cylinder(p, 0.016, 0.01, ShapeKit.AX, Vector3(0.03, -0.01, -0.12), steel)                       # flange nut
	# side handle: a rubber bar out of the gear head, on the left
	ShapeKit.cylinder(p, 0.011, 0.13, ShapeKit.AX, Vector3(-0.09, 0.02, -0.05), black)
	ShapeKit.cylinder(p, 0.014, 0.014, ShapeKit.AX, Vector3(-0.16, 0.02, -0.05), ShapeKit.plastic(Color(0.2, 0.2, 0.22)))
	battery_block(p, [Vector2(0.15, 0.05), Vector2(0.23, 0.05), Vector2(0.226, -0.01), Vector2(0.155, -0.01)], -0.025, 0.025)
	ToolModels.box(p, Vector3(0.012, 0.01, 0.03), Vector3(0.0, 0.054, 0.06), ShapeKit.plastic(Color(0.3, 0.3, 0.32)))        # slide switch

## 18 V orbital sander: pad underside Y = 0.
static func sander(p: Node3D) -> bool:
	# a premade CC0 model (Innerscene "Orbital Sander"), scaled to the pad size; true when it was used
	var model := ToolModels.load_model("res://assets/models/innerscene/orbital_sander.glb", Vector3.ZERO, Vector3.ONE * 0.9, Vector3(0, 0, 0.013))
	if model != null:
		p.add_child(model)
		return true
	var orange := ShapeKit.plastic(ORANGE)
	var black := ShapeKit.rubber()
	ShapeKit.extrude(p, ShapeKit.rrect(0.0, 0.019, 0.13, 0.02, 0.008, 3), -0.065, 0.065, ShapeKit.plastic(Color(0.2, 0.2, 0.22)))      # backing plate under the pad
	ShapeKit.cylinder(p, 0.055, 0.04, ShapeKit.AY, Vector3(0, 0.043, 0), orange, 0.047)                       # body shell
	ShapeKit.cylinder(p, 0.036, 0.04, ShapeKit.AY, Vector3(0, 0.083, -0.005), black, 0.03)                    # neck
	ShapeKit.cylinder(p, 0.034, 0.03, ShapeKit.AY, Vector3(0, 0.116, -0.005), black, 0.022)                   # palm dome
	var sph := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.024
	sm.height = 0.032
	sph.mesh = sm
	sph.material_override = black
	sph.position = Vector3(0, 0.13, -0.005)
	p.add_child(sph)
	battery_block(p, [Vector2(0.035, 0.12), Vector2(0.115, 0.12), Vector2(0.11, 0.075), Vector2(0.04, 0.075)], -0.03, 0.03)
	ToolModels.box(p, Vector3(0.025, 0.012, 0.012), Vector3(0, 0.075, 0.06), ShapeKit.plastic(Color(0.3, 0.3, 0.32)))     # switch
	for i in 6:        # dust-extraction holes ring on the pad edge
		var a := float(i) / 6.0 * TAU
		ShapeKit.cylinder(p, 0.005, 0.014, ShapeKit.AY, Vector3(cos(a) * 0.045, 0.0, sin(a) * 0.045), ShapeKit.rubber(Color(0.03, 0.03, 0.03)))
	return false

## 18 V plunge router: base plate underside Y = 0, the bit points down.
static func router(p: Node3D) -> void:
	var orange := ShapeKit.plastic(ORANGE)
	var black := ShapeKit.rubber()
	ShapeKit.cylinder(p, 0.058, 0.014, ShapeKit.AY, Vector3(0, 0.014, 0), ShapeKit.plastic(Color(0.17, 0.17, 0.19)))     # sub-base
	ShapeKit.cylinder(p, 0.047, 0.07, ShapeKit.AY, Vector3(0, 0.055, 0), ShapeKit.steel(Color(0.55, 0.57, 0.6)))        # the machined plunge column
	ShapeKit.cylinder(p, 0.049, 0.08, ShapeKit.AY, Vector3(0, 0.1, 0), orange)                                          # motor housing
	ShapeKit.cylinder(p, 0.051, 0.014, ShapeKit.AY, Vector3(0, 0.15, 0), black)                                         # top cap
	for side in [-1, 1]:
		var x: float = side * 0.085
		ShapeKit.cylinder(p, 0.006, 0.08, ShapeKit.AX, Vector3(x * 0.6, 0.075, 0), ShapeKit.steel())                    # the handle arm
		ShapeKit.cylinder(p, 0.014, 0.1, ShapeKit.AY, Vector3(x, 0.115, 0), black, 0.011)                                # the handle post
		var knob := MeshInstance3D.new()
		var km := SphereMesh.new()
		km.radius = 0.019
		km.height = 0.036
		knob.mesh = km
		knob.material_override = black
		knob.position = Vector3(x, 0.17, 0)
		p.add_child(knob)
	ShapeKit.cylinder(p, 0.013, 0.012, ShapeKit.AY, Vector3(0.0, 0.066, -0.05), ShapeKit.plastic(Color(0.2, 0.2, 0.22)))   # depth turret
	battery_block(p, [Vector2(0.035, 0.158), Vector2(0.105, 0.158), Vector2(0.1, 0.118), Vector2(0.04, 0.118)], -0.027, 0.027)

## Mains mitre saw: the table top is Y = 0.06, the fence runs along X at the back (-Z). The arm and blade live under `head`.
static func mitre_base(p: Node3D, table_top: float) -> void:
	var grey := ShapeKit.mat(Color(0.28, 0.29, 0.32), 0.4, 0.5)
	var green := ShapeKit.plastic(GREEN)
	var black := ShapeKit.rubber()
	var steel := ShapeKit.steel()
	ShapeKit.extrude(p, ShapeKit.rrect(0.0, table_top * 0.5, 0.5, table_top, 0.012, 3), -0.35, 0.35, grey)                       # base casting
	ShapeKit.cylinder(p, 0.155, 0.012, ShapeKit.AY, Vector3(0, table_top + 0.001, 0.0), ShapeKit.steel(Color(0.52, 0.54, 0.58)))     # the turntable
	ToolModels.box(p, Vector3(0.05, 0.012, 0.17), Vector3(0, table_top + 0.002, 0.0), ShapeKit.rubber(Color(0.05, 0.05, 0.05)))      # the kerf insert slot
	# fence: two uprights with a gap for the blade
	for side in [-1, 1]:
		ToolModels.box(p, Vector3(0.3, 0.1, 0.03), Vector3(side * 0.2, table_top + 0.05, -0.235), grey)
	ToolModels.box(p, Vector3(0.1, 0.05, 0.03), Vector3(0, table_top + 0.025, -0.235), grey)
	# rear column and the hinge
	ShapeKit.extrude(p, [Vector2(-0.32, 0.04), Vector2(-0.22, 0.04), Vector2(-0.2, 0.3), Vector2(-0.31, 0.3)], -0.05, 0.05, green)
	ShapeKit.cylinder(p, 0.045, 0.14, ShapeKit.AX, Vector3(0, 0.28, -0.2), green)
	# angle scale and the front lock handle
	ToolModels.box(p, Vector3(0.28, 0.006, 0.02), Vector3(0, table_top + 0.003, 0.22), ShapeKit.steel(Color(0.85, 0.86, 0.88)))
	ShapeKit.cylinder(p, 0.014, 0.08, ShapeKit.AZ, Vector3(0.0, table_top * 0.6, 0.31), black)

## The pivoting arm of the mitre saw (child of `head`; the arm points back to the front along +Z): motor, guard, handle.
static func mitre_head(head: Node3D, blade: Node3D) -> void:
	var green := ShapeKit.plastic(GREEN)
	var black := ShapeKit.rubber()
	var steel := ShapeKit.steel()
	ShapeKit.extrude(head, ShapeKit.rrect(0.15, 0.04, 0.3, 0.09, 0.03, 4), -0.045, 0.045, green)                             # arm
	ShapeKit.cylinder(head, 0.05, 0.09, ShapeKit.AX, Vector3(0.0, 0.04, 0.34), green)                                         # motor can at the front
	var guard := ShapeKit.arc(0.2, -0.02, 0.145, 0.15, PI - 0.15, 14)
	ShapeKit.extrude(head, guard, -0.03, 0.03, ShapeKit.plastic(Color(0.16, 0.16, 0.18)))                                 # blade guard
	var handle: Array[Vector2] = [Vector2(0.32, 0.12), Vector2(0.34, 0.2), Vector2(0.4, 0.22), Vector2(0.44, 0.16), Vector2(0.4, 0.07), Vector2(0.38, 0.07), Vector2(0.4, 0.15), Vector2(0.38, 0.17), Vector2(0.36, 0.12)]
	ShapeKit.extrude(head, handle, -0.025, 0.025, black)                                                                      # D handle with trigger
	ShapeKit.extrude(head, ShapeKit.rrect(0.37, 0.12, 0.016, 0.04, 0.005, 2), -0.01, 0.01, ShapeKit.plastic(Color(0.9, 0.2, 0.15)))   # trigger switch
	ToolModels.box(head, Vector3(0.02, 0.02, 0.02), Vector3(0, 0.1, 0.34), black)

## 18 V framing nailer: nose toward -Z, the magazine runs along the underside.
static func nail_gun(p: Node3D) -> void:
	var yellow := ShapeKit.plastic(YELLOW)
	var black := ShapeKit.rubber()
	var steel := ShapeKit.steel()
	ShapeKit.cylinder(p, 0.034, 0.2, ShapeKit.AZ, Vector3(0, 0.0, -0.06), ShapeKit.plastic(Color(0.12, 0.12, 0.13)))             # barrel
	ShapeKit.cylinder(p, 0.036, 0.09, ShapeKit.AZ, Vector3(0, 0.0, 0.07), yellow)                                              # motor and flywheel housing
	ShapeKit.cylinder(p, 0.02, 0.07, ShapeKit.AZ, Vector3(0, -0.0, -0.185), steel, 0.012)                                      # the nose
	ShapeKit.cylinder(p, 0.008, 0.06, ShapeKit.AZ, Vector3(0, -0.02, -0.215), ShapeKit.steel(Color(0.5, 0.52, 0.56)))           # the contact tip
	var handle: Array[Vector2] = [Vector2(0.02, -0.025), Vector2(0.075, -0.025), Vector2(0.08, -0.115), Vector2(0.03, -0.115)]
	ShapeKit.extrude(p, handle, -0.019, 0.019, black)
	ShapeKit.extrude(p, [Vector2(0.075, -0.025), Vector2(0.095, -0.025), Vector2(0.1, -0.07), Vector2(0.078, -0.07)], -0.014, 0.014, ShapeKit.plastic(Color(0.3, 0.3, 0.32)))   # trigger guard
	# the magazine: a long angled box of collated nails under the barrel, and the nails showing in it
	var mag: Array[Vector2] = [Vector2(-0.19, -0.03), Vector2(0.03, -0.045), Vector2(0.03, -0.08), Vector2(-0.19, -0.05)]
	ShapeKit.extrude(p, mag, 0.012, 0.045, steel)
	for i in 14:
		ToolModels.box(p, Vector3(0.016, 0.002, 0.003), Vector3(0.0285, -0.035 - float(i) * 0.0008, -0.16 + i * 0.012), ShapeKit.steel(Color(0.85, 0.7, 0.4)))
	battery_block(p, [Vector2(0.03, -0.115), Vector2(0.14, -0.115), Vector2(0.136, -0.158), Vector2(0.036, -0.158)], -0.032, 0.032)
	ToolModels.box(p, Vector3(0.012, 0.016, 0.03), Vector3(0.0, 0.037, -0.08), ShapeKit.plastic(Color(0.9, 0.2, 0.15)))     # depth adjust wheel

## Removable 18 V battery pack: 0.07 wide, 0.06 tall, 0.1 deep, centred. Terminals face -Z, the latch is on top.
static func battery_pack(p: Node3D, band: Material) -> void:
	var black := ShapeKit.plastic(Color(0.12, 0.12, 0.13))
	ShapeKit.extrude(p, [Vector2(-0.05, -0.03), Vector2(0.05, -0.03), Vector2(0.05, 0.015), Vector2(0.035, 0.03), Vector2(-0.035, 0.03), Vector2(-0.05, 0.015)], -0.035, 0.035, black)
	ShapeKit.extrude(p, [Vector2(-0.035, 0.019), Vector2(0.035, 0.019), Vector2(0.034, 0.029), Vector2(-0.034, 0.029)], -0.0355, 0.0355, band)   # coloured top
	ShapeKit.extrude(p, ShapeKit.rrect(0.0, 0.034, 0.03, 0.01, 0.004, 2), -0.012, 0.012, ShapeKit.plastic(Color(0.2, 0.2, 0.22)))                   # release latch
	for i in 3:
		ToolModels.box(p, Vector3(0.006, 0.014, 0.012), Vector3(-0.014 + i * 0.014, -0.012, -0.053), ShapeKit.steel(Color(0.9, 0.75, 0.4)))     # terminals
	for i in 5:
		ToolModels.box(p, Vector3(0.0715, 0.003, 0.004), Vector3(0, -0.02 + i * 0.002, 0.0), black)      # moulded ribs (kept faint)

## Charger: a low rounded body with the pack slot on top and a charge light.
static func charger(p: Node3D) -> void:
	var black := ShapeKit.plastic(Color(0.12, 0.12, 0.13))
	ShapeKit.extrude(p, ShapeKit.rrect(0.0, 0.0, 0.2, 0.05, 0.014, 4), -0.08, 0.08, black)
	ShapeKit.extrude(p, ShapeKit.rrect(0.0, -0.012, 0.202, 0.008, 0.003, 2), -0.081, 0.081, ShapeKit.plastic(YELLOW))        # yellow base band
	ToolModels.box(p, Vector3(0.082, 0.014, 0.112), Vector3(0, 0.03, 0.0), ShapeKit.rubber(Color(0.05, 0.05, 0.05)))      # the slot
	for side in [-1, 1]:
		ToolModels.box(p, Vector3(0.006, 0.02, 0.1), Vector3(side * 0.045, 0.034, 0), black)              # slot rails
	ToolModels.box(p, Vector3(0.012, 0.004, 0.012), Vector3(0.06, 0.026, -0.085), ShapeKit.mat(Color(0.2, 1.0, 0.3), 0.0, 0.3))   # charge light
	ShapeKit.cylinder(p, 0.008, 0.04, ShapeKit.AZ, Vector3(0, -0.005, 0.115), ShapeKit.rubber())          # the mains lead strain relief

## Ratchet tie-down strap: coiled webbing, ratchet buckle with a long handle, and a hook on the end.
static func tie_strap(p: Node3D) -> void:
	var orange := ShapeKit.plastic(Color(1.0, 0.5, 0.1))
	var black := ShapeKit.rubber(Color(0.1, 0.1, 0.11))
	var steel := ShapeKit.steel(Color(0.7, 0.72, 0.76))
	ShapeKit.cylinder(p, 0.036, 0.052, ShapeKit.AX, Vector3(0, 0, 0.05), orange)                        # the coiled webbing
	ShapeKit.cylinder(p, 0.038, 0.004, ShapeKit.AX, Vector3(0.027, 0, 0.05), ShapeKit.plastic(Color(0.9, 0.4, 0.05)))
	ShapeKit.cylinder(p, 0.038, 0.004, ShapeKit.AX, Vector3(-0.027, 0, 0.05), ShapeKit.plastic(Color(0.9, 0.4, 0.05)))
	var buckle: Array[Vector2] = [Vector2(-0.07, -0.025), Vector2(-0.01, -0.03), Vector2(0.0, 0.0), Vector2(-0.01, 0.03), Vector2(-0.07, 0.028)]
	ShapeKit.extrude(p, buckle, -0.018, 0.018, steel)                                                    # ratchet frame
	ShapeKit.cylinder(p, 0.012, 0.045, ShapeKit.AX, Vector3(0, 0.0, -0.045), ShapeKit.steel(Color(0.5, 0.52, 0.56)))        # the ratchet drum
	var lever: Array[Vector2] = [Vector2(-0.05, 0.028), Vector2(0.04, 0.05), Vector2(0.06, 0.044), Vector2(-0.04, 0.02)]
	ShapeKit.extrude(p, lever, -0.012, 0.012, black)                                                     # the handle
	var hook := ShapeKit.arc(-0.115, -0.03, 0.027, PI * 0.5, PI * 1.65, 12)       # a C-shaped hook: outer edge going round...
	var inner := ShapeKit.arc(-0.115, -0.03, 0.015, PI * 0.5, PI * 1.65, 12)
	inner.reverse()
	hook.append_array(inner)                                                           # ...and back along the inner edge
	ShapeKit.extrude(p, hook, -0.006, 0.006, steel)
	ShapeKit.extrude(p, ShapeKit.rrect(-0.092, 0.0, 0.05, 0.012, 0.004, 2), -0.006, 0.006, steel)     # the flat shank into the buckle

## Sharpening stone: a bonded stone sitting in a wooden tray.
static func sharpening_stone(p: Node3D) -> void:
	var wood := ShapeKit.mat(Color(0.55, 0.38, 0.2), 0.0, 0.8)
	ShapeKit.extrude(p, ShapeKit.rrect(0.0, 0.01, 0.06, 0.02, 0.004, 2), -0.1, 0.1, wood)                # the tray
	ShapeKit.extrude(p, ShapeKit.rrect(0.0, 0.025, 0.05, 0.016, 0.004, 2), -0.092, 0.092, ShapeKit.mat(Color(0.62, 0.6, 0.55), 0.0, 1.0))   # the stone
	ShapeKit.extrude(p, ShapeKit.rrect(0.0, 0.019, 0.051, 0.004, 0.001, 1), -0.0925, 0.0925, ShapeKit.mat(Color(0.36, 0.34, 0.3), 0.0, 1.0))


## A modern framing hammer: forged steel head with a milled face, a straight rip claw with a nail slot and a magnetic
## nail starter, an orange fibreglass shaft and a black rubber grip with a steel butt. Grip at the origin, shaft along +Y,
## the face toward -Z and the claw toward +Z (the frame the Hammer tool documents).
## A premade CC0 claw hammer (Innerscene "Claw Strike - Claw Hammer"): turned so the handle runs along +Y with the head at
## the top, the striking face towards -Z and the claw towards +Z. True when it was used.
const HAMMER_MODEL := "res://assets/models/innerscene/hammer_b.glb"
const HAMMER_SCALE := 1.0
const HAMMER_OFFSET := Vector3(0.027, 0.10, -0.017)
static func _premade_hammer(p: Node3D) -> bool:
	var model := ToolModels.load_model(HAMMER_MODEL, Vector3.ZERO, Vector3.ONE, Vector3.ZERO)
	if model == null:
		return false
	model.name = "Premade"
	var inst := model.get_child(0) as Node3D
	var turn := Basis(Vector3.UP, deg_to_rad(-90.0)) * Basis(Vector3.RIGHT, deg_to_rad(90.0))
	inst.transform = Transform3D(turn.scaled(Vector3.ONE * HAMMER_SCALE), HAMMER_OFFSET)
	# a modern hammer: the wooden shaft is dressed as an orange fibreglass one
	var orange := ShapeKit.plastic(Color(1.0, 0.45, 0.08))
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		for k in mesh.get_surface_count():
			var mat := mesh.surface_get_material(k)
			if mat != null and (mat.resource_name.to_lower().contains("ash") or mat.resource_name.to_lower().contains("grain")):
				(mi as MeshInstance3D).set_surface_override_material(k, orange)
	p.add_child(model)
	return true

static func hammer(p: Node3D) -> void:
	if _premade_hammer(p):
		return
	var steel := ShapeKit.mat(Color(0.8, 0.82, 0.86), 0.7, 0.25)
	var dark := ShapeKit.mat(Color(0.18, 0.19, 0.21), 0.6, 0.4)
	var rubber := ShapeKit.rubber()
	var orange := ShapeKit.plastic(Color(1.0, 0.45, 0.08))
	# grip: rubber, a little fatter in the middle, orange finger rings, steel butt cap
	ShapeKit.cylinder(p, 0.0155, 0.13, ShapeKit.AY, Vector3(0, 0.0, 0), rubber, 0.0135)
	for i in 3:
		ShapeKit.cylinder(p, 0.0163, 0.008, ShapeKit.AY, Vector3(0, -0.035 + i * 0.03, 0), orange)
	ShapeKit.cylinder(p, 0.0185, 0.008, ShapeKit.AY, Vector3(0, -0.069, 0), steel)
	ShapeKit.cylinder(p, 0.0135, 0.014, ShapeKit.AY, Vector3(0, 0.07, 0), rubber, 0.0105)       # the grip runs out into the shaft
	# shaft up to the head
	ShapeKit.cylinder(p, 0.0095, 0.13, ShapeKit.AY, Vector3(0, 0.134, 0), orange)
	ShapeKit.cylinder(p, 0.0102, 0.006, ShapeKit.AY, Vector3(0, 0.168, 0), dark)
	# head: the poll and eye block, the neck into the face, the claw
	ShapeKit.extrude(p, ShapeKit.rrect(-0.004, 0.19, 0.05, 0.038, 0.009, 4), -0.0135, 0.0135, steel)
	ShapeKit.cylinder(p, 0.0148, 0.046, ShapeKit.AZ, Vector3(0, 0.19, -0.06), steel, 0.0118)                # neck and face
	ShapeKit.cylinder(p, 0.0151, 0.006, ShapeKit.AZ, Vector3(0, 0.19, -0.0895), dark)                       # the face itself
	for i in 5:
		ToolModels.box(p, Vector3(0.027, 0.0007, 0.001), Vector3(0, 0.19 - 0.0115 + i * 0.0058, -0.0928), steel)     # milled waffle
		ToolModels.box(p, Vector3(0.0007, 0.027, 0.001), Vector3(-0.0115 + i * 0.0058, 0.19, -0.0928), steel)
	var claw: Array[Vector2] = [Vector2(0.015, 0.2085), Vector2(0.06, 0.2035), Vector2(0.095, 0.19), Vector2(0.111, 0.172), Vector2(0.105, 0.167), Vector2(0.085, 0.174), Vector2(0.055, 0.18), Vector2(0.015, 0.174)]
	ShapeKit.extrude(p, claw, -0.0115, 0.0115, steel)
	ToolModels.box(p, Vector3(0.0055, 0.02, 0.055), Vector3(0, 0.182, 0.088), dark)                         # the nail slot between the claws
	ToolModels.box(p, Vector3(0.007, 0.004, 0.022), Vector3(0, 0.2105, -0.035), dark)                       # magnetic nail starter: a slot...
	ToolModels.box(p, Vector3(0.011, 0.0035, 0.012), Vector3(0, 0.2105, -0.035), ShapeKit.mat(Color(0.5, 0.5, 0.55), 0.8, 0.3))   # ...and its magnet
	ToolModels.box(p, Vector3(0.0276, 0.012, 0.004), Vector3(0, 0.19, -0.005), orange)                      # a coloured band across the head


## A frame winch: a heavy base with two cheeks, a cable drum (the "Drum" child turns), a hand crank and a gear.
static func winch(p: Node3D) -> void:
	var yellow := ShapeKit.plastic(Color(1.0, 0.8, 0.1))
	var steel := ShapeKit.steel()
	var black := ShapeKit.rubber()
	var dark := ShapeKit.plastic(Color(0.2, 0.2, 0.23))
	ToolModels.box(p, Vector3(0.5, 0.03, 0.34), Vector3(0, 0.015, 0), yellow)                             # base plate
	for side in [-1, 1]:
		ShapeKit.extrude(p, [Vector2(-0.14, 0.03), Vector2(0.14, 0.03), Vector2(0.1, 0.3), Vector2(-0.1, 0.3)], side * 0.12 - 0.01, side * 0.12 + 0.01, yellow)     # the cheek plates
		ToolModels.box(p, Vector3(0.04, 0.03, 0.06), Vector3(side * 0.2, 0.015, 0.1), black)               # feet
		ToolModels.box(p, Vector3(0.04, 0.03, 0.06), Vector3(side * 0.2, 0.015, -0.1), black)
	var drum := Node3D.new()
	drum.name = "Drum"
	drum.position = Vector3(0, 0.17, 0)
	p.add_child(drum)
	ShapeKit.cylinder(drum, 0.07, 0.22, ShapeKit.AX, Vector3.ZERO, steel)                                  # the drum
	ShapeKit.cylinder(drum, 0.078, 0.18, ShapeKit.AX, Vector3.ZERO, ShapeKit.plastic(Color(0.95, 0.75, 0.15)))        # the cable wound on it
	ShapeKit.cylinder(drum, 0.085, 0.01, ShapeKit.AX, Vector3(0.1, 0, 0), steel)                            # flanges
	ShapeKit.cylinder(drum, 0.085, 0.01, ShapeKit.AX, Vector3(-0.1, 0, 0), steel)
	ShapeKit.cylinder(drum, 0.045, 0.04, ShapeKit.AX, Vector3(0.14, 0, 0), dark)                           # the gearbox on one side
	ToolModels.box(drum, Vector3(0.02, 0.012, 0.16), Vector3(0.17, 0, 0.08), steel)                      # the crank arm
	ShapeKit.cylinder(drum, 0.014, 0.07, ShapeKit.AX, Vector3(0.19, 0, 0.16), black)                       # and its handle
	ToolModels.box(p, Vector3(0.04, 0.012, 0.04), Vector3(0, 0.3, 0.0), dark)                              # the fairlead on top


## A speed square: a thin aluminium right triangle, 200 mm legs, with a fence lip along the long leg (+Z) and tick
## marks. The right-angle corner is the origin; the legs run along +Z (the fence) and +Y; the face is across X.
static func rafter_square(p: Node3D) -> void:
	var alu := ShapeKit.mat(Color(0.86, 0.5, 0.12), 0.35, 0.4)
	var steel := ShapeKit.steel()
	var black := ShapeKit.rubber()
	ShapeKit.extrude(p, [Vector2(0.0, 0.0), Vector2(0.2, 0.0), Vector2(0.0, 0.2)], -0.0015, 0.0015, alu)         # the triangle (z, y)
	ShapeKit.extrude(p, [Vector2(0.0, 0.0), Vector2(0.2, 0.0), Vector2(0.2, 0.012), Vector2(0.0, 0.012)], -0.0045, 0.0045, steel)      # the fence lip along the long leg
	for i in range(1, 20):
		var len := 0.012 if i % 5 == 0 else 0.007
		ToolModels.box(p, Vector3(0.0034, len, 0.0008), Vector3(0, 0.013 + len * 0.5, i * 0.01), black)             # ticks along the fence
