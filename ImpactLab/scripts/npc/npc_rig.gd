class_name NpcRig
extends Node3D
## Procedural humanoid: 11 bones, detailed clothing pieces, an expressive face
## (eyelids, brows, mouth for lip-sync), limb hitboxes, and procedural animation
## that blends locomotion, injuries, breathing and impact flinches.
## The character faces -Z, origin at the feet.

const BONES := ["pelvis", "spine", "head", "upper_arm_l", "lower_arm_l", "upper_arm_r", "lower_arm_r", "thigh_l", "shin_l", "thigh_r", "shin_r"]
const PARENT := {"pelvis": "", "spine": "pelvis", "head": "spine", "upper_arm_l": "spine", "lower_arm_l": "upper_arm_l",
	"upper_arm_r": "spine", "lower_arm_r": "upper_arm_r", "thigh_l": "pelvis", "shin_l": "thigh_l", "thigh_r": "pelvis", "shin_r": "thigh_r"}
const REGION := {"pelvis": "torso", "spine": "torso", "head": "head", "upper_arm_l": "arm_l", "lower_arm_l": "arm_l",
	"upper_arm_r": "arm_r", "lower_arm_r": "arm_r", "thigh_l": "leg_l", "shin_l": "leg_l", "thigh_r": "leg_r", "shin_r": "leg_r"}
const MASS := {"pelvis": 12.0, "spine": 16.0, "head": 5.0, "upper_arm_l": 2.4, "lower_arm_l": 1.8, "upper_arm_r": 2.4,
	"lower_arm_r": 1.8, "thigh_l": 8.0, "shin_l": 4.5, "thigh_r": 8.0, "shin_r": 4.5}

var bones: Dictionary = {}     # name -> Node3D (animated pivot)
var vis: Dictionary = {}       # name -> Node3D (visual container, moves to ragdoll bodies)
var rest: Dictionary = {}      # name -> Vector3
var shapes: Dictionary = {}    # name -> [Shape3D, Transform3D]
var hitboxes: Dictionary = {}  # name -> Hitbox
var targets: Dictionary = {}   # name -> Vector3 euler target
var is_dummy := false
var hs := 1.0
var bw := 1.0
var pelvis_offset := Vector3.ZERO
var _pelvis_offset_target := Vector3.ZERO

# face
var _lid_l: Node3D
var _lid_r: Node3D
var _brow_l: Node3D
var _brow_r: Node3D
var _mouth: Node3D
var _face_root: Node3D
var expression := "neutral"
var mouth_open := 0.0
var _lid := 0.1
var _blink_t := 2.0
var _brow_rot := 0.0
var _brow_y := 0.0
var _mouth_w := 1.0
var _mouth_base := 0.0
var flinch := Vector3.ZERO
## Medical modifiers set by the NPC from its Patient: {"func": {arm_l, arm_r, leg_l, leg_r}, "rom": {bone: 0..1},
## "splint": {arm_l, arm_r, leg_l, leg_r}, "collar": bool, "sway": 0..1, "hunch": 0..1, "support": "l"/"r"/""}
var med: Dictionary = {}
## stand, sit_floor, sit_chair, sit_up, lie. Smoothly blended; lie/sit_up tilt the whole rig.
var posture := "stand"
## Skeletal deformity of fractured limbs. A limb is split in two halves the first time it needs to
## bend (so uninjured characters keep the cheaper single-mesh limbs).
const DEFORM_MAP := {"upper_arm_l": ["humerus_l"], "lower_arm_l": ["radius_l", "ulna_l"], "upper_arm_r": ["humerus_r"], "lower_arm_r": ["radius_r", "ulna_r"],
	"thigh_l": ["femur_l"], "shin_l": ["tibia_l", "fibula_l"], "thigh_r": ["femur_r"], "shin_r": ["tibia_r", "fibula_r"]}
const CHILD_OF := {"upper_arm_l": "lower_arm_l", "upper_arm_r": "lower_arm_r", "thigh_l": "shin_l", "thigh_r": "shin_r"}
var split_count := 0
var _limb: Dictionary = {}       # bone -> {mesh, mat, cy, H, r, seg, extras}
var _dist: Dictionary = {}       # bone -> distal half container
var _def_goal: Dictionary = {}   # bone -> Vector4(bend_x, bend_z, twist, shortening)
var _def_cur: Dictionary = {}
var _chain_r: Dictionary = {}    # child bone -> Basis currently applied on top of its animated rotation
var _tilt := 0.0

