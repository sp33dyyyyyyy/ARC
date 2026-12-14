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
var foot_delta := Vector2.ZERO   # how far the ground under each foot (x left, y right) is above (+) the flat plane, set by the Npc
var ik_on := true
var _ik_mode := "idle"
var _leg_base := {}       # leg bone -> its blended rotation before the foot correction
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
var _rag_mode := false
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
	var girth := float(app.get("girth", 1.0))
	var lt := float(app.get("limb", 1.0))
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
	MeshKit.add(vis["pelvis"], MeshKit.capsule(0.11, 0.32 * bw, 12), pants, Vector3(0, 0, 0), Vector3(0, 0, 90), Vector3(1, 1, 0.95 * girth))
	if not is_dummy:
		MeshKit.add(vis["pelvis"], MeshKit.cyl(0.152 * bw, 0.152 * bw, 0.04, 16), Mats.paint(Color(0.1, 0.08, 0.06), 0.5, 0.2), Vector3(0, 0.085, 0), Vector3.ZERO, Vector3(1, 1, 0.72 * girth))
	# ---- spine / torso
	_shape("spine", _box_shape(Vector3(0.3 * bw, 0.44 * hs, 0.2)), Vector3(0, 0.22 * hs, 0))
	var female_body: bool = bool(app.get("female", false))
	if is_dummy:
		MeshKit.add(vis["spine"], MeshKit.capsule(0.15, 0.52 * hs, 14), shirt, Vector3(0, 0.23 * hs, 0), Vector3.ZERO, Vector3(1.12 * bw * (0.5 + 0.5 * girth), 1, 0.74 * girth))
		MeshKit.add(vis["spine"], MeshKit.capsule(0.07, 0.42 * bw, 10), shirt, Vector3(0, 0.42 * hs, 0), Vector3(0, 0, 90))
	else:
		# shaped torso: narrower waist, chest and hip curves, shoulder bar, collar and chest/rear detail
		MeshKit.add(vis["spine"], MeshKit.lathe(NpcDetail.torso_profile(hs, female_body), 20), shirt, Vector3.ZERO, Vector3.ZERO, Vector3(bw * (0.5 + 0.5 * girth), 1, 0.72 * girth))
		MeshKit.add(vis["spine"], MeshKit.capsule(0.066, 0.42 * bw, 10), shirt, Vector3(0, 0.42 * hs, 0), Vector3(0, 0, 90))
		NpcDetail.torso_extras(vis["spine"], vis["pelvis"], shirt, pants, hs, bw, female_body)
		NpcDetail.lod(vis["spine"], 20.0 * float(Settings.g("lod_bias", 1.0)))
		NpcDetail.lod(vis["pelvis"], 20.0 * float(Settings.g("lod_bias", 1.0)))
	# ---- head
	_shape("head", _sphere_shape(0.125), Vector3(0, 0.15 * hs, 0))
	MeshKit.add(vis["head"], MeshKit.cyl(0.05, 0.055, 0.12, 10), skin, Vector3(0, 0.03, 0))
	if is_dummy:
		MeshKit.add(vis["head"], MeshKit.sphere(0.11, 20, 12), skin, Vector3(0, 0.15 * hs, 0), Vector3.ZERO, Vector3(0.9, 1.1, 1.0))
		for s in [-1.0, 1.0]:
			var mk := MeshKit.add(vis["head"], MeshKit.cyl(0.03, 0.03, 0.01, 16), Mats.m("dummy_joint"), Vector3(s * 0.099, 0.15 * hs, 0), Vector3(0, 0, 90))
			mk.name = "marker"
		_face_root = null
	else:
		var hh := NpcDetail.head(vis["head"], skin, bool(app.get("female", false)))
		hh.position = Vector3(0, 0.15 * hs, 0)
		_build_face(skin, hair, app.get("female", false), app)
		vis["head"].scale = Vector3.ONE * float(app.get("head", 1.0))
	# ---- arms
	for side in ["l", "r"]:
		var ua: String = "upper_arm_" + side
		var la: String = "lower_arm_" + side
		_shape(ua, _capsule_shape(0.055 * lt, 0.32 * hs), Vector3(0, -0.145 * hs, 0))
		_reg_limb(ua, MeshKit.add(vis[ua], MeshKit.capsule(0.056 * lt, 0.32 * hs, 10), shirt, Vector3(0, -0.14 * hs, 0)), shirt, -0.14 * hs, 0.32 * hs, 0.056 * lt, 10, [])
		_shape(la, _capsule_shape(0.045 * lt, 0.37 * hs), Vector3(0, -0.165 * hs, 0))
		var forearm := MeshKit.add(vis[la], MeshKit.capsule(0.043 * lt, 0.29 * hs, 10), skin, Vector3(0, -0.13 * hs, 0))
		var hand := MeshKit.add(vis[la], MeshKit.box(Vector3(0.055, 0.085, 0.03) if is_dummy else Vector3(0.072, 0.08, 0.026)), skin, Vector3(0, -0.31 * hs, -0.005))
		_reg_limb(la, forearm, skin, -0.13 * hs, 0.29 * hs, 0.043 * lt, 10, [hand])
		if is_dummy:
			MeshKit.add(hand, MeshKit.capsule(0.012, 0.07, 6), skin, Vector3(0.0, 0.0, -0.025), Vector3(0, 0, 0))
		else:
			NpcDetail.hand(hand, skin, side)
			NpcDetail.lod(hand, 9.0 * float(Settings.g("lod_bias", 1.0)))
			NpcDetail.deltoid(vis[ua], shirt, 0.056 * lt)
		if is_dummy:
			MeshKit.add(vis[ua], MeshKit.sphere(0.05, 10, 6), Mats.m("dummy_joint"))
			MeshKit.add(vis[la], MeshKit.sphere(0.045, 10, 6), Mats.m("dummy_joint"))
	# ---- legs
	for side in ["l", "r"]:
		var th: String = "thigh_" + side
		var sh: String = "shin_" + side
		_shape(th, _capsule_shape(0.075 * lt, 0.46 * hs), Vector3(0, -0.22 * hs, 0))
		_reg_limb(th, MeshKit.add(vis[th], MeshKit.capsule(0.078 * lt, 0.48 * hs, 12), pants, Vector3(0, -0.21 * hs, 0)), pants, -0.21 * hs, 0.48 * hs, 0.078 * lt, 12, [])
		_shape(sh, _capsule_shape(0.062 * lt, 0.44 * hs), Vector3(0, -0.2 * hs, 0))
		var shin_mesh := MeshKit.add(vis[sh], MeshKit.capsule(0.062 * lt, 0.44 * hs, 12), pants, Vector3(0, -0.2 * hs, 0))
		var shoe := MeshKit.add(vis[sh], MeshKit.box(Vector3(0.1, 0.085, 0.26) if is_dummy else Vector3(0.092, 0.06, 0.2)), shoes, Vector3(0, -0.405 * hs if is_dummy else -0.41 * hs, -0.05))
		var extras: Array = [shoe]
		if not is_dummy:
			extras.append(MeshKit.add(vis[sh], MeshKit.box(Vector3(0.098, 0.02, 0.25)), Mats.paint(Color(0.85, 0.85, 0.82), 0.8, 0.0), Vector3(0, -0.44 * hs, -0.05)))
			NpcDetail.shoe(shoe, shoes)
			NpcDetail.calf(vis[sh], pants, lt, hs)
			NpcDetail.lod(shoe, 16.0 * float(Settings.g("lod_bias", 1.0)))
		_reg_limb(sh, shin_mesh, pants, -0.2 * hs, 0.44 * hs, 0.062 * lt, 12, extras)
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
	_rag_mode = ragdolled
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
		if _rag_mode:
			# a ragdoll's limb bodies are separate: the bend shows on the shaft only, the rest stays put
			_chain_r[ch] = Basis.IDENTITY
		else:
			cn.position = piv + R * (rest[ch] - piv) + Vector3(0, c.w, 0)
			cn.basis = R * cn.basis
			_chain_r[ch] = R

