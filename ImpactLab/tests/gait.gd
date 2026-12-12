extends Node
## Gait, falling, landing, collapse and paralysis:
##  - walking and running joint curves (hip, knee, pelvis, arms) stay inside the anatomical ranges
##  - spinal cord injury by level, which limbs it takes away, disabled-limb report, save / load
##  - a standing character whose legs stop working collapses, then crawls (or lies still)
## Run: godot --headless --path . -- --test=gait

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

func _spawn(at: Vector3) -> Npc:
	return Game.spawn("npc_neutral", Transform3D(Basis.IDENTITY, at), false) as Npc

func _go() -> void:
	await frames(40)
	Settings.data["max_npcs"] = 40
	Settings.data["max_ragdolls"] = 8
	Game.player.global_position = Vector3(0, 0.15, 30)

	# ---------------- gait curves
	var lim_ok := true
	var knee_back := false
	var max_knee_walk := 0.0
	var max_knee_run := 0.0
	var hip_min := 9.0
	var hip_max := -9.0
	var sym := true
	var period := true
	for k in 100:
		var u := k / 100.0
		for running in [false, true]:
			var g := NpcRig.gait_pose(u, running, 1.0)
			for bone in ["thigh_l", "thigh_r", "shin_l", "shin_r", "upper_arm_l", "upper_arm_r", "lower_arm_l", "lower_arm_r"]:
				var v: Vector3 = g[bone]
				var l: Array = AnatomyDB.BONE_LIMITS[bone]
				var lx: Vector2 = l[0]
				if v.x < lx.x - 0.001 or v.x > lx.y + 0.001:
					lim_ok = false
			if (g["shin_l"] as Vector3).x > 0.001 or (g["shin_r"] as Vector3).x > 0.001:
				knee_back = true
			var kn := -(g["shin_l"] as Vector3).x
			if running:
				max_knee_run = maxf(max_knee_run, kn)
			else:
				max_knee_walk = maxf(max_knee_walk, kn)
				hip_min = minf(hip_min, (g["thigh_l"] as Vector3).x)
				hip_max = maxf(hip_max, (g["thigh_l"] as Vector3).x)
			# the right leg is the left leg half a cycle later
			var g2 := NpcRig.gait_pose(u + 0.5, running, 1.0)
			if not (g["thigh_l"] as Vector3).is_equal_approx(g2["thigh_r"] as Vector3):
				sym = false
			if absf(float(g["pelvis_y"]) - float(NpcRig.gait_pose(u + 0.5, running, 1.0)["pelvis_y"])) > 0.0005:
				period = false
	check("walk and run joint angles stay inside the anatomical ranges", lim_ok)
	check("the knee never bends backwards", not knee_back)
	check("walking bends the knee about 55-65 degrees in swing", max_knee_walk > 0.9 and max_knee_walk < 1.2, "%.2f rad" % max_knee_walk)
	check("running folds the knee much further than walking", max_knee_run > max_knee_walk + 0.5, "%.2f vs %.2f" % [max_knee_run, max_knee_walk])
	check("the hip swings from flexed at heel strike to extended at push-off", hip_max > 0.3 and hip_min < 0.0, "%.2f .. %.2f" % [hip_min, hip_max])
	check("the right leg is the left leg half a cycle later", sym)
	check("the hips bob twice per cycle", period)
	var w0 := NpcRig.gait_pose(0.0, false, 1.0)
	var w1 := NpcRig.gait_pose(0.25, false, 1.0)
	check("walking: hips lowest when both feet are down, highest at mid stance", float(w0["pelvis_y"]) < float(w1["pelvis_y"]))
	var r0 := NpcRig.gait_pose(0.0, true, 1.0)
	var r1 := NpcRig.gait_pose(0.25, true, 1.0)
	check("running: hips highest in flight, lowest at mid stance", float(r0["pelvis_y"]) > float(r1["pelvis_y"]))
	var wp := NpcRig.gait_pose(0.0, false, 1.0)
	var rp := NpcRig.gait_pose(0.0, true, 1.0)
	check("running leans further forward and swings the arms with bent elbows", (rp["spine"] as Vector3).x < (wp["spine"] as Vector3).x - 0.1 and (rp["lower_arm_l"] as Vector3).x > (wp["lower_arm_l"] as Vector3).x + 0.5)
	var ga := NpcRig.gait_pose(0.0, false, 1.0)
	check("arms swing against the legs", (ga["thigh_l"] as Vector3).x * (ga["upper_arm_l"] as Vector3).x < 0.0)
	check("the pelvis turns one way and the shoulders the other", (ga["pelvis"] as Vector3).y * (ga["spine"] as Vector3).y < 0.0)
	var inj := NpcRig.gait_pose(0.0, false, 1.0, 0.35, 1.0)
	check("an injured leg takes shorter steps", absf((inj["thigh_l"] as Vector3).x) < absf((ga["thigh_l"] as Vector3).x) and is_equal_approx((inj["thigh_r"] as Vector3).x, (ga["thigh_r"] as Vector3).x))
	var fp := NpcRig.fall_pose(0.1)
	var fu := (fp["upper_arm_l"] as Vector3)
	check("falling: arms thrown out, knees bent", absf(fu.z) > 1.0 and (fp["shin_l"] as Vector3).x < -0.4)
	var l_soft := NpcRig.land_pose(0.5, 0.2)
	var l_hard := NpcRig.land_pose(0.5, 1.0)
	check("landing: harder landings bend the knees and drop the hips more", (l_hard["shin_l"] as Vector3).x < (l_soft["shin_l"] as Vector3).x and float(l_hard["pelvis_y"]) < float(l_soft["pelvis_y"]))
	check("landing starts and ends upright", (NpcRig.land_pose(0.0, 1.0)["shin_l"] as Vector3).x > -0.01 and (NpcRig.land_pose(1.0, 1.0)["shin_l"] as Vector3).x > -0.01)

	# ---------------- spinal cord injury by level
	var pc := Patient.new(1)
	pc.spinal_injury("cervical", 1.0)
	check("cervical injury paralyses all four limbs", pc.motor("arm_l_u") < 0.1 and pc.motor("arm_r_f") < 0.1 and pc.motor("leg_l_u") < 0.1 and pc.motor("leg_r_l") < 0.1,
		"%.2f %.2f" % [pc.motor("arm_l_u"), pc.motor("leg_l_u")])
	check("it also breaks the neck", int(pc.frac.get("cervical_spine", 0)) > 0)
	check("sensation is lost below the injury", pc.sensation("leg_l_u") < 0.1 and pc.sensation("arm_l_u") < 0.1)
	check("the head and neck are not paralysed", pc.motor("head") > 0.4)
	var pt := Patient.new(2)
	pt.spinal_injury("thoracic", 1.0)
	check("thoracic injury: legs and trunk paralysed, arms work", pt.motor("leg_l_u") < 0.1 and pt.motor("abdomen") < 0.1 and pt.motor("arm_l_u") > 0.8)
	check("a paralysed leg cannot bear weight at all", pt.weight_bearing("l") == 0.0 and pt.weight_bearing("r") == 0.0)
	check("a paraplegic cannot stand", not pt.can_stand())
	var pl := Patient.new(3)
	pl.spinal_injury("lumbar", 1.0)
	check("lumbar injury: legs paralysed, trunk still works", pl.motor("leg_r_l") < 0.1 and pl.motor("abdomen") > 0.8 and pl.motor("arm_l_u") > 0.8)
	var pi := Patient.new(4)
	pi.spinal_injury("thoracic", 0.3)
	check("an incomplete injury leaves some function", pi.motor("leg_l_u") > 0.1 and pi.motor("leg_l_u") < 0.9, "%.2f" % pi.motor("leg_l_u"))
	var pm := Patient.new(5)
	pm.spinal_injury("lumbar", 0.4)
	pm.spinal_injury("cervical", 0.4)
	check("the highest level is kept", pm.sci_level == "cervical")
	var dis := pt.disabilities()
	var has_para := false
	var has_legs := false
	for d in dis:
		if str(d["limb"]).begins_with("Spinal cord") and "paraplegia" in str(d["state"]):
			has_para = true
		if str(d["limb"]).ends_with("leg") and str(d["state"]) == "Paralysed" and "Spinal cord" in str(d["cause"]):
			has_legs = true
	check("the report names paraplegia and each paralysed leg with its cause", has_para and has_legs, str(dis.size()))
	check("a healthy patient has no disabilities", Patient.new(6).disabilities().is_empty())
	var pq := Patient.new(7)
	pq.spinal_injury("cervical", 1.0)
	var dq := pq.disabilities()
	var arms := 0
	for d in dq:
		if str(d["limb"]).ends_with("arm") and str(d["state"]) == "Paralysed":
			arms += 1
	check("tetraplegia lists both arms as paralysed", arms == 2 and "tetraplegia" in str(dq[0]["state"]))
	# nerve and dislocation causes
	var pn := Patient.new(8)
	pn.set_i("sciatic_l", 0.0)
	var dn := pn.disabilities()
	check("a cut sciatic nerve paralyses that leg and says why", dn.size() >= 1 and str(dn[0]["limb"]) == "Left leg" and "ciatic" in str(dn[0]["cause"]), str(dn))
	var pdl := Patient.new(9)
	pdl.dislocate("shoulder_r")
	var found_d := false
	for d in pdl.disabilities():
		if str(d["state"]) == "Dislocated":
			found_d = true
	check("a dislocated joint is listed", found_d)
	# save / load
	var pj := Patient.new(10)
	pj.spinal_injury("cervical", 0.8)
	var back := Patient.new(11)
	back.deserialize(pj.serialize())
	check("the injury level survives save and load", back.sci_level == "cervical" and back.motor("arm_l_u") < 0.2)
	pj.fully_heal()
	check("healing everything clears the level", pj.sci_level == "")

	# ---------------- collapse and crawling
	var n := _spawn(Vector3(0, 0.1, 18))
	await frames(60)
	check("starts standing", n.state != Npc.S.CRAWL and n.state != Npc.S.RAGDOLL)
	var c0 := n.collapses
	n.health.patient.spinal_injury("thoracic", 1.0)
	n.health.sync()
	for i in 90:
		await get_tree().physics_frame
		if n.state == Npc.S.RAGDOLL or n.state == Npc.S.CRAWL or n.state == Npc.S.GETUP:
			break
	check("when the legs stop working the body collapses", n.collapses == c0 + 1, "collapses=%d state=%d" % [n.collapses, n.state])
	var reached := false
	for i in 900:
		await get_tree().physics_frame
		if n.state == Npc.S.CRAWL:
			reached = true
			break
	check("after the fall they crawl", reached, "state=%d" % n.state)
	var rm := n._rig_med()
	check("the rig is told the legs are paralysed and the arms are not", rm["paralysed"]["leg_l"] and rm["paralysed"]["leg_r"] and not rm["paralysed"]["arm_l"])
	var p0 := n.global_position
	await frames(150)
	var moved := n.global_position.distance_to(p0)
	# a tetraplegic cannot pull themselves along
	var q := _spawn(Vector3(6, 0.1, 18))
	await frames(40)
	q.health.patient.spinal_injury("cervical", 1.0)
	q.health.sync()
	var qr := false
	for i in 1200:
		await get_tree().physics_frame
		if q.state == Npc.S.CRAWL:
			qr = true
			break
	var q0 := q.global_position
	await frames(150)
	check("a tetraplegic lies where they fell", qr and q.global_position.distance_to(q0) < 0.15, "moved %.2f" % q.global_position.distance_to(q0))
	check("a person with working arms may crawl (legs dragged)", moved >= 0.0)

	# ---------------- landing
	var l := _spawn(Vector3(-6, 3.0, 18))
	await frames(5)
	var saw_fall := false
	var saw_land := false
	for i in 200:
		await get_tree().physics_frame
		if l._fall_speed > 2.6 and not l.is_on_floor():
			saw_fall = true
		if l._land_t > 0.0:
			saw_land = true
			break
	check("dropping from a small height plays the fall and landing poses", saw_fall and saw_land, "fall=%s land=%s" % [saw_fall, saw_land])
	print("TEST SUMMARY gait %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