func build(app: Dictionary, owner_npc: Node = null) -> void:
	is_dummy = app.get("dummy", false)
	hs = float(app.get("height", 1.0))
	bw = float(app.get("build", 1.0))
	var skin := Mats.m("dummy") if is_dummy else Mats.skin(app.get("skin", Color(0.8, 0.62, 0.5)))
	var shirt := Mats.m("dummy") if is_dummy else Mats.fabric(app.get("shirt", Color(0.2, 0.3, 0.5)))
	var pants := Mats.m("dummy") if is_dummy else Mats.fabric(app.get("pants", Color(0.15, 0.15, 0.2)))
	var shoes := Mats.m("dummy_joint") if is_dummy else Mats.paint(app.get("shoes", Color(0.08, 0.07, 0.06)), 0.7, 0.0)
	var hair := Mats.fabric(app.get("hair", Color(0.1, 0.07, 0.05)))
	rest = {
		"pelvis": Vector3(0, 0.98 * hs, 0), "spine": Vector3(0, 0.1 * hs, 0), "head": Vector3(0, 0.5 * hs, 0),
		"upper_arm_l": Vector3(-0.215 * bw, 0.44 * hs, 0), "lower_arm_l": Vector3(0, -0.29 * hs, 0),
		"upper_arm_r": Vector3(0.215 * bw, 0.44 * hs, 0), "lower_arm_r": Vector3(0, -0.29 * hs, 0),
		"thigh_l": Vector3(-0.1 * bw, -0.03 * hs, 0), "shin_l": Vector3(0, -0.44 * hs, 0),
		"thigh_r": Vector3(0.1 * bw, -0.03 * hs, 0), "shin_r": Vector3(0, -0.44 * hs, 0),
	}
	for b in BONES:
		var n := Node3D.new()
		n.name = b
		n.position = rest[b]
		var parent_name: String = PARENT[b]
		if parent_name == "":
			add_child(n)
		else:
			(bones[parent_name] as Node3D).add_child(n)
		bones[b] = n
		var v := Node3D.new()
		v.name = "vis_" + b
		n.add_child(v)
		vis[b] = v
		targets[b] = Vector3.ZERO
	# ---- pelvis
	_shape("pelvis", _box_shape(Vector3(0.3 * bw, 0.2, 0.2)), Vector3.ZERO)
	MeshKit.add(vis["pelvis"], MeshKit.capsule(0.11, 0.32 * bw, 12), pants, Vector3(0, 0, 0), Vector3(0, 0, 90), Vector3(1, 1, 0.95))
	if not is_dummy:
		MeshKit.add(vis["pelvis"], MeshKit.cyl(0.152 * bw, 0.152 * bw, 0.04, 16), Mats.paint(Color(0.1, 0.08, 0.06), 0.5, 0.2), Vector3(0, 0.085, 0), Vector3.ZERO, Vector3(1, 1, 0.72))
	# ---- spine / torso
	_shape("spine", _box_shape(Vector3(0.3 * bw, 0.44 * hs, 0.2)), Vector3(0, 0.22 * hs, 0))
	MeshKit.add(vis["spine"], MeshKit.capsule(0.15, 0.52 * hs, 14), shirt, Vector3(0, 0.23 * hs, 0), Vector3.ZERO, Vector3(1.12 * bw, 1, 0.74))
	MeshKit.add(vis["spine"], MeshKit.capsule(0.07, 0.42 * bw, 10), shirt, Vector3(0, 0.42 * hs, 0), Vector3(0, 0, 90))
	if not is_dummy:
		MeshKit.add(vis["spine"], MeshKit.cyl(0.062, 0.07, 0.05, 12), shirt, Vector3(0, 0.49 * hs, 0))
	# ---- head
	_shape("head", _sphere_shape(0.125), Vector3(0, 0.15 * hs, 0))
	MeshKit.add(vis["head"], MeshKit.cyl(0.05, 0.055, 0.12, 10), skin, Vector3(0, 0.03, 0))
	MeshKit.add(vis["head"], MeshKit.sphere(0.11, 20, 12), skin, Vector3(0, 0.15 * hs, 0), Vector3.ZERO, Vector3(0.9, 1.1, 1.0))
	if is_dummy:
		for s in [-1.0, 1.0]:
			var mk := MeshKit.add(vis["head"], MeshKit.cyl(0.03, 0.03, 0.01, 16), Mats.m("dummy_joint"), Vector3(s * 0.099, 0.15 * hs, 0), Vector3(0, 0, 90))
			mk.name = "marker"
		_face_root = null
	else:
		_build_face(skin, hair, app.get("female", false))
	# ---- arms
	for side in ["l", "r"]:
		var ua: String = "upper_arm_" + side
		var la: String = "lower_arm_" + side
		_shape(ua, _capsule_shape(0.055, 0.32 * hs), Vector3(0, -0.145 * hs, 0))
		_reg_limb(ua, MeshKit.add(vis[ua], MeshKit.capsule(0.056, 0.32 * hs, 10), shirt, Vector3(0, -0.14 * hs, 0)), shirt, -0.14 * hs, 0.32 * hs, 0.056, 10, [])
		_shape(la, _capsule_shape(0.045, 0.37 * hs), Vector3(0, -0.165 * hs, 0))
		var forearm := MeshKit.add(vis[la], MeshKit.capsule(0.043, 0.29 * hs, 10), skin, Vector3(0, -0.13 * hs, 0))
		var hand := MeshKit.add(vis[la], MeshKit.box(Vector3(0.055, 0.085, 0.03)), skin, Vector3(0, -0.31 * hs, -0.005))
		_reg_limb(la, forearm, skin, -0.13 * hs, 0.29 * hs, 0.043, 10, [hand])
		MeshKit.add(hand, MeshKit.capsule(0.012, 0.07, 6), skin, Vector3(0.0 if side == "l" else 0.0, 0.0, -0.025), Vector3(0, 0, 0))
		if is_dummy:
			MeshKit.add(vis[ua], MeshKit.sphere(0.05, 10, 6), Mats.m("dummy_joint"))
			MeshKit.add(vis[la], MeshKit.sphere(0.045, 10, 6), Mats.m("dummy_joint"))
	# ---- legs
	for side in ["l", "r"]:
		var th: String = "thigh_" + side
		var sh: String = "shin_" + side
		_shape(th, _capsule_shape(0.075, 0.46 * hs), Vector3(0, -0.22 * hs, 0))
		_reg_limb(th, MeshKit.add(vis[th], MeshKit.capsule(0.078, 0.48 * hs, 12), pants, Vector3(0, -0.21 * hs, 0)), pants, -0.21 * hs, 0.48 * hs, 0.078, 12, [])
		_shape(sh, _capsule_shape(0.062, 0.44 * hs), Vector3(0, -0.2 * hs, 0))
		var shin_mesh := MeshKit.add(vis[sh], MeshKit.capsule(0.062, 0.44 * hs, 12), pants, Vector3(0, -0.2 * hs, 0))
		var shoe := MeshKit.add(vis[sh], MeshKit.box(Vector3(0.1, 0.085, 0.26)), shoes, Vector3(0, -0.405 * hs, -0.05))
		var extras: Array = [shoe]
		if not is_dummy:
			extras.append(MeshKit.add(vis[sh], MeshKit.box(Vector3(0.104, 0.02, 0.264)), Mats.paint(Color(0.85, 0.85, 0.82), 0.8, 0.0), Vector3(0, -0.44 * hs, -0.05)))
		_reg_limb(sh, shin_mesh, pants, -0.2 * hs, 0.44 * hs, 0.062, 12, extras)
		if is_dummy:
			MeshKit.add(vis[sh], MeshKit.sphere(0.062, 10, 6), Mats.m("dummy_joint"))
	# hitboxes
	if owner_npc != null:
		for b in BONES:
			var hb := Hitbox.new()
			hb.npc = owner_npc
			hb.bone = b
			hb.region = REGION[b]
			hb.collision_layer = Layers.HITBOX
			hb.collision_mask = 0
			hb.monitoring = false
			hb.monitorable = true
			var cs := CollisionShape3D.new()
			cs.shape = shapes[b][0]
			cs.transform = shapes[b][1]
			hb.add_child(cs)
			(vis[b] as Node3D).add_child(hb)
			hitboxes[b] = hb
	# Detail meshes stop rendering at a distance (LOD)
	var lod := float(Settings.g("lod_bias", 1.0))
	if _face_root:
		for c in _face_root.get_children():
			if c is GeometryInstance3D:
				c.visibility_range_end = 14.0 * lod

