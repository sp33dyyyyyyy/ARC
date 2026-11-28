class_name Holes
extends RefCounted
## Holes drilled into timber. Stored on the piece (meta "holes") in its local space as dictionaries
## {entry, axis, diameter_mm, depth_mm, through, node}. A screw started in a pilot hole does not split the wood.

static func list(host: Grabbable) -> Array:
	return host.get_meta("holes", [])

## A hole starting within 4 mm of `entry` and running within 10 degrees of `axis`, or {}.
static func find(host: Grabbable, entry: Vector3, axis: Vector3, diameter_mm: float) -> Dictionary:
	for h in list(host):
		if h["entry"].distance_to(entry) <= 0.004 and absf(h["diameter_mm"] - diameter_mm) < 0.01:
			if rad_to_deg(acos(clampf(h["axis"].dot(axis.normalized()), -1.0, 1.0))) <= 10.0:
				return h
	return {}

static func create(host: Grabbable, entry: Vector3, axis: Vector3, diameter_mm: float) -> Dictionary:
	var h := {"entry": entry, "axis": axis.normalized(), "diameter_mm": diameter_mm, "depth_mm": 0.0, "through": false, "node": null}
	var all := list(host)
	all.append(h)
	host.set_meta("holes", all)
	update_visual(host, h)
	return h

## The dark mouth of the hole, sitting on the surface it was drilled into.
static func update_visual(host: Grabbable, h: Dictionary) -> void:
	var node: MeshInstance3D = h["node"]
	if node == null or not is_instance_valid(node):
		node = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.height = 0.0006
		cm.top_radius = 0.5
		cm.bottom_radius = 0.5
		node.mesh = cm
		var mat := ToolModels.material(Color(0.04, 0.025, 0.015), 0.0, 1.0)
		node.material_override = mat
		host.add_child(node)
		h["node"] = node
	var r := float(h["diameter_mm"]) / 2000.0
	var axis: Vector3 = h["axis"]
	var up := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var b := Basis.looking_at(axis, up) * Basis(Vector3.RIGHT, PI * 0.5)   # cylinder axis (Y) along the hole
	node.transform = Transform3D(b.scaled(Vector3(r * 2.0, 1.0, r * 2.0)), h["entry"] - axis * 0.0004)

## Pilot-hole quality for a screw at `entry`, or {}: {factor}. A hole 45-90% of the screw's thickness is ideal;
## a hole nearly as wide as the screw leaves it loose.
static func pilot_for(host: Grabbable, entry: Vector3, axis: Vector3, spec: Dictionary) -> Dictionary:
	if spec["kind"] != "screw":
		return {}
	for h in list(host):
		if h["entry"].distance_to(entry) <= 0.003 and h["depth_mm"] >= 6.0 \
				and rad_to_deg(acos(clampf(h["axis"].dot(axis.normalized()), -1.0, 1.0))) <= 12.0:
			var r := float(h["diameter_mm"]) / float(spec["diameter_mm"])
			if r > 1.0:
				return {"factor": 0.4}
			if r > 0.9:
				return {"factor": 0.55}
			if r >= 0.45:
				return {"factor": 1.0}
			return {"factor": 0.85}
	return {}
