extends RefCounted
## Nails, screws, joints and failure, driven by calling the tools' strike/twist/claw functions directly.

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

func _nail(tree: SceneTree, spec_id: String, tip: Vector3, dir: Vector3) -> FastenerItem:
	var n := FastenerItem.build(spec_id)
	tree.root.add_child(n)
	n.freeze = true
	n.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT), tip - dir * n.length_m() * 0.5)
	return n

func _hammer(tree: SceneTree) -> Hammer:
	var h := Hammer.new()
	h.freeze = true
	tree.root.add_child(h)
	return h

# Drives until `depth_mm` or `max_blows`; returns the record.
func _drive(h: Hammer, rec: Embedded, dir: Vector3, depth_mm: float, max_blows: int) -> int:
	var blows := 0
	while rec.depth_mm < depth_mm and blows < max_blows:
		h.strike_at(rec.head_world(), dir * 5.0)
		blows += 1
	return blows

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Embedded.registry.clear()
	var mgr := StructureManager.new()
	tree.root.add_child(mgr)
	var ground := _ground(tree)

	# ---------------- hammering a nail through board B into board A
	var a := TimberFactory.build("c16", "4x2", 600.0)
	a.position = Vector3(0, 0.05, 0)
	a.freeze = true
	tree.root.add_child(a)
	var b := TimberFactory.build("c16", "4x2", 600.0)
	b.rotation = Vector3(0, 0, PI * 0.5)   # lie it flat: its 47 mm side is vertical
	b.position = Vector3(0, 0.1235, 0)
	tree.root.add_child(b)
	var hammer := _hammer(tree)
	var down := Vector3.DOWN

	T.eq(hammer.strike_at(Vector3(0, 1, 0), down * 5.0)["hit"], false, "hammering empty air hits nothing")
	var n1 := _nail(tree, "nail_75", Vector3(0, 0.148, -0.1), down)
	var soft := hammer.strike_at(n1.head_world(), down * 0.3)
	T.eq(soft["hit"], false, "a feather-light tap on a loose nail does nothing")
	T.truthy(is_instance_valid(n1), "the loose nail is still a loose nail")
	var first := hammer.strike_at(n1.head_world(), down * 5.0)
	T.eq(first["hit"], true, "a proper blow drives the nail")
	T.truthy(first["advance_mm"] > 8.0 and first["advance_mm"] < 12.0, "one blow drives about 10 mm, got %f" % first["advance_mm"])
	T.eq(Embedded.registry.size(), 1, "the nail is now embedded")
	var rec: Embedded = Embedded.registry[0]
	T.eq(rec.host, b, "it went into the top board")
	T.eq(mgr.connection_count(), 0, "not through yet, so no joint")
	T.eq(int(b.get_meta("fastener_count", 0)), 1, "the board knows it has a fastener in it")
	T.eq(Cutter.cut(b, Vector3(1, 0, 0), b.global_position).size(), 0, "a board with a nail in it cannot be sawn")
	var blows := _drive(hammer, rec, down, 60.0, 30)
	T.truthy(blows >= 4 and blows <= 9, "a nail goes through 47 mm in a handful of blows, took %d" % blows)
	T.eq(mgr.connection_count(), 1, "the nail reached the second board: a joint exists")
	var conn := mgr.conn_between(a, b)
	T.truthy(conn != null, "the joint is between the two boards")
	T.eq(mgr.joint_kind(conn), "hinge", "one nail is a hinge, not a rigid joint")
	T.truthy(conn.capacity_n > 50.0, "the joint has some strength, got %f N" % conn.capacity_n)
	var tilt_nail := _nail(tree, "nail_75", Vector3(0, 0.148, 0.1), down)
	var crooked := hammer.strike_at(tilt_nail.head_world(), Vector3(2.9, -4.1, 0.0))   # about 35 degrees off the nail
	T.eq(crooked["hit"], true, "a crooked blow still hits")
	T.truthy(crooked["bend_deg"] > 5.0, "and bends the nail, got %f" % crooked["bend_deg"])
	var rec2: Embedded = Embedded.registry[1]
	rec2.bent_deg = 0.0   # (use it straight for the joint test)
	_drive(hammer, rec2, down, 70.0, 30)
	T.eq(mgr.connection_count(), 1, "two nails between the same two boards share one joint")
	T.eq(mgr.joint_kind(conn), "rigid", "two nails 60 mm apart make it rigid")
	T.truthy(conn.capacity_n > 300.0, "two nails hold more than one, got %f N" % conn.capacity_n)

	# the rigid joint really holds the board: shove it sideways
	b.linear_velocity = Vector3(2.0, 0, 0)
	for i in 36:
		await tree.physics_frame
	T.truthy(absf(b.position.x) < 0.06, "a nailed board does not slide away, x=%f" % b.position.x)

	# ---------------- pulling nails with the claw
	var claw := rec.head_world() + Vector3(0, 0.002, 0)
	var steps := 0
	while is_instance_valid(rec.host) and Embedded.registry.has(rec) and steps < 60:
		hammer.claw_step(true, claw)
		claw += Vector3.UP * 0.004
		steps += 1
	T.truthy(not Embedded.registry.has(rec), "the claw pulled the first nail right out, %d steps" % steps)
	T.eq(mgr.joint_kind(conn), "hinge", "with one nail left it is a hinge again")
	claw = rec2.head_world() + Vector3(0, 0.002, 0)
	hammer.claw_step(false, claw)
	steps = 0
	while Embedded.registry.has(rec2) and steps < 60:
		hammer.claw_step(true, claw)
		claw += Vector3.UP * 0.004
		steps += 1
	T.eq(Embedded.registry.size(), 0, "both nails are out")
	T.eq(mgr.connection_count(), 0, "no nails, no joint")
	T.eq(int(b.get_meta("fastener_count", 0)), 0, "the board is clean again and can be sawn")
	var pulled := tree.get_nodes_in_group("fasteners_loose")
	T.truthy(pulled.size() >= 2, "the pulled nails are loose items you can pick up again")
	for n in pulled:
		n.free()
	hammer.free()
	b.free()
	a.free()
	for n in [n1, tilt_nail]:
		if is_instance_valid(n):
			n.free()

	# ---------------- screws: magnet bit, twisting in, backing out
	var plank := TimberFactory.build("c16", "4x2", 600.0)
	plank.rotation = Vector3(0, 0, PI * 0.5)
	plank.position = Vector3(0, 0.0235, 0)
	plank.freeze = true
	tree.root.add_child(plank)
	var sd := Screwdriver.new()
	sd.freeze = true
	tree.root.add_child(sd)
	sd.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), Vector3(0.3, 0.3, 0))
	var screw := _nail(tree, "screw_4x40", Vector3(0.3, 0.0, 0), Vector3.DOWN)
	screw.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), sd.tip_world() - Vector3(0, screw.length_m() * 0.5, 0))
	T.eq(sd.pickup(screw), true, "touching a screw head with the bit picks it up (magnetic bit)")
	T.eq(sd.held_spec_id(), "screw_4x40", "the bit is holding a 4 x 40 screw")
	sd.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), Vector3(0, 0.047 + sd.tip_offset() + 0.03 + 0.04, 0))
	var none := sd.twist_step(TAU, sd.screw_tip_world(), Vector3.DOWN)
	T.eq(none["hit"], false, "twisting in mid air drives nothing")
	sd.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), Vector3(0, 0.047 + sd.tip_offset() + 0.04 + 0.0005, 0))
	var wrong := sd.twist_step(TAU, sd.screw_tip_world(), Vector3(0.8, -0.6, 0))
	T.eq(wrong["hit"], false, "a driver 53 degrees off the screw cams out")
	var started := sd.twist_step(TAU, sd.screw_tip_world(), Vector3.DOWN)
	T.eq(started["hit"], true, "a clockwise turn starts the screw")
	T.eq(Embedded.registry.size(), 1, "the screw is embedded")
	var srec: Embedded = Embedded.registry[0]
	T.near(srec.depth_mm, 1.75, 0.01, "one turn drives one pitch")
	for i in 9:
		sd.twist_step(TAU, srec.head_world(), Vector3.DOWN)
	T.near(srec.depth_mm, 17.5, 0.05, "ten turns, 17.5 mm")
	for i in 20:
		sd.twist_step(-TAU, srec.head_world(), Vector3.DOWN)
		if not Embedded.registry.has(srec):
			break
	T.truthy(not Embedded.registry.has(srec), "backing it out takes it out of the wood")
	T.eq(sd.held_spec_id(), "screw_4x40", "and it goes back on the magnetic bit")
	# the screwdriver is powered: holding the trigger spins the screw in (no wrist twisting needed)
	var held := sd.held_spec_id() == "screw_4x40"
	T.eq(held, true, "screw is back on the bit for the powered test")
	sd.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), Vector3(0, 0.047 + sd.tip_offset() + 0.04 + 0.0005, 0))
	T.eq(sd.spin_step(0.0, false, 0.5)["hit"], false, "trigger not pulled: nothing spins")
	var spun := sd.spin_step(1.0, false, 0.5)
	T.eq(spun["hit"], true, "full trigger spins the screw in")
	var prec: Embedded = Embedded.registry[Embedded.registry.size() - 1]
	T.near(prec.depth_mm, Screwdriver.SPIN_RPS * 0.5 * 1.75, 0.01, "half a second at full trigger drives %f turns" % (Screwdriver.SPIN_RPS * 0.5))
	var half := prec.depth_mm
	sd.spin_step(0.5, false, 0.5)
	T.near(prec.depth_mm - half, Screwdriver.SPIN_RPS * 0.25 * 1.75, 0.01, "half trigger spins at half speed")
	var spin_steps := 0
	var driver_basis := Basis.looking_at(Vector3.DOWN, Vector3.RIGHT)
	while prec.depth_mm < 40.0 and spin_steps < 100:
		# a hand presses the driver down after the screw as it goes in
		sd.global_transform = Transform3D(driver_basis, prec.head_world() + Vector3.UP * sd.tip_offset())
		sd.spin_step(1.0, false, 0.25)
		spin_steps += 1
	T.near(prec.depth_mm, 40.0, 0.01, "it stops with the head flush, it does not drive on")
	T.eq(sd.spin_step(1.0, false, 0.25)["hit"], false, "a flush screw does not spin further (clutch)")
	T.truthy(prec.spin > 5.0, "the screw visibly turned as it went in (%f rad)" % prec.spin)
	sd.global_transform = Transform3D(driver_basis, prec.head_world() + Vector3.UP * sd.tip_offset())
	sd.spin_step(1.0, true, 0.5)
	T.truthy(prec.depth_mm < 40.0 - 2.0, "reverse backs the screw out, depth %f" % prec.depth_mm)
	spin_steps = 0
	while Embedded.registry.has(prec) and spin_steps < 100:
		sd.global_transform = Transform3D(driver_basis, prec.head_world() + Vector3.UP * sd.tip_offset())
		sd.spin_step(1.0, true, 0.25)
		spin_steps += 1
	T.eq(sd.held_spec_id(), "screw_4x40", "backed all the way out it is back on the bit")
	sd.free()
	plank.free()

	# ---------------- overload: a shelf on two shallow nails, then a heavy weight
	var post := TimberFactory.build("c16", "4x2", 1000.0)
	post.rotation = Vector3(PI * 0.5, 0, 0)
	post.position = Vector3(0, 0.5, 0)
	post.freeze = true
	tree.root.add_child(post)
	var shelf := TimberFactory.sheet("plywood", 12.0, Vector2(300, 300))
	shelf.position = Vector3(0.0235 + 0.15, 0.6, 0)
	tree.root.add_child(shelf)
	var h2 := _hammer(tree)
	var along := Vector3.RIGHT
	var failures := [0]
	mgr.joint_failed.connect(func(_id): failures[0] += 1)
	for z in [-0.03, 0.03]:
		var nl := _nail(tree, "nail_50", Vector3(-0.0245, 0.6, z), along)
		h2.strike_at(nl.head_world(), along * 5.0)
		var r: Embedded = Embedded.registry[Embedded.registry.size() - 1]
		_drive(h2, r, along, 50.0, 30)
	T.eq(mgr.connection_count(), 1, "the shelf is nailed to the post")
	var sc := mgr.conn_between(post, shelf)
	T.eq(mgr.joint_kind(sc), "rigid", "two nails 120 mm apart: rigid")
	var capacity := sc.capacity_n
	T.truthy(capacity > 100.0 and capacity < 400.0, "two shallow 50 mm nails (3 mm into the shelf) hold little, got %f N" % capacity)
	Settings.set_value("inspection", true)
	var w10 := TestWeight.new()
	w10.setup(10)
	tree.root.add_child(w10)
	w10.position = Vector3(0.18, 0.606 + w10.half_size(), 0)
	for i in 160:
		await tree.physics_frame
	T.eq(mgr.connection_count(), 1, "a 10 kg weight is fine, load %f of %f N" % [sc.load_n, sc.capacity_n])
	T.truthy(sc.load_n > 90.0 and sc.load_n < 130.0, "the joint is carrying about 10 kg + the shelf, load %f N" % sc.load_n)
	T.truthy(is_instance_valid(sc.marker), "stress view puts a marker on the joint")
	T.truthy((sc.marker.get_node("Text") as Label3D).text.begins_with("rigid"), "the marker says what kind of joint it is")
	w10.free()
	var w50 := TestWeight.new()
	w50.setup(50)
	tree.root.add_child(w50)
	w50.position = Vector3(0.18, 0.606 + w50.half_size(), 0)
	for i in 220:
		await tree.physics_frame
		if mgr.connection_count() == 0:
			break
	T.eq(mgr.connection_count(), 0, "a 50 kg weight overloads two shallow nails: the joint fails")
	T.eq(failures[0], 1, "joint_failed was announced")
	Settings.set_value("inspection", false)
	for i in 90:
		await tree.physics_frame
	T.truthy(shelf.global_position.y < 0.45, "the shelf and weight come down, shelf y=%f" % shelf.global_position.y)

	# a weight dropped on bare ground reports its support (checks the contact direction convention)
	var wg := TestWeight.new()
	wg.setup(10)
	wg.contact_monitor = true
	wg.max_contacts_reported = 4
	tree.root.add_child(wg)
	wg.position = Vector3(2.0, 0.5, 2.0)
	for i in 90:
		await tree.physics_frame
	T.truthy(wg.support_bodies.has(ground), "a resting body lists the ground as its support")

	for n in [wg, w50, h2, shelf, post]:
		if is_instance_valid(n):
			n.free()
	for n in tree.get_nodes_in_group("fasteners_loose"):
		n.free()
	mgr.free()
	ground.free()
	Embedded.registry.clear()
	ObjectBudget.reset()
