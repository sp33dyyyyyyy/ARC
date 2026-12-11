class_name AnatomyDB
extends RefCounted
## Static anatomical reference for the game's fictional medical simulation.
##
## A simplified adult human: ~190 named structures in ten systems, each attached to one
## bone of the NPC rig (so an inspection view follows animation and ragdolls for free),
## plus the 13 body regions and 12 joints with their ranges of motion.
## Positions are in rig-bone local space for a character of height scale 1.0 and are
## multiplied by the character's height/build when meshes are built.
##
## Not a medical reference: proportions are approximate and the model is deliberately simplified.

const REGIONS := ["head", "neck", "thorax", "abdomen", "pelvis", "arm_l_u", "arm_l_f", "arm_r_u", "arm_r_f",
	"leg_l_u", "leg_l_l", "leg_r_u", "leg_r_l"]
const REGION_NAMES := {"head": "Head", "neck": "Neck", "thorax": "Chest", "abdomen": "Abdomen", "pelvis": "Pelvis",
	"arm_l_u": "Left upper arm", "arm_l_f": "Left forearm and hand", "arm_r_u": "Right upper arm", "arm_r_f": "Right forearm and hand",
	"leg_l_u": "Left thigh", "leg_l_l": "Left lower leg and foot", "leg_r_u": "Right thigh", "leg_r_l": "Right lower leg and foot"}
## Gameplay region (6-region legacy model used by weapons, hit areas and old saves)
const COARSE := {"head": "head", "neck": "head", "thorax": "torso", "abdomen": "torso", "pelvis": "torso",
	"arm_l_u": "arm_l", "arm_l_f": "arm_l", "arm_r_u": "arm_r", "arm_r_f": "arm_r",
	"leg_l_u": "leg_l", "leg_l_l": "leg_l", "leg_r_u": "leg_r", "leg_r_l": "leg_r"}
const COARSE_TO_MED := {"head": ["head", "neck"], "torso": ["thorax", "abdomen", "pelvis"], "arm_l": ["arm_l_u", "arm_l_f"],
	"arm_r": ["arm_r_u", "arm_r_f"], "leg_l": ["leg_l_u", "leg_l_l"], "leg_r": ["leg_r_u", "leg_r_l"]}
## Rig bone that holds each body region's skin
const REGION_BONE := {"head": "head", "neck": "head", "thorax": "spine", "abdomen": "spine", "pelvis": "pelvis",
	"arm_l_u": "upper_arm_l", "arm_l_f": "lower_arm_l", "arm_r_u": "upper_arm_r", "arm_r_f": "lower_arm_r",
	"leg_l_u": "thigh_l", "leg_l_l": "shin_l", "leg_r_u": "thigh_r", "leg_r_l": "shin_r"}

const SYSTEMS := ["skeleton", "joint", "ligament", "muscle", "tendon", "nerve", "vessel", "organ", "skin"]
const SYSTEM_NAMES := {"skeleton": "Skeleton", "joint": "Joints", "ligament": "Ligaments", "muscle": "Muscles", "tendon": "Tendons",
	"nerve": "Nervous system", "vessel": "Circulatory system", "organ": "Organs", "skin": "Skin and soft tissue"}
## Inspection view modes -> systems shown
const VIEWS := ["external", "skeletal", "muscular", "nervous", "circulatory", "organs", "joints", "combined"]
const VIEW_NAMES := {"external": "External", "skeletal": "Skeletal", "muscular": "Muscular", "nervous": "Nervous",
	"circulatory": "Circulatory", "organs": "Organs", "joints": "Joints and ligaments", "combined": "Combined"}
const VIEW_SYSTEMS := {"external": [], "skeletal": ["skeleton"], "muscular": ["muscle", "tendon"], "nervous": ["nerve"],
	"circulatory": ["vessel", "organ_heart"], "organs": ["organ"], "joints": ["joint", "ligament", "skeleton"],
	"combined": ["skeleton", "muscle", "tendon", "nerve", "vessel", "organ", "joint", "ligament"]}

