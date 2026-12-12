extends Node
## Broken-limb ragdoll behaviour and wound visuals: loose joints around a fracture, splints that
## hold, per-kind wound shapes, and the bone spur of an open fracture.
## Run: godot --headless --path . -- --test=bones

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

func _hinge_upper(n: Npc, part: String) -> float:
	for c in n.ragdoll_root.get_children():
		if c is HingeJoint3D:
			var h := c as HingeJoint3D
			if h.get_node(h.node_b) == n.parts[part]:
				return maxf(absf(h.get_param(HingeJoint3D.PARAM_LIMIT_UPPER)), absf(h.get_param(HingeJoint3D.PARAM_LIMIT_LOWER)))
	return -1.0

func _hinge_span(n: Npc, part: String) -> float:
	for c in n.ragdoll_root.get_children():
		if c is HingeJoint3D:
			var h := c as HingeJoint3D
			if h.get_node(h.node_b) == n.parts[part]:
				return h.get_param(HingeJoint3D.PARAM_LIMIT_UPPER) - h.get_param(HingeJoint3D.PARAM_LIMIT_LOWER)
	return -1.0

func _count_group(n: Npc, cls: String) -> int:
	var k := 0
	for m in n.get_tree().get_nodes_in_group(InjuryVisuals.GROUP):
		if is_instance_valid(m) and n.is_ancestor_of(m) and (m as MeshInstance3D).mesh.get_class() == cls and (m as MeshInstance3D).visible:
			k += 1
	return k

func _visible_parts(n: Npc) -> int:
	var k := 0
	for m in n.get_tree().get_nodes_in_group(InjuryVisuals.GROUP):
		if is_instance_valid(m) and n.is_ancestor_of(m) and (m as MeshInstance3D).visible:
			k += 1
	return k

func _go() -> void:
	await frames(40)
	Settings.data["max_npcs"] = 40
	Settings.data["max_ragdolls"] = 8
	Game.player.global_position = Vector3(0, 0.15, 30)

	# ---- softness helpers
	var p := Patient.new()
	check("an intact limb is not loose", RagdollGuard.softness(p, "shin_l") == 0.0)
	p._fracture("tibia_l", 2, "complete")
	var s1 := RagdollGuard.softness(p, "shin_l")
	check("a broken shin is loose", s1 >= 0.8, "%.2f" % s1)
	check("the other leg stays firm", RagdollGuard.softness(p, "shin_r") == 0.0)
	var reg := str(AnatomyDB.get_def("tibia_l").get("region", ""))
	p.splint[reg] = true
	check("a splint holds the break", RagdollGuard.softness(p, "shin_l") == 0.0)
	p.splint.clear()
	check("a rib break does not loosen a limb", RagdollGuard.softness(p, "thigh_l") == 0.0)
	var w := RagdollGuard.soften(Vector2(-2.5, 0.05), 1.0)
	check("a loose joint has a wider range", w.x < -2.5 and w.y > 0.05 and RagdollGuard.soften(Vector2(-2.5, 0.05), 0.0) == Vector2(-2.5, 0.05))

	# ---- ragdoll joints
	var a := _spawn(Vector3(-4, 0.1, 22))
	var b := _spawn(Vector3(4, 0.1, 22))
	await frames(40)
	b.health.patient._fracture("tibia_l", 2, "complete")
	a.go_ragdoll(Vector3.ZERO)
	b.go_ragdoll(Vector3.ZERO)
	await frames(3)
	var sa := _hinge_span(a, "shin_l")
	var sb := _hinge_span(b, "shin_l")
	check("a broken shin's knee hinge opens wider", sb > sa + 0.4, "intact %.2f broken %.2f" % [sa, sb])
	check("the unbroken knee is unchanged", absf(_hinge_span(a, "shin_r") - _hinge_span(b, "shin_r")) < 0.05)
	# throw both and check they stay stable
	for part in b.parts:
		(b.parts[part] as RigidBody3D).apply_central_impulse(Vector3(30, 20, 0))
	var spread := 0.0
	var finite := true
	var frames_seen := 0
	for i in 200:
		await get_tree().physics_frame
		if b.parts.is_empty():
			break
		frames_seen += 1
		var pp: Vector3 = (b.parts["pelvis"] as Node3D).global_position
		finite = finite and pp.is_finite()
		for part in b.parts:
			spread = maxf(spread, (b.parts[part] as Node3D).global_position.distance_to(pp))
	check("a broken-legged ragdoll stays together", frames_seen > 60 and spread < 2.4 and finite, "%.2f over %d frames" % [spread, frames_seen])

	# ---- wound visuals
	var c := _spawn(Vector3(0, 0.1, 16))
	await frames(40)
	var cp := c.health.patient
	cp._add_wound("leg_l_l", 3, 60.0, "bullet", 0.5)
	cp._add_wound("arm_r_f", 2, 40.0, "slash", 0.5)
	await frames(60)
	var base_parts := _visible_parts(c)
	check("bullet and slash wounds are drawn in several parts", base_parts >= 4, str(base_parts))
	check("no bone spur on a plain wound", _count_group(c, "CylinderMesh") == 0)
	cp._add_wound("leg_r_u", 3, 40.0, "open_fracture", 0.5)
	await frames(60)
	check("an open fracture shows the bone end", _count_group(c, "CylinderMesh") >= 1, str(_count_group(c, "CylinderMesh")))
	for wd in cp.wounds:
		wd["dressed"] = true
	cp._dirty_visual = true
	await frames(60)
	check("dressed wounds are covered", _visible_parts(c) < base_parts)

	# ---- bone chips
	var live0 := Debris._live.size()
	var made := Debris.bone_chips(Vector3(0, 1.0, 12), Vector3(0, 0, -1), 4)
	check("a shattered bone throws chips", made == 4 and Debris._live.size() == live0 + 4, "%d" % made)
	await frames(30)
	var moved := false
	for ch in Debris._live:
		if is_instance_valid(ch) and (ch as RigidBody3D).linear_velocity.length() > 0.1:
			moved = true
	check("the chips fly and fall as physics bodies", moved)
	Settings.data["fx_bone_chips"] = false
	check("bone chips can be switched off", Debris.bone_chips(Vector3(0, 1, 12), Vector3.UP, 4) == 0)
	Settings.data["fx_bone_chips"] = true
	print("TEST SUMMARY bones %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
