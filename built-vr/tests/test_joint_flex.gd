extends RefCounted
## Joints that flex under load, creak and creep before they fail, and feel shocks.

func _make_conn(mgr: StructureManager, a: Grabbable, b: Grabbable, fasteners: Array) -> StructureManager.Conn:
	var c := StructureManager.Conn.new()
	c.id = 900
	c.a = a
	c.b = b
	c.fasteners = fasteners
	mgr.conns.append(c)
	return c

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Embedded.registry.clear()
	var mgr := StructureManager.new()
	tree.root.add_child(mgr)
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(80, 1, 80)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	ground.collision_layer = 5
	tree.root.add_child(ground)

	# ---------------- dynamic load from real acceleration
	T.near(StructureManager.dynamic_factor(0.0), 1.0, 1e-9, "at rest there is no extra load")
	T.near(StructureManager.dynamic_factor(9.81), 1.0 + StructureManager.ACCEL_LOAD, 1e-6, "one g of shock adds a quarter")
	T.near(StructureManager.dynamic_factor(1000.0), 1.0 + StructureManager.ACCEL_LOAD * StructureManager.MAX_ACCEL_G, 1e-6, "and it is capped")
	T.truthy(StructureManager.dynamic_factor(30.0) > StructureManager.dynamic_factor(10.0), "a harder yank loads more")

	var a := TimberFactory.build("c16", "4x2", 600.0)
	var b := TimberFactory.build("c16", "4x2", 600.0)
	for p in [a, b]:
		p.gravity_scale = 0.0
		tree.root.add_child(p)
	a.global_position = Vector3(0, 5, 0)
	b.global_position = Vector3(2, 5, 0)
	var nail := Embedded.new()
	nail.spec = FastenerSpec.get_spec("nail_75")
	nail.host = a
	var c := _make_conn(mgr, a, b, [nail])
	c.prev_va = a.linear_velocity
	c.prev_vb = b.linear_velocity
	a.linear_velocity = Vector3(0, 0, 0)
	mgr._track_accel(c, 0.0139)
	T.near(c.accel, 0.0, 1e-6, "nothing moving: no acceleration")
	a.linear_velocity = Vector3(3.0, 0, 0)
	mgr._track_accel(c, 0.0139)
	T.truthy(c.accel > 100.0, "a sudden 3 m/s jerk is a big acceleration (%f m/s2)" % c.accel)
	var peak := c.accel
	a.linear_velocity = Vector3(3.0, 0, 0)
	mgr._track_accel(c, 0.5)
	T.truthy(c.accel < peak and c.accel > 0.0, "the shock is remembered but fades (%f)" % c.accel)
	for i in 20:
		mgr._track_accel(c, 0.5)
	T.near(c.accel, 0.0, 1e-6, "and is gone after a few seconds")

	# ---------------- progressive failure
	c.strain = 0.0
	c.utilization = 0.5
	T.eq(mgr.advance_strain(c, 0.25), false, "comfortably loaded: fine")
	T.near(c.strain, 0.0, 1e-9, "and no strain")
	c.utilization = 0.85
	mgr.advance_strain(c, 1.0)
	T.truthy(c.strain > 0.1 and c.strain < 0.6, "at 85%% it creeps slowly (%f in a second)" % c.strain)
	var s85 := c.strain
	c.strain = 0.0
	c.utilization = 1.0
	var t_fail := 0.0
	while not mgr.advance_strain(c, 0.1) and t_fail < 10.0:
		t_fail += 0.1
	T.truthy(t_fail > 1.0 and t_fail < 3.0, "at 100%% it holds for a second or two before it lets go (%f s)" % t_fail)
	c.strain = 0.0
	c.utilization = 3.0
	var quick := 0.0
	while not mgr.advance_strain(c, 0.1) and quick < 10.0:
		quick += 0.1
	T.truthy(quick < 0.5, "a big overload fails almost at once (%f s)" % quick)
	c.strain = 0.9
	c.utilization = 0.3
	mgr.advance_strain(c, 2.0)
	T.truthy(c.strain < 0.7, "when the load comes off the strain recovers (%f)" % c.strain)
	T.truthy(s85 > 0.0, "(creep recorded)")

	# ---------------- creaks while straining
	c.strain = 0.0
	c.utilization = 0.95
	c.creak_cool = 0.0
	var played := Sfx.played
	mgr.advance_strain(c, 0.5)
	mgr.advance_strain(c, 0.5)
	T.truthy(Sfx.played > played, "a joint creaks as it strains")
	T.truthy(SoundBank.get_stream(&"creak") != null, "the creak sound exists")

	# ---------------- play: racking depends on the fasteners and the load
	var nails := Embedded.new()
	nails.spec = FastenerSpec.get_spec("nail_75")
	var screw := Embedded.new()
	screw.spec = FastenerSpec.get_spec("screw_5x60")
	var lag := Embedded.new()
	lag.spec = FastenerSpec.get_spec("lag_10x120")
	var bolt := Embedded.new()
	bolt.spec = FastenerSpec.get_spec("bolt_m10x120").duplicate()
	bolt.has_nut = true
	bolt.nut_turns = Bolts.TURNS_TO_TIGHT
	var cn := _make_conn(mgr, a, b, [nails])
	var cs := _make_conn(mgr, a, b, [screw])
	var cl := _make_conn(mgr, a, b, [lag])
	var cb := _make_conn(mgr, a, b, [bolt])
	T.truthy(mgr._give_per_load(cn) > mgr._give_per_load(cs) and mgr._give_per_load(cs) > mgr._give_per_load(cl) and mgr._give_per_load(cl) > mgr._give_per_load(cb), "nails give most, then screws, then lags, then tight bolts")
	bolt.nut_turns = 0.5
	T.truthy(mgr._give_per_load(cb) > mgr._give_per_load(cl), "a loose bolt gives a lot")
	for cc in [cn, cs, cl, cb]:
		mgr.conns.erase(cc)

	# a real joint's limits open as load and strain build
	var rigid_a := TimberFactory.build("c16", "4x2", 600.0)
	var rigid_b := TimberFactory.build("c16", "4x2", 600.0)
	for p in [rigid_a, rigid_b]:
		tree.root.add_child(p)
		p.freeze = true
	rigid_a.global_position = Vector3(10, 0.05, 0)
	rigid_b.global_position = Vector3(10, 0.05, 0.1)
	mgr.conns.erase(c)
	var n1 := Embedded.create(FastenerSpec.get_spec("nail_75"), rigid_a, Vector3(0.0235, 0.0, 0.2), Vector3(-1, 0, 0))
	n1.depth_mm = 75.0
	n1.other = rigid_b
	var n2 := Embedded.create(FastenerSpec.get_spec("nail_75"), rigid_a, Vector3(0.0235, 0.0, -0.2), Vector3(-1, 0, 0))
	n2.depth_mm = 75.0
	n2.other = rigid_b
	var jc := _make_conn(mgr, rigid_a, rigid_b, [n1, n2])
	mgr._rebuild_joint(jc)
	T.truthy(is_instance_valid(jc.joint), "a joint was built")
	jc.utilization = 0.0
	jc.strain = 0.0
	mgr._apply_play(jc)
	T.near(jc.give_deg, 0.0, 1e-6, "an unloaded joint has no play")
	jc.utilization = 0.9
	mgr._apply_play(jc)
	T.truthy(jc.give_deg > 1.0 and jc.give_deg < 2.0, "a nailed joint at 90%% racks about a degree and a half (%f)" % jc.give_deg)
	var give_loaded := jc.give_deg
	jc.strain = 0.8
	mgr._apply_play(jc)
	T.truthy(jc.give_deg > give_loaded + 2.0, "and a lot more as it creeps (%f deg)" % jc.give_deg)
	T.truthy(jc.give_m > 0.003, "and a gap opens (%f mm)" % (jc.give_m * 1000.0))
	var lim: float = jc.joint.get_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT)
	T.near(lim, deg_to_rad(jc.give_deg), 1e-4, "the physics joint's limit follows the play")
	mgr.conns.erase(jc)
	for r in Embedded.registry.duplicate():
		r.destroy()
	for p in [a, b, rigid_a, rigid_b]:
		p.free()
	ground.free()
	mgr.free()