func _build_face(skin: Material, hair: Material, female: bool, app: Dictionary = {}) -> void:
	var h: Node3D = vis["head"]
	_face_root = Node3D.new()
	_face_root.name = "face"
	h.add_child(_face_root)
	var y0 := 0.15 * hs
	var iris_cols := [Color(0.25, 0.16, 0.08), Color(0.3, 0.2, 0.1), Color(0.18, 0.3, 0.45), Color(0.25, 0.4, 0.28), Color(0.12, 0.08, 0.05)]
	var iris: Color = iris_cols[int(absf(hair_seed(app))) % iris_cols.size()]
	for s in [-1.0, 1.0]:
		var ex: float = s * 0.032
		NpcDetail.eye(_face_root, ex, y0 + 0.012, iris)
		var lid := Node3D.new()
		lid.position = Vector3(ex, y0 + 0.03, -0.094)
		_face_root.add_child(lid)
		MeshKit.add(lid, MeshKit.box(Vector3(0.034, 0.036, 0.018)), skin, Vector3(0, -0.018, 0))
		if female:
			NpcDetail.lashes(lid)
		var brow := Node3D.new()
		brow.position = Vector3(ex, y0 + 0.045, -0.1)
		_face_root.add_child(brow)
		MeshKit.add(brow, MeshKit.box(Vector3(0.036, 0.007 if female else 0.009, 0.01)), hair)
		if s < 0:
			_lid_l = lid; _brow_l = brow
		else:
			_lid_r = lid; _brow_r = brow
	NpcDetail.face_shape(_face_root, skin, y0, female)
	_mouth = Node3D.new()
	_mouth.position = Vector3(0, y0 - 0.058, -0.097)
	_face_root.add_child(_mouth)
	NpcDetail.lips(_mouth, (skin as StandardMaterial3D).albedo_color, female)
	# Hair
	var style := str(app.get("hair_style", "long" if female else "short"))
	var hd: Node3D = vis["head"]
	match style:
		"bald":
			pass
		"buzz":
			NpcDetail.hair_cap(hd, hair, y0, 0.055, 0.004, 10.0, female)
		"long":
			NpcDetail.hair_cap(hd, hair, y0, 0.03, 0.013, 12.0, female)
			MeshKit.add(hd, MeshKit.capsule(0.07, 0.3, 12), hair, Vector3(0, y0 - 0.07, 0.07), Vector3.ZERO, Vector3(1.0, 1.0, 0.6))
		"bun":
			NpcDetail.hair_cap(hd, hair, y0, 0.03, 0.012, 12.0, female)
			MeshKit.add(hd, MeshKit.sphere(0.045, 10, 6), hair, Vector3(0, y0 + 0.125, 0.065))
		_:
			NpcDetail.hair_cap(hd, hair, y0, 0.035, 0.012, 12.0, female)
			if female and style == "short" and app.is_empty():
				MeshKit.add(hd, MeshKit.capsule(0.07, 0.26, 12), hair, Vector3(0, y0 - 0.06, 0.07), Vector3.ZERO, Vector3(1.0, 1.0, 0.6))
	if bool(app.get("beard", false)):
		MeshKit.add(_face_root, MeshKit.sphere(0.06, 12, 6), hair, Vector3(0, y0 - 0.082, -0.05), Vector3.ZERO, Vector3(0.82, 0.7, 0.95))
	if bool(app.get("glasses", false)):
		var gm := Mats.paint(Color(0.05, 0.05, 0.06), 0.4, 0.3)
		for sg in [-1.0, 1.0]:
			MeshKit.add(_face_root, MeshKit.torus(0.014, 0.02, 12), gm, Vector3(sg * 0.032, y0 + 0.012, -0.106), Vector3(90, 0, 0))
		MeshKit.add(_face_root, MeshKit.box(Vector3(0.02, 0.004, 0.004)), gm, Vector3(0, y0 + 0.018, -0.106))
	var hat := str(app.get("hat", ""))
	if hat == "cap":
		var cm := Mats.fabric(app.get("shirt", Color(0.2, 0.3, 0.5)))
		NpcDetail.hair_cap(hd, cm, y0, 0.03, 0.02, 8.0, female)
		MeshKit.add(hd, MeshKit.box(Vector3(0.12, 0.012, 0.085)), cm, Vector3(0, y0 + 0.055, -0.115), Vector3(8, 0, 0))
	elif hat == "beanie":
		var bm := Mats.fabric(Color(0.3, 0.12, 0.12))
		NpcDetail.hair_cap(hd, bm, y0, 0.0, 0.022, 6.0, female)

