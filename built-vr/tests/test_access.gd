extends RefCounted
## Ladders and scaffolding: models, climbing, standing on decks, locking sections and decks together.

const HAND_SRC := """extends Hand
var trig := 0.0
var grip := false
func trigger_value() -> float:
	return trig
"""

func _ground(tree: SceneTree) -> StaticBody3D:
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(60, 1, 60)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	ground.collision_layer = 5
	tree.root.add_child(ground)
	return ground

func _hull_box(g: Grabbable) -> AABB:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for c in g.get_children():
		if c is CollisionShape3D and c.shape is ConvexPolygonShape3D:
			for p in (c.shape as ConvexPolygonShape3D).points:
				lo = lo.min(p)
				hi = hi.max(p)
	return AABB(lo, hi - lo)

func _hand(rig: Node3D, local: Vector3) -> Hand:
	var script := GDScript.new()
	script.source_code = HAND_SRC
	script.reload()
	var h: Hand = script.new()
	h.attach_desktop(rig, local)
	h.grip_fn = func() -> bool: return h.get("grip")
	return h

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300

	# ---- the pure maths
	T.near(Locomotion.climb_shift(Vector3(0, 1.2, 0), Vector3(0, 0.9, 0)).y, 0.3, 0.0001, "pulling a hand down by 30 cm lifts the rig 30 cm")
	T.near(Locomotion.step_up(0.0, 1.0, 0.1), 0.3, 0.0001, "stepping up rises 3 m/s")
	T.eq(Locomotion.step_up(0.99, 1.0, 0.1), 1.0, "and stops exactly on the surface")
	var f := Locomotion.fall_step(2.0, 0.0, 0.0, 0.1)
	T.truthy(f[0] < 2.0 and f[0] > 1.9 and f[1] > 0.0, "falling accelerates from rest, y %f" % f[0])
	T.eq(Locomotion.fall_step(0.0, 5.0, 0.0, 0.1), [0.0, 0.0], "on the ground there is no fall")
	T.truthy(Locomotion.fall_step(50.0, 7.9, 0.0, 1.0)[1] <= 8.0, "falling speed is capped")

	# ---- ladders: Poly Haven models, hull collision, sensible size and weight
	var step13: Ladder = ToolFactory.build("ladder_step_1m3")
	var step17: Ladder = ToolFactory.build("ladder_step_1m7")
	var straight: Ladder = ToolFactory.build("ladder_straight_2m1")
	T.truthy(step13 != null and step17 != null and straight != null, "the factory builds all three ladders")
	T.truthy(step13.get_node_or_null("Model") != null, "the stepladder uses the CC0 model")
	var hb := _hull_box(step13)
	T.near(hb.size.y, 1.335, 0.03, "stepladder is 1.3 m high, got %f" % hb.size.y)
	T.near(_hull_box(step17).size.y, 1.72, 0.03, "tall stepladder is 1.7 m")
	T.near(_hull_box(straight).size.y, 2.135, 0.03, "straight ladder is 2.1 m")
	T.truthy(_hull_box(step13).position.y > -0.02 and _hull_box(step13).position.y < 0.02, "the ladder stands on the origin")
	T.truthy(step13.mass >= 8.0 and straight.mass >= 10.0, "ladders feel heavy")
	T.eq(step13.climbable and step13.walkable, true, "stepladders can be climbed and stood on")
	T.eq(straight.climbable and not straight.walkable, true, "the straight ladder is climbed only")
	T.eq(straight.anchored, true, "a straight ladder spawns leaning and standing still")
	T.near(absf(straight.rotation_degrees.x), 12.0, 0.1, "leaning 12 degrees")
	T.eq(step13.anchored, false, "a stepladder just stands")
	T.eq(step13.collision_layer & Grabbable.WALK_LAYER, 0, "walkable bit is applied when it enters the scene")
	for l in [step13, step17, straight]:
		l.free()
	ObjectBudget.reset()

	# ---- walkable materials
	var board := TimberFactory.build("c16", "4x2", 1200.0)
	tree.root.add_child(board)
	T.truthy(board.collision_layer & Grabbable.WALK_LAYER != 0, "timber can be stood on")
	var plank_pieces := Cutter.cut(board, Vector3(0, 0, 1), board.global_position)
	T.truthy(plank_pieces.size() == 2 and (plank_pieces[0].collision_layer & Grabbable.WALK_LAYER) != 0, "and so can the offcuts")
	for p in plank_pieces:
		p.free()
	ObjectBudget.reset()

	# ---- scaffold section and deck
	var sec: ScaffoldSection = ToolFactory.build("scaffold_section")
	T.near(sec.mass, 32.0, 0.01, "section weighs 32 kg")
	var shapes := 0
	for c in sec.get_children():
		if c is CollisionShape3D:
			shapes += 1
	T.eq(shapes, 14, "section has 4 posts, 2 end panels and 8 ledgers to collide with")
	sec.free()
	ObjectBudget.reset()

	var ground := _ground(tree)
	# ---- standing: the probe under the head finds decks and boards
	var rig := Node3D.new()
	var head := Node3D.new()
	head.position.y = 1.6
	rig.add_child(head)
	tree.root.add_child(rig)
	var lift := PlayerLift.new()
	lift.setup(rig, head, 0.0)
	var plank := TimberFactory.build("c16", "4x2", 1200.0)
	plank.position = Vector3(3, 0.02, 0)
	tree.root.add_child(plank)
	for i in 30:
		await tree.physics_frame
	T.near(rig.global_position.y, 0.0, 0.001, "on bare ground the rig stays at the floor")
	rig.global_position = Vector3(3.0, 0.0, 0.0)
	for i in 30:
		await tree.physics_frame
	var top_y := -INF
	for v in Cutter.solid_of(plank).vertices():
		top_y = maxf(top_y, (plank.global_transform * v).y)
	T.near(rig.global_position.y, top_y, 0.01, "standing on a board lifts the rig onto its top (%f), y %f" % [top_y, rig.global_position.y])
	rig.global_position = Vector3(6.0, rig.global_position.y, 0.0)
	for i in 40:
		await tree.physics_frame
	T.near(rig.global_position.y, 0.0, 0.001, "stepping off drops you back to the floor")
	plank.free()

	# ---- scaffold locking
	var a: ScaffoldSection = ToolFactory.build("scaffold_section")
	a.position = Vector3(0, 0.02, -8)
	tree.root.add_child(a)
	for i in 60:
		await tree.physics_frame
	var b: ScaffoldSection = ToolFactory.build("scaffold_section")
	b.position = a.global_position + Vector3(0.05, 2.1, 0.04)
	tree.root.add_child(b)
	b.freeze = true
	b.freeze = false
	Snap.try_lock(b)
	T.eq(Snap.locked_count(b), 1, "a section let go just above another locks onto it")
	T.near(b.global_position.distance_to(a.to_global(Vector3(0, 2.0, 0))), 0.0, 0.001, "and sits exactly on its posts")
	for i in 90:
		await tree.physics_frame
	T.near(b.global_position.y - a.global_position.y, 2.0, 0.02, "it stays there under gravity, offset %f" % (b.global_position.y - a.global_position.y))
	var far: ScaffoldSection = ToolFactory.build("scaffold_section")
	far.position = Vector3(5, 3.0, -8)
	tree.root.add_child(far)
	far.freeze = true
	T.eq(Snap.try_lock(far), false, "a section far from any other does not lock")
	far.free()
	var deck: ScaffoldDeck = ToolFactory.build("scaffold_deck")
	deck.position = a.to_global(Vector3(0.03, 1.0 + 0.04 + 0.05, 0.02))
	tree.root.add_child(deck)
	Snap.try_lock(deck)
	T.eq(Snap.locked_count(deck), 1, "a deck let go over a ledger locks on")
	T.near(deck.global_position.distance_to(a.to_global(ScaffoldSection.deck_seat(1.0))), 0.0, 0.001, "at ledger height")
	var deck2: ScaffoldDeck = ToolFactory.build("scaffold_deck")
	deck2.position = a.to_global(Vector3(0.0, 1.0 + 0.04, 0.0))
	tree.root.add_child(deck2)
	T.eq(Snap.try_lock(deck2), false, "two decks never share a slot")
	deck2.free()
	for i in 60:
		await tree.physics_frame
	T.near(deck.global_position.distance_to(a.to_global(ScaffoldSection.deck_seat(1.0))), 0.0, 0.02, "the deck holds its place")

	# ---- standing on a locked deck
	rig.global_position = Vector3(a.global_position.x, 0.95, a.global_position.z)   # as if you had just climbed up
	for i in 60:
		await tree.physics_frame
	T.near(rig.global_position.y, 1.0 + 0.04 + 0.02, 0.03, "standing on the deck at the 1 m ledge, y %f" % rig.global_position.y)

	# ---- picking a locked piece up pulls its joints
	var hand_b := _hand(rig, Vector3(0, 0, 0))
	hand_b.global_position = b.global_position
	hand_b.grab_object(b)
	T.eq(Snap.locked_count(b), 0, "grabbing a locked section unlocks it")
	T.eq(Snap.locked_count(a), 1, "the deck on the lower section stays locked")
	hand_b.free()
	b.free()
	deck.free()

	# ---- climbing
	rig.global_position = Vector3(-1.6, 0.0, -8.0)
	a.global_position = Vector3(0, 0.02, -8)
	a.global_rotation = Vector3.ZERO
	a.linear_velocity = Vector3.ZERO
	for i in 40:
		await tree.physics_frame
	var h := _hand(rig, Vector3(1.0, 1.0, 0.0))     # world (-0.6, 1.0, -8): inside the section's end panel
	for i in 3:
		await tree.physics_frame
	h.set("grip", true)
	await tree.physics_frame
	await tree.physics_frame
	T.truthy(h.climbing_on() == a, "gripping a standing scaffold climbs it")
	T.eq(a.freeze, true, "the section is held still while climbed")
	T.eq(h.held(), null, "and is not picked up")
	var world_y := h.global_position.y
	var y0 := rig.global_position.y
	for i in 10:
		h.position.y -= 0.02
		await tree.physics_frame
	T.near(rig.global_position.y - y0, 0.2, 0.03, "pulling the hand down 20 cm lifts the rig 20 cm, got %f" % (rig.global_position.y - y0))
	T.near(h.global_position.y, world_y, 0.03, "the hand stays on its rung in the world")
	T.eq(lift.climbing, true, "the player is climbing")
	h.set("grip", false)
	for i in 5:
		await tree.physics_frame
	T.eq(lift.climbing, false, "letting go ends the climb")
	for i in 60:
		await tree.physics_frame
	T.near(rig.global_position.y, 0.0, 0.01, "with nothing to stand on you drop back down")
	T.eq(a.anchored, true, "a climbed scaffold stays frozen in place")

	# ---- trigger + grip carries instead
	h.position = Vector3(1.0, 1.0, 0.0)
	h.set("trig", 1.0)
	for i in 3:
		await tree.physics_frame
	h.set("grip", true)
	await tree.physics_frame
	await tree.physics_frame
	T.truthy(h.held() == a, "trigger and grip picks the scaffold up instead")
	T.eq(a.anchored, false, "and unfreezes it")
	T.truthy(h.climbing_on() == null, "so it is not a climb")
	h.set("grip", false)
	h.set("trig", 0.0)
	await tree.physics_frame
	h.free()

	# ---- ladders settle by themselves and then climb
	a.free()
	var lad: Ladder = ToolFactory.build("ladder_step_1m3")
	lad.position = Vector3(10, 0.02, 0)
	tree.root.add_child(lad)
	for i in 200:
		await tree.physics_frame
	T.eq(lad.anchored, true, "a stepladder left standing freezes where it is")
	lad.free()
	rig.free()
	ground.free()
	ObjectBudget.reset()

	# ---- the Access page
	var parent := Node3D.new()
	tree.root.add_child(parent)
	var tab := CatalogueTab.new()
	tab.setup(Spawner.new(), parent, func(): return Vector3(0, 1, -2))
	tab.set_mode("access")
	T.eq(tab.visible_entries().size(), 9, "access page: three ladders, scaffold section, deck, tie-off strap and three stair stringers")
	for id in ["tool:ladder_step_1m3", "tool:ladder_straight_2m1", "tool:scaffold_section", "tool:scaffold_deck"]:
		tab.select_entry(id)
		T.truthy(tab._preview.has_model(), "%s preview builds" % id)
	parent.free()
	tab.free()
	ObjectBudget.reset()