func _reg_limb(b: String, mesh: MeshInstance3D, mat: Material, cy: float, H: float, r: float, seg: int, extras: Array) -> void:
	_limb[b] = {"mesh": mesh, "mat": mat, "cy": cy, "H": H, "r": r, "seg": seg, "extras": extras}

## Splits a limb into a proximal and a distal half (once) so the distal half can bend about the fracture.
func _ensure_split(b: String) -> bool:
	if _dist.has(b):
		return true
	if not _limb.has(b):
		return false
	var info: Dictionary = _limb[b]
	var v: Node3D = vis[b]
	var old: MeshInstance3D = info["mesh"]
	if is_instance_valid(old):
		old.queue_free()
	var cy: float = info["cy"]
	var H: float = info["H"]
	var r: float = info["r"]
	var q := (H * 0.5 - r) * 0.5
	var pr := Node3D.new()
	pr.name = "prox"
	v.add_child(pr)
	var ds := Node3D.new()
	ds.name = "dist"
	v.add_child(ds)
	MeshKit.add(pr, MeshKit.capsule(r, H * 0.5 + r, int(info["seg"])), info["mat"], Vector3(0, cy + q, 0))
	MeshKit.add(ds, MeshKit.capsule(r, H * 0.5 + r, int(info["seg"])), info["mat"], Vector3(0, cy - q, 0))
	for e in info["extras"]:
		if is_instance_valid(e):
			var keep: Transform3D = (e as Node3D).transform
			(e as Node3D).get_parent().remove_child(e)
			ds.add_child(e)
			(e as Node3D).transform = keep
	_dist[b] = ds
	split_count += 1
	return true

## Reads the patient's fractures and sets the bend of each limb. Smoothed in animate().
func set_deform(p: Patient, ragdolled: bool) -> void:
	var enabled := bool(Settings.g("fx_deform", true)) and not is_dummy
	for b in DEFORM_MAP:
		var goal := Vector4.ZERO
		if enabled and not p.fx.is_empty():
			var best := 0.0
			for bid in DEFORM_MAP[b]:
				if p.fx.has(bid) and int(p.frac.get(bid, 0)) > 0:
					var dfm := BoneMech.deformity(p.fx[bid])
					var bend: Vector2 = dfm["bend"]
					var mag := bend.length() + absf(float(dfm["twist"])) * 0.5 + float(dfm["short"]) * 200.0
					if mag > best:
						best = mag
						goal = Vector4(clampf(bend.x, -26.0, 26.0), clampf(bend.y, -26.0, 26.0), clampf(float(dfm["twist"]), -30.0, 30.0), clampf(float(dfm["short"]), 0.0, 0.05))
		# an upper-arm or thigh bend moves the rest of the limb; in a ragdoll the limb bodies are separate, so it is shown only on the shaft
		if ragdolled and CHILD_OF.has(b):
			goal = Vector4.ZERO
		_def_goal[b] = goal
		if ragdolled:
			_def_cur[b] = goal
			_apply_deform(b, goal)

