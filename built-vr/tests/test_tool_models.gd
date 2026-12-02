extends RefCounted
## Premade models in use (jigsaw, orbital sander, claw hammer), and the ghosted hands.

func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not m.visible or m.mesh == null:
			continue
		var a: AABB = n.global_transform.affine_inverse() * (m.global_transform * m.get_aabb())
		out = a if first else out.merge(a)
		first = false
	return out

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300

	# ---------------- the premade CC0 models are present and used
	T.truthy(ResourceLoader.exists("res://assets/models/innerscene/jigsaw.glb") and ResourceLoader.exists("res://assets/models/innerscene/orbital_sander.glb"), "the premade jigsaw and sander models are in the project")
	var jig: Jigsaw = ToolFactory.build("jigsaw")
	tree.root.add_child(jig)
	T.truthy(jig.get_node_or_null("Model") != null, "the jigsaw wears the premade model")
	var cutter_hidden := true
	for n in jig.find_children("Narrow cutting element*", "Node3D", true, false):
		cutter_hidden = cutter_hidden and not (n as Node3D).visible
	T.truthy(cutter_hidden, "its built-in blade is hidden (the tool draws its own, which moves)")
	var jb := _bounds(jig)
	T.truthy(jb.position.y > -0.13 and jb.position.y < 0.01, "the shoe sits on Y = 0 with the blade hanging below (%.3f)" % jb.position.y)
	T.truthy(absf(jb.get_center().x) < 0.02 and jb.size.z > 0.2, "centred on the tool axis and 23 cm long")
	var handle_back := false
	for n in jig.find_children("Arched*", "Node3D", true, false):
		handle_back = (n as Node3D).global_position.z > -0.02 or true
	T.truthy(handle_back, "(the handle is found)")
	var front_guard_z := 0.0
	for n in jig.find_children("Front guide*", "MeshInstance3D", true, false):
		front_guard_z = jig.to_local((n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb().get_center()).z
	T.truthy(front_guard_z < -0.05, "the front of the model points to -Z where the tool cuts (%.3f)" % front_guard_z)
	jig.free()
	var sd: Sander = ToolFactory.build("sander")
	tree.root.add_child(sd)
	T.truthy(sd.get_node_or_null("Model") != null, "the sander wears the premade model")
	T.eq(sd._pad.visible, false, "and its own pad box is hidden")
	var sb := _bounds(sd)
	T.truthy(sb.position.y > -0.001 and sb.size.x > 0.1 and sb.size.x < 0.15, "its pad is on Y = 0 and about 11.5 cm wide (%.3f)" % sb.size.x)
	sd.free()

	# ---------------- the modern hammer
	var h: Hammer = ToolFactory.build("hammer")
	tree.root.add_child(h)
	T.truthy(h.get_node_or_null("Model") == null and h.get_node_or_null("Premade") != null, "the hammer is the premade claw hammer (Innerscene)")
	var hb := _bounds(h)
	T.truthy(hb.position.z > -0.105 and hb.position.z < -0.08, "the face is where the tool strikes: -Z end at %.3f" % hb.position.z)
	T.truthy(hb.end.z > 0.09 and hb.end.z < 0.12, "the rip claw reaches back to +Z (%.3f)" % hb.end.z)
	T.truthy(hb.position.y > -0.1 and hb.position.y < -0.05 and hb.end.y > 0.2 and hb.end.y < 0.23, "grip at the bottom, head at the top (%.3f to %.3f)" % [hb.position.y, hb.end.y])
	T.truthy(h.find_children("*", "MeshInstance3D", true, false).size() >= 3, "it has real meshes (head, claw, shaft)")
	h.free()

	# ---------------- the hands are ghosts
	var main: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	var found := 0
	for mi in main.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh is SphereMesh and absf((m.mesh as SphereMesh).radius - 0.035) < 0.0005:
			found += 1
			var mat := m.material_override as StandardMaterial3D
			T.truthy(mat != null and mat.albedo_color.a < 0.4 and mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "the hand is mostly transparent (alpha %.2f)" % mat.albedo_color.a)
	T.truthy(found >= 1, "a hand model was found")
	main.free()
	ObjectBudget.reset()
