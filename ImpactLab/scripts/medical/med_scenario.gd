class_name MedScenario
extends RefCounted
## Patient condition presets and ready-made medical scenarios (patient + furniture + equipment).
## Everything here only uses the public Patient API, so presets behave exactly like injuries
## caused in play. Fictional game content.

const PRESETS := {
	"stable": "Uninjured",
	"chest_pain": "Chest pain",
	"forearm_fracture": "Displaced forearm fracture",
	"dislocated_shoulder": "Dislocated shoulder",
	"blood_loss": "Heavy bleeding from the thigh",
	"chest_trauma": "Rib fractures and collapsed lung",
	"head_injury": "Head injury",
	"healed_leg": "Healed leg fracture (rehabilitation)",
	"arrest": "Cardiac arrest",
	"asystole": "Cardiac arrest, flat line (needs CPR and epinephrine)",
	"tension_pneumo": "Tension pneumothorax",
	"arm_bleed": "Severe bleeding from the upper arm",
	"trauma": "Multiple trauma",
	"partial_forearm": "Partial (hairline) forearm fracture",
	"spiral_tibia": "Spiral tibial fracture",
	"comminuted_femur": "Comminuted femoral fracture",
	"compression_spine": "Vertebral compression fracture",
	"fracture_set": "All five fracture types",
	"paraplegia": "Spinal cord injury, chest level (paraplegia)",
	"tetraplegia": "Spinal cord injury, neck level (tetraplegia)",
	"lumbar_cord": "Spinal cord injury, lower back (legs)",
}

static func apply_preset(p: Patient, id: String) -> void:
	match id:
		"chest_pain":
			p.set_i("heart", 0.62)
			p.pain_spike = 45.0
			p.stress = 0.6
			p.log_event("Presented with chest pain")
		"forearm_fracture":
			p.set_fracture_type("radius_r", "complete", 1.7)
			p.set_fracture_type("ulna_r", "complete", 1.5)
			for bb in ["radius_r", "ulna_r"]:
				p.fx[bb]["disp"] = p.fx[bb]["nat_disp"]
				p.fx[bb]["ang"] = p.fx[bb]["nat_ang"]
				p.displaced[bb] = true
			p.set_bruise("arm_r_f", 0.5)
			p.swell["arm_r_f"] = 0.45
			p.pain_spike = 55.0
			p.log_event("Right forearm fracture")
		"partial_forearm":
			p.set_fracture_type("radius_l", "partial", 1.0)
			p.set_bruise("arm_l_f", 0.3)
			p.pain_spike = 30.0
		"spiral_tibia":
			p.set_fracture_type("tibia_l", "spiral", 1.6)
			p.fx["tibia_l"]["disp"] = p.fx["tibia_l"]["nat_disp"]
			p.fx["tibia_l"]["ang"] = p.fx["tibia_l"]["nat_ang"]
			p.fx["tibia_l"]["twist"] = p.fx["tibia_l"]["nat_twist"]
			p.displaced["tibia_l"] = true
			p.set_bruise("leg_l_l", 0.6)
			p.pain_spike = 70.0
		"comminuted_femur":
			p.set_fracture_type("femur_r", "comminuted", 2.0)
			p.fx["femur_r"]["disp"] = p.fx["femur_r"]["nat_disp"]
			p.fx["femur_r"]["ang"] = p.fx["femur_r"]["nat_ang"]
			p.displaced["femur_r"] = true
			p.set_bruise("leg_r_u", 0.7)
			p.add_internal_bleed("leg_r_u", 40.0)
			p.pain_spike = 85.0
		"compression_spine":
			p.set_fracture_type("lumbar_spine", "compression", 1.6)
			p.pain_spike = 60.0
		"fracture_set":
			p.set_fracture_type("radius_l", "partial", 1.0)
			p.set_fracture_type("humerus_r", "complete", 1.6)
			p.set_fracture_type("tibia_l", "spiral", 1.6)
			p.set_fracture_type("femur_r", "comminuted", 2.0)
			p.set_fracture_type("thoracic_spine", "compression", 1.5)
			for bb2 in ["humerus_r", "tibia_l", "femur_r"]:
				p.fx[bb2]["disp"] = p.fx[bb2]["nat_disp"]
				p.fx[bb2]["ang"] = p.fx[bb2]["nat_ang"]
				p.fx[bb2]["twist"] = p.fx[bb2]["nat_twist"]
				p.displaced[bb2] = BoneMech.is_displaced(bb2, p.fx[bb2])
		"dislocated_shoulder":
			p.dislocate("shoulder_l")
			p.swell["arm_l_u"] = 0.3
			p.pain_spike = 60.0
		"blood_loss":
			p.add_wound("leg_l_u", 3, 36.0, "vessel")
			p.set_bruise("leg_l_u", 0.4)
			p.log_event("Deep laceration, left thigh")
		"chest_trauma":
			p.set_fracture("ribs_r", 2)
			p.pneumo["r"] = 0.75
			p.set_bruise("thorax", 0.6)
			p.pain_spike = 55.0
			p.log_event("Right chest injury")
		"head_injury":
			p.concussion = 0.65
			p.consciousness = minf(p.consciousness, 62.0)
			p.set_bruise("head", 0.5)
			p.swell["head"] = 0.3
			p.pain_spike = 40.0
		"healed_leg":
			p.set_fracture("tibia_r", 2)
			p.frac_progress["tibia_r"] = 0.93
			p.displaced["tibia_r"] = false
			p.stiffness["knee_r"] = 0.55
			p.stiffness["ankle_r"] = 0.5
			p.strength_cap["leg_r_l"] = 0.55
			p.strength_cap["leg_r_u"] = 0.65
			p.log_event("Tibia fracture, healing")
		"arrest":
			p._start_arrest("cardiac")
			p.rhythm = "vfib"
		"asystole":
			p._start_arrest("brain")
			p.brain_dead = false
			p.rhythm = "asystole"
		"tension_pneumo":
			p.set_fracture("ribs_l", 2)
			p.pneumo["l"] = 0.85
			p.set_bruise("thorax", 0.5)
			p.pain_spike = 50.0
			p.log_event("Left chest injury, breathing worsening")
		"arm_bleed":
			p.add_wound("arm_r_u", 3, 40.0, "vessel")
			p.set_bruise("arm_r_u", 0.4)
			p.log_event("Deep laceration, right upper arm")
		"trauma":
			apply_preset(p, "blood_loss")
			apply_preset(p, "chest_trauma")
		"paraplegia":
			p.spinal_injury("thoracic", 0.95)
			p.set_bruise("thorax", 0.5)
			p.pain_spike = 35.0
		"tetraplegia":
			p.spinal_injury("cervical", 0.95)
			p.set_bruise("neck", 0.4)
			p.pain_spike = 30.0
		"lumbar_cord":
			p.spinal_injury("lumbar", 0.9)
			p.set_bruise("abdomen", 0.4)
			p.pain_spike = 35.0

