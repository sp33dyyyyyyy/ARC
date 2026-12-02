extends RefCounted
## The load solver finds the joints whose loss would drop part of a structure with one linear pass. It must agree with
## the slow, obviously-right way (take each joint out and see what falls) on lots of random structures.

const G := 9.81

static func _component(start, edges: Array, skip_id) -> Array:
	var seen: Array = [start]
	var frontier: Array = [start]
	while not frontier.is_empty():
		var cur = frontier.pop_back()
		for e in edges:
			if e["id"] == skip_id:
				continue
			var other = null
			if e["a"] == cur:
				other = e["b"]
			elif e["b"] == cur:
				other = e["a"]
			if other != null and not (other in seen):
				seen.append(other)
				frontier.append(other)
	return seen

static func _slow(nodes: Dictionary, edges: Array) -> Dictionary:
	var out := {}
	for e in edges:
		var comp_a := _component(e["a"], edges, e["id"])
		var load := 0.0
		if not (e["b"] in comp_a):
			var comp_b := _component(e["b"], edges, e["id"])
			var sup_a := false
			for n in comp_a:
				sup_a = sup_a or bool(nodes[n]["supported"])
			var sup_b := false
			for n in comp_b:
				sup_b = sup_b or bool(nodes[n]["supported"])
			var w_a := 0.0
			for n in comp_a:
				w_a += (float(nodes[n]["mass"]) + float(nodes[n]["rest_mass"])) * G
			var w_b := 0.0
			for n in comp_b:
				w_b += (float(nodes[n]["mass"]) + float(nodes[n]["rest_mass"])) * G
			if sup_a and not sup_b:
				load = w_b
			elif sup_b and not sup_a:
				load = w_a
		var cap := float(e["capacity_n"])
		var util := 0.0
		if load > 0.0:
			util = load / cap if cap > 0.0 else 1.0e6
		out[e["id"]] = {"load_n": load, "utilization": util}
	return out

func run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var bad := 0
	var total_edges := 0
	for trial in 300:
		var n := rng.randi_range(2, 14)
		var nodes := {}
		for i in n:
			nodes[i + 100] = {"mass": rng.randf_range(0.5, 40.0), "supported": rng.randf() < 0.2, "rest_mass": rng.randf_range(0.0, 20.0) if rng.randf() < 0.3 else 0.0}
		var edges: Array = []
		var m := rng.randi_range(1, n + 4)
		for k in m:
			var a := rng.randi_range(0, n - 1)
			var b := rng.randi_range(0, n - 1)
			if a == b:
				continue
			edges.append({"id": k + 1, "a": a + 100, "b": b + 100, "capacity_n": rng.randf_range(50.0, 2000.0) if rng.randf() < 0.95 else 0.0})
		if edges.is_empty():
			continue
		var fast := StructureSolver.analyze(nodes, edges)
		var slow := _slow(nodes, edges)
		for e in edges:
			total_edges += 1
			var f: Dictionary = fast[e["id"]]
			var s: Dictionary = slow[e["id"]]
			if absf(float(f["load_n"]) - float(s["load_n"])) > 1e-6 or absf(float(f["utilization"]) - float(s["utilization"])) > 1e-6 * maxf(1.0, float(s["utilization"])):
				bad += 1
	T.eq(bad, 0, "the fast solver agrees with the slow one on %d random joints in 300 structures" % total_edges)
	# and it is fast: a thousand-joint structure in a few milliseconds
	var big_nodes := {}
	var big_edges: Array = []
	for i in 600:
		big_nodes[i] = {"mass": 3.0, "supported": i < 20, "rest_mass": 0.0}
	for i in range(1, 600):
		big_edges.append({"id": i, "a": i, "b": rng.randi_range(maxi(i - 12, 0), i - 1), "capacity_n": 500.0})
	for k in 400:
		big_edges.append({"id": 1000 + k, "a": rng.randi_range(0, 599), "b": rng.randi_range(0, 599), "capacity_n": 500.0})
	var t0 := Time.get_ticks_usec()
	StructureSolver.analyze(big_nodes, big_edges)
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	T.truthy(ms < 40.0, "a 1000-joint structure is judged in %.1f ms" % ms)