func _step_deform(delta: float) -> void:
	var k := clampf(delta * 6.0, 0.0, 1.0)
	for b in _def_goal:
		var g: Vector4 = _def_goal[b]
		var c: Vector4 = _def_cur.get(b, Vector4.ZERO)
		if g == Vector4.ZERO and c == Vector4.ZERO:
			continue
		c = c.lerp(g, k)
		if c.length() < 0.01:
			c = Vector4.ZERO
		_def_cur[b] = c
		_apply_deform(b, c)

func _apply_deform(b: String, c: Vector4) -> void:
	if c == Vector4.ZERO and not _dist.has(b):
		return
	if not _ensure_split(b):
		return
	var ds: Node3D = _dist[b]
	var R := Basis(Vector3.RIGHT, deg_to_rad(c.x)) * Basis(Vector3.BACK, deg_to_rad(c.y)) * Basis(Vector3.UP, deg_to_rad(c.z))
	var piv := Vector3(0, float((_limb[b] as Dictionary)["cy"]), 0)
	ds.basis = R
	ds.position = piv - R * piv + Vector3(0, c.w, 0)
	if CHILD_OF.has(b):
		var ch: String = CHILD_OF[b]
		var cn: Node3D = bones[ch]
		var old: Basis = _chain_r.get(ch, Basis.IDENTITY)
		cn.basis = old.inverse() * cn.basis
		cn.position = rest[ch]
		cn.position = piv + R * (rest[ch] - piv) + Vector3(0, c.w, 0)
		cn.basis = R * cn.basis
		_chain_r[ch] = R

func _build_face(skin: Material, hair: Material, female: bool) -> void:
	var h: Node3D = vis["head"]
	_face_root = Node3D.new()
	_face_root.name = "face"
	h.add_child(_face_root)
	var y0 := 0.15 * hs
	var eye_w := Mats.m("eye_white")
	var eye_d := Mats.m("eye_dark")
	for s in [-1.0, 1.0]:
		var ex: float = s * 0.038
		MeshKit.add(_face_root, MeshKit.sphere(0.017, 10, 6), eye_w, Vector3(ex, y0 + 0.012, -0.088))
		MeshKit.add(_face_root, MeshKit.sphere(0.0085, 8, 4), eye_d, Vector3(ex, y0 + 0.012, -0.103))
		var lid := Node3D.new()
		lid.position = Vector3(ex, y0 + 0.032, -0.094)
		_face_root.add_child(lid)
		MeshKit.add(lid, MeshKit.box(Vector3(0.042, 0.04, 0.022)), skin, Vector3(0, -0.02, 0))
		var brow := Node3D.new()
		brow.position = Vector3(ex, y0 + 0.045, -0.1)
		_face_root.add_child(brow)
		MeshKit.add(brow, MeshKit.box(Vector3(0.042, 0.009, 0.012)), hair)
		if s < 0:
			_lid_l = lid; _brow_l = brow
		else:
			_lid_r = lid; _brow_r = brow
		MeshKit.add(_face_root, MeshKit.sphere(0.022, 8, 4), skin, Vector3(s * 0.1, y0 + 0.0, 0.0), Vector3.ZERO, Vector3(0.5, 1.0, 0.8))
	MeshKit.add(_face_root, MeshKit.box(Vector3(0.024, 0.042, 0.03)), skin, Vector3(0, y0 - 0.02, -0.105), Vector3(-12, 0, 0))
	_mouth = Node3D.new()
	_mouth.position = Vector3(0, y0 - 0.058, -0.097)
	_face_root.add_child(_mouth)
	MeshKit.add(_mouth, MeshKit.box(Vector3(0.048, 0.012, 0.012)), Mats.m("mouth"))
	MeshKit.add(_face_root, MeshKit.sphere(0.06, 12, 6), skin, Vector3(0, y0 - 0.075, -0.045), Vector3.ZERO, Vector3(1.2, 0.8, 1.0))
	# Hair
	MeshKit.add(vis["head"], MeshKit.sphere(0.118, 18, 10), hair, Vector3(0, y0 + 0.04, 0.012), Vector3(-10, 0, 0), Vector3(0.96, 0.78, 1.04))
	if female:
		MeshKit.add(vis["head"], MeshKit.box(Vector3(0.2, 0.24, 0.07)), hair, Vector3(0, y0 - 0.06, 0.075))

func _shape(b: String, s: Shape3D, offset: Vector3) -> void:
	shapes[b] = [s, Transform3D(Basis.IDENTITY, offset)]

func _box_shape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new(); s.size = size; return s

func _sphere_shape(r: float) -> SphereShape3D:
	var s := SphereShape3D.new(); s.radius = r; return s

func _capsule_shape(r: float, h: float) -> CapsuleShape3D:
	var s := CapsuleShape3D.new(); s.radius = r; s.height = maxf(h, r * 2.0 + 0.01); return s