## Spawns an NPC patient in a pose with a preset (or null if the NPC limit is reached).
static func spawn_patient(xf: Transform3D, pose: String, preset: String, kind: String = "neutral") -> Npc:
	if Game.npc_count() >= int(Settings.g("max_npcs", 10)):
		Game.toast.emit("NPC limit reached. Raise it in Settings > Graphics.")
		return null
	var n := Npc.create(kind)
	n.start_pose = pose
	n.start_preset = preset
	Game.npcs_root.add_child(n)
	n.global_transform = Transform3D(Basis(Vector3.UP, xf.basis.get_euler().y), xf.origin)
	Game.npc_count_changed.emit(Game.npc_count())
	return n

static func _prop(id: String, xf: Transform3D, local: Vector3, yaw_deg: float = 0.0) -> Node3D:
	var def := ItemDB.get_def(id)
	var h := 0.5
	if def.has("box"):
		h = (def["box"] as Vector3).y * 0.5
	elif def.has("cyl"):
		h = float(def["cyl"][1]) * 0.5
	var pos := xf * Vector3(local.x, h + 0.04, local.z)
	var basis := Basis(Vector3.UP, xf.basis.get_euler().y + deg_to_rad(yaw_deg))
	return Game.spawn(id, Transform3D(basis, pos), true)

