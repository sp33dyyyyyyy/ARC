extends Node
## Character physics test (headless): ragdoll stability, weight distribution, joint limits,
## floor contact, self-repair, sleeping, limits on simultaneous ragdolls, and the transitions
## between standing, walking and ragdoll.
## Run: godot --headless --path . -- --test=ragdoll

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

func _spawn(id: String, at: Vector3, yaw: float = 0.0) -> Npc:
	return Game.spawn(id, Transform3D(Basis(Vector3.UP, yaw), at), false) as Npc

func _max_part_speed(n: Npc) -> float:
	var m := 0.0
	for b in n.parts:
		m = maxf(m, (n.parts[b] as RigidBody3D).linear_velocity.length())
	return m

func _spread(n: Npc) -> float:
	if n.parts.is_empty():
		return 0.0
	var pp := (n.parts["pelvis"] as Node3D).global_position
	var m := 0.0
	for b in n.parts:
		m = maxf(m, (n.parts[b] as Node3D).global_position.distance_to(pp))
	return m

func _go() -> void:
	await frames(40)
	Settings.data["max_npcs"] = 40
	Settings.data["max_ragdolls"] = 8
	var base := Vector3(0, 0.1, 22)
	Game.player.global_position = Vector3(0, 0.15, 30)

	# ---------------- weight distribution
	var total_mass := 0.0
	for b in NpcRig.MASS:
		total_mass += float(NpcRig.MASS[b])
	check("body segment masses add up to a human body", total_mass > 60.0 and total_mass < 75.0, "%.1f kg" % total_mass)
	check("trunk is the heaviest part, head heavier than a hand-sized limb", float(NpcRig.MASS["spine"]) > float(NpcRig.MASS["thigh_l"]) and float(NpcRig.MASS["thigh_l"]) > float(NpcRig.MASS["shin_l"]) and float(NpcRig.MASS["head"]) > float(NpcRig.MASS["lower_arm_l"]))

	var hv := _spawn("npc_neutral", base + Vector3(0, 0.1, 10))
	await frames(40)
	hv.health.patient.weight_kg = 100.0
	hv.go_ragdoll(Vector3.ZERO)
	await frames(2)
	var heavy := 0.0
	for b in hv.parts:
		heavy += (hv.parts[b] as RigidBody3D).mass
	check("ragdoll mass follows the patient's weight", heavy > total_mass * 1.3, "%.1f kg" % heavy)
	hv.queue_free()
	var n := _spawn("dummy", base + Vector3(0, 0.1, 0))
	await frames(60)
	n.go_ragdoll(Vector3(30, 20, 0))
	await frames(2)

	# ---------------- stability over a hard throw
	var worst_speed := 0.0
	var worst_spread := 0.0
	var finite := true
	for i in 240:
		await get_tree().physics_frame
		worst_speed = maxf(worst_speed, _max_part_speed(n))
		worst_spread = maxf(worst_spread, _spread(n))
		for b in n.parts:
			finite = finite and ((n.parts[b] as Node3D).global_position.is_finite())
	check("thrown ragdoll stays finite", finite)
	check("thrown ragdoll never explodes", worst_speed < 45.0 and worst_spread < 2.4, "%.1f m/s, spread %.2f m" % [worst_speed, worst_spread])

	# ---------------- floor contact
	var lowest := 99.0
	for b in n.parts:
		lowest = minf(lowest, (n.parts[b] as Node3D).global_position.y)
	check("ragdoll rests on the floor, not through it", lowest > -0.15 and lowest < 0.5, "%.3f" % lowest)

	# ---------------- joint limits
	var n2 := _spawn("dummy", base + Vector3(3, 0.1, 0))
	await frames(40)
	n2.go_ragdoll(Vector3(-25, 25, 10), "spine")
	var worst := {}
	var settled := {}
	var ext := {}
	for i in 220:
		await get_tree().physics_frame
		if n2.guard == null:
			break
		if i < 20:
			continue    # the first frames settle the initial pose into the limits
		for b in RagdollGuard.LIMITED:
			var c: RigidBody3D = n2.parts.get(b)
			var pr: RigidBody3D = n2.parts.get(NpcRig.PARENT[b])
			if c == null or pr == null:
				continue
			var e := RagdollGuard.joint_angles(pr.global_basis, c.global_basis, b == "spine" or b == "head", RagdollGuard.is_hinge(b))
			var lim: Array = AnatomyDB.BONE_LIMITS[b]
			for ax in 3:
				var l: Vector2 = lim[[0, 1, 2][ax]]
				var over := absf(e[ax] - clampf(e[ax], l.x, l.y))
				var key := "%s.%d" % [b, ax]
				var rng: Vector2 = ext.get(key, Vector2(99, -99))
				ext[key] = Vector2(minf(rng.x, e[ax]), maxf(rng.y, e[ax]))
				worst[b] = maxf(float(worst.get(b, 0.0)), over)
				if i >= 150:
					settled[b] = maxf(float(settled.get(b, 0.0)), over)
	var bad := ""
	# a violent 25 m/s throw may overshoot a soft limit for a moment (peak bound 90°); once the body
	# has come to rest (last 70 frames) every joint must be back within 35° of its range
	for b in worst:
		if float(worst[b]) > deg_to_rad(90.0) or float(settled.get(b, 0.0)) > deg_to_rad(35.0):
			bad += "%s peak %.0f° settled %.0f° " % [b, rad_to_deg(float(worst[b])), rad_to_deg(float(settled.get(b, 0.0)))]
	var ex_s := ""
	for k in ["shin_l.0", "shin_r.0", "lower_arm_l.0", "lower_arm_r.0", "thigh_l.0", "thigh_l.2", "lower_arm_l.1", "shin_l.1", "shin_l.2"]:
		var r: Vector2 = ext.get(k, Vector2.ZERO)
		ex_s += "%s[%d..%d] " % [k, rad_to_deg(r.x), rad_to_deg(r.y)]
	print("TEST INFO ranges ", ex_s)
	check("joints stay near their anatomical ranges", bad == "", bad)
	check("knees and elbows never hyperextend", float(worst.get("shin_l", 0.0)) < deg_to_rad(25.0) and float(worst.get("lower_arm_l", 0.0)) < deg_to_rad(25.0), str(worst.get("shin_l", 0.0)))

	# ---------------- repair
	var n3 := _spawn("dummy", base + Vector3(-3, 0.1, 0))
	await frames(30)
	n3.go_ragdoll(Vector3.ZERO)
	await frames(30)
	(n3.parts["shin_l"] as RigidBody3D).global_position += Vector3(8, 0, 0)
	n3.guard._check_t = 0.0
	await frames(5)
	check("a limb torn away is put back", _spread(n3) < 2.4 and n3.guard.corrections > 0, "%.2f / %d" % [_spread(n3), n3.guard.corrections])
	(n3.parts["spine"] as RigidBody3D).linear_velocity = Vector3(200, 0, 0)
	n3.guard._check_t = 0.0
	await frames(3)
	check("runaway speed is clamped", _max_part_speed(n3) < 60.0, "%.1f" % _max_part_speed(n3))
	n3.guard._check_t = 99.0
	(n3.parts["pelvis"] as RigidBody3D).global_position = Vector3(0, -1.2, 22) + Vector3(-3, 0, 0)
	n3.guard._check_t = 0.0
	await frames(80)
	check("a body pushed through the floor is lifted back", (n3.parts["pelvis"] as Node3D).global_position.y > -0.05, "%.2f" % (n3.parts["pelvis"] as Node3D).global_position.y)

	# ---------------- sleeping and waking
	var n4 := _spawn("dummy", base + Vector3(6, 0.1, 0))
	await frames(30)
	n4.go_ragdoll(Vector3(2, 1, 0))
	await frames(60)
	n4.guard._still = 99.0
	n4.guard.sleep()
	check("a ragdoll can sleep (no simulation cost)", n4.is_ragdoll_asleep() and (n4.parts["pelvis"] as RigidBody3D).freeze)
	n4.on_hit("spine", (n4.parts["spine"] as Node3D).global_position, Vector3(1, 0, 0), 5.0, 1.0, "blunt")
	check("a hit wakes a sleeping ragdoll", not n4.is_ragdoll_asleep() and not (n4.parts["pelvis"] as RigidBody3D).freeze)
	n4.go_ragdoll(Vector3.ZERO)
	n4.guard.sleep()
	n4.go_ragdoll(Vector3(1, 0, 0))
	check("grabbing a sleeping ragdoll wakes it", not n4.is_ragdoll_asleep())

	# ---------------- ragdoll limit
	for npc in Game.npcs_root.get_children():
		npc.queue_free()
	await frames(5)
	Settings.data["max_ragdolls"] = 3
	var dead: Array = []
	for i in 7:
		var d := _spawn("dummy", base + Vector3(-12 + i * 2.2, 0.1, 6))
		dead.append(d)
	await frames(30)
	for d in dead:
		d.go_ragdoll(Vector3(0.5, 0.5, 0))
		(d as Npc).health.patient.consciousness = 0.0
		await frames(2)
	await frames(30)
	var counts := Game.ragdoll_counts()
	check("max_ragdolls limits the awake ragdolls", counts.x == 7 and counts.y <= 3 + 1, str(counts))
	Settings.data["max_ragdolls"] = 8

	# ---------------- transitions
	for npc in Game.npcs_root.get_children():
		npc.queue_free()
	await frames(5)
	var w := _spawn("npc_neutral", base)
	await frames(90)
	check("npc stands on the floor", w.is_on_floor() or w.global_position.y < 0.5, str(w.global_position))
	w.go_ragdoll(Vector3(3, 2, 0))
	await frames(10)
	check("standing -> ragdoll", w.is_ragdoll() and w.state == Npc.S.RAGDOLL)
	var got_up := false
	for i in 900:
		await get_tree().physics_frame
		if not w.is_ragdoll() and w.state != Npc.S.GETUP:
			got_up = true
			break
	check("ragdoll -> get up -> standing again", got_up, str(w.state))
	await frames(60)
	check("after getting up it is not inside the floor", w.global_position.y > -0.2 and w.global_position.y < 1.0, str(w.global_position))
	w.reset_character()
	await frames(30)
	check("reset_character restores a standing healthy body", not w.is_ragdoll() and w.health.patient.region_condition("thorax") > 0.95)

	# fallen-from-height
	var f := _spawn("dummy", base + Vector3(5, 8, 0))
	f.global_position = base + Vector3(5, 8, 0)
	await frames(10)
	f.go_ragdoll(Vector3.ZERO)
	var peak := 0.0
	for i in 200:
		await get_tree().physics_frame
		peak = maxf(peak, _max_part_speed(f))
	check("fall from height lands without exploding", peak < 40.0 and (f.parts["pelvis"] as Node3D).global_position.y > -0.2, "%.1f m/s" % peak)

	# heavy crowd pile
	for npc in Game.npcs_root.get_children():
		npc.queue_free()
	await frames(5)
	var pile: Array = []
	for i in 6:
		var q := _spawn("npc_neutral", base + Vector3(i * 0.15, 0.3 + i * 0.8, 0))
		pile.append(q)
	await frames(10)
	for q in pile:
		(q as Npc).go_ragdoll(Vector3(0, 0, 1))
	var pile_peak := 0.0
	for i in 300:
		await get_tree().physics_frame
		for q in pile:
			if (q as Npc).ragdoll_root and not (q as Npc).parts.is_empty():
				pile_peak = maxf(pile_peak, _max_part_speed(q))
	var all_ok := true
	for q in pile:
		if (q as Npc).ragdoll_root and not (q as Npc).parts.is_empty():
			all_ok = all_ok and (q.parts["pelvis"] as Node3D).global_position.y > -0.2 and _spread(q) < 2.4
	check("a pile of six ragdolls stays stable", all_ok and pile_peak < 45.0, "%.1f m/s" % pile_peak)

	print("TEST SUMMARY ragdoll %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