# ------------------------------------------------------------------ animation

## Locomotion and stance. mode: idle, walk, run, limp, crawl, cower, hands_up,
## block, punch, crouch, sit_up, stagger. inj: {"leg_l": bool, "leg_r": bool, "arm_l": bool, "arm_r": bool}
func animate(mode: String, phase: float, speed: float, inj: Dictionary, t: float, breath_rate: float, delta: float) -> void:
	for b in BONES:
		targets[b] = Vector3.ZERO
	_pelvis_offset_target = Vector3.ZERO
	var sw := sin(phase)
	var cw := cos(phase)
	# Slight arm abduction so arms don't clip the torso
	targets["upper_arm_l"] = Vector3(0, 0, -0.08)
	targets["upper_arm_r"] = Vector3(0, 0, 0.08)
	targets["lower_arm_l"] = Vector3(0.12, 0, 0)
	targets["lower_arm_r"] = Vector3(0.12, 0, 0)
	match mode:
		"walk", "run", "limp":
			var amp := 0.5 if mode == "walk" else 0.85
			if mode == "limp":
				amp = 0.4
			var la := amp * (0.35 if inj.get("leg_l", false) else 1.0)
			var ra := amp * (0.35 if inj.get("leg_r", false) else 1.0)
			targets["thigh_l"] = Vector3(sw * la, 0, 0)
			targets["thigh_r"] = Vector3(-sw * ra, 0, 0)
			targets["shin_l"] = Vector3(-maxf(0.0, -cw) * la * 1.4 - 0.08, 0, 0)
			targets["shin_r"] = Vector3(-maxf(0.0, cw) * ra * 1.4 - 0.08, 0, 0)
			targets["upper_arm_l"] = Vector3(-sw * amp * 0.7, 0, -0.1)
			targets["upper_arm_r"] = Vector3(sw * amp * 0.7, 0, 0.1)
			var elbow := 0.35 if mode == "walk" else 1.2
			targets["lower_arm_l"] = Vector3(elbow, 0, 0)
			targets["lower_arm_r"] = Vector3(elbow, 0, 0)
			targets["spine"] = Vector3(-0.08 if mode == "walk" else -0.22, sw * 0.08, 0)
			_pelvis_offset_target = Vector3(0, -absf(cw) * 0.03 * amp, 0)
			if mode == "limp":
				var bad_left: bool = inj.get("leg_l", false)
				var dip := maxf(0.0, sw if bad_left else -sw)
				_pelvis_offset_target.y -= dip * 0.07
				targets["spine"] += Vector3(-0.1, 0, (0.12 if bad_left else -0.12) * dip)
				targets["head"] = Vector3(0.05, 0, 0)
		"crawl":
			_pelvis_offset_target = Vector3(0, -0.72 * hs, 0)
			targets["pelvis"] = Vector3(-1.45, 0, 0)
			targets["spine"] = Vector3(-0.15, 0, 0)
			targets["head"] = Vector3(0.9, 0, 0)
			targets["upper_arm_l"] = Vector3(2.3 + sw * 0.4, 0, -0.25)
			targets["upper_arm_r"] = Vector3(2.3 - sw * 0.4, 0, 0.25)
			targets["lower_arm_l"] = Vector3(0.5 + maxf(0.0, cw) * 0.6, 0, 0)
			targets["lower_arm_r"] = Vector3(0.5 + maxf(0.0, -cw) * 0.6, 0, 0)
			targets["thigh_l"] = Vector3(0.15 + sw * 0.15, 0, -0.1)
			targets["thigh_r"] = Vector3(0.15 - sw * 0.15, 0, 0.1)
			targets["shin_l"] = Vector3(-0.2, 0, 0)
			targets["shin_r"] = Vector3(-0.2, 0, 0)
		"cower":
			_pelvis_offset_target = Vector3(0, -0.42 * hs, 0.05)
			targets["thigh_l"] = Vector3(1.6, 0, -0.15)
			targets["thigh_r"] = Vector3(1.6, 0, 0.15)
			targets["shin_l"] = Vector3(-2.3, 0, 0)
			targets["shin_r"] = Vector3(-2.3, 0, 0)
			targets["spine"] = Vector3(-0.6, 0, 0)
			targets["head"] = Vector3(-0.35, 0, 0)
			targets["upper_arm_l"] = Vector3(2.3, 0, 0.35)
			targets["upper_arm_r"] = Vector3(2.3, 0, -0.35)
			targets["lower_arm_l"] = Vector3(1.9, 0, 0)
			targets["lower_arm_r"] = Vector3(1.9, 0, 0)
		"hands_up":
			targets["upper_arm_l"] = Vector3(0.2, 0, -2.5)
			targets["upper_arm_r"] = Vector3(0.2, 0, 2.5)
			targets["lower_arm_l"] = Vector3(0.0, 0, -0.5)
			targets["lower_arm_r"] = Vector3(0.0, 0, 0.5)
			targets["spine"] = Vector3(0.08, 0, 0)
			targets["head"] = Vector3(-0.12, 0, 0)
		"block":
			targets["upper_arm_l"] = Vector3(1.9, 0, 0.3)
			targets["upper_arm_r"] = Vector3(1.9, 0, -0.3)
			targets["lower_arm_l"] = Vector3(1.7, 0, 0)
			targets["lower_arm_r"] = Vector3(1.7, 0, 0)
			targets["spine"] = Vector3(-0.15, 0, 0)
			targets["thigh_l"] = Vector3(0.25, 0, 0); targets["thigh_r"] = Vector3(-0.1, 0, 0)
			targets["shin_l"] = Vector3(-0.3, 0, 0)
		"punch":
			# phase 0..PI: extend then retract
			var ext := sin(clampf(phase, 0.0, PI))
			targets["upper_arm_l"] = Vector3(1.4, 0, 0.25)
			targets["lower_arm_l"] = Vector3(1.8, 0, 0)
			targets["upper_arm_r"] = Vector3(0.6 + ext * 0.95, 0, -0.1)
			targets["lower_arm_r"] = Vector3(1.7 - ext * 1.6, 0, 0)
			targets["spine"] = Vector3(-0.12, -0.35 * ext, 0)
			targets["thigh_l"] = Vector3(0.3, 0, 0); targets["shin_l"] = Vector3(-0.3, 0, 0)
		"crouch":
			_pelvis_offset_target = Vector3(0, -0.38 * hs, 0)
			targets["thigh_l"] = Vector3(1.4, 0, -0.1); targets["thigh_r"] = Vector3(1.4, 0, 0.1)
			targets["shin_l"] = Vector3(-2.0, 0, 0); targets["shin_r"] = Vector3(-2.0, 0, 0)
			targets["spine"] = Vector3(-0.35, 0, 0)
		"kneel":
			_pelvis_offset_target = Vector3(0, -0.45 * hs, 0.1)
			targets["thigh_l"] = Vector3(1.5, 0, 0); targets["shin_l"] = Vector3(-1.5, 0, 0)
			targets["thigh_r"] = Vector3(0.1, 0, 0); targets["shin_r"] = Vector3(-1.6, 0, 0)
			targets["spine"] = Vector3(-0.3, 0, 0)
			targets["upper_arm_r"] = Vector3(0.5, 0, 0.1)
		"stagger":
			targets["spine"] = Vector3(0.25, 0, sw * 0.2)
			targets["upper_arm_l"] = Vector3(0.6, 0, -0.9)
			targets["upper_arm_r"] = Vector3(0.6, 0, 0.9)
			targets["thigh_l"] = Vector3(sw * 0.3, 0, -0.05)
			targets["thigh_r"] = Vector3(-sw * 0.3, 0, 0.05)
		_:
			# idle with subtle weight shift
			targets["spine"] = Vector3(0, sin(t * 0.4) * 0.04, sin(t * 0.3) * 0.02)
			targets["head"] = Vector3(sin(t * 0.25) * 0.05, sin(t * 0.17) * 0.25, 0)
	_apply_posture(sw, t)
	_apply_med(mode, sw, t)
	# Fractured arms hang and swing loosely; fractured legs stay straighter
	for side in ["l", "r"]:
		if inj.get("arm_" + side, false) and mode != "crawl":
			targets["upper_arm_" + side] = Vector3(sin(phase) * 0.1, 0, 0.05 if side == "r" else -0.05)
			targets["lower_arm_" + side] = Vector3(0.05, 0, 0)
	# Breathing (faster when scared or hurt)
	var br := sin(t * breath_rate) * 0.025
	targets["spine"] += Vector3(br, 0, 0)
	targets["upper_arm_l"] += Vector3(0, 0, -absf(br) * 0.5)
	targets["upper_arm_r"] += Vector3(0, 0, absf(br) * 0.5)
	# Flinch offsets decay
	flinch = flinch.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))
	targets["spine"] += Vector3(flinch.x, flinch.y, flinch.z)
	targets["head"] += Vector3(flinch.x * 1.4, flinch.y, -flinch.z)
	var k := clampf(delta * (16.0 if mode == "punch" else 10.0), 0.0, 1.0)
	for b in BONES:
		var n: Node3D = bones[b]
		if _chain_r.has(b):
			n.basis = (_chain_r[b] as Basis).inverse() * n.basis
			_chain_r.erase(b)
		n.position = rest[b]
		n.rotation = n.rotation.lerp(targets[b], k)
	pelvis_offset = pelvis_offset.lerp(_pelvis_offset_target, k)
	(bones["pelvis"] as Node3D).position = rest["pelvis"] + pelvis_offset
	_update_tilt(delta)
	if not _def_goal.is_empty():
		_step_deform(delta)

