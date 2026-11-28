class_name FastenerModel
extends RefCounted
## Visual for a nail or screw, centred on the origin, tip toward -Z, head toward +Z.

static func build(spec: Dictionary) -> Node3D:
	var root := Node3D.new()
	var len := float(spec["length_mm"]) / 1000.0
	var d := float(spec["diameter_mm"]) / 1000.0
	var head_r := float(spec["head_mm"]) / 2000.0
	var steel := ToolModels.material(Color(0.62, 0.64, 0.68), 0.9, 0.35)
	var shaft_r := maxf(d * 0.5, 0.0012)
	var head_h := 0.0012 if spec["kind"] == "nail" else 0.0035
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = shaft_r
	cm.bottom_radius = shaft_r
	cm.height = len - head_h
	shaft.mesh = cm
	shaft.material_override = steel if spec["kind"] == "nail" else ToolModels.material(Color(0.35, 0.36, 0.38), 0.7, 0.45)
	shaft.rotation_degrees = Vector3(90, 0, 0)
	shaft.position = Vector3(0, 0, -head_h * 0.5)
	root.add_child(shaft)
	var head := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = head_r
	hm.bottom_radius = head_r if spec["kind"] == "nail" else shaft_r * 1.2
	hm.height = head_h
	head.mesh = hm
	head.material_override = steel
	head.rotation_degrees = Vector3(90, 0, 0)
	head.position = Vector3(0, 0, len * 0.5 - head_h * 0.5)
	root.add_child(head)
	if spec["kind"] == "screw":
		var slot := ToolModels.material(Color(0.1, 0.1, 0.1))
		ToolModels.box(root, Vector3(head_r * 1.6, 0.0007, 0.0007), Vector3(0, 0, len * 0.5 + 0.0001), slot)
		ToolModels.box(root, Vector3(0.0007, head_r * 1.6, 0.0007), Vector3(0, 0, len * 0.5 + 0.0001), slot)
	return root
