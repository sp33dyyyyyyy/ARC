extends Node
## Foot placement on stairs: a character walks up and down the apartment stairs with the foot solver on
## and off; the feet are compared with the real step surface under them.
## Run: godot --headless --path . -- --test=feet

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

func surface_y(x: float, z: float, from_y: float) -> float:
	var space: PhysicsDirectSpaceState3D = (Game.player as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y + 0.6, z), Vector3(x, from_y - 0.8, z), Layers.WORLD_ALL)
	var h := space.intersect_ray(q)
	return -99.0 if h.is_empty() else (h["position"] as Vector3).y

## Foot clearance above the surface directly beneath it (ankle height, metres) for both feet.
func clearances(n: Npc) -> Array:
	var out: Array = []
	for s in ["l", "r"]:
		var sh: Node3D = n.rig.bones["shin_" + s]
		var foot := sh.to_global(Vector3(0, -0.44 * n.rig.hs, 0))
		out.append(foot.y - surface_y(foot.x, foot.z, n.global_position.y))
	return out

## Walks `from` to `to` on the ground; returns {low_mean_abs, worst_clip, worst_hover, frames, climbed}.
func walk(n: Npc, to: Vector3, max_frames: int, flat_clear: float) -> Dictionary:
	var sum := 0.0
	var cnt := 0
	var clip := 0.0
	var hover := 0.0
	var bad := 0
	for i in max_frames:
		n._set_state(Npc.S.WANDER)
		n.wander_target = to
		await get_tree().physics_frame
		if i > 20:
			var c := clearances(n)
			var low: float = minf(c[0], c[1]) - flat_clear
			sum += absf(low)
			cnt += 1
			clip = minf(clip, low)
			if low < -0.05:
				bad += 1
			if low > hover:
				hover = low
		var flat := Vector2(n.global_position.x - to.x, n.global_position.z - to.z).length()
		if flat < 0.5 or (absf(n.global_position.y - to.y) < 0.5 and flat < 2.6):
			break
	return {"mean": sum / maxf(1.0, float(cnt)), "clip": clip, "hover": hover, "frames": cnt, "y": n.global_position.y, "bad": float(bad) / maxf(1.0, float(cnt))}

func _go() -> void:
	await frames(40)
	Settings.data["max_npcs"] = 40
	for c in Game.npcs_root.get_children():
		c.queue_free()
	await frames(5)
	Game.player.global_position = Vector3(-5, 0.15, -127)
	var n := Npc.create("neutral")
	get_tree().current_scene.add_child(n)
	n.global_position = Vector3(-12.0, 0.05, -131.0)
	n.rotation.y = 0.0
	await frames(90)
	var flat := clearances(n)
	var flat_clear: float = minf(flat[0], flat[1])
	print("DEBUG flat clearance %s hs=%.2f" % [str(flat), n.rig.hs])
	check("standing on flat ground the foot solver does nothing", n.rig.foot_delta.length() < 0.03, str(n.rig.foot_delta))
	n.queue_free()
	await frames(5)

	# walk up and down the first plaza ziggurat flight (0..-1.96 in z, 1.2 m rise), solver off and on
	var results := {}
	for on in [false, true]:
		var w := Npc.create("neutral")
		get_tree().current_scene.add_child(w)
		w.rig.ik_on = on
		w.global_position = Vector3(-5.0, 0.05, -131.0)
		await frames(60)
		var up := await walk(w, Vector3(-5.0, 3.45, -139.6), 1500, flat_clear)
		var down := await walk(w, Vector3(-5.0, 0.05, -131.0), 1500, flat_clear)
		results[on] = [up, down]
		print("DEBUG solver %s: up %s | down %s" % [str(on), str(up), str(down)])
		w.queue_free()
		await frames(5)
	var off_up: Dictionary = results[false][0]
	var on_up: Dictionary = results[true][0]
	var off_dn: Dictionary = results[false][1]
	var on_dn: Dictionary = results[true][1]
	check("the NPC climbed to the top of the flight", float(on_up["y"]) > 2.8, "y=%.2f" % float(on_up["y"]))
	check("and walked back down", float(on_dn["y"]) < 0.5, "y=%.2f" % float(on_dn["y"]))
	check("going up: feet are closer to the treads with the solver (%.3f vs %.3f m mean error)" % [on_up["mean"], off_up["mean"]], float(on_up["mean"]) < float(off_up["mean"]) * 0.8)
	check("going down: feet are closer to the treads with the solver (%.3f vs %.3f m)" % [on_dn["mean"], off_dn["mean"]], float(on_dn["mean"]) < float(off_dn["mean"]) * 0.9)
	check("fewer frames have a foot sunk more than 5 cm into a tread: up %.0f%% vs %.0f%%, down %.0f%% vs %.0f%% (on vs off)" % [on_up["bad"] * 100.0, off_up["bad"] * 100.0, on_dn["bad"] * 100.0, off_dn["bad"] * 100.0], float(on_up["bad"]) < float(off_up["bad"]) * 0.7 and float(on_dn["bad"]) <= float(off_dn["bad"]))
	check("the lowest foot is on average within 3 cm of where it should be on the way up", float(on_up["mean"]) < 0.03)
	print("SUMMARY %d/%d passed, %d failed" % [total - fails, total, fails])
	get_tree().quit(1 if fails > 0 else 0)