static func hair_seed(app: Dictionary) -> float:
	return float(str(app.get("skin", "")).hash() % 97)

func _shape(b: String, s: Shape3D, offset: Vector3) -> void:
	shapes[b] = [s, Transform3D(Basis.IDENTITY, offset)]

func _box_shape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new(); s.size = size; return s

func _sphere_shape(r: float) -> SphereShape3D:
	var s := SphereShape3D.new(); s.radius = r; return s

func _capsule_shape(r: float, h: float) -> CapsuleShape3D:
	var s := CapsuleShape3D.new(); s.radius = r; s.height = maxf(h, r * 2.0 + 0.01); return s

# ------------------------------------------------------------------ animation

# ------------------------------------------------------------------ gait

## Smooth periodic bump centred at c (cycle 0..1) with width w, so a joint curve can have a peak
## wherever the real gait has one.
static func _bump(u: float, c: float, w: float) -> float:
	var d := absf(fposmod(u - c + 0.5, 1.0) - 0.5)
	return exp(-(d * d) / (2.0 * w * w))

## One leg's hip and knee angle at gait cycle position u (0..1, 0 = heel strike), in radians.
## Hip: flexed at heel strike, extends through stance, swings forward. Knee: slight bend at
## loading, nearly straight in mid stance, bends at push-off and folds in swing (never backwards).
## Returns Vector2(hip_flexion, knee_flexion).
static func leg_cycle(u: float, running: bool, amp: float = 1.0) -> Vector2:
	var hip: float
	var knee: float
	if running:
		hip = 0.1 + 0.75 * amp * (0.82 * cos(u * TAU) + 0.18 * cos(2.0 * u * TAU - 0.7))
		knee = 0.15 + 0.6 * amp * _bump(u, 0.08, 0.06) + 1.75 * amp * _bump(u, 0.7, 0.13)
	else:
		hip = 0.05 + 0.42 * amp * (0.85 * cos(u * TAU) + 0.15 * cos(2.0 * u * TAU - 0.6))
		knee = 0.05 + 0.25 * amp * _bump(u, 0.08, 0.06) + 1.0 * amp * _bump(u, 0.72, 0.13)
	return Vector2(hip, knee)