## Joint ranges of motion in degrees: [flexion/forward, extension/back, abduction/side, rotation]
const JOINTS := {
	"neck": {"name": "Cervical spine", "region": "neck", "bone": "head", "pos": Vector3(0, 0.02, 0.02), "rom": [60, 70, 45, 80], "can_dislocate": false},
	"lumbar": {"name": "Lumbar spine", "region": "abdomen", "bone": "spine", "pos": Vector3(0, 0.02, 0.05), "rom": [60, 25, 25, 30], "can_dislocate": false},
	"shoulder_l": {"name": "Left shoulder", "region": "arm_l_u", "bone": "upper_arm_l", "pos": Vector3(0, 0, 0), "rom": [180, 60, 180, 90], "can_dislocate": true},
	"shoulder_r": {"name": "Right shoulder", "region": "arm_r_u", "bone": "upper_arm_r", "pos": Vector3(0, 0, 0), "rom": [180, 60, 180, 90], "can_dislocate": true},
	"elbow_l": {"name": "Left elbow", "region": "arm_l_f", "bone": "lower_arm_l", "pos": Vector3(0, 0, 0), "rom": [150, 0, 0, 80], "can_dislocate": true},
	"elbow_r": {"name": "Right elbow", "region": "arm_r_f", "bone": "lower_arm_r", "pos": Vector3(0, 0, 0), "rom": [150, 0, 0, 80], "can_dislocate": true},
	"wrist_l": {"name": "Left wrist", "region": "arm_l_f", "bone": "lower_arm_l", "pos": Vector3(0, -0.275, 0), "rom": [80, 70, 30, 0], "can_dislocate": false},
	"wrist_r": {"name": "Right wrist", "region": "arm_r_f", "bone": "lower_arm_r", "pos": Vector3(0, -0.275, 0), "rom": [80, 70, 30, 0], "can_dislocate": false},
	"hip_l": {"name": "Left hip", "region": "leg_l_u", "bone": "thigh_l", "pos": Vector3(0, 0, 0), "rom": [120, 20, 45, 45], "can_dislocate": true},
	"hip_r": {"name": "Right hip", "region": "leg_r_u", "bone": "thigh_r", "pos": Vector3(0, 0, 0), "rom": [120, 20, 45, 45], "can_dislocate": true},
	"knee_l": {"name": "Left knee", "region": "leg_l_l", "bone": "shin_l", "pos": Vector3(0, 0, 0), "rom": [140, 0, 0, 10], "can_dislocate": true},
	"knee_r": {"name": "Right knee", "region": "leg_r_l", "bone": "shin_r", "pos": Vector3(0, 0, 0), "rom": [140, 0, 0, 10], "can_dislocate": true},
	"ankle_l": {"name": "Left ankle", "region": "leg_l_l", "bone": "shin_l", "pos": Vector3(0, -0.385, 0.0), "rom": [20, 50, 25, 0], "can_dislocate": true},
	"ankle_r": {"name": "Right ankle", "region": "leg_r_l", "bone": "shin_r", "pos": Vector3(0, -0.385, 0.0), "rom": [20, 50, 25, 0], "can_dislocate": true},
}
## Animation-space joint limits (radians) per rig bone: [min, max] per euler axis. Used to stop impossible poses.
const BONE_LIMITS := {
	"spine": [Vector2(-1.0, 0.6), Vector2(-0.7, 0.7), Vector2(-0.5, 0.5)],
	"head": [Vector2(-0.9, 1.0), Vector2(-1.3, 1.3), Vector2(-0.6, 0.6)],
	"upper_arm_l": [Vector2(-1.1, 3.1), Vector2(-1.4, 1.4), Vector2(-2.8, 1.0)],
	"upper_arm_r": [Vector2(-1.1, 3.1), Vector2(-1.4, 1.4), Vector2(-1.0, 2.8)],
	"lower_arm_l": [Vector2(-0.05, 2.6), Vector2(-1.2, 1.2), Vector2(-0.3, 0.3)],
	"lower_arm_r": [Vector2(-0.05, 2.6), Vector2(-1.2, 1.2), Vector2(-0.3, 0.3)],
	"thigh_l": [Vector2(-0.8, 2.1), Vector2(-0.8, 0.8), Vector2(-0.9, 0.5)],
	"thigh_r": [Vector2(-0.8, 2.1), Vector2(-0.8, 0.8), Vector2(-0.5, 0.9)],
	"shin_l": [Vector2(-2.5, 0.05), Vector2(-0.2, 0.2), Vector2(-0.1, 0.1)],
	"shin_r": [Vector2(-2.5, 0.05), Vector2(-0.2, 0.2), Vector2(-0.1, 0.1)],
}

static var _list: Array = []
static var _by_id: Dictionary = {}
static var _by_region: Dictionary = {}
static var _by_system: Dictionary = {}

