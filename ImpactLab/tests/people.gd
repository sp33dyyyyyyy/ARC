extends Node
## Characters: body types and faces, ragdoll limb deformity, and bystanders who give CPR.
## Run: godot --headless --path . -- --test=people

var fails := 0
var total := 0

func check(name: String, ok: bool, info: String = "") -> void:
	total += 1
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	_go.call_deferred()

func _go() -> void:
	await frames(40)
	Settings.data["max_npcs"] = 60
	Settings.data["max_ragdolls"] = 8
	Game.player.global_position = Vector3(0, 0.15, 30)

	# ---- variety
	var types := {}
	var styles := {}
	var hmin := 9.0
	var hmax := 0.0
	var gmin := 9.0
	var gmax := 0.0
	var lmin := 9.0
	var lmax := 0.0
	var hats := 0
	var specs := 0
	var beards := 0
	var gen := Npc.create("neutral")
	for i in 200:
		var a := gen._random_appearance()
		types[a["body_type"]] = true
		styles[a["hair_style"]] = true
		hmin = minf(hmin, float(a["height"]))
		hmax = maxf(hmax, float(a["height"]))
		gmin = minf(gmin, float(a["girth"]))
		gmax = maxf(gmax, float(a["girth"]))
		lmin = minf(lmin, float(a["limb"]))
		lmax = maxf(lmax, float(a["limb"]))
		if str(a["hat"]) != "":
			hats += 1
		if bool(a["glasses"]):
			specs += 1
		if bool(a["beard"]):
			beards += 1
	gen.free()
	check("200 people use all %d body types" % Npc.BODY_TYPES.size(), types.size() == Npc.BODY_TYPES.size())
	check("hair styles vary (%d)" % styles.size(), styles.size() >= 5)
	check("heights span a real range (%.2f to %.2f)" % [hmin, hmax], hmax - hmin > 0.15 and hmin > 0.8 and hmax < 1.25)
	check("torso girth varies (%.2f to %.2f)" % [gmin, gmax], gmax - gmin > 0.5)
	check("limb thickness varies (%.2f to %.2f)" % [lmin, lmax], lmax - lmin > 0.3)
	check("some wear hats, glasses and beards (%d/%d/%d of 200)" % [hats, specs, beards], hats > 20 and specs > 10 and beards > 5)

	# ---- the rig follows the body type
	var thin := NpcRig.new()
	var wide := NpcRig.new()
	add_child(thin)
	add_child(wide)
	thin.build({"height": 1.0, "build": 1.0, "girth": 0.84, "limb": 0.84, "head": 1.0, "hair_style": "bald"})
	wide.build({"height": 1.0, "build": 1.0, "girth": 1.5, "limb": 1.34, "head": 1.05, "hair_style": "long", "hat": "cap", "glasses": true, "beard": true})
	var rt := float((thin._limb["thigh_l"] as Dictionary)["r"])
	var rw := float((wide._limb["thigh_l"] as Dictionary)["r"])
	check("a heavy build has thicker thighs (%.3f vs %.3f)" % [rw, rt], rw > rt * 1.4)
	check("head scale applies", absf(wide.vis["head"].scale.x - 1.05) < 0.001)
	check("accessories add meshes to the head", _meshes(wide.vis["head"]) > _meshes(thin.vis["head"]) + 4, "%d vs %d" % [_meshes(wide.vis["head"]), _meshes(thin.vis["head"])])
	thin.queue_free()
	wide.queue_free()
	var big := Patient.new(1)
	big.randomise_identity({"height": 1.0, "build": 1.1, "girth": 1.5, "name": "A"})
	var small := Patient.new(1)
	small.randomise_identity({"height": 1.0, "build": 1.1, "girth": 0.84, "name": "B"})
	check("girth changes body weight (%.0f vs %.0f kg)" % [big.weight_kg, small.weight_kg], big.weight_kg > small.weight_kg * 1.4)
	var app := {"girth": 1.3, "limb": 1.1, "head": 1.02, "hair_style": "bun", "hat": "beanie", "glasses": true, "beard": false, "body_type": "stocky", "height": 1.0, "build": 1.0, "skin": Color(0.5, 0.4, 0.3)}
	var tn := Game.spawn("npc_neutral", Transform3D(Basis.IDENTITY, Vector3(6, 0.2, 40)), false) as Npc
	tn.app = app
	var js := tn.serialize()
	var back := Npc.app_from_json(js["app"])
	check("body type and accessories survive saving", str(back.get("hair_style")) == "bun" and str(back.get("hat")) == "beanie" and bool(back.get("glasses")) and absf(float(back.get("girth")) - 1.3) < 0.001)

	# ---- ragdoll limb deformity: a broken upper arm and thigh show on the shaft
	var n := Game.spawn("npc_neutral", Transform3D(Basis.IDENTITY, Vector3(-6, 0.2, 40)), false) as Npc
	await frames(30)
	var pt := n.health.patient
	pt.set_fracture_type("humerus_l", "complete", 1.5)
	pt.set_fracture_type("femur_r", "complete", 1.5)
	for bb in [["humerus_l", Vector2(20.0, 5.0)], ["femur_r", Vector2(18.0, 6.0)]]:
		pt.fx[bb[0]]["ang"] = bb[1]
		pt.fx[bb[0]]["nat_ang"] = bb[1]
	n.rig.set_deform(pt, true)
	check("ragdoll: the broken upper arm shaft bends", n.rig._dist.has("upper_arm_l") and (n.rig._dist["upper_arm_l"] as Node3D).rotation_degrees.length() > 5.0, "%.1f deg" % ((n.rig._dist["upper_arm_l"] as Node3D).rotation_degrees.length() if n.rig._dist.has("upper_arm_l") else 0.0))
	check("ragdoll: so does the broken thigh", n.rig._dist.has("thigh_r") and (n.rig._dist["thigh_r"] as Node3D).rotation_degrees.length() > 5.0)
	check("ragdoll: the forearm is not dragged along (its body is separate)", (n.rig.bones["lower_arm_l"] as Node3D).position.distance_to(n.rig.rest["lower_arm_l"]) < 0.001)
	n.rig.set_deform(pt, false)
	await frames(60)
	check("standing: the same break carries the forearm", (n.rig.bones["lower_arm_l"] as Node3D).position.distance_to(n.rig.rest["lower_arm_l"]) > 0.001)
	n.rig.set_deform(pt, true)
	check("back to a ragdoll puts the forearm home again", (n.rig.bones["lower_arm_l"] as Node3D).position.distance_to(n.rig.rest["lower_arm_l"]) < 0.001)

	# ---- bystanders give CPR
	var victim := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 38.0)), "lie", "arrest")
	var helper := Game.spawn("npc_neutral", Transform3D(Basis.IDENTITY, Vector3(3.0, 0.15, 38.0)), false) as Npc
	helper.fear = 0.0
	var vp := victim.health.patient
	var secs := 0
	while secs < 45 and vp.comp_count < 12:
		await frames(60)
		secs += 1
	check("a neutral bystander goes to the patient and gives compressions (%d in %d s)" % [vp.comp_count, secs], vp.comp_count >= 12)
	var doing: Npc = null
	var count_helping := 0
	for cand in [helper, tn, n]:
		if cand.state == Npc.S.HELP and cand.help_target == victim:
			count_helping += 1
			if cand._cpr_n > 0:
				doing = cand
	check("someone kneels and does it, and only one person at a time", doing != null and count_helping == 1, "%d helping" % count_helping)
	check("their CPR is decent (quality %.2f)" % vp.cpr_quality, vp.cpr_quality > 0.5)
	var held_comps := vp.comp_count
	secs = 0
	while secs < 40 and vp.breath_count < 2:
		await frames(60)
		secs += 1
	check("they stop for rescue breaths after 30 (%d breaths, %d compressions)" % [vp.breath_count, vp.comp_count], vp.breath_count >= 2 and vp.comp_count >= 30)
	var rival := Game.spawn("npc_neutral", Transform3D(Basis.IDENTITY, Vector3(-3.0, 0.15, 38.0)), false) as Npc
	await frames(120)
	check("a second bystander does not crowd in on the same patient", rival.state != Npc.S.HELP or rival.help_target != victim)
	vp.restart_heart(0.0)
	await frames(90)
	check("they stop when the heart restarts", doing.state != Npc.S.HELP or doing._cpr_n == 0)
	print("SUMMARY %d/%d passed, %d failed" % [total - fails, total, fails])
	get_tree().quit(1 if fails > 0 else 0)

func _meshes(n: Node) -> int:
	var c := 0
	for ch in n.get_children():
		if ch is MeshInstance3D:
			c += 1
		c += _meshes(ch)
	return c