const LEG_SEG := 0.44           # thigh and shin length in metres at height scale 1
const STANCE_WALK := Vector2(0.02, 0.56)   # part of the cycle the foot is on the ground
const STANCE_RUN := Vector2(0.0, 0.38)

## Forward position of the ankle relative to the hip (m) for a hip flexion h and knee flexion k.
static func ankle_fwd(h: float, k: float) -> float:
	return LEG_SEG * (sin(h) + sin(h - k))

## Distance the body travels in one full gait cycle (two steps) for the feet not to slide: while a
## foot is planted the hip moves over it, so the ankle's travel relative to the hip during stance
## equals the ground covered in that part of the cycle. Metres at height scale 1.
static func cycle_length(running: bool, amp: float = 1.0) -> float:
	var st := STANCE_RUN if running else STANCE_WALK
	var a := leg_cycle(st.x, running, amp)
	var b := leg_cycle(st.y, running, amp)
	return (ankle_fwd(a.x, a.y) - ankle_fwd(b.x, b.y)) / (st.y - st.x)

## Stride amplitude for a speed: the amplitude at which a natural cadence (about 1.2 cycles/s at
## 1.4 m/s walking, 1.9 at 4.3 m/s running) matches the ground speed. Limited to what the joints allow.
static func amp_for_speed(v: float, running: bool) -> float:
	if v < 0.1:
		return 1.0 if running else 0.8
	var f := (1.35 + 0.12 * v) if running else (0.85 + 0.22 * v)
	var want := v / f
	var lo := 0.45
	var hi := 1.15
	for i in 10:
		var mid := (lo + hi) * 0.5
		if cycle_length(running, mid) < want:
			lo = mid
		else:
			hi = mid
	return clampf((lo + hi) * 0.5, 0.45, 1.15)

