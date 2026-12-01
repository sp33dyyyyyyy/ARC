extends RefCounted
## Cut quality: a sharp blade at the right speed leaves a clean edge, a dull or rushed one a rough, burnt or ragged one;
## an unsupported offcut pinches the blade and tears the end; rough edges sting bare hands until sanded.

class StubHand extends Node3D:
	func pulse(_a: float, _s: float) -> void:
		pass

var _tree: SceneTree

func _wait(n: int) -> void:
	for i in n:
		await _tree.physics_frame

func _static_box(size: Vector3, at: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	b.collision_layer = 5
	_tree.root.add_child(b)
	b.global_position = at
	return b

func _kerf_for(board: Grabbable, z: float) -> CutProgress:
	var down_l := (board.global_basis.transposed() * Vector3.DOWN).normalized()      # the cut goes down, in the board's own axes
	var entry := board.to_local(board.global_position + Vector3(0, 0.0235, 0)) + Vector3(0, 0, z)
	return CutProgress.create(Cutter.solid_of(board), Vector3(0, 0, 1), z, down_l, entry)

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300

	# ---------------- the numbers
	var sharp := CutProgress.new()
	sharp.note(0.04, 1.0, 1.0, 0.0)
	T.truthy(sharp.quality() > 0.97 and sharp.burn() < 0.01, "a sharp blade at a steady speed cuts clean (%.2f)" % sharp.quality())
	var dull := CutProgress.new()
	dull.note(0.04, BladeWear.sharpness_of(0.9), 1.0, 0.0)
	T.truthy(dull.quality() < CutQuality.RAGGED, "a worn-out blade cuts ragged (%.2f)" % dull.quality())
	var rushed := CutProgress.new()
	rushed.note(0.04, 1.0, 2.4, 0.0)
	T.truthy(rushed.quality() < 0.65 and rushed.quality() > 0.4, "shoving a sharp blade through tears the edge (%.2f)" % rushed.quality())
	var twisted := CutProgress.new()
	twisted.note(0.04, 1.0, 1.0, 9.0)
	T.truthy(twisted.quality() < 0.6, "a twisted blade leaves a rough edge (%.2f)" % twisted.quality())
	var slow_dull := CutProgress.new()
	slow_dull.note(0.04, BladeWear.sharpness_of(0.85), 0.15, 0.0)
	T.truthy(slow_dull.burn() > 0.4, "a dull blade pushed slowly burns the wood (%.2f)" % slow_dull.burn())
	var slow_sharp := CutProgress.new()
	slow_sharp.note(0.04, 1.0, 0.15, 0.0)
	T.truthy(slow_sharp.burn() < 0.01, "but a sharp one does not")
	var mixed := CutProgress.new()
	mixed.note(0.03, 1.0, 1.0, 0.0)
	mixed.note(0.01, 1.0, 3.0, 0.0)
	T.truthy(mixed.quality() > 0.85 and mixed.quality() < 0.97, "one rushed stretch in a clean cut only dents it (%.2f)" % mixed.quality())
	T.eq(CutProgress.new().quality(), 1.0, "a cut with no record is clean")
	T.eq(CutQuality.describe({"quality": 0.9}), "Clean cut", "a good cut is called clean")
	T.truthy(CutQuality.describe({"quality": 0.6}).contains("Rough"), "a so-so one rough")
	T.truthy(CutQuality.describe({"quality": 0.3}).contains("Ragged"), "a bad one ragged")
	T.truthy(CutQuality.describe({"quality": 0.9, "burn": 0.8}).contains("Burnt"), "a scorched one burnt")
	T.truthy(CutQuality.describe({"quality": 0.9, "tear": true}).contains("Torn"), "a torn end is called that")

	# ---------------- how the cut face looks
	var clean := TimberFactory.cut_material("c16")
	T.truthy(TimberFactory.cut_material("c16", 1.0, 0.0) == clean, "a clean cut uses the usual cut face")
	var ragged := TimberFactory.cut_material("c16", 0.3, 0.0)
	var burnt := TimberFactory.cut_material("c16", 1.0, 0.9)
	T.truthy(ragged != clean and burnt != clean, "ragged and burnt cuts have faces of their own")
	T.truthy(burnt.albedo_color.get_luminance() < clean.albedo_color.get_luminance() - 0.2, "a burnt face is dark")
	T.truthy(ragged.albedo_color.get_luminance() > clean.albedo_color.get_luminance(), "a ragged face is pale and fuzzy")
	T.truthy(TimberFactory.cut_material("c16", 0.3, 0.0) == ragged, "they are shared, not made again for every cut")

	# ---------------- what the cut leaves behind
	var bar := TimberFactory.build("c16", "4x2", 1200.0)
	_tree.root.add_child(bar)
	bar.freeze = true
	bar.global_transform = Transform3D(Basis.IDENTITY, Vector3(40, 0.0235, 0))
	var parts := Cutter.cut(bar, Vector3(0, 0, 1), Vector3(40, 0.0235, 0.0), {"quality": 0.3, "burn": 0.8, "tear": true})
	T.eq(parts.size(), 2, "a cut with an edge record still parts the wood")
	T.near(float(parts[0].get_meta("ragged", 0.0)), 0.7, 0.01, "the pieces are ragged by what the cut was")
	var uses_ragged := false
	for c in parts[0].get_children():
		if c is MeshInstance3D:
			for s in (c as MeshInstance3D).mesh.get_surface_count():
				if (c as MeshInstance3D).mesh.surface_get_material(s) == TimberFactory.cut_material("c16", 0.3, 0.8):
					uses_ragged = true
	T.truthy(uses_ragged, "and their cut faces look it")
	var plain_bar := TimberFactory.build("c16", "4x2", 1200.0)
	_tree.root.add_child(plain_bar)
	plain_bar.freeze = true
	plain_bar.global_transform = Transform3D(Basis.IDENTITY, Vector3(42, 0.0235, 0))
	var good := Cutter.cut(plain_bar, Vector3(0, 0, 1), Vector3(42, 0.0235, 0.0))
	T.eq(float(good[0].get_meta("ragged", 0.0)), 0.0, "an ordinary cut leaves nothing ragged")
	Sanding.set_smoothness(parts[0], 0.5)
	T.near(float(parts[0].get_meta("ragged", 0.0)), 0.35, 0.01, "sanding takes half the fuzz off at half smooth")
	# bare hands: a rough edge stings sooner
	var safety := Safety.new()
	_tree.root.add_child(safety)
	var h1 := StubHand.new()
	var h2 := StubHand.new()
	_tree.root.add_child(h1)
	_tree.root.add_child(h2)
	var a := TimberFactory.build("c16", "4x2", 600.0)
	var b := TimberFactory.build("c16", "4x2", 600.0)
	_tree.root.add_child(a)
	_tree.root.add_child(b)
	a.set_meta("smoothness", 0.4)
	b.set_meta("smoothness", 0.4)
	b.set_meta("ragged", 0.5)
	var before := safety.splinters
	Safety.on_grab(a, h1)
	T.eq(safety.splinters, before, "lightly sanded wood is fine to hold")
	Safety.on_grab(b, h2)
	T.eq(safety.splinters, before + 1, "the same wood with a ragged cut on it is not")

	# ---------------- what holds the wood up
	var left_post := _static_box(Vector3(0.2, 0.3, 0.2), Vector3(50, 0.15, -0.5))
	var right_post := _static_box(Vector3(0.2, 0.3, 0.2), Vector3(50, 0.15, 0.3))
	var span := TimberFactory.build("c16", "4x2", 1200.0)
	_tree.root.add_child(span)
	span.freeze = true
	span.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(50, 0.3 + 0.0235, 0.0))      # lying flat across the two posts, overhanging the right
	await _wait(3)
	var k_over := _kerf_for(span, 0.45)         # near the right end: a 150 mm offcut hanging in the air
	var sup := CutQuality.support_of(span, k_over)
	T.eq(sup["offcut"], 1, "the short side is the offcut")
	T.truthy(sup["neg_supported"] and not sup["pos_supported"], "the board side is held up and the offcut hangs")
	T.truthy(CutQuality.pinching(sup), "so it will pinch the blade")
	k_over.depth = k_over.extent * 0.8
	CutQuality.refresh(span, k_over)
	T.truthy(k_over.pinched and k_over.tear, "the cut records it: pinching, and the end will tear")
	var edge := CutQuality.edge_of(k_over)
	T.truthy(bool(edge["tear"]) and float(edge["quality"]) <= 0.55, "and the finished cut is marked torn")
	var k_mid := _kerf_for(span, -0.1)          # between the posts: both sides are the long ones
	var sup2 := CutQuality.support_of(span, k_mid)
	T.truthy(not CutQuality.pinching(sup2), "a cut between the supports does not pinch")
	var k_hang := _kerf_for(span, -0.55)        # near the left end: offcut just past the left post? the post is under -0.6..-0.4
	var sup3 := CutQuality.support_of(span, k_hang)
	T.truthy(sup3["offcut"] == -1, "(the other end's short side is found too)")
	# a board lying flat on the ground is supported everywhere
	var ground := _static_box(Vector3(30, 1, 30), Vector3(60, -0.5, 0))
	var flat := TimberFactory.build("c16", "4x2", 1200.0)
	_tree.root.add_child(flat)
	flat.freeze = true
	flat.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(60, 0.0235, 0.0))
	await _wait(3)
	var k_flat := _kerf_for(flat, 0.45)
	var sup4 := CutQuality.support_of(flat, k_flat)
	T.truthy(sup4["pos_supported"] and sup4["neg_supported"] and not CutQuality.pinching(sup4), "a board on the ground is held up on both sides of a cut")
	k_flat.depth = k_flat.extent * 0.8
	CutQuality.refresh(flat, k_flat)
	T.truthy(not k_flat.pinched and not k_flat.tear, "so it neither pinches nor tears")
	# a board in your hand is held
	var hand := StubHand.new()
	_tree.root.add_child(hand)
	hand.global_position = Vector3(50, 1.0, 0)
	span.freeze = false
	span.global_position = Vector3(50, 1.2, 0)
	span.grab(hand)
	T.truthy(CutQuality.support_of(span, k_over)["held"] and not CutQuality.pinching(CutQuality.support_of(span, k_over)), "a board in your hand is supported by it")
	span.release(hand)

	# ---------------- the hand saw end to end: a dull blade leaves a ragged cut
	Settings.set_value("cut_speed", 1.0)
	var blade_bar := TimberFactory.build("c16", "4x2", 1200.0)
	_tree.root.add_child(blade_bar)
	blade_bar.freeze = true
	blade_bar.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(70, 0.0235, 0))
	_static_box(Vector3(2, 0.5, 2), Vector3(70, -0.25, 0))
	await _wait(3)
	var saw: HandSaw = ToolFactory.build("hand_saw")
	saw.freeze = true
	_tree.root.add_child(saw)
	saw.blade.wear = 0.85
	var top := 0.047
	saw.global_transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(69.9, top + saw.teeth_height(), 0.0))
	var done: Dictionary = {}
	for i in 4000:
		done = saw.saw_step(0.012)
		if is_instance_valid(blade_bar) and blade_bar.kerfs.size() > 0:
			saw.global_position.y = top + saw.teeth_height() - blade_bar.kerfs[0].depth
		if done.completed:
			break
	T.eq(done.completed, true, "a dull saw gets there in the end")
	T.truthy(float(done.pieces[0].get_meta("ragged", 0.0)) > 0.5, "and leaves a ragged cut (ragged %.2f)" % float(done.pieces[0].get_meta("ragged", 0.0)))
	T.truthy(saw.status_text().contains("Ragged") or saw.status_text().contains("Burnt"), "which the saw tells you: %s" % saw.status_text().replace("\n", " / "))
	saw.free()

	for n in _tree.root.get_children():
		if n is StaticBody3D or n is Grabbable or n is Safety or n is StubHand:
			n.queue_free()
	await _wait(2)
	ObjectBudget.reset()