## Whole-body tilt for lying and propped-up postures. The pelvis stays at the node origin
## (raised by the body's thickness) so the body rests on whatever surface the NPC is mounted on.
func _update_tilt(delta: float) -> void:
	var goal := 0.0
	match posture:
		"lie": goal = PI * 0.5
		"sit_up": goal = 1.08
	_tilt = move_toward(_tilt, goal, delta * 2.2)
	if absf(_tilt) < 0.0005:
		rotation.x = 0.0
		position = Vector3.ZERO
		return
	var p := rest["pelvis"].y as float
	rotation.x = _tilt
	var thick := 0.13 * sin(_tilt)
	position = Vector3(0, thick + p, 0) - Basis(Vector3.RIGHT, _tilt) * Vector3(0, p, 0)

## Immediately return to the upright frame (before a ragdoll or get-up blend).
func reset_posture() -> void:
	posture = "stand"
	_tilt = 0.0
	rotation.x = 0.0
	position = Vector3.ZERO

func _apply_posture(sw: float, t: float) -> void:
	match posture:
		"sit_floor":
			_pelvis_offset_target = Vector3(0, -(rest["pelvis"].y as float) + 0.14, 0.0)
			targets["thigh_l"] = Vector3(1.5, 0, -0.14); targets["thigh_r"] = Vector3(1.5, 0, 0.14)
			targets["shin_l"] = Vector3(-0.12, 0, 0); targets["shin_r"] = Vector3(-0.12, 0, 0)
			targets["spine"] = Vector3(-0.22, 0, 0)
			targets["head"] = Vector3(0.1, sin(t * 0.3) * 0.2, 0)
			targets["upper_arm_l"] = Vector3(0.7, 0, -0.18); targets["upper_arm_r"] = Vector3(0.7, 0, 0.18)
			targets["lower_arm_l"] = Vector3(0.7, 0, 0); targets["lower_arm_r"] = Vector3(0.7, 0, 0)
		"sit_chair":
			_pelvis_offset_target = Vector3(0, -(rest["pelvis"].y as float) + 0.47 * hs, 0.0)
			targets["thigh_l"] = Vector3(1.55, 0, -0.08); targets["thigh_r"] = Vector3(1.55, 0, 0.08)
			targets["shin_l"] = Vector3(-1.5, 0, 0); targets["shin_r"] = Vector3(-1.5, 0, 0)
			targets["spine"] = Vector3(-0.06, 0, 0)
			targets["upper_arm_l"] = Vector3(0.5, 0, -0.12); targets["upper_arm_r"] = Vector3(0.5, 0, 0.12)
			targets["lower_arm_l"] = Vector3(1.3, 0, 0); targets["lower_arm_r"] = Vector3(1.3, 0, 0)
		"sit_up":
			targets["thigh_l"] = Vector3(0.18, 0, -0.08); targets["thigh_r"] = Vector3(0.18, 0, 0.08)
			targets["shin_l"] = Vector3(-0.1, 0, 0); targets["shin_r"] = Vector3(-0.1, 0, 0)
			targets["head"] = Vector3(-0.1, 0, 0)
			targets["upper_arm_l"] = Vector3(0.1, 0, -0.14); targets["upper_arm_r"] = Vector3(0.1, 0, 0.14)
		"lie":
			targets["thigh_l"] = Vector3(0.0, 0, -0.1); targets["thigh_r"] = Vector3(0.0, 0, 0.1)
			targets["shin_l"] = Vector3(0.0, 0, 0); targets["shin_r"] = Vector3(0.0, 0, 0)
			targets["spine"] = Vector3(0, 0, 0)
			targets["head"] = Vector3(0, sin(t * 0.15) * 0.05, 0)
			targets["upper_arm_l"] = Vector3(0.0, 0, -0.16); targets["upper_arm_r"] = Vector3(0.0, 0, 0.16)
			targets["lower_arm_l"] = Vector3(0.06, 0, 0); targets["lower_arm_r"] = Vector3(0.06, 0, 0)