## Whole-body walking or running pose at cycle position u (0..1; the left foot strikes at 0, the
## right at 0.5). `la` / `ra` scale each leg (injured legs take shorter steps), `amp` scales the
## stride with speed. Returns {bone: Vector3 euler, "pelvis_y": vertical pelvis offset in metres}.
static func gait_pose(u: float, running: bool, amp: float = 1.0, la: float = 1.0, ra: float = 1.0) -> Dictionary:
	var l := leg_cycle(u, running, amp * la)
	var r := leg_cycle(u + 0.5, running, amp * ra)
	var out := {}
	out["thigh_l"] = Vector3(l.x, 0, 0)
	out["thigh_r"] = Vector3(r.x, 0, 0)
	out["shin_l"] = Vector3(-l.y, 0, 0)
	out["shin_r"] = Vector3(-r.y, 0, 0)
	# arms swing against the legs; the elbow bends more on the forward swing and much more when running
	var ka := 1.15 if running else 0.85
	var al := -(l.x - 0.05) * ka
	var ar := -(r.x - 0.05) * ka
	var eb := 1.25 if running else 0.3
	out["upper_arm_l"] = Vector3(al, 0, -0.1)
	out["upper_arm_r"] = Vector3(ar, 0, 0.1)
	out["lower_arm_l"] = Vector3(eb + 0.35 * maxf(al, 0.0) * (1.4 if running else 1.0), 0, 0)
	out["lower_arm_r"] = Vector3(eb + 0.35 * maxf(ar, 0.0) * (1.4 if running else 1.0), 0, 0)
	# the pelvis turns about the vertical axis towards the swinging leg and the shoulders turn against it
	var yaw := (0.17 if running else 0.1) * amp
	var lean := -0.24 if running else -0.05
	out["pelvis"] = Vector3(0, -yaw * cos(u * TAU), 0.045 * sin(u * TAU))
	out["spine"] = Vector3(lean, 1.3 * yaw * cos(u * TAU), -0.03 * sin(u * TAU))
	out["head"] = Vector3(-lean * 0.55, -0.5 * yaw * cos(u * TAU), 0)
	# vertical movement of the hips: lowest when both feet are down while walking, lowest at mid stance
	# and highest in the flight phase while running
	if running:
		out["pelvis_y"] = -0.05 * amp * (0.5 - 0.5 * cos(4.0 * PI * u))
	else:
		out["pelvis_y"] = -0.03 * amp * (0.5 + 0.5 * cos(4.0 * PI * u))
	return out

## Arms thrown out and legs scissoring while airborne. t is a running clock in seconds.
static func fall_pose(t: float, spin: float = 1.0) -> Dictionary:
	var f := sin(t * 11.0) * 0.45 * spin
	return {
		"upper_arm_l": Vector3(1.0 + f, 0, -1.3), "upper_arm_r": Vector3(1.0 - f, 0, 1.3),
		"lower_arm_l": Vector3(0.5, 0, 0), "lower_arm_r": Vector3(0.5, 0, 0),
		"thigh_l": Vector3(0.35 + f * 0.7, 0, -0.12), "thigh_r": Vector3(0.35 - f * 0.7, 0, 0.12),
		"shin_l": Vector3(-0.55 - maxf(f, 0.0), 0, 0), "shin_r": Vector3(-0.55 - maxf(-f, 0.0), 0, 0),
		"spine": Vector3(-0.12, 0, 0), "head": Vector3(0.15, 0, 0), "pelvis_y": 0.0}

## Absorbing a landing: knees, hips and trunk fold and the body drops, then straightens.
## p is progress 0..1, depth 0..1 how hard the landing is.
static func land_pose(p: float, depth: float) -> Dictionary:
	var k := sin(clampf(p, 0.0, 1.0) * PI) * clampf(depth, 0.0, 1.0)
	return {
		"thigh_l": Vector3(1.15 * k, 0, -0.1 * k), "thigh_r": Vector3(1.15 * k, 0, 0.1 * k),
		"shin_l": Vector3(-1.9 * k, 0, 0), "shin_r": Vector3(-1.9 * k, 0, 0),
		"spine": Vector3(-0.45 * k, 0, 0), "head": Vector3(0.3 * k, 0, 0),
		"upper_arm_l": Vector3(0.7 * k, 0, -0.35 * k), "upper_arm_r": Vector3(0.7 * k, 0, 0.35 * k),
		"lower_arm_l": Vector3(0.6 * k, 0, 0), "lower_arm_r": Vector3(0.6 * k, 0, 0),
		"pelvis_y": -0.4 * k}

