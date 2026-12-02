class_name StructureSolver
extends RefCounted
## Load on each joint from what is and is not supported. Pure maths, no nodes.
## A joint carries the weight of the part that would lose all support if that joint failed.

const G := 9.81

## nodes: {id: {mass, supported, rest_mass (optional)}}; edges: [{id, a, b, capacity_n}].
## Returns {edge_id: {load_n, utilization}}.
## Only an edge whose loss would split the structure can carry anyone's weight (anything with a second route is shared),
## so the bridges are found in one pass (a depth-first search with low-links) and each one's two sides are weighed from
## running totals. That is linear in the size of the structure; walking out both sides of every joint was not.
static func analyze(nodes: Dictionary, edges: Array) -> Dictionary:
	var out := {}
	var adj := {}                                  # node -> [[other, edge_id], ...]
	for e in edges:
		out[e["id"]] = {"load_n": 0.0, "utilization": 0.0}
		if not adj.has(e["a"]):
			adj[e["a"]] = []
		if not adj.has(e["b"]):
			adj[e["b"]] = []
		adj[e["a"]].append([e["b"], e["id"]])
		adj[e["b"]].append([e["a"], e["id"]])
	var cap_of := {}
	for e in edges:
		cap_of[e["id"]] = float(e["capacity_n"])
	var disc := {}
	var low := {}
	var weight := {}                               # weight of the subtree under a node (N)
	var held := {}                                 # supported nodes in the subtree under a node
	var parent := {}                               # node -> [parent node, edge id]
	var clock := 0
	for root in adj.keys():
		if disc.has(root):
			continue
		var order: Array = []
		var stack: Array = [[root, 0]]
		disc[root] = clock
		low[root] = clock
		clock += 1
		parent[root] = [null, null]
		while not stack.is_empty():
			var top: Array = stack[stack.size() - 1]
			var v = top[0]
			var k: int = top[1]
			if k == 0:
				var nd: Dictionary = nodes.get(v, {})
				weight[v] = (float(nd.get("mass", 0.0)) + float(nd.get("rest_mass", 0.0))) * G
				held[v] = 1 if nd.get("supported", false) else 0
				order.append(v)
			var list: Array = adj[v]
			if k < list.size():
				top[1] = k + 1
				var w = list[k][0]
				var eid = list[k][1]
				if eid == parent[v][1]:
					continue
				if disc.has(w):
					low[v] = mini(int(low[v]), int(disc[w]))
				else:
					disc[w] = clock
					low[w] = clock
					clock += 1
					parent[w] = [v, eid]
					stack.append([w, 0])
			else:
				stack.pop_back()
				var p = parent[v][0]
				if p != null:
					low[p] = mini(int(low[p]), int(low[v]))
					weight[p] = float(weight[p]) + float(weight[v])
					held[p] = int(held[p]) + int(held[v])
		var total_w: float = weight[root]
		var total_held: int = held[root]
		for v in order:
			var pe: Array = parent[v]
			if pe[0] == null:
				continue
			if int(low[v]) > int(disc[pe[0]]):                       # the edge to its parent is a bridge
				var sub_w: float = weight[v]
				var sub_sup: bool = int(held[v]) > 0
				var rest_w: float = total_w - sub_w
				var rest_sup: bool = total_held - int(held[v]) > 0
				var load := 0.0
				if rest_sup and not sub_sup:
					load = sub_w
				elif sub_sup and not rest_sup:
					load = rest_w
				var cap: float = cap_of[pe[1]]
				var util := 0.0
				if load > 0.0:
					util = load / cap if cap > 0.0 else 1.0e6
				out[pe[1]] = {"load_n": load, "utilization": util}
	return out
