extends RefCounted

func _bar(parent: Node) -> Grabbable:
	var b := TimberFactory.build("c16", "4x2", 2400.0)
	b.position = Vector3(0, 1, 0)
	parent.add_child(b)
	return b

# Pretend `holder` holds `g` at world position `pos` (recomputes the grip offset each time).
func _place_held(g: Grabbable, holder: Node3D, pos: Vector3) -> void:
	g.release(holder)
	g.global_position = pos
	g.grab(holder)

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var parent := Node3D.new()
	tree.root.add_child(parent)
	ObjectBudget.reset()
	ObjectBudget.limit = 300

	# ---- factory
	var saw := ToolFactory.build("hand_saw")
	T.truthy(saw is HandSaw, "factory builds a hand saw")
	T.near(saw.mass, 0.5, 0.001, "saw mass")
	T.eq(saw.collision_layer, 2, "saw is on its own layer")
	T.eq(saw.collision_mask, 5, "saw collides with the ground and with timber, so it cannot pass through wood")
	T.eq(ToolFactory.build("nope"), null, "unknown tool is null")
	ObjectBudget.reset()
	ObjectBudget.limit = 1
	var one := ToolFactory.build("pencil")
	T.truthy(one != null, "pencil within budget")
	T.eq(ToolFactory.build("pencil"), null, "tool refused at the object cap")
	one.free()
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	saw.free()
	T.eq(ItemDB.catalogue_entry("tool:hand_saw").get("category", ""), "Tools", "tools are in the catalogue")
	T.eq(ItemDB.catalogue_entry("tool:tape").get("kind", ""), "tool", "tool entries have kind tool")

	# ---- materials glide to the hand, tools keep a stiff grip
	var board := TimberFactory.build("c16", "4x2", 1200.0)
	T.eq(board.smooth_hold, true, "timber is held with the smooth grip")
	T.truthy(board.angular_damp > 0.3, "and settles instead of spinning on")
	board.free()
	var sheet := TimberFactory.sheet("plywood", 12.0)
	T.eq(sheet.smooth_hold, true, "sheets too")
	sheet.free()
	var hammer_t := ToolFactory.build("hammer")
	T.eq(hammer_t.smooth_hold, false, "a hammer keeps the stiff grip so swings stay accurate")
	hammer_t.free()
	var bench_t := ToolFactory.build("workbench")
	T.eq(bench_t.smooth_hold, true, "equipment glides")
	bench_t.free()
	ObjectBudget.reset()

	# ---- spirit level
	var level: SpiritLevelTool = ToolFactory.build("spirit_level")
	parent.add_child(level)
	level.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 2, 0))
	level.update_bubble()
	T.near(level.current_offset(), 0.0, 1e-6, "level on the flat reads centred")
	level.global_transform = Transform3D(Basis.from_euler(Vector3(0, 0, deg_to_rad(1.0))), Vector3(0, 2, 0))
	level.update_bubble()
	T.near(level.current_offset(), 0.5, 1e-3, "1 degree tilt moves the bubble half way")
	T.truthy(level.label_text().begins_with("Level"), "label shows level mode")
	level.global_transform = Transform3D(Basis.from_euler(Vector3(0, 0, deg_to_rad(90.0))), Vector3(0, 2, 0))
	level.update_bubble()
	T.truthy(level.label_text().begins_with("Plumb"), "upright level shows plumb mode")
	level.free()

	# ---- tape measure
	var tape: TapeMeasure = ToolFactory.build("tape")
	tape.position = Vector3(0, 3, 0)
	tape.freeze = true   # no ground in this test scene: keep the case where it is
	parent.add_child(tape)
	await tree.process_frame
	await tree.physics_frame
	T.truthy(tape.hook != null and tape.hook.is_inside_tree(), "tape has its hook in the world")
	T.eq(tape.is_docked(), true, "tape starts docked")
	T.near(tape.length_m(), 0.0, 0.03, "docked tape reads about zero")
	_place_held(tape.hook, parent, tape.mouth_world() + Vector3(1.2, 0, 0))
	await tree.physics_frame
	T.near(tape.length_m(), 1.2, 0.01, "tape reads the pulled distance")
	T.eq(tape.reading_text(), "1.200 m", "tape text in metric")
	_place_held(tape.hook, parent, tape.mouth_world() + Vector3(10, 0, 0))
	await tree.physics_frame
	await tree.physics_frame
	T.truthy(tape.length_m() <= TapeMeasure.MAX_LENGTH + 0.01, "tape cannot be pulled past its blade length")
	_place_held(tape.hook, parent, tape.mouth_world() + Vector3(0.8, 0, 0))
	await tree.physics_frame
	tape.set_locked(true)
	T.near(tape.length_m(), 0.8, 0.01, "locking keeps the reading")
	tape.hook.release(parent)
	tape.global_position += Vector3(0, 0, 1)
	await tree.physics_frame
	await tree.physics_frame
	T.near(tape.length_m(), 0.8, 0.02, "a locked tape keeps its length when the case moves")
	tape.set_locked(false)
	for i in 120:
		await tree.physics_frame
	T.eq(tape.is_docked(), true, "an unlocked, released hook retracts")
	tape.queue_free()
	await tree.process_frame

	# ---- pencil
	var bar := _bar(parent)
	await tree.physics_frame
	await tree.physics_frame
	var pencil: PencilTool = ToolFactory.build("pencil")
	parent.add_child(pencil)
	pencil.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-90.0), 0, 0)), Vector3(0, 1.05 + 0.0885, 0))
	T.eq(pencil.mark_step(false), false, "no drawing when not pressed")
	T.eq(pencil.mark_step(true), true, "pencil marks the bar top")
	var marks: Array = bar.get_meta("marks", [])
	T.eq(marks.size(), 1, "one stroke started")
	T.near(marks[0][0].y, 0.05, 0.002, "mark sits on the top face of the bar")
	pencil.global_position += Vector3(0.0, 0, 0.02)
	pencil.mark_step(true)
	T.eq((bar.get_meta("marks") as Array).size(), 1, "short move continues the stroke")
	T.eq((bar.get_meta("marks") as Array)[0].size(), 2, "stroke has two points")
	pencil.global_position = Vector3(0, 5, 0)
	T.eq(pencil.mark_step(true), false, "pencil in mid air marks nothing")
	pencil.free()

	# ---- hand saw, end to end (strokes fed directly)
	Settings.set_value("cut_speed", 1.0)   # unscaled rate so the stroke length is the physical one
	var saw2: HandSaw = ToolFactory.build("hand_saw")
	parent.add_child(saw2)
	saw2.global_transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(-0.30, 1.047 + saw2.teeth_height(), 0))
	var base_y := 1.047 + saw2.teeth_height()
	var miss := saw2.saw_step(0.1)
	T.eq(miss.engaged, true, "teeth inside the bar means engaged")
	var r0 := saw2.saw_step(0.0)
	T.eq(r0.gained, 0.0, "no stroke, no gain")
	T.eq(bar.kerfs.size(), 1, "a kerf was started")
	T.truthy(bar.get_node_or_null("Kerf0") != null, "kerf is visible on the bar")
	T.eq(saw2.status_text().begins_with("Cutting"), true, "the saw tells you the cut is progressing")
	var partial: float = bar.kerfs[0].depth
	T.truthy(partial > 0.0, "the first stroke cut something")
	saw2.saw_step(0.0)
	T.near(bar.kerfs[0].depth, partial, 1e-9, "a partial cut stays put")
	for i in 12:
		saw2.saw_step(0.02)
		saw2.global_position.y = base_y - bar.kerfs[0].depth   # a hand presses the saw down as the cut deepens
	var kmesh := (bar.get_node("Kerf0") as MeshInstance3D).mesh
	var kv: PackedVector3Array = kmesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var top_seen := false
	for v in kv:
		if v.y > 0.0494:
			top_seen = true
	T.truthy(kv.size() >= 18, "the kerf is drawn as grooves on at least three faces, got %d vertices" % kv.size())
	T.truthy(top_seen, "the kerf groove shows on the top face where the saw went in")
	var stroke_total := 0.1
	var done: Dictionary = {}
	for i in 2000:
		done = saw2.saw_step(0.02)
		if is_instance_valid(bar) and bar.kerfs.size() > 0:
			saw2.global_position.y = base_y - bar.kerfs[0].depth
		stroke_total += 0.02
		if done.completed:
			break
	T.eq(done.completed, true, "sawing eventually cuts through")
	T.truthy(stroke_total > 3.0 and stroke_total < 4.6, "a 2x4 crosscut takes about 3.6 m of sawing, got %f" % stroke_total)
	T.eq(done.pieces.size(), 2, "the cut produced two offcuts")
	T.eq(is_instance_valid(bar), false, "the bar was replaced")
	T.near(done.pieces[0].mass + done.pieces[1].mass, 4.17, 0.05, "wood was conserved")
	T.near(absf(done.pieces[0].mass - done.pieces[1].mass), 0.0, 0.05, "cut in the middle gives equal halves")
	T.truthy(saw2.status_text().begins_with("Cut through!"), "the saw announces the cut and keeps the message up")
	var away := saw2.saw_step(0.5)
	T.eq(away.engaged, false, "once the wood is gone the saw is free")
	Settings.load_from("user://__none__.cfg")

	for c in parent.get_children():
		c.free()
	parent.queue_free()
	ObjectBudget.reset()