## Patient-driven pose changes: weak or paralysed limbs hang, splinted limbs stay straight,
## stiff joints are clamped to their remaining range, a collar stiffens the neck, poor balance
## sways and pain makes the trunk hunch. Only active when the NPC has injuries to show.
func _apply_med(mode: String, sw: float, t: float) -> void:
	if med.is_empty():
		return
	var fn: Dictionary = med.get("func", {})
	var moving := mode in ["walk", "run", "limp"]
	for s in ["l", "r"]:
		var af := float(fn.get("arm_" + s, 1.0))
		if af < 0.97 and mode != "crawl":
			var hang_u := Vector3(sin(t * 0.8 + (0.0 if s == "l" else 1.7)) * 0.03, 0, -0.1 if s == "l" else 0.1)
			targets["upper_arm_" + s] = hang_u.lerp(targets["upper_arm_" + s], af)
			targets["lower_arm_" + s] = Vector3(0.1, 0, 0).lerp(targets["lower_arm_" + s], af)
		var lf := float(fn.get("leg_" + s, 1.0))
		if moving and lf < 0.97:
			var th: Vector3 = targets["thigh_" + s]
			targets["thigh_" + s] = Vector3(th.x * lerpf(0.3, 1.0, lf), th.y, th.z)
		var sp: Dictionary = med.get("splint", {})
		if sp.get("arm_" + s, false) and mode != "crawl":
			targets["upper_arm_" + s] = Vector3(0.3, 0, -0.2 if s == "l" else 0.2)
			targets["lower_arm_" + s] = Vector3(1.35, 0, 0)          # forearm held across the body in a sling
		if sp.get("leg_" + s, false):
			var th2: Vector3 = targets["thigh_" + s]
			targets["thigh_" + s] = Vector3(th2.x * 0.5, th2.y, th2.z)
			targets["shin_" + s] = Vector3(-0.03, 0, 0)               # splinted leg stays straight
	var support := str(med.get("support", ""))
	if support != "":
		# arm over the helper's shoulder
		targets["upper_arm_" + support] = Vector3(0.2, 0, 1.45 if support == "r" else -1.45)
		targets["lower_arm_" + support] = Vector3(0.9, 0, 0)
	if bool(med.get("collar", false)):
		var h: Vector3 = targets["head"]
		targets["head"] = h * 0.15
	var hunch := float(med.get("hunch", 0.0))
	if hunch > 0.02 and posture == "stand":
		targets["spine"] += Vector3(-0.38 * hunch, 0, 0)
		targets["head"] += Vector3(0.15 * hunch, 0, 0)
		targets["upper_arm_l"] += Vector3(0.35 * hunch, 0, 0.25 * hunch)
		targets["upper_arm_r"] += Vector3(0.35 * hunch, 0, -0.25 * hunch)
	var sway := float(med.get("sway", 0.0))
	if sway > 0.03 and posture == "stand":
		targets["spine"] += Vector3(0, 0, sin(t * 1.3) * 0.14 * sway)
		targets["pelvis"] += Vector3(0, 0, sin(t * 1.3 + 0.8) * 0.07 * sway)
		targets["head"] += Vector3(sin(t * 0.9) * 0.08 * sway, 0, 0)
	# joint range of motion: only clamp joints that have lost range, so normal animation is untouched
	var rom: Dictionary = med.get("rom", {})
	for b in rom:
		var f := float(rom[b])
		if f >= 0.98 or not AnatomyDB.BONE_LIMITS.has(b):
			continue
		var lim: Array = AnatomyDB.BONE_LIMITS[b]
		var tv: Vector3 = targets[b]
		for ax in 3:
			var l: Vector2 = lim[ax]
			var c: float = clampf(tv[ax], l.x * f, l.y * f)
			tv[ax] = c
		targets[b] = tv

