class_name NpcDetail
extends RefCounted
## Shaped body parts for NPCs, built from lathe profiles and a few primitives (no downloaded
## models): a head with a jaw, brow, nose and ears at human proportions (about 15 cm wide),
## a torso that narrows at the waist, hands with fingers and a thumb, shoes with a rounded toe.
## Only the look changes; hit boxes, bones and the fracture/deform system are the same as before.

## Lathe profile (radius, height) of a head centred on the skull; scaled in x/z by the caller.
static func head_profile(female: bool) -> PackedVector2Array:
	var jaw := 0.054 if female else 0.062
	var chin := 0.026 if female else 0.032
	return PackedVector2Array([
		Vector2(0.0, -0.118), Vector2(chin, -0.113), Vector2(jaw, -0.098), Vector2(0.080, -0.07),
		Vector2(0.095, -0.03), Vector2(0.102, 0.01), Vector2(0.108, 0.05), Vector2(0.100, 0.088),
		Vector2(0.078, 0.113), Vector2(0.040, 0.125), Vector2(0.0, 0.128)])

## Torso profile in spine space (radius, height) before the width/depth scaling. The waist is
## narrower than the hips and chest; women are narrower at the waist and wider at the hip.
static func torso_profile(hs: float, female: bool) -> PackedVector2Array:
	var waist := 0.118 if female else 0.132
	var hip := 0.152 if female else 0.146
	var chest := 0.150 if female else 0.158
	return PackedVector2Array([
		Vector2(0.0, -0.07 * hs), Vector2(0.115, -0.065 * hs), Vector2(hip, -0.02 * hs), Vector2(hip * 0.99, 0.05 * hs),
		Vector2(waist, 0.15 * hs), Vector2(waist * 1.06, 0.24 * hs), Vector2(chest * 0.97, 0.33 * hs),
		Vector2(chest, 0.40 * hs), Vector2(chest * 0.95, 0.44 * hs), Vector2(0.105, 0.47 * hs),
		Vector2(0.065, 0.492 * hs), Vector2(0.0, 0.5 * hs)])

static func head(parent: Node3D, skin: Material, female: bool) -> MeshInstance3D:
	return MeshKit.add(parent, MeshKit.lathe(head_profile(female), 24), skin, Vector3.ZERO, Vector3.ZERO, Vector3(0.74, 1.0, 0.93))

## A cap of hair (or hat) that follows the skull above `ymin` (relative to head centre), `t` thick,
## tilted so the hairline sits higher at the front than at the nape.
static func hair_cap(parent: Node3D, mat: Material, y0: float, ymin: float, t: float, tilt_deg: float, female: bool = false) -> MeshInstance3D:
	var base := head_profile(female)
	var prof := PackedVector2Array()
	for i in base.size() - 1:
		var p0: Vector2 = base[i]
		var p1: Vector2 = base[i + 1]
		if p1.y < ymin:
			continue
		if prof.is_empty():
			var k := inverse_lerp(p0.y, p1.y, ymin) if p1.y != p0.y else 0.0
			prof.append(Vector2(lerpf(p0.x, p1.x, k) + t, ymin))
		prof.append(Vector2(p1.x + t, p1.y) if p1.x > 0.0 else Vector2(0.0, p1.y + t))
	return MeshKit.add(parent, MeshKit.lathe(prof, 24), mat, Vector3(0, y0, 0.004), Vector3(tilt_deg, 0, 0), Vector3(0.74, 1.0, 0.93))

## Nose (bridge, tip with wings), ears and brow ridge on the face node (face looks along -Z).
static func face_shape(face: Node3D, skin: Material, y0: float, female: bool) -> void:
	MeshKit.add(face, MeshKit.capsule(0.0105, 0.05, 8), skin, Vector3(0, y0 - 0.012, -0.093), Vector3(-14, 0, 0), Vector3(0.85, 1.0, 0.95))
	MeshKit.add(face, MeshKit.sphere(0.0135, 10, 6), skin, Vector3(0, y0 - 0.036, -0.106), Vector3.ZERO, Vector3(1.0, 0.85, 0.95))
	MeshKit.add(face, MeshKit.sphere(0.0085, 8, 4), skin, Vector3(0, y0 - 0.039, -0.098), Vector3.ZERO, Vector3(2.6, 0.8, 0.9))
	for s in [-1.0, 1.0]:
		MeshKit.add(face, MeshKit.sphere(0.022, 10, 6), skin, Vector3(s * 0.074, y0 - 0.004, 0.006), Vector3(0, 0, s * 10.0), Vector3(0.38, 1.0, 0.62))
	if not female:
		MeshKit.add(face, MeshKit.capsule(0.011, 0.1, 8), skin, Vector3(0, y0 + 0.037, -0.088), Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.8))

## Eye: white, coloured iris, pupil and a small highlight. `ex` is the x offset of this eye.
static func eye(face: Node3D, ex: float, y: float, iris: Color) -> void:
	MeshKit.add(face, MeshKit.sphere(0.0125, 12, 8), Mats.m("eye_white"), Vector3(ex, y, -0.083))
	MeshKit.add(face, MeshKit.sphere(0.0075, 10, 6), Mats.paint(iris, 0.15, 0.0), Vector3(ex, y, -0.0945), Vector3.ZERO, Vector3(1, 1, 0.45))
	MeshKit.add(face, MeshKit.sphere(0.0038, 8, 4), Mats.m("eye_dark"), Vector3(ex, y, -0.0972), Vector3.ZERO, Vector3(1, 1, 0.4))
	var hl := MeshKit.add(face, MeshKit.sphere(0.0013, 6, 3), Mats.m("eye_highlight"), Vector3(ex + 0.0025, y + 0.0035, -0.0985))
	hl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Lips: two pads, children of the mouth node (which scales to open the mouth).