static func all() -> Array:
	if _list.is_empty():
		_build()
	return _list

static func get_def(id: String) -> Dictionary:
	if _list.is_empty():
		_build()
	return _by_id.get(id, {})

static func in_region(region: String, system: String = "") -> Array:
	if _list.is_empty():
		_build()
	var out: Array = []
	for d in _by_region.get(region, []):
		if system == "" or d["system"] == system:
			out.append(d)
	return out

static func in_system(system: String) -> Array:
	if _list.is_empty():
		_build()
	return _by_system.get(system, [])

static func count() -> int:
	return all().size()

static func joint_region(joint: String) -> String:
	return str(JOINTS[joint]["region"])

## Region that a rig bone belongs to; `local_y` (0 at the bone origin, in height units) splits the torso.
static func region_of_bone(bone: String, local_y: float = -999.0) -> String:
	var known := local_y > -900.0
	match bone:
		"head": return "neck" if (known and local_y < 0.045) else "head"
		"spine": return "abdomen" if (known and local_y < 0.2) else "thorax"
		"pelvis": return "pelvis"
		"upper_arm_l": return "arm_l_u"
		"lower_arm_l": return "arm_l_f"
		"upper_arm_r": return "arm_r_u"
		"lower_arm_r": return "arm_r_f"
		"thigh_l": return "leg_l_u"
		"shin_l": return "leg_l_l"
		"thigh_r": return "leg_r_u"
		"shin_r": return "leg_r_l"
	return "thorax"

static func side_of(region: String) -> String:
	if region.contains("_l"):
		return "l"
	if region.contains("_r"):
		return "r"
	return ""

static func _add(id: String, nm: String, system: String, region: String, bone: String, shape: String, pos: Vector3, size: Vector3,
		rot: Vector3 = Vector3.ZERO, extra: Dictionary = {}) -> void:
	var d := {"id": id, "name": nm, "system": system, "region": region, "bone": bone, "shape": shape, "pos": pos, "size": size, "rot": rot}
	d.merge(extra, true)
	_list.append(d)
	_by_id[id] = d
	if not _by_region.has(region):
		_by_region[region] = []
	_by_region[region].append(d)
	if not _by_system.has(system):
		_by_system[system] = []
	_by_system[system].append(d)