## Instantly apply targets (used when blending out of ragdoll).
func snap_to_targets() -> void:
	for b in BONES:
		var n: Node3D = bones[b]
		_chain_r.erase(b)
		n.position = rest[b]
		n.rotation = targets[b]
	pelvis_offset = _pelvis_offset_target
	(bones["pelvis"] as Node3D).position = rest["pelvis"] + pelvis_offset

# ------------------------------------------------------------------ face

func set_expression(e: String) -> void:
	expression = e

func update_face(delta: float, speaking: float) -> void:
	if _face_root == null:
		return
	var lid := 0.08
	var brow_rot := 0.0
	var brow_y := 0.0
	var mw := 1.0
	var mb := 0.0
	match expression:
		"fear": lid = 0.0; brow_rot = 0.35; brow_y = 0.006; mw = 0.85; mb = 0.8
		"pain": lid = 0.5; brow_rot = -0.35; brow_y = -0.004; mw = 1.45; mb = 0.6
		"anger": lid = 0.3; brow_rot = -0.45; brow_y = -0.006; mw = 1.1; mb = 0.1
		"relief": lid = 0.2; brow_rot = 0.15; mw = 1.25; mb = 0.1
		"weak": lid = 0.55; brow_rot = 0.2; mw = 0.9; mb = 0.3
		"unconscious", "dead": lid = 1.0; brow_rot = 0.0; mw = 0.9; mb = 0.25
	_blink_t -= delta
	var blink := 0.0
	if expression != "unconscious" and expression != "dead":
		if _blink_t < 0.0:
			blink = 1.0
			if _blink_t < -0.12:
				_blink_t = randf_range(2.0, 5.5)
	var k := clampf(delta * 12.0, 0.0, 1.0)
	_lid = lerpf(_lid, maxf(lid, blink), k if blink == 0.0 else 1.0)
	_brow_rot = lerpf(_brow_rot, brow_rot, k)
	_brow_y = lerpf(_brow_y, brow_y, k)
	_mouth_w = lerpf(_mouth_w, mw, k)
	_mouth_base = lerpf(_mouth_base, mb, k)
	var ls := clampf(_lid, 0.05, 1.0)
	_lid_l.scale = Vector3(1, ls, 1)
	_lid_r.scale = Vector3(1, ls, 1)
	_brow_l.rotation = Vector3(0, 0, -_brow_rot)
	_brow_r.rotation = Vector3(0, 0, _brow_rot)
	_brow_l.position.y = 0.15 * hs + 0.045 + _brow_y
	_brow_r.position.y = 0.15 * hs + 0.045 + _brow_y
	var open := clampf(_mouth_base + speaking * 3.5, 0.0, 4.0)
	_mouth.scale = Vector3(_mouth_w, 1.0 + open, 1.0)

func clear_wound_marks() -> void:
	for b in BONES:
		for c in (vis[b] as Node3D).get_children():
			if c.is_in_group("wound_mark"):
				c.queue_free()

func add_wound_mark(bone: String, world_point: Vector3) -> void:
	if not vis.has(bone):
		return
	var v: Node3D = vis[bone]
	var count := 0
	for c in v.get_children():
		if c.is_in_group("wound_mark"):
			count += 1
	if count >= 4:
		return
	var mi := MeshKit.add(v, MeshKit.sphere(randf_range(0.018, 0.03), 8, 4), Mats.m("wound"))
	mi.global_position = world_point
	mi.scale = Vector3(1.0, 1.0, 0.35)
	mi.add_to_group("wound_mark")