static func lips(mouth: Node3D, skin_color: Color, female: bool) -> void:
	var lip := Mats.paint(skin_color.darkened(0.12).lerp(Color(0.62, 0.28, 0.28), 0.45 if female else 0.3), 0.5, 0.0)
	MeshKit.add(mouth, MeshKit.capsule(0.0065, 0.046, 8), lip, Vector3(0, 0.004, 0.0), Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.8))
	MeshKit.add(mouth, MeshKit.capsule(0.0075, 0.04, 8), lip, Vector3(0, -0.006, 0.001), Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.8))
	MeshKit.add(mouth, MeshKit.box(Vector3(0.04, 0.003, 0.004)), Mats.m("mouth"), Vector3(0, -0.001, -0.004))

## Eyelashes (women): a thin dark bar on the lid edge.
static func lashes(lid: Node3D) -> void:
	MeshKit.add(lid, MeshKit.box(Vector3(0.03, 0.003, 0.004)), Mats.m("eye_dark"), Vector3(0, -0.037, -0.011))

## A hand: four fingers and a two-segment thumb on the palm box. `hand_node` hangs along -Y.
static func hand(hand_node: Node3D, skin: Material, side: String) -> void:
	var sgn := -1.0 if side == "l" else 1.0           # medial side is toward the body
	var xs := [-0.026, -0.0088, 0.0088, 0.026]
	var lens := [0.056, 0.068, 0.066, 0.05]
	for i in 4:
		var len_f: float = lens[i]
		var f := MeshKit.add(hand_node, MeshKit.capsule(0.0088, len_f, 6), skin, Vector3(xs[i], -0.04 - len_f * 0.46, -0.003), Vector3(-9.0, 0, 0))
		f.name = "finger"
	var th := MeshKit.add(hand_node, MeshKit.capsule(0.0108, 0.05, 6), skin, Vector3(-sgn * 0.04, -0.012, -0.012), Vector3(-22, 0, -sgn * 18.0))
	th.name = "thumb"
	MeshKit.add(th, MeshKit.capsule(0.0098, 0.036, 6), skin, Vector3(0, -0.036, -0.006), Vector3(-20, 0, 0)).name = "thumb2"

## Shoe: rounded toe cap, heel and a collar, children of the (smaller) shoe box.
static func shoe(shoe_node: Node3D, mat: Material) -> void:
	MeshKit.add(shoe_node, MeshKit.sphere(0.05, 12, 6), mat, Vector3(0, 0.0, -0.07), Vector3.ZERO, Vector3(0.92, 0.7, 1.1))
	MeshKit.add(shoe_node, MeshKit.sphere(0.045, 10, 5), mat, Vector3(0, 0.0, 0.07), Vector3.ZERO, Vector3(1.0, 0.8, 0.9))
	MeshKit.add(shoe_node, MeshKit.cyl(0.054, 0.058, 0.03, 12), mat, Vector3(0, 0.044, 0.04))

## Shoulder, chest and rear shaping on top of the torso lathe (marked as "shape" for LOD).
static func torso_extras(spine: Node3D, pelvis: Node3D, shirt: Material, pants: Material, hs: float, bw: float, female: bool) -> void:
	MeshKit.add(spine, MeshKit.torus(0.05, 0.074, 16), shirt, Vector3(0, 0.495 * hs, 0)).name = "collar"
	for s in [-1.0, 1.0]:
		MeshKit.add(spine, MeshKit.capsule(0.04, 0.17, 8), shirt, Vector3(s * 0.1 * bw, 0.478 * hs, 0.0), Vector3(0, 0, s * 65.0)).name = "shape"
		var r := 0.062 if female else 0.055
		var y := 0.345 if female else 0.375
		var zc := -0.083 if female else -0.095
		MeshKit.add(spine, MeshKit.sphere(r, 12, 8), shirt, Vector3(s * 0.066 * bw, y * hs, zc), Vector3.ZERO, Vector3(1.0, 0.8 if female else 0.6, 0.72 if female else 0.45)).name = "shape"
		MeshKit.add(pelvis, MeshKit.sphere(0.087, 12, 8), pants, Vector3(s * 0.062 * bw, -0.035, 0.05), Vector3.ZERO, Vector3(0.95, 1.0, 0.85)).name = "shape"

## Deltoid on the upper arm.
static func deltoid(upper_arm: Node3D, shirt: Material, r: float) -> void:
	MeshKit.add(upper_arm, MeshKit.sphere(r * 1.2, 12, 8), shirt, Vector3(0, -0.01, 0)).name = "shape"

## Calf bulge on the shin (pants material).
static func calf(shin: Node3D, pants: Material, lt: float, hs: float) -> void:
	MeshKit.add(shin, MeshKit.sphere(0.056 * lt, 10, 6), pants, Vector3(0, -0.1 * hs, 0.026), Vector3.ZERO, Vector3(1.0, 1.7, 1.0)).name = "shape"

## Sets a distance cut-off on every mesh under `root` (small detail stops drawing far away).
static func lod(root: Node, dist: float) -> void:
	for c in root.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).visibility_range_end = dist
		lod(c, dist)
