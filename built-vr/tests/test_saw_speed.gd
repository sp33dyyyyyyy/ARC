extends RefCounted
## Regression for "the saw cuts through but only says 50% and nothing comes off": a hand that pushes the circular
## saw through a 4x2 faster than it can cut must not get the blade through the wood ahead of the cut, and a cut that the
## blade has gone right through must part the wood.

const FAKE := "extends Node3D\nfunc trigger_value() -> float:\n\treturn 1.0\nfunc pulse(_a, _b) -> void:\n\tpass\nfunc reverse_pressed() -> bool:\n\treturn false\n"

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(80, 1, 80)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	ground.collision_layer = 5
	tree.root.add_child(ground)
	for speed in [0.5, 0.9, 1.5]:
		var src := GDScript.new()
		src.source_code = FAKE
		src.reload()
		var hand: Node3D = src.new()
		tree.root.add_child(hand)
		var board := TimberFactory.build("c16", "4x2", 1200.0)
		board.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(20, 0.0235, 0))   # lying flat, 47 mm thick, 100 wide
		tree.root.add_child(board)
		var saw := CircularSaw.new()
		tree.root.add_child(saw)
		saw.gravity_scale = 0.0
		saw.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(20.3, 0.048, 0.0))     # heading -x, across the width
		hand.global_transform = saw.global_transform
		saw.grab(hand)
		for i in 40:
			await tree.physics_frame
		var cut := false
		var saw_ahead := 0.0
		for i in 400:
			hand.global_position.x -= speed / 72.0
			await tree.physics_frame
			if is_instance_valid(board) and board.is_inside_tree() and board.kerfs.size() > 0:
				var k: CutProgress = board.kerfs[0]
				var c_l: Vector3 = board.global_transform.affine_inverse() * (saw.global_transform * Vector3(0, saw.blade_center_y(), 0))
				saw_ahead = maxf(saw_ahead, c_l.dot(k.dir) - (k.s0 + k.lead_offset + k.depth))
			if not is_instance_valid(board) or not board.is_inside_tree():
				cut = true
				break
		T.eq(cut, true, "pushed at %.1f m/s the saw parts the board" % speed)
		T.truthy(saw_ahead < 0.06, "the blade never gets more than a few cm ahead of the cut (%.1f m/s): %f m" % [speed, saw_ahead])
		var pieces := 0
		for node in tree.get_nodes_in_group("cuttable"):
			if node is Grabbable and node.global_position.distance_to(Vector3(20, 0.02, 0)) < 0.8:
				pieces += 1
		T.eq(pieces, 2, "two pieces afterwards at %.1f m/s" % speed)
		saw.release(hand)
		hand.free()
		saw.free()
		for node in tree.get_nodes_in_group("cuttable"):
			node.free()
	# ---- the same at an angle: a 45 degree mitre across the board, which is longer than it is wide, so the kerf only
	# crosses a short stretch of the board (the progress has to be measured along the cut, not along the whole board)
	for deg in [45.0, 30.0]:
		var src2 := GDScript.new()
		src2.source_code = FAKE
		src2.reload()
		var hand2: Node3D = src2.new()
		tree.root.add_child(hand2)
		var board2 := TimberFactory.build("c16", "4x2", 1200.0)
		board2.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(20, 0.0235, 0))
		tree.root.add_child(board2)
		var saw2 := CircularSaw.new()
		tree.root.add_child(saw2)
		saw2.gravity_scale = 0.0
		var yaw := deg_to_rad(deg)
		var heading := Vector3(-sin(yaw), 0, -cos(yaw))
		var b2 := Basis(Vector3.UP, yaw)
		saw2.global_transform = Transform3D(b2, Vector3(20, 0.048, 0) - heading * 0.45)
		hand2.global_transform = saw2.global_transform
		saw2.grab(hand2)
		for i in 40:
			await tree.physics_frame
		var cut2 := false
		var peak := 0.0
		for i in 400:
			hand2.global_position += heading * (0.5 / 72.0)
			await tree.physics_frame
			if is_instance_valid(board2) and board2.is_inside_tree() and board2.kerfs.size() > 0:
				peak = maxf(peak, board2.kerfs[0].depth / board2.kerfs[0].extent)
			if not is_instance_valid(board2) or not board2.is_inside_tree():
				cut2 = true
				break
		T.eq(cut2, true, "an angled cut (%d degrees to the board) parts the board; progress peaked at %f" % [roundi(deg), peak])
		var vols: Array = []
		for node in tree.get_nodes_in_group("cuttable"):
			if node is Grabbable and node.global_position.distance_to(Vector3(20, 0.02, 0)) < 0.8:
				vols.append(Cutter.solid_of(node).volume())
		T.eq(vols.size(), 2, "two pieces from the %d degree cut" % roundi(deg))
		if vols.size() == 2:
			T.truthy(vols[0] + vols[1] > 0.0 and absf(vols[0] + vols[1] - 0.047 * 0.1 * 1.2) < 0.0002, "and nothing but the kerf was lost")
		saw2.release(hand2)
		hand2.free()
		saw2.free()
		for node in tree.get_nodes_in_group("cuttable"):
			node.free()
	ground.free()
	ObjectBudget.reset()