var react: Dictionary = {}     # bone -> Vector3 extra rotation from a recent hit, fading out

## A hit makes the struck part react before any ragdoll: a hit arm is pulled in across the chest,
## a hit leg lifts and buckles, the head snaps back, the trunk doubles over and the arms fly out.
## Returns the reaction added (for tests). Strength 0..1.
func hit_react(bone: String, strength: float) -> Dictionary:
	var s := clampf(strength, 0.0, 1.0)
	var add := {}
	if bone == "head":
		add["head"] = Vector3(0.55 * s, 0.35 * s * (1.0 if randf() < 0.5 else -1.0), 0)
		add["spine"] = Vector3(0.15 * s, 0, 0)
	elif bone.begins_with("upper_arm") or bone.begins_with("lower_arm"):
		var side := "l" if bone.ends_with("_l") else "r"
		var sg := -1.0 if side == "l" else 1.0
		add["upper_arm_" + side] = Vector3(0.7 * s, 0, sg * 0.45 * s)
		add["lower_arm_" + side] = Vector3(0.8 * s, 0, 0)
		add["spine"] = Vector3(-0.12 * s, -sg * 0.25 * s, 0)
	elif bone.begins_with("thigh") or bone.begins_with("shin"):
		var side2 := "l" if bone.ends_with("_l") else "r"
		add["thigh_" + side2] = Vector3(0.6 * s, 0, 0)
		add["shin_" + side2] = Vector3(-0.8 * s, 0, 0)
		add["spine"] = Vector3(-0.2 * s, 0, 0)
	else:
		add["spine"] = Vector3(-0.5 * s, 0, 0)
		add["upper_arm_l"] = Vector3(0.3 * s, 0, -0.7 * s)
		add["upper_arm_r"] = Vector3(0.3 * s, 0, 0.7 * s)
		add["head"] = Vector3(0.2 * s, 0, 0)
	for b in add:
		react[b] = (react.get(b, Vector3.ZERO) as Vector3) + (add[b] as Vector3)
	return add

