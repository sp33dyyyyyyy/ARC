extends RefCounted
## More screws and long hex-head lag screws: data, drivers, pilot holes, joining thick timber.

var _tree: SceneTree

func _flat(at: Vector3, len_mm: float) -> Grabbable:      # a 4x2 lying with its wide face up: 47 mm thick
	var b := TimberFactory.build("c16", "4x2", len_mm)
	b.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), at)
	b.freeze = true
	_tree.root.add_child(b)
	return b

func _aim(tool: Node3D, local: Vector3, world: Vector3, dir: Vector3) -> void:
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var b := Basis.looking_at(dir, up)
	tool.global_transform = Transform3D(b, world - b * local)

func _item(id: String, tip_at: Vector3) -> FastenerItem:
	var it := FastenerItem.build(id)
	_tree.root.add_child(it)
	it.freeze = true
	it.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), tip_at + Vector3.DOWN * it.length_m() * 0.5)
	return it

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Embedded.registry.clear()
	Settings.set_value("battery_infinite", true)
	var mgr := StructureManager.new()
	_tree.root.add_child(mgr)
	var tw: float = (ItemDB.timber_actual_mm("c16", "4x2") / 1000.0).x

	# ---------------- the catalogue
	var ids := FastenerSpec.all_ids()
	for want in ["screw_3x25", "screw_45x50", "screw_5x80", "screw_6x120", "lag_8x80", "lag_10x120", "lag_10x200", "lag_12x200", "lag_12x300"]:
		T.truthy(ids.has(want), "%s is in the fastener catalogue" % want)
	var longest := 0.0
	for id in ids:
		var spec := FastenerSpec.get_spec(id)
		longest = maxf(longest, float(spec["length_mm"]))
		var m := FastenerModel.build(spec)
		T.truthy(m.get_child_count() >= 2, "%s builds a visual" % id)
		m.free()
		T.truthy(ItemDB.catalogue_entry("fastener:" + id).size() > 0, "%s has a catalogue entry on the Fasteners page" % id)
	T.near(longest, 300.0, 0.01, "the longest lag screw is 300 mm")
	var lag := FastenerSpec.get_spec("lag_10x120")
	T.eq(lag["head_style"], "hex", "lag screws have hex heads")
	T.truthy(float(lag["shear_n"]) > float(FastenerSpec.get_spec("screw_5x60")["shear_n"]) * 2.0, "a 10 mm lag is far stronger across the grain than a decking screw")
	T.truthy(float(FastenerSpec.get_spec("lag_12x300")["withdrawal_n"]) > float(FastenerSpec.get_spec("lag_12x200")["withdrawal_n"]), "a longer lag pulls out harder")
	var hexmodel := FastenerModel.build(lag)
	var hex_head := false
	for mi in hexmodel.find_children("*", "MeshInstance3D", false, false):
		var cm := (mi as MeshInstance3D).mesh as CylinderMesh
		if cm != null and cm.radial_segments == 6:
			hex_head = true
	T.truthy(hex_head, "the lag screw head is a six-sided cylinder")
	hexmodel.free()
	T.truthy(ItemDB.catalogue_entry("tool:bit_hex").size() > 0 and ItemDB.catalogue_entry("tool:bit_twist_10").size() > 0, "the hex socket and 10 mm drill bit are in the catalogue")
	T.truthy(BitItem.build("bit_hex") != null, "the hex socket bit builds")

	# ---------------- a hand screwdriver cannot turn a lag screw
	var sd := Screwdriver.new()
	sd.freeze = true
	_tree.root.add_child(sd)
	_aim(sd, sd._tip_local(), Vector3(0, 2, 0), Vector3.DOWN)
	var lag_item := _item("lag_10x120", sd.tip_world() + Vector3.DOWN * 0.001)
	lag_item.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), sd.tip_world() - Vector3(0, lag_item.length_m() * 0.5, 0))
	T.eq(sd.pickup(lag_item), false, "the hand screwdriver will not pick up a lag screw")
	T.truthy(sd.last_status.contains("impact driver"), "and says to use the impact driver, got '%s'" % sd.last_status)
	lag_item.free()
	var small := _item("screw_3x25", Vector3(0, 2, 0))
	small.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), sd.tip_world() - Vector3(0, small.length_m() * 0.5, 0))
	T.eq(sd.pickup(small), true, "but it still picks up an ordinary screw")
	sd.free()

	# ---------------- impact driver: pilot hole, then a 120 mm lag joins two 4x2s
	var lower := _flat(Vector3(20, tw * 0.5, 0), 800.0)
	var upper := _flat(Vector3(20, tw * 1.5 + 0.0005, 0), 800.0)
	var imp: ImpactDriver = ToolFactory.build("impact_driver")
	imp.freeze = true
	_tree.root.add_child(imp)
	_aim(imp, ImpactDriver.TIP, Vector3(20, 2.0, 0), Vector3.DOWN)
	var lag_a := _item("lag_10x120", imp.tip_world())
	lag_a.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), imp.tip_world() - Vector3(0, lag_a.length_m() * 0.5, 0))
	T.eq(imp.pickup(lag_a), true, "the impact driver picks up a lag screw")
	var top_y := tw * 2.0 + 0.0005
	var entry_pt := Vector3(20, top_y, 0.0)
	# pilot hole drilled in both boards (hole 6 mm = 60% of the 10 mm lag)
	var down_local_u := (upper.global_basis.transposed() * Vector3.DOWN).normalized()
	var hole_u := Holes.create(upper, upper.to_local(entry_pt), down_local_u, 6.0)
	hole_u["depth_mm"] = 47.0
	_aim(imp, ImpactDriver.TIP, entry_pt + Vector3.UP * (0.12 + 0.0005), Vector3.DOWN)
	var turns := 0
	var rec: Embedded = null
	while turns < 400:
		var r := imp.spin_step(1.0, false, 0.1)
		turns += 1
		if r.get("record") != null:
			rec = r["record"]
			_aim(imp, ImpactDriver.TIP, rec.head_world() + Vector3.UP * 0.0005, Vector3.DOWN)
		if rec != null and rec.depth_mm >= 119.0:
			break
	T.truthy(rec != null, "the lag screw started in the wood")
	T.near(rec.quality, 1.0, 1e-6, "a pilot hole of 60% of its thickness gives it full hold")
	T.near(rec.depth_mm, 120.0, 0.5, "it is driven all the way home, depth %f" % rec.depth_mm)
	T.truthy(mgr.conn_between(upper, lower) != null, "it joins the two boards")
	var conn = mgr.conn_between(upper, lower)
	var cap_lag: float = conn.capacity_n
	T.truthy(cap_lag > 1000.0, "one lag screw holds well over 1 kN, got %f N" % cap_lag)

	# backing the lag out of the lower board un-joins them; driving it home joins them again
	var home := rec.depth_mm
	rec.depth_mm = 40.0
	mgr.update_fastener(rec)
	T.truthy(mgr.conn_between(upper, lower) == null, "backed out so the tip is back in the first board: no longer joined")
	rec.depth_mm = home
	mgr.update_fastener(rec)
	T.truthy(mgr.conn_between(upper, lower) != null, "driven home again: joined again")

	# without a pilot hole the same lag holds much less
	var lower2 := _flat(Vector3(24, tw * 0.5, 0), 800.0)
	var upper2 := _flat(Vector3(24, tw * 1.5 + 0.0005, 0), 800.0)
	var raw := Embedded.create(lag, upper2, upper2.to_local(Vector3(24, top_y, 0.0)), (upper2.global_basis.transposed() * Vector3.DOWN).normalized())
	T.truthy(raw.quality < 0.7, "a lag screw with no pilot hole has poor hold, quality %f" % raw.quality)
	raw.node.free()
	Embedded.registry.erase(raw)
	T.eq(Embedded.create(FastenerSpec.get_spec("lag_12x200"), upper2, upper2.to_local(Vector3(24.045, top_y, 0.0)), (upper2.global_basis.transposed() * Vector3.DOWN).normalized()).split, true, "a 12 mm lag 5 mm from the edge of a 4x2 splits it")
	imp.free()

	# ---------------- the drill needs the hex socket bit for lags
	var dd: PowerDrill = ToolFactory.build("power_drill")
	dd.freeze = true
	_tree.root.add_child(dd)
	var ph := BitItem.build("bit_ph2")
	_tree.root.add_child(ph)
	ph.global_transform = Transform3D(Basis.IDENTITY, dd.chuck_world() + Vector3(0, 0, -0.0275))
	T.eq(dd.load_bit(ph), true, "PH2 bit loads")
	_aim(dd, dd._tip_local(), Vector3(30, 2, 0), Vector3.DOWN)
	var lag_b := _item("lag_8x80", dd.tip_world())
	lag_b.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), dd.tip_world() - Vector3(0, lag_b.length_m() * 0.5, 0))
	T.eq(dd.pickup(lag_b), false, "a drill with the Phillips bit cannot pick up a lag screw")
	T.truthy(dd.last_status.contains("hex"), "and says it needs the hex socket bit, got '%s'" % dd.last_status)
	var eject := dd.eject_bit(_tree.root)
	T.truthy(eject != null, "the bit comes out")
	eject.free()
	var hx := BitItem.build("bit_hex")
	_tree.root.add_child(hx)
	hx.global_transform = Transform3D(dd.global_basis, dd.chuck_world() + dd.global_basis * Vector3(0, 0, -0.03))
	T.eq(dd.load_bit(hx), true, "the hex socket bit loads")
	_aim(dd, dd._tip_local(), Vector3(30, 2, 0), Vector3.DOWN)
	lag_b.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), dd.tip_world() - Vector3(0, lag_b.length_m() * 0.5, 0))
	T.eq(dd.pickup(lag_b), true, "with the hex socket bit the drill picks up a lag screw")
	dd.free()
	for n in _tree.get_nodes_in_group("fasteners_loose"):
		n.free()
	Embedded.registry.clear()
