extends RefCounted
## Concrete: four mixes that stay soft for 15, 20, 30 and 40 seconds, poured into a mould, and setting things in it.

const HAND_SRC := "extends Node3D\nfunc trigger_value() -> float:\n\treturn 0.0\nfunc pulse(_a, _b) -> void:\n\tpass\nfunc reverse_pressed() -> bool:\n\treturn false\n"

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(60, 1, 60)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	ground.collision_layer = 5
	tree.root.add_child(ground)

	# ---- four mixes with four set times: the clock starts when it is poured, not in the bucket
	var times := {"concrete_15": 15.0, "concrete_20": 20.0, "concrete_30": 30.0, "concrete_40": 40.0}
	var buckets := {}
	var moulds := {}
	var x := 0.0
	for id in times:
		var b: ConcreteBucket = ToolFactory.build(id)
		T.truthy(b != null, "%s builds" % id)
		b.position = Vector3(x, 0.0, 5)
		b.freeze = true
		tree.root.add_child(b)
		buckets[id] = b
		T.near(b.set_s, float(times[id]), 0.001, "%s sets %d seconds after pouring" % [id, int(times[id])])
		T.near(b.mass, ConcreteBucket.EMPTY_MASS + 15.0 * ConcreteBucket.KG_PER_L, 0.01, "a full bucket is heavy, %f kg" % b.mass)
		T.truthy(b._label.text.contains("after pouring"), "the label says when it starts: %s" % b._label.text.replace("\n", " "))
		var m: ConcreteMould = ToolFactory.build("concrete_mould")
		m.position = Vector3(x, 0.0, 8)
		m.freeze = true
		tree.root.add_child(m)
		moulds[id] = m
		x += 2.0
	for i in 600:       # eight seconds of a bucket just standing there: nothing happens to it
		for b in buckets.values():
			b._physics_process(1.0 / 72.0)
	for id in times:
		T.near(buckets[id].level, 1.0, 0.001, "%s is as good as new after standing in its bucket" % id)
	for id in times:
		buckets[id].pour_into(moulds[id], 5.0)
		T.near(moulds[id].remaining, float(times[id]), 0.001, "pouring starts the clock: %d s" % int(times[id]))
	for m in moulds.values():
		m.advance(14.9)
	T.eq(moulds["concrete_15"].hard, false, "the rapid mix is still soft at 14.9 s after pouring")
	for m in moulds.values():
		m.advance(0.2)
	T.eq([moulds["concrete_15"].hard, moulds["concrete_20"].hard, moulds["concrete_30"].hard, moulds["concrete_40"].hard], [true, false, false, false], "at 15.1 s only the rapid mix has set")
	for m in moulds.values():
		m.advance(5.0)
	T.eq([moulds["concrete_15"].hard, moulds["concrete_20"].hard, moulds["concrete_30"].hard, moulds["concrete_40"].hard], [true, true, false, false], "at 20.1 s the fast mix has set too")
	for m in moulds.values():
		m.advance(10.0)
	T.eq([moulds["concrete_15"].hard, moulds["concrete_20"].hard, moulds["concrete_30"].hard, moulds["concrete_40"].hard], [true, true, true, false], "at 30.1 s the standard mix has set")
	T.truthy(moulds["concrete_40"]._label.text.contains("soft for"), "the slow slab's label counts down: %s" % moulds["concrete_40"]._label.text)
	for m in moulds.values():
		m.advance(10.0)
	T.eq(moulds["concrete_40"].hard, true, "after 40 s every mix has set")
	T.truthy(moulds["concrete_15"]._label.text.contains("SET"), "and says so")
	for b in buckets.values():
		b.free()
	for m in moulds.values():
		m.free()
	ObjectBudget.reset()

	# ---- pouring into the mould
	var mould: ConcreteMould = ToolFactory.build("concrete_mould")
	mould.position = Vector3(10, 0.0, 0)
	tree.root.add_child(mould)
	T.near(mould.mass, ConcreteMould.EMPTY_MASS, 0.01, "an empty mould is light")
	var bucket: ConcreteBucket = ToolFactory.build("concrete_30")
	bucket.position = Vector3(10, 1.5, 0)
	bucket.freeze = true
	tree.root.add_child(bucket)
	var got := bucket.pour_into(mould, 5.0)
	T.near(got, 5.0, 0.001, "five litres go in")
	T.near(mould.volume_l, 5.0, 0.001, "the mould holds them")
	T.near(mould.remaining, 30.0, 0.001, "and the 30 s clock starts now")
	mould.advance(10.0)
	T.near(mould.remaining, 20.0, 0.001, "ten seconds later it has 20 s left")
	T.near(bucket.level, 1.0 - 5.0 / 15.0, 0.001, "the bucket is two thirds full")
	T.truthy(mould.mass > ConcreteMould.EMPTY_MASS + 11.0, "wet concrete is heavy, %f kg" % mould.mass)
	T.truthy(mould.depth_m() > 0.01 and mould.depth_m() < 0.02, "about 12 mm deep, %f" % mould.depth_m())
	var rest := bucket.pour_into(mould, 100.0)
	T.near(rest, 10.0, 0.001, "the rest of the bucket goes in")
	T.near(bucket.level, 0.0, 0.001, "leaving it empty")
	T.eq(bucket.pour_into(mould, 5.0), 0.0, "an empty bucket pours nothing")
	T.near(mould.remaining, 20.0, 0.001, "a slower batch poured on top does not extend the setting time")
	var b2: ConcreteBucket = ToolFactory.build("concrete_15")
	b2.freeze = true
	b2.position = Vector3(12, 1.5, 0)
	tree.root.add_child(b2)
	b2.pour_into(mould, 1.0)
	T.near(mould.remaining, 15.0, 0.001, "a quicker batch poured on top makes the whole slab set when it would")
	mould.advance(0.0)

	# ---- things dropped in while it is soft are fixed when it sets
	var brick: Grabbable = TimberFactory.build("c16", "4x2", 200.0)
	brick.position = mould.to_global(Vector3(0.0, 0.04 + 0.02, 0.0))      # lying in the concrete
	tree.root.add_child(brick)
	var outside: Grabbable = TimberFactory.build("c16", "4x2", 200.0)
	outside.position = mould.to_global(Vector3(1.5, 0.05, 0.0))
	tree.root.add_child(outside)
	for i in 5:
		await tree.physics_frame
	T.eq(mould.hard, false, "still soft")
	mould.advance(5.0)
	T.eq(mould.hard, false, "10 s left")
	mould.advance(10.5)
	T.eq(mould.hard, true, "the slab has set")
	T.eq(mould.cast_count(), 1, "one thing was in it")
	T.eq(Snap.locked_count(brick), 1, "the offcut in the concrete is fixed in it")
	T.eq(brick.can_grab(null), false, "and cannot be picked out")
	T.eq(Snap.locked_count(outside), 0, "an offcut beside the mould is not")
	T.eq(mould.add(1.0, 10.0, 10.0, "x"), 0.0, "a set slab takes no more concrete")
	T.truthy(mould._label.text.contains("SET"), "the mould says it is set")
	for i in 60:
		await tree.physics_frame
	T.truthy(brick.global_position.distance_to(mould.to_global(Vector3(0.0, 0.06, 0.0))) < 0.05, "the offcut has not moved relative to the slab")

	# ---- soft concrete slows what is in it
	var m2: ConcreteMould = ToolFactory.build("concrete_mould")
	m2.position = Vector3(20, 0.0, 0)
	tree.root.add_child(m2)
	m2.add(40.0, 30.0, 30.0, "Standard")
	var weight: Grabbable = ToolFactory.build("test_weight_10")
	weight.position = m2.to_global(Vector3(0, 0.1, 0))
	tree.root.add_child(weight)
	weight.linear_velocity = Vector3(0, -4.0, 0)
	for i in 6:
		await tree.physics_frame
	T.truthy(weight.linear_velocity.length() < 2.0, "a weight dropped into wet concrete is slowed right down, %f m/s" % weight.linear_velocity.length())
	T.eq(weight.impact_kind, &"metal", "test weights ring like steel")

	# ---- the catalogue
	var parent := Node3D.new()
	tree.root.add_child(parent)
	var tab := CatalogueTab.new()
	tab.setup(Spawner.new(), parent, func(): return Vector3(0, 1, -2))
	tab.set_mode("concrete")
	for id in ["tool:concrete_15", "tool:concrete_20", "tool:concrete_30", "tool:concrete_40", "tool:concrete_mould"]:
		tab.select_entry(id)
		T.truthy(tab._preview.has_model(), "%s preview builds" % id)
	parent.free()
	tab.free()
	for n in [mould, bucket, b2, brick, outside, m2, weight]:
		if is_instance_valid(n):
			n.free()
	ground.free()
	ObjectBudget.reset()