func _apply_pose(pose: Dictionary) -> void:
	for b in pose:
		if b == "pelvis_y":
			_pelvis_offset_target = Vector3(0, float(pose[b]) * hs, 0)
		elif targets.has(b):
			targets[b] = pose[b]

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
			var running := mode == "run"
			var amp := amp_for_speed(speed, running)
			if mode == "limp":
				amp = 0.6
			var la := 0.35 if inj.get("leg_l", false) else 1.0
			var ra := 0.35 if inj.get("leg_r", false) else 1.0
			var pose := gait_pose(phase / PI * 0.5, running, amp, la, ra)
			_apply_pose(pose)
			if mode == "limp":
				var bad_left: bool = inj.get("leg_l", false)
				var dip := maxf(0.0, sw if bad_left else -sw)
				_pelvis_offset_target.y -= dip * 0.07
				targets["spine"] += Vector3(-0.1, 0, (0.12 if bad_left else -0.12) * dip)
				targets["head"] += Vector3(0.05, 0, 0)
		"fall":
			_apply_pose(fall_pose(t))
		"land":
			_apply_pose(land_pose(phase, speed))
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
		"cpr":
			# kneeling over a patient, arms locked straight, rocking from the hips about 110 times a minute
			var pump := sin(t * 11.5)
			_pelvis_offset_target = Vector3(0, -0.45 * hs, 0.1)
			targets["thigh_l"] = Vector3(1.5, 0, -0.08); targets["shin_l"] = Vector3(-1.5, 0, 0)
			targets["thigh_r"] = Vector3(1.5, 0, 0.08); targets["shin_r"] = Vector3(-1.5, 0, 0)
			targets["spine"] = Vector3(-0.5 + pump * 0.08, 0, 0)
			targets["head"] = Vector3(0.35, 0, 0)
			targets["upper_arm_l"] = Vector3(1.35 + pump * 0.1, 0, -0.04); targets["upper_arm_r"] = Vector3(1.35 + pump * 0.1, 0, 0.04)
			targets["lower_arm_l"] = Vector3(0.05, 0, 0); targets["lower_arm_r"] = Vector3(0.05, 0, 0)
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
	_ik_mode = mode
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
	if not react.is_empty():
		var fade := exp(-delta * 5.0)
		for rb in react.keys():
			var rv: Vector3 = (react[rb] as Vector3) * fade
			if rv.length() < 0.01:
				react.erase(rb)
				continue
			react[rb] = rv
			if targets.has(rb):
				targets[rb] = (targets[rb] as Vector3) + rv
	var k := clampf(delta * (16.0 if mode == "punch" else 10.0), 0.0, 1.0)
	for b in BONES:
		var n: Node3D = bones[b]
		if _chain_r.has(b):
			n.basis = (_chain_r[b] as Basis).inverse() * n.basis
			_chain_r.erase(b)
			_leg_base.erase(b)
		n.position = rest[b]
		if _leg_base.has(b) and _leg_base[b] != null:
			n.rotation = _leg_base[b]          # undo last frame's foot correction before blending
		n.rotation = n.rotation.lerp(targets[b], k)
		if b.begins_with("thigh") or b.begins_with("shin"):
			_leg_base[b] = n.rotation
	pelvis_offset = pelvis_offset.lerp(_pelvis_offset_target, k)
	(bones["pelvis"] as Node3D).position = rest["pelvis"] + pelvis_offset
	_apply_foot_ik()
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
	var par: Dictionary = med.get("paralysed", {})
	for s in ["l", "r"]:
		if par.get("leg_" + s, false) and mode == "crawl":
			# a paralysed leg is dragged: no swing, hanging straight with a little roll
			targets["thigh_" + s] = Vector3(0.08, 0, -0.12 if s == "l" else 0.12)
			targets["shin_" + s] = Vector3(-0.05, 0, 0)
		if par.get("arm_" + s, false) and mode == "crawl":
			targets["upper_arm_" + s] = Vector3(0.3, 0, -0.25 if s == "l" else 0.25)
			targets["lower_arm_" + s] = Vector3(0.1, 0, 0)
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

## Two-bone leg solve in the walking plane so a foot reaches the ground under it when that ground
## is higher or lower than the flat plane the gait assumes (steps, kerbs). The hip and knee
## angles are the same ones the gait uses (see ankle_fwd): ankle = L (sin h + sin(h-k)) forward and
## L (cos h + cos(h-k)) down, so for a wanted reach d the knee is k = 2 acos(d / 2L) and the hip
## h = atan2(forward, down) + k / 2. When one foot lands lower than the other the pelvis drops with
## it. Does nothing on flat ground (both deltas under 2 cm), for other postures or for legs the
## medical state is controlling.
func _apply_foot_ik() -> void:
	if not ik_on or posture != "stand" or not (_ik_mode in ["idle", "walk", "run", "limp"]):
		return
	if maxf(absf(foot_delta.x), absf(foot_delta.y)) < 0.02:
		return
	var L := LEG_SEG * hs
	var shift := maxf(minf(0.0, minf(foot_delta.x, foot_delta.y)), -0.25 * hs)
	(bones["pelvis"] as Node3D).position.y += shift
	for i in 2:
		var s := "l" if i == 0 else "r"
		var d := clampf(foot_delta[i], -0.3 * hs, 0.3 * hs)
		var tn: Node3D = bones["thigh_" + s]
		var sn: Node3D = bones["shin_" + s]
		var h := tn.rotation.x
		var k := -sn.rotation.x
		var f := L * (sin(h) + sin(h - k))
		var dn := L * (cos(h) + cos(h - k)) + shift - d
		var reach := minf(sqrt(f * f + dn * dn), 0.995 * 2.0 * L)
		var nk := 2.0 * acos(clampf(reach / (2.0 * L), 0.0, 1.0))
		var nh := atan2(f, dn) + nk * 0.5
		tn.rotation.x = nh
		sn.rotation.x = -nk

## Instantly apply targets (used when blending out of ragdoll).
func snap_to_targets() -> void:
	for b in BONES:
		var n: Node3D = bones[b]
		_chain_r.erase(b)
		n.position = rest[b]
		n.rotation = targets[b]
	_leg_base.clear()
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
