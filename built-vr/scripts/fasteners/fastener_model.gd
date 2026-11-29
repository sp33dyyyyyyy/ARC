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
	var hex: bool = spec.get("head_style", "") == "hex"
	var head_h := 0.0012 if spec["kind"] == "nail" else (maxf(d * 0.65, 0.0035) if hex else 0.0035)
	var bolt: bool = spec["kind"] == "bolt"
	var tip_h := 0.0 if (spec["kind"] == "nail" or bolt) else minf(shaft_r * 3.0, len * 0.2)   # screws end in a point; bolts are blunt
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = shaft_r
	cm.bottom_radius = shaft_r
	cm.height = len - head_h - tip_h
	shaft.mesh = cm
	var dark_steel := ToolModels.material(Color(0.35, 0.36, 0.38), 0.7, 0.45)
	if spec["kind"] != "nail" and (bolt or float(spec["pitch_mm"]) >= 2.7):   # fat screws and bolts show their thread
		dark_steel = _thread_material(dark_steel)
		(shaft.mesh as CylinderMesh).rings = 1
		dark_steel.uv1_scale = Vector3(1.0, maxf(floorf((len - head_h - tip_h) * 1000.0 / float(spec["pitch_mm"])), 1.0), 1.0)
	shaft.material_override = steel if spec["kind"] == "nail" else dark_steel
	shaft.rotation_degrees = Vector3(90, 0, 0)
	shaft.position = Vector3(0, 0, (tip_h - head_h) * 0.5)
	root.add_child(shaft)
	if tip_h > 0.0:
		var tip := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = shaft_r
		tm.bottom_radius = 0.0002
		tm.height = tip_h
		tip.mesh = tm
		tip.material_override = steel if spec["kind"] == "nail" else dark_steel
		tip.rotation_degrees = Vector3(90, 0, 0)
		tip.position = Vector3(0, 0, -len * 0.5 + tip_h * 0.5)
		root.add_child(tip)
	var head := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = head_r
	hm.bottom_radius = head_r if (spec["kind"] == "nail" or hex) else shaft_r * 1.2
	if hex:
		hm.radial_segments = 6
		hm.top_radius = head_r * 1.1547   # head_mm is the across-flats size; the cylinder radius is the corner radius
		hm.bottom_radius = hm.top_radius
	hm.height = head_h
	head.mesh = hm
	head.material_override = steel
	head.rotation_degrees = Vector3(90, 0, 0)
	head.position = Vector3(0, 0, len * 0.5 - head_h * 0.5)
	root.add_child(head)
	if hex:   # a thin washer face under the head
		var wm := MeshInstance3D.new()
		var wc := CylinderMesh.new()
		wc.top_radius = head_r * 1.25
		wc.bottom_radius = head_r * 1.25
		wc.height = 0.0015
		wm.mesh = wc
		wm.material_override = steel
		wm.rotation_degrees = Vector3(90, 0, 0)
		wm.position = Vector3(0, 0, len * 0.5 - head_h - 0.00075)
		root.add_child(wm)
	elif spec["kind"] == "screw":
		var slot := ToolModels.material(Color(0.1, 0.1, 0.1))
		ToolModels.box(root, Vector3(head_r * 1.6, 0.0007, 0.0007), Vector3(0, 0, len * 0.5 + 0.0001), slot)
		ToolModels.box(root, Vector3(0.0007, head_r * 1.6, 0.0007), Vector3(0, 0, len * 0.5 + 0.0001), slot)
	return root

static var _thread_tex: ImageTexture

## Fine light/dark bands around a shank so a fat screw reads as threaded (repeated along its length).
static func _thread_material(base: StandardMaterial3D) -> StandardMaterial3D:
	if _thread_tex == null:
		var img := Image.create(4, 8, false, Image.FORMAT_RGB8)
		for y in 8:
			var v := 1.0 if y < 4 else 0.78
			for x in 4:
				img.set_pixel(x, y, Color(v, v, v))
		_thread_tex = ImageTexture.create_from_image(img)
	var m := base.duplicate() as StandardMaterial3D
	m.albedo_texture = _thread_tex
	m.texture_repeat = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.albedo_color = Color(0.7, 0.72, 0.76)
	return m
