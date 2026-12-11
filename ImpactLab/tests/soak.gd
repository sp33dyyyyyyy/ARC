extends Node
## Soak / leak test (headless): repeated spawn -> fracture -> ragdoll -> break -> reset cycles, with
## object / node / resource / memory counts compared between an early and the final cycle, plus
## measured spawn times (stutter). Several characters are alive at once in every cycle.
## Run: godot --headless --path . -- --test=soak [--cycles=12]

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

func _counts() -> Dictionary:
	return {
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"mem_mb": float(OS.get_static_memory_usage()) / 1048576.0,
	}

func _go() -> void:
	await frames(60)
	Settings.data["max_npcs"] = 30
	Settings.data["max_ragdolls"] = 6
	var cycles := int(DevTools.arg("cycles", "10"))
	var base := Vector3(0, 0.1, 22)
	var snaps: Array = []
	var npc_ms: Array = []
	var prop_ms: Array = []
	var frame_worst := 0.0
	var ids := ["npc_neutral", "npc_passive", "dummy", "npc_hostile"]
	var bones := ["tibia_l", "femur_r", "radius_l", "humerus_r", "thoracic_spine"]
	var types := ["complete", "spiral", "comminuted", "partial", "compression"]
	for c in cycles:
		var npcs: Array = []
		for i in 8:
			var t0 := Time.get_ticks_usec()
			var n := Game.spawn(ids[i % ids.size()], Transform3D(Basis(Vector3.UP, i), base + Vector3(-9 + i * 2.4, 0.1, 6 + (i % 2) * 3)), false) as Npc
			npc_ms.append((Time.get_ticks_usec() - t0) / 1000.0)
			if n:
				npcs.append(n)
			await get_tree().physics_frame
		for i in 24:
			var t1 := Time.get_ticks_usec()
			var pr := Game.spawn(["crate", "barrel", "glass_pane", "crate_small"][i % 4], Transform3D(Basis.IDENTITY, base + Vector3(-10 + i * 0.9, 0.6 + (i % 3) * 0.7, -6)), false)
			prop_ms.append((Time.get_ticks_usec() - t1) / 1000.0)
		await frames(20)
		var k := 0
		for n in npcs:
			if is_instance_valid(n) and n.health.patient:
				n.health.patient.set_fracture_type(bones[k % bones.size()], types[k % types.size()], 1.5)
				n.go_ragdoll(Vector3(randf_range(-4, 4), 3, randf_range(-4, 4)))
				k += 1
		# smash everything breakable
		for pr in Game.props_root.get_children():
			if pr is Prop and (pr as Prop).break_force > 0.0 and randf() < 0.8:
				(pr as Prop).shatter(Vector3(0, 2, -2))
		var t_frames := 150
		for i in t_frames:
			var tt := Time.get_ticks_usec()
			await get_tree().physics_frame
			frame_worst = maxf(frame_worst, (Time.get_ticks_usec() - tt) / 1000.0)
		Game.reset_environment()
		await frames(30)
		snaps.append(_counts())
		print("TEST INFO cycle %d: %s  npcs_alive=%d debris_active=%d pooled=%d" % [c + 1, str(snaps[-1]), Game.npc_count(), Debris.active_count(), Debris.pooled_count()])
	var warm: Dictionary = snaps[mini(2, snaps.size() - 1)]
	var last: Dictionary = snaps[-1]
	check("no characters left after reset", Game.npc_count() == 0)
	var live_props := Game.props_root.get_children().filter(func(x): return not x.is_queued_for_deletion()).size()
	var default_props := Game.facility._default_props.size()
	check("reset leaves exactly the default props (no spawned crates / shards left)", live_props == default_props, "%d vs %d defaults" % [live_props, default_props])
	check("no live debris after reset", Debris.active_count() == 0)
	check("debris pool is bounded", Debris.pooled_count() <= Debris.POOL_MAX, str(Debris.pooled_count()))
	var d_nodes := int(last["nodes"]) - int(warm["nodes"])
	check("node count does not grow cycle after cycle", d_nodes < 120, "%+d" % d_nodes)
	var d_orph := int(last["orphans"]) - int(warm["orphans"])
	check("no orphan nodes accumulate", d_orph < 60, "%+d" % d_orph)
	var d_obj := int(last["objects"]) - int(warm["objects"])
	check("object count does not leak", d_obj < 1500, "%+d" % d_obj)
	var d_res := int(last["resources"]) - int(warm["resources"])
	check("resource count does not leak", d_res < 800, "%+d" % d_res)
	var d_mem := float(last["mem_mb"]) - float(warm["mem_mb"])
	check("memory does not climb", d_mem < 40.0, "%+.1f MB over %d cycles" % [d_mem, cycles - 3])
	var sum := 0.0
	var worst := 0.0
	for v in npc_ms:
		sum += v
		worst = maxf(worst, v)
	print("TEST INFO character spawn: avg %.1f ms, worst %.1f ms (%d spawns)" % [sum / npc_ms.size(), worst, npc_ms.size()])
	var psum := 0.0
	var pworst := 0.0
	for v in prop_ms:
		psum += v
		pworst = maxf(pworst, v)
	print("TEST INFO prop spawn: avg %.2f ms, worst %.1f ms (%d spawns)" % [psum / prop_ms.size(), pworst, prop_ms.size()])
	check("spawning a character stays under a stutter budget", worst < 80.0, "worst %.1f ms" % worst)
	check("spawning a prop is cheap", pworst < 40.0, "worst %.1f ms" % pworst)
	print("TEST INFO worst physics frame during the soak: %.1f ms" % frame_worst)
	print("TEST SUMMARY soak %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
