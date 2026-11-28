class_name StructureSolver
extends RefCounted
## Load on each joint from what is and is not supported. Pure maths, no nodes.
## A joint carries the weight of the part that would lose all support if that joint failed.

const G := 9.81

## nodes: {id: {mass, supported, rest_mass (optional)}}; edges: [{id, a, b, capacity_n}].
## Returns {edge_id: {load_n, utilization}}.
static func analyze(nodes: Dictionary, edges: Array) -> Dictionary:
	var out := {}
	for e in edges:
		var comp_a := _component(e["a"], edges, e["id"])
		var load := 0.0
		if not (e["b"] in comp_a):
			var comp_b := _component(e["b"], edges, e["id"])
			var sup_a := _supported(comp_a, nodes)
			var sup_b := _supported(comp_b, nodes)
			if sup_a and not sup_b:
				load = _weight(comp_b, nodes)
			elif sup_b and not sup_a:
				load = _weight(comp_a, nodes)
		var cap := float(e["capacity_n"])
		var util := 0.0
		if load > 0.0:
			util = load / cap if cap > 0.0 else 1.0e6
		out[e["id"]] = {"load_n": load, "utilization": util}
	return out

# Nodes reachable from `start` without crossing edge `skip_id`.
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

static func _supported(comp: Array, nodes: Dictionary) -> bool:
	for n in comp:
		if nodes.has(n) and nodes[n].get("supported", false):
			return true
	return false

static func _weight(comp: Array, nodes: Dictionary) -> float:
	var w := 0.0
	for n in comp:
		if nodes.has(n):
			w += (float(nodes[n].get("mass", 0.0)) + float(nodes[n].get("rest_mass", 0.0))) * G
	return w