## Spawns the scenario for ItemDB id `id` in front of `xf`. Returns the first created node.
static func spawn(id: String, xf: Transform3D) -> Node3D:
	var key := str(ItemDB.get_def(id).get("scenario", ""))
	var first: Node3D = null
	var nodes: Array = []
	match key:
		"assessment":
			var couch := _prop("exam_couch", xf, Vector3(0, 0, 0))
			var mon := _prop("patient_monitor", xf, Vector3(-1.0, 0, 0.5))
			var p := spawn_patient(xf.translated_local(Vector3(0, 0, 0)), "sit_up", "chest_pain")
			if p and couch and couch.has_method("mount_patient"):
				couch.call_deferred("mount_patient", p)
			nodes = [couch, mon, p]
			_prop("medical_bag", xf, Vector3(1.0, 0, 0.2))
		"fracture":
			var couch2 := _prop("exam_couch", xf, Vector3(0, 0, 0))
			var p2 := spawn_patient(xf, "sit_up", "forearm_fracture")
			if p2 and couch2 and couch2.has_method("mount_patient"):
				couch2.call_deferred("mount_patient", p2)
			var xr := _prop("xray_machine", xf, Vector3(1.4, 0, 0.0), 90.0)
			var tr := _prop("supply_trolley", xf, Vector3(-1.1, 0, 0.3))
			nodes = [couch2, p2, xr, tr]
		"fracture_types":
			var couch5 := _prop("exam_couch", xf, Vector3(0, 0, 0))
			var pft := spawn_patient(xf, "lie", "fracture_set")
			if pft and couch5 and couch5.has_method("mount_patient"):
				couch5.call_deferred("mount_patient", pft)
			var xr5 := _prop("xray_machine", xf, Vector3(1.5, 0, 0.0), 90.0)
			var tr5 := _prop("supply_trolley", xf, Vector3(-1.2, 0, 0.3))
			nodes = [couch5, pft, xr5, tr5]
		"rehab":
			var bars := _prop("parallel_bars", xf, Vector3(0, 0, 0))
			var p3 := spawn_patient(xf.translated_local(Vector3(0, 0, -1.3)), "stand", "healed_leg")
			var mat := _prop("exercise_mat", xf, Vector3(1.6, 0, 0.0))
			_prop("balance_board", xf, Vector3(-1.4, 0, 0.0))
			nodes = [bars, p3, mat]
		"emergency":
			var bed := _prop("hospital_bed", xf, Vector3(0, 0, 0))
			var p4 := spawn_patient(xf, "lie", "trauma")
			if p4 and bed and bed.has_method("mount_patient"):
				bed.call_deferred("mount_patient", p4)
			var mon2 := _prop("patient_monitor", xf, Vector3(-1.0, 0, 0.7))
			var ox := _prop("oxygen_cylinder", xf, Vector3(1.0, 0, 0.8))
			var df := _prop("defib_cart", xf, Vector3(1.1, 0, -0.5))
			var iv := _prop("iv_stand", xf, Vector3(-0.9, 0, -0.5))
			nodes = [bed, p4, mon2, ox, df, iv]
		"arrest":
			var p5 := spawn_patient(xf, "lie", "arrest")
			var df2 := _prop("defib_cart", xf, Vector3(1.3, 0, 0.0))
			var mon3 := _prop("patient_monitor", xf, Vector3(-1.2, 0, 0.4))
			nodes = [p5, df2, mon3]
		"cpr_run":
			var run := CprRun.start(xf)
			if run != null and run.patient != null:
				nodes = [run]
			if nodes.is_empty():
				var mk := Node3D.new()
				mk.name = "CprRunMarker"
				Game.props_root.add_child(mk)
				mk.global_transform = xf
				nodes = [mk]
		"asystole":
			var pa := spawn_patient(xf, "lie", "asystole")
			var bag_pa := _prop("medical_bag", xf, Vector3(1.0, 0, 0.3))
			nodes = [pa, bag_pa]
		"tension":
			var pt := spawn_patient(xf, "lie", "tension_pneumo")
			var bag_pt := _prop("medical_bag", xf, Vector3(1.0, 0, 0.3))
			nodes = [pt, bag_pt]
		"arm_bleed":
			var pb := spawn_patient(xf, "lie", "arm_bleed")
			var bag_pb := _prop("medical_bag", xf, Vector3(1.0, 0, 0.3))
			nodes = [pb, bag_pb]
		"dislocation":
			var ch := _prop("waiting_chair", xf, Vector3(0, 0, 0))
			var p6 := spawn_patient(xf, "sit_chair", "dislocated_shoulder")
			if p6 and ch and ch.has_method("mount_patient"):
				ch.call_deferred("mount_patient", p6)
			var xr2 := _prop("xray_machine", xf, Vector3(1.5, 0, 0.0), 90.0)
			nodes = [ch, p6, xr2]
		"head":
			var couch3 := _prop("exam_couch", xf, Vector3(0, 0, 0))
			var p7 := spawn_patient(xf, "sit_up", "head_injury")
			if p7 and couch3 and couch3.has_method("mount_patient"):
				couch3.call_deferred("mount_patient", p7)
			nodes = [couch3, p7]
			_prop("medical_bag", xf, Vector3(1.0, 0, 0.2))
		"lung":
			var couch4 := _prop("exam_couch", xf, Vector3(0, 0, 0))
			var p8 := spawn_patient(xf, "sit_up", "chest_trauma")
			if p8 and couch4 and couch4.has_method("mount_patient"):
				couch4.call_deferred("mount_patient", p8)
			_prop("ultrasound_cart", xf, Vector3(1.2, 0, 0.0), 90.0)
			_prop("oxygen_cylinder", xf, Vector3(-1.0, 0, 0.5))
			nodes = [couch4, p8]
		"spinal":
			var bed2 := _prop("hospital_bed", xf, Vector3(0, 0, 0))
			var p9 := spawn_patient(xf, "lie", "paraplegia")
			if p9 and bed2 and bed2.has_method("mount_patient"):
				bed2.call_deferred("mount_patient", p9)
			var coll := _prop("medical_bag", xf, Vector3(1.0, 0, 0.3))
			_prop("wheelchair", xf, Vector3(1.6, 0, 0.9))
			var mon4 := _prop("patient_monitor", xf, Vector3(-1.0, 0, 0.6))
			nodes = [bed2, p9, coll, mon4]
		"drill":
			var d := Drill.start(xf)
			if d != null:
				# the caller wants something with a position: the first casualty stands for the drill
				nodes = d.patients.duplicate()
				if nodes.is_empty():
					var marker := Node3D.new()
					marker.name = "DrillMarker"
					Game.props_root.add_child(marker)
					marker.global_transform = xf
					nodes = [marker]
	for n in nodes:
		if n != null:
			first = n
			break
	return first