static func _build() -> void:
	_list = []
	_by_id = {}
	_by_region = {}
	_by_system = {}
	var A := _add
	# ------------------------------------------------------------- head and neck
	A.call("skull", "Skull", "skeleton", "head", "head", "sph", Vector3(0, 0.165, -0.004), Vector3(0.082, 0.100, 0.092), Vector3.ZERO, {"load": "head"})
	A.call("mandible", "Mandible", "skeleton", "head", "head", "box", Vector3(0, 0.082, -0.05), Vector3(0.048, 0.016, 0.034))
	A.call("cervical_spine", "Cervical spine", "skeleton", "neck", "head", "cap", Vector3(0, 0.02, 0.028), Vector3(0.017, 0.14, 0.017))
	A.call("brain", "Brain", "organ", "head", "head", "sph", Vector3(0, 0.178, -0.003), Vector3(0.068, 0.075, 0.08), Vector3.ZERO, {"vital": true})
	A.call("neck_muscles", "Neck muscles (sternocleidomastoid)", "muscle", "neck", "head", "cap", Vector3(0, 0.025, -0.012), Vector3(0.033, 0.12, 0.033))
	A.call("trapezius", "Trapezius", "muscle", "neck", "spine", "box", Vector3(0, 0.46, 0.065), Vector3(0.16, 0.08, 0.02))
	A.call("carotid_l", "Left carotid artery", "vessel", "neck", "head", "cap", Vector3(-0.022, 0.03, -0.012), Vector3(0.006, 0.13, 0.006), Vector3.ZERO, {"artery": true})
	A.call("carotid_r", "Right carotid artery", "vessel", "neck", "head", "cap", Vector3(0.022, 0.03, -0.012), Vector3(0.006, 0.13, 0.006), Vector3.ZERO, {"artery": true})
	A.call("jugular_l", "Left jugular vein", "vessel", "neck", "head", "cap", Vector3(-0.03, 0.03, -0.01), Vector3(0.006, 0.12, 0.006))
	A.call("jugular_r", "Right jugular vein", "vessel", "neck", "head", "cap", Vector3(0.03, 0.03, -0.01), Vector3(0.006, 0.12, 0.006))
	A.call("cranial_nerves", "Cranial nerves", "nerve", "head", "head", "cap", Vector3(0, 0.1, -0.02), Vector3(0.005, 0.08, 0.005), Vector3(90, 0, 0))
	A.call("trachea", "Trachea", "organ", "neck", "spine", "cap", Vector3(0, 0.46, -0.025), Vector3(0.011, 0.12, 0.011), Vector3.ZERO, {"airway": true})
	A.call("neck", "Cervical spine joint", "joint", "neck", "head", "sph", Vector3(0, 0.02, 0.028), Vector3(0.026, 0.022, 0.026), Vector3.ZERO, {"joint": "neck"})
	A.call("lig_neck", "Cervical ligaments", "ligament", "neck", "head", "cap", Vector3(0, 0.02, 0.045), Vector3(0.007, 0.1, 0.007), Vector3.ZERO, {"joint": "neck"})
	A.call("skin_head", "Scalp and face", "skin", "head", "head", "sph", Vector3(0, 0.15, 0), Vector3(0.099, 0.121, 0.11))
	A.call("skin_neck", "Neck skin and soft tissue", "skin", "neck", "head", "cap", Vector3(0, 0.03, 0), Vector3(0.05, 0.12, 0.05))
	# ------------------------------------------------------------- thorax
	A.call("thoracic_spine", "Thoracic spine", "skeleton", "thorax", "spine", "cap", Vector3(0, 0.34, 0.07), Vector3(0.02, 0.3, 0.02))
	A.call("sternum", "Sternum", "skeleton", "thorax", "spine", "box", Vector3(0, 0.36, -0.092), Vector3(0.02, 0.12, 0.008))
	A.call("ribs_l", "Left ribs", "skeleton", "thorax", "spine", "sph", Vector3(-0.07, 0.35, -0.004), Vector3(0.068, 0.145, 0.088), Vector3.ZERO, {"ribs": true})
	A.call("ribs_r", "Right ribs", "skeleton", "thorax", "spine", "sph", Vector3(0.07, 0.35, -0.004), Vector3(0.068, 0.145, 0.088), Vector3.ZERO, {"ribs": true})
	for s: String in ["l", "r"]:
		var sx := -1.0 if s == "l" else 1.0
		var sn := "Left" if s == "l" else "Right"
		A.call("clavicle_" + s, sn + " clavicle", "skeleton", "thorax", "spine", "cap", Vector3(sx * 0.115, 0.468, -0.04), Vector3(0.009, 0.2, 0.009), Vector3(0, 0, 90))
		A.call("scapula_" + s, sn + " scapula", "skeleton", "thorax", "spine", "box", Vector3(sx * 0.1, 0.4, 0.075), Vector3(0.05, 0.065, 0.006))
		A.call("lung_" + s, sn + " lung", "organ", "thorax", "spine", "sph", Vector3(sx * 0.07, 0.35, 0.0), Vector3(0.055, 0.115, 0.07), Vector3.ZERO, {"lung": s})
		A.call("pectoralis_" + s, sn + " pectoralis major", "muscle", "thorax", "spine", "box", Vector3(sx * 0.085, 0.4, -0.095), Vector3(0.065, 0.055, 0.012))
		A.call("latissimus_" + s, sn + " latissimus dorsi", "muscle", "thorax", "spine", "box", Vector3(sx * 0.1, 0.27, 0.088), Vector3(0.07, 0.11, 0.012))
		A.call("intercostal_" + s, sn + " intercostal nerves", "nerve", "thorax", "spine", "cap", Vector3(sx * 0.1, 0.35, -0.04), Vector3(0.004, 0.2, 0.004), Vector3(90, 0, 0))
		A.call("skin_chest_" + s, sn + " chest wall", "skin", "thorax", "spine", "sph", Vector3(sx * 0.05, 0.35, 0.0), Vector3(0.09, 0.15, 0.1))
	A.call("heart", "Heart", "organ", "thorax", "spine", "sph", Vector3(-0.025, 0.34, -0.045), Vector3(0.042, 0.05, 0.038), Vector3.ZERO, {"vital": true})
	A.call("aorta", "Aorta", "vessel", "thorax", "spine", "cap", Vector3(-0.012, 0.31, 0.012), Vector3(0.012, 0.34, 0.012), Vector3.ZERO, {"artery": true, "major": true})
	A.call("vena_cava", "Vena cava", "vessel", "thorax", "spine", "cap", Vector3(0.02, 0.27, 0.01), Vector3(0.012, 0.32, 0.012), Vector3.ZERO, {"major": true})
	A.call("spinal_cord", "Spinal cord", "nerve", "thorax", "spine", "cap", Vector3(0, 0.26, 0.056), Vector3(0.007, 0.5, 0.007), Vector3.ZERO, {"vital": true})
	A.call("diaphragm", "Diaphragm", "muscle", "thorax", "spine", "sph", Vector3(0, 0.205, -0.004), Vector3(0.115, 0.012, 0.075), Vector3.ZERO, {"resp": true})
	A.call("skin_back", "Back skin and soft tissue", "skin", "thorax", "spine", "box", Vector3(0, 0.35, 0.095), Vector3(0.17, 0.14, 0.02))
	# ------------------------------------------------------------- abdomen
	A.call("lumbar_spine", "Lumbar spine", "skeleton", "abdomen", "spine", "cap", Vector3(0, 0.1, 0.06), Vector3(0.022, 0.2, 0.022))
	A.call("lumbar", "Lumbar spine joint", "joint", "abdomen", "spine", "sph", Vector3(0, 0.02, 0.055), Vector3(0.028, 0.02, 0.028), Vector3.ZERO, {"joint": "lumbar"})
	A.call("lig_lumbar", "Lumbar ligaments", "ligament", "abdomen", "spine", "cap", Vector3(0, 0.1, 0.082), Vector3(0.006, 0.2, 0.006), Vector3.ZERO, {"joint": "lumbar"})
	A.call("liver", "Liver", "organ", "abdomen", "spine", "sph", Vector3(0.055, 0.15, -0.03), Vector3(0.068, 0.045, 0.05))
	A.call("stomach", "Stomach", "organ", "abdomen", "spine", "sph", Vector3(-0.05, 0.155, -0.038), Vector3(0.042, 0.04, 0.034))
	A.call("spleen", "Spleen", "organ", "abdomen", "spine", "sph", Vector3(-0.09, 0.15, 0.025), Vector3(0.025, 0.04, 0.02))
	A.call("kidney_l", "Left kidney", "organ", "abdomen", "spine", "sph", Vector3(-0.05, 0.1, 0.05), Vector3(0.022, 0.038, 0.02))
	A.call("kidney_r", "Right kidney", "organ", "abdomen", "spine", "sph", Vector3(0.05, 0.1, 0.05), Vector3(0.022, 0.038, 0.02))
	A.call("rectus", "Abdominal wall muscles", "muscle", "abdomen", "spine", "box", Vector3(0, 0.1, -0.09), Vector3(0.1, 0.18, 0.012))
	A.call("erector_spinae", "Erector spinae", "muscle", "abdomen", "spine", "box", Vector3(0, 0.22, 0.08), Vector3(0.1, 0.4, 0.016))
	A.call("lumbar_plexus", "Lumbar nerve roots", "nerve", "abdomen", "spine", "cap", Vector3(0, 0.08, 0.05), Vector3(0.004, 0.12, 0.004), Vector3(0, 0, 90))
	A.call("skin_abdomen", "Abdominal skin and soft tissue", "skin", "abdomen", "spine", "box", Vector3(0, 0.1, -0.005), Vector3(0.28, 0.2, 0.18))
	# ------------------------------------------------------------- pelvis
	A.call("pelvic_bone", "Pelvis", "skeleton", "pelvis", "pelvis", "box", Vector3(0, 0.03, 0.0), Vector3(0.26, 0.09, 0.12))
	A.call("sacrum", "Sacrum", "skeleton", "pelvis", "pelvis", "box", Vector3(0, 0.03, 0.06), Vector3(0.05, 0.08, 0.02))
	A.call("intestines", "Intestines", "organ", "pelvis", "pelvis", "sph", Vector3(0, 0.1, -0.02), Vector3(0.115, 0.08, 0.07))
	A.call("bladder", "Bladder", "organ", "pelvis", "pelvis", "sph", Vector3(0, 0.0, -0.04), Vector3(0.03, 0.03, 0.03))
	A.call("gluteus_l", "Left gluteal muscles", "muscle", "pelvis", "pelvis", "sph", Vector3(-0.1, 0.0, 0.07), Vector3(0.08, 0.075, 0.05))
	A.call("gluteus_r", "Right gluteal muscles", "muscle", "pelvis", "pelvis", "sph", Vector3(0.1, 0.0, 0.07), Vector3(0.08, 0.075, 0.05))
	A.call("skin_pelvis", "Pelvic skin and soft tissue", "skin", "pelvis", "pelvis", "box", Vector3(0, 0.03, 0.0), Vector3(0.32, 0.14, 0.2))
	# ------------------------------------------------------------- arms
	for s: String in ["l", "r"]:
		var sn := "Left" if s == "l" else "Right"
		var ru := "arm_%s_u" % s
		var rf := "arm_%s_f" % s
		var ub := "upper_arm_" + s
		var lb := "lower_arm_" + s
		A.call("humerus_" + s, sn + " humerus", "skeleton", ru, ub, "cap", Vector3(0, -0.14, 0), Vector3(0.014, 0.29, 0.014))
		A.call("deltoid_" + s, sn + " deltoid", "muscle", ru, ub, "sph", Vector3(0, -0.055, 0), Vector3(0.05, 0.075, 0.05))
		A.call("biceps_" + s, sn + " biceps", "muscle", ru, ub, "cap", Vector3(0, -0.15, -0.024), Vector3(0.026, 0.2, 0.026))
		A.call("triceps_" + s, sn + " triceps", "muscle", ru, ub, "cap", Vector3(0, -0.15, 0.026), Vector3(0.028, 0.21, 0.028))
		A.call("rotator_cuff_" + s, sn + " rotator cuff tendons", "tendon", ru, ub, "sph", Vector3(0, -0.02, 0), Vector3(0.036, 0.03, 0.036), Vector3.ZERO, {"joint": "shoulder_" + s})
		A.call("biceps_tendon_" + s, sn + " biceps tendon", "tendon", ru, ub, "cap", Vector3(0, -0.27, -0.018), Vector3(0.006, 0.07, 0.006))
		A.call("brachial_artery_" + s, sn + " brachial artery", "vessel", ru, ub, "cap", Vector3(0.006, -0.15, -0.006), Vector3(0.006, 0.28, 0.006), Vector3.ZERO, {"artery": true})
		A.call("arm_nerve_" + s, sn + " brachial plexus and arm nerves", "nerve", ru, ub, "cap", Vector3(-0.006, -0.15, -0.002), Vector3(0.005, 0.28, 0.005), Vector3.ZERO, {"limb_nerve": "arm_" + s})
		A.call("shoulder_" + s, sn + " shoulder joint", "joint", ru, ub, "sph", Vector3(0, 0, 0), Vector3(0.028, 0.028, 0.028), Vector3.ZERO, {"joint": "shoulder_" + s})
		A.call("lig_shoulder_" + s, sn + " shoulder capsule and ligaments", "ligament", ru, ub, "sph", Vector3(0, 0.0, 0), Vector3(0.036, 0.034, 0.036), Vector3.ZERO, {"joint": "shoulder_" + s})
		A.call("skin_" + ru, sn + " upper arm skin and soft tissue", "skin", ru, ub, "cap", Vector3(0, -0.14, 0), Vector3(0.056, 0.32, 0.056))
		A.call("radius_" + s, sn + " radius", "skeleton", rf, lb, "cap", Vector3(-0.01 if s == "l" else 0.01, -0.14, -0.004), Vector3(0.008, 0.26, 0.008))
		A.call("ulna_" + s, sn + " ulna", "skeleton", rf, lb, "cap", Vector3(0.01 if s == "l" else -0.01, -0.14, 0.006), Vector3(0.008, 0.27, 0.008))
		A.call("hand_" + s, sn + " hand bones", "skeleton", rf, lb, "box", Vector3(0, -0.315, 0.0), Vector3(0.05, 0.075, 0.016))
		A.call("elbow_" + s, sn + " elbow joint", "joint", rf, lb, "sph", Vector3(0, 0, 0), Vector3(0.022, 0.022, 0.022), Vector3.ZERO, {"joint": "elbow_" + s})
		A.call("lig_elbow_" + s, sn + " elbow collateral ligaments", "ligament", rf, lb, "sph", Vector3(0, -0.005, 0), Vector3(0.03, 0.016, 0.03), Vector3.ZERO, {"joint": "elbow_" + s})
		A.call("wrist_" + s, sn + " wrist joint", "joint", rf, lb, "sph", Vector3(0, -0.275, 0), Vector3(0.022, 0.014, 0.016), Vector3.ZERO, {"joint": "wrist_" + s})
		A.call("lig_wrist_" + s, sn + " wrist ligaments", "ligament", rf, lb, "sph", Vector3(0, -0.28, 0), Vector3(0.028, 0.012, 0.02), Vector3.ZERO, {"joint": "wrist_" + s})
		A.call("forearm_flexors_" + s, sn + " forearm muscles", "muscle", rf, lb, "cap", Vector3(0, -0.12, 0), Vector3(0.026, 0.2, 0.026))
		A.call("forearm_tendons_" + s, sn + " wrist and finger tendons", "tendon", rf, lb, "cap", Vector3(0, -0.23, -0.004), Vector3(0.007, 0.1, 0.007))
		A.call("radial_artery_" + s, sn + " radial artery", "vessel", rf, lb, "cap", Vector3(-0.012 if s == "l" else 0.012, -0.14, -0.015), Vector3(0.004, 0.26, 0.004), Vector3.ZERO, {"artery": true})
		A.call("forearm_nerve_" + s, sn + " median and radial nerves", "nerve", rf, lb, "cap", Vector3(0, -0.15, -0.012), Vector3(0.004, 0.28, 0.004), Vector3.ZERO, {"limb_nerve": "arm_" + s})
		A.call("skin_" + rf, sn + " forearm and hand skin", "skin", rf, lb, "cap", Vector3(0, -0.13, 0), Vector3(0.045, 0.3, 0.045))
	# ------------------------------------------------------------- legs
	for s: String in ["l", "r"]:
		var sn2 := "Left" if s == "l" else "Right"
		var ru2 := "leg_%s_u" % s
		var rl := "leg_%s_l" % s
		var tb := "thigh_" + s
		var sb := "shin_" + s
		A.call("femur_" + s, sn2 + " femur", "skeleton", ru2, tb, "cap", Vector3(0, -0.22, 0), Vector3(0.02, 0.45, 0.02))
		A.call("quadriceps_" + s, sn2 + " quadriceps", "muscle", ru2, tb, "cap", Vector3(0, -0.21, -0.018), Vector3(0.05, 0.4, 0.045))
		A.call("hamstrings_" + s, sn2 + " hamstrings", "muscle", ru2, tb, "cap", Vector3(0, -0.2, 0.026), Vector3(0.044, 0.38, 0.04))
		A.call("quad_tendon_" + s, sn2 + " quadriceps and patellar tendon", "tendon", ru2, tb, "cap", Vector3(0, -0.43, -0.03), Vector3(0.011, 0.07, 0.008))
		A.call("femoral_artery_" + s, sn2 + " femoral artery", "vessel", ru2, tb, "cap", Vector3(0.008, -0.21, -0.03), Vector3(0.008, 0.42, 0.008), Vector3.ZERO, {"artery": true, "major": true})
		A.call("sciatic_" + s, sn2 + " sciatic nerve", "nerve", ru2, tb, "cap", Vector3(-0.006, -0.21, 0.02), Vector3(0.006, 0.42, 0.006), Vector3.ZERO, {"limb_nerve": "leg_" + s})
		A.call("hip_" + s, sn2 + " hip joint", "joint", ru2, tb, "sph", Vector3(0, 0, 0), Vector3(0.032, 0.032, 0.032), Vector3.ZERO, {"joint": "hip_" + s})
		A.call("lig_hip_" + s, sn2 + " hip capsule and ligaments", "ligament", ru2, tb, "sph", Vector3(0, -0.01, 0), Vector3(0.04, 0.036, 0.04), Vector3.ZERO, {"joint": "hip_" + s})
		A.call("skin_" + ru2, sn2 + " thigh skin and soft tissue", "skin", ru2, tb, "cap", Vector3(0, -0.21, 0), Vector3(0.078, 0.48, 0.078))
		A.call("patella_" + s, sn2 + " patella", "skeleton", rl, sb, "sph", Vector3(0, 0.0, -0.045), Vector3(0.02, 0.022, 0.01))
		A.call("tibia_" + s, sn2 + " tibia", "skeleton", rl, sb, "cap", Vector3(0, -0.2, -0.004), Vector3(0.018, 0.4, 0.018))
		A.call("fibula_" + s, sn2 + " fibula", "skeleton", rl, sb, "cap", Vector3(0.035 if s == "l" else -0.035, -0.2, 0.006), Vector3(0.009, 0.38, 0.009))
		A.call("foot_" + s, sn2 + " foot bones", "skeleton", rl, sb, "box", Vector3(0, -0.41, -0.05), Vector3(0.07, 0.036, 0.2))
		A.call("knee_" + s, sn2 + " knee joint", "joint", rl, sb, "sph", Vector3(0, 0.0, 0), Vector3(0.034, 0.03, 0.034), Vector3.ZERO, {"joint": "knee_" + s})
		A.call("acl_" + s, sn2 + " cruciate ligaments", "ligament", rl, sb, "cap", Vector3(0, 0.0, -0.004), Vector3(0.006, 0.05, 0.006), Vector3(20, 0, 0), {"joint": "knee_" + s})
		A.call("mcl_" + s, sn2 + " collateral ligaments", "ligament", rl, sb, "cap", Vector3(0.036 if s == "l" else -0.036, -0.02, 0.0), Vector3(0.005, 0.08, 0.005), Vector3.ZERO, {"joint": "knee_" + s})
		A.call("ankle_" + s, sn2 + " ankle joint", "joint", rl, sb, "sph", Vector3(0, -0.385, 0.0), Vector3(0.03, 0.022, 0.03), Vector3.ZERO, {"joint": "ankle_" + s})
		A.call("lig_ankle_" + s, sn2 + " ankle ligaments", "ligament", rl, sb, "sph", Vector3(0, -0.39, 0.0), Vector3(0.04, 0.02, 0.036), Vector3.ZERO, {"joint": "ankle_" + s})
		A.call("gastrocnemius_" + s, sn2 + " calf muscles", "muscle", rl, sb, "cap", Vector3(0, -0.11, 0.03), Vector3(0.045, 0.24, 0.04))
		A.call("tibialis_" + s, sn2 + " tibialis anterior", "muscle", rl, sb, "cap", Vector3(0, -0.15, -0.032), Vector3(0.022, 0.26, 0.022))
		A.call("achilles_" + s, sn2 + " Achilles tendon", "tendon", rl, sb, "cap", Vector3(0, -0.32, 0.034), Vector3(0.009, 0.13, 0.009), Vector3.ZERO, {"joint": "ankle_" + s})
		A.call("tibial_artery_" + s, sn2 + " tibial artery", "vessel", rl, sb, "cap", Vector3(0, -0.2, 0.012), Vector3(0.005, 0.38, 0.005), Vector3.ZERO, {"artery": true})
		A.call("tibial_nerve_" + s, sn2 + " tibial and peroneal nerves", "nerve", rl, sb, "cap", Vector3(0.012, -0.2, 0.016), Vector3(0.005, 0.38, 0.005), Vector3.ZERO, {"limb_nerve": "leg_" + s})
		A.call("skin_" + rl, sn2 + " lower leg and foot skin", "skin", rl, sb, "cap", Vector3(0, -0.2, 0), Vector3(0.062, 0.44, 0.062))
	for d in _list:
		d["center"] = d["pos"]
		var sz: Vector3 = d["size"]
		d["radius"] = (maxf(sz.x, maxf(sz.y * (0.5 if d["shape"] == "cap" else 1.0), sz.z))) * (1.0 if d["shape"] != "box" else 0.8)

## Layer grouping used by the inspection view and its visibility toggles.
static func layer_of(def: Dictionary) -> String:
	var sysid: String = def["system"]
	if sysid == "organ" and def["id"] == "heart":
		return "vessel"
	if sysid == "tendon":
		return "muscle"
	if sysid == "ligament" or sysid == "joint":
		return "joint"
	return sysid

static func layers_for_view(view: String) -> Array:
	match view:
		"external": return []
		"skeletal": return ["skeleton"]
		"muscular": return ["muscle"]
		"nervous": return ["nerve"]
		"circulatory": return ["vessel"]
		"organs": return ["organ"]
		"joints": return ["joint", "skeleton"]
		"combined": return ["skeleton", "muscle", "nerve", "vessel", "organ", "joint"]
	return []

const LAYERS := ["skin", "skeleton", "joint", "muscle", "nerve", "vessel", "organ"]
const LAYER_NAMES := {"skin": "Skin", "skeleton": "Skeleton", "joint": "Joints and ligaments", "muscle": "Muscles and tendons",
	"nerve": "Nervous system", "vessel": "Circulation", "organ": "Organs"}
