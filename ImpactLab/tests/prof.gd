extends Node
## Profiling helper: counts processing nodes per script and measures the cost of each class by switching it off.
## Run: godot --headless --path . -- --test=prof

func _ready() -> void:
	_go.call_deferred()

func _measure(n: int) -> float:
	var total := 0.0
	for i in n:
		await get_tree().physics_frame
		total += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0 + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	return total / n

func _walk(n: Node, out: Dictionary) -> void:
	var sc: Script = n.get_script()
	if sc != null and (n.is_processing() or n.is_physics_processing()):
		var nm: String = String(sc.resource_path.get_file())
		out[nm] = int(out.get(nm, 0)) + 1
	for c in n.get_children():
		_walk(c, out)

func _walk_nodes(n: Node, nm: String, acc: Array) -> void:
	var sc: Script = n.get_script()
	if sc != null and sc.resource_path.get_file() == nm:
		acc.append(n)
	for c in n.get_children():
		_walk_nodes(c, nm, acc)

func _go() -> void:
	for i in 90:
		await get_tree().physics_frame
	var counts := {}
	_walk(get_tree().root, counts)
	var keys: Array = counts.keys()
	keys.sort_custom(func(a, b): return counts[a] > counts[b])
	for k in keys:
		print("TEST INFO processing script %s x%d" % [k, counts[k]])
	var base: float = await _measure(120)
	print("TEST INFO baseline %.2f ms" % base)
	for k in keys:
		var acc: Array = []
		_walk_nodes(get_tree().root, k, acc)
		for n in acc:
			if is_instance_valid(n):
				n.set_process(false)
				n.set_physics_process(false)
		var t: float = await _measure(60)
		print("TEST INFO without %-24s %.2f ms  (saves %.2f)" % [k, t, base - t])
		for n in acc:
			if is_instance_valid(n):
				n.set_process(true)
				n.set_physics_process(true)
	get_tree().quit()
