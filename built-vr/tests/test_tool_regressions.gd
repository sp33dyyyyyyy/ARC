extends RefCounted
## Regression tests for bugs found on the headset: the pencil never drew, the saw seemed not to cut.
## They recreate the conditions with a fake hand driving the tool, including hand wobble.

const FAKE_HAND_SRC := "extends Node3D\nfunc trigger_value() -> float:\n\treturn 1.0\nfunc pulse(_a, _b) -> void:\n\tpass\n"

func _fake_hand(tree: SceneTree) -> Node3D:
	var s := GDScript.new()
	s.source_code = FAKE_HAND_SRC
	s.reload()
	var h: Node3D = s.new()
	tree.root.add_child(h)
	return h

func _ground(tree: SceneTree) -> StaticBody3D:
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(50, 1, 50)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	ground.collision_layer = 5
	tree.root.add_child(ground)
	return ground

func _pencil_marks_while_pushed_on_timber(tree: SceneTree) -> Array:
	var ground := _ground(tree)
	var bar := TimberFactory.build("c16", "4x2", 2400.0)
	bar.position = Vector3(0, 0.05, 0)
	bar.freeze = true
	tree.root.add_child(bar)
	var pencil: PencilTool = ToolFactory.build("pencil")
	pencil.gravity_scale = 0.0
	tree.root.add_child(pencil)
	var base := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-90.0), 0, 0)), Vector3(0, 0.10 + 0.0885 + 0.03, 0))
	pencil.global_transform = base
	var hand := _fake_hand(tree)
	hand.global_transform = base
	pencil.grab(hand)
	for f in 216:
		await tree.physics_frame
		var t := f / 72.0
		var down := minf(t / 1.0, 1.0) * 0.05   # hand goes 2 cm "into" the wood, like a real hand would
		var drag := maxf(t - 1.0, 0.0) * 0.10
		hand.global_transform = Transform3D(base.basis, base.origin + Vector3(0, -down, drag))
	var marks: Array = bar.get_meta("marks", [])
	var out := [marks, bar.get_node_or_null("Marks") != null]
	pencil.release(hand)
	for n in [hand, pencil, bar, ground]:
		n.free()
	return out

func _saw_through_bar_with_wobble(tree: SceneTree, wobble_mm: float, wobble_deg: float, max_seconds: float) -> Dictionary:
	var ground := _ground(tree)
	var bar := TimberFactory.build("c16", "4x2", 2400.0)
	bar.position = Vector3(0, 0.05, 0)
	bar.freeze = true
	tree.root.add_child(bar)
	var saw: HandSaw = ToolFactory.build("hand_saw")
	saw.gravity_scale = 0.0
	tree.root.add_child(saw)
	var base := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(-0.30, 0.10 + saw.teeth_height(), 0))
	saw.global_transform = base
	var hand := _fake_hand(tree)
	hand.global_transform = base
	saw.grab(hand)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var nz := 0.0
	var nr := 0.0
	var ny := 0.0
	var done_at := -1.0
	var max_kerfs := 0
	var frames := int(max_seconds * 72.0)
	for f in frames:
		await tree.physics_frame
		var t := f / 72.0
		nz = lerpf(nz, rng.randf_range(-1, 1) * wobble_mm / 1000.0, 0.08)
		nr = lerpf(nr, rng.randf_range(-1, 1) * deg_to_rad(wobble_deg), 0.08)
		ny = lerpf(ny, rng.randf_range(-1, 1) * deg_to_rad(wobble_deg), 0.08)
		var x := -0.30 + 0.15 * sin(TAU * 1.2 * t)   # 30 cm strokes, 1.2 per second
		var depth := 0.0
		if is_instance_valid(bar) and bar.kerfs.size() > 0:
			depth = bar.kerfs[0].depth
		# a real hand rests the teeth on the wood to start, then presses down a bit beyond the bottom of the cut
		var hand_y := base.origin.y - 0.001 - (depth + 0.012 if depth > 0.0 else 0.0)
		hand.global_transform = Transform3D(base.basis * Basis.from_euler(Vector3(nr, ny, 0)), Vector3(x, hand_y, nz))
		if is_instance_valid(bar):
			max_kerfs = maxi(max_kerfs, bar.kerfs.size())
		else:
			done_at = t
			break
	var pieces: Array = []
	for c in tree.root.get_children():
		if c is Grabbable and c != saw and c != bar and c.is_in_group("cuttable"):
			pieces.append(c)
	var result := {"done_at": done_at, "max_kerfs": max_kerfs, "pieces": pieces.size(),
		"mass_diff": absf(pieces[0].mass - pieces[1].mass) if pieces.size() == 2 else -1.0}
	saw.release(hand)
	for c in pieces:
		c.free()
	for n in [hand, saw, ground]:
		n.free()
	if is_instance_valid(bar):
		bar.free()
	return result

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Settings.set_value("cut_speed", 2.5)

	var p: Array = await _pencil_marks_while_pushed_on_timber(tree)
	var marks: Array = p[0]
	var pts := 0
	var on_top := true
	for s in marks:
		pts += s.size()
		for pt in s:
			if absf(pt.y - 0.05) > 0.004:
				on_top = false
	T.truthy(pts >= 5, "pencil pushed onto a 2x4 by a hand that goes into the wood still draws, got %d points" % pts)
	T.truthy(on_top, "pencil marks lie on the top face")
	T.eq(p[1], true, "the marks are drawn on the timber")

	ObjectBudget.reset()
	var r := await _saw_through_bar_with_wobble(tree, 10.0, 5.0, 12.0)
	T.truthy(r.done_at > 0.0 and r.done_at < 10.0, "a wobbly hand still saws a 2x4 through in under 10 s, took %f" % r.done_at)
	T.truthy(r.max_kerfs <= 1, "wobble must not spawn a pile of separate kerfs, got %d" % r.max_kerfs)
	T.eq(r.pieces, 2, "the cut gives two pieces")
	T.truthy(r.mass_diff >= 0.0 and r.mass_diff < 0.15, "cut stays on the original line despite wobble, halves differ by %f kg" % r.mass_diff)
	ObjectBudget.reset()
	Settings.load_from("user://__none__.cfg")
