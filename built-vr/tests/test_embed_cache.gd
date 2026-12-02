extends RefCounted
## Judging a joint walks along each nail through the wood; the answer is kept until the nail is driven further or the
## second piece changes, so the joint check stays cheap (it used to cost 18 ms for 56 joints, a stutter every quarter second).

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var prev := StructureManager.instance
	var mgr := StructureManager.new()
	tree.root.add_child(mgr)
	var a := TimberFactory.build("c16", "4x2", 600.0)
	var b := TimberFactory.build("c16", "4x2", 600.0)
	for p in [a, b]:
		p.gravity_scale = 0.0
		tree.root.add_child(p)
	a.global_position = Vector3(5000, 5, 0)
	b.global_position = Vector3(5000.04, 5, 0)
	var n := Embedded.create(FastenerSpec.get_spec("nail_75"), a, Vector3(0, 0, 0), Vector3(1, 0, 0))
	n.depth_mm = 70.0
	n.other = b
	var first := mgr.embed_mm(n)
	T.truthy(first > 0.0, "a nail through one board into the next has length in it (%f mm)" % first)
	T.eq(n.embed_key != "", true, "and the answer is kept")
	var cached := mgr.embed_mm(n)
	T.eq(cached, first, "asking again gives the same answer")
	n.depth_mm = 40.0
	var shallower := mgr.embed_mm(n)
	T.truthy(shallower < first, "driven less far, the answer follows (%f then %f mm)" % [first, shallower])
	n.other = null
	var none := mgr.embed_mm(n)
	T.truthy(none <= shallower, "with no second piece it falls back (%f mm)" % none)
	var t0 := Time.get_ticks_usec()
	for i in 200:
		mgr.embed_mm(n)
	T.truthy(float(Time.get_ticks_usec() - t0) / 1000.0 < 5.0, "200 repeat questions cost next to nothing")
	for r in Embedded.registry.duplicate():
		r.destroy()
	for p in [a, b]:
		p.free()
	mgr.free()
	StructureManager.instance = prev
