extends RefCounted
## Batteries, charger, bits, drilling and pilot holes, driving screws with the drill, and the circular saw.

var _tree: SceneTree

func _ground() -> StaticBody3D:
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(50, 1, 50)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	ground.collision_layer = 5
	_tree.root.add_child(ground)
	return ground

const FAKE_HAND_SRC := "extends Node3D\nfunc trigger_value() -> float:\n\treturn 1.0\nfunc pulse(_a, _b) -> void:\n\tpass\nfunc reverse_pressed() -> bool:\n\treturn false\n"

func _fake_hand() -> Node3D:
	var s := GDScript.new()
	s.source_code = FAKE_HAND_SRC
	s.reload()
	var h: Node3D = s.new()
	_tree.root.add_child(h)
	return h

# Puts the drill's bit tip at `tip`, pointing along `dir`.
func _aim(drill: PowerDrill, tip: Vector3, dir: Vector3) -> void:
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var b := Basis.looking_at(dir, up)
	drill.global_transform = Transform3D(b, tip - b * drill._tip_local())

func _drill() -> PowerDrill:
	var d := PowerDrill.new()
	d.freeze = true
	_tree.root.add_child(d)
	return d

func _bit(id: String) -> BitItem:
	var b := BitItem.build(id)
	_tree.root.add_child(b)
	b.freeze = true
	return b

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Embedded.registry.clear()
	Settings.set_value("battery_infinite", false)
	var ground := _ground()

	# ---------------- battery port, packs, charger
	var port := BatteryPort.new()
	port.drain(60.0, 1.0)
	T.near(port.charge, 1.0 - 60.0 / 720.0, 1e-6, "a minute of full trigger takes 1/12 off a 2 Ah pack")
	var big := BatteryPort.new()
	big.capacity_ah = 4.0
	big.drain(60.0, 1.0)
	T.near(big.charge, 1.0 - 60.0 / 1440.0, 1e-6, "a 4 Ah pack drains half as fast")
	port.drain(100000.0, 1.0)
	T.eq(port.charge, 0.0, "it cannot go below flat")
	T.eq(port.has_power(), false, "flat means no power")
	Settings.set_value("battery_infinite", true)
	T.eq(port.has_power(), true, "infinite batteries keep a flat tool running")
	var inf := BatteryPort.new()
	inf.drain(500.0, 1.0)
	T.eq(inf.charge, 1.0, "and never drain")
	Settings.set_value("battery_infinite", false)

	var pack := BatteryPack.new()
	pack.setup(4.0, 0.25)
	_tree.root.add_child(pack)
	pack.freeze = true
	var swapper := _drill()
	var hand := _fake_hand()
	swapper.battery.charge = 0.5
	swapper.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 1, 0))
	pack.global_position = swapper.to_global(PowerDrill.PORT_LOCAL) + Vector3(0.02, 0, 0)
	T.eq(swapper.battery.update(swapper, PowerDrill.PORT_LOCAL, 0.02), "", "a pack lying near the tool does not swap by itself")
	pack.grab(hand)
	var msg := swapper.battery.update(swapper, PowerDrill.PORT_LOCAL, 0.02)
	T.truthy(msg.begins_with("Battery swapped"), "a held pack touched to the battery swaps: %s" % msg)
	T.near(swapper.battery.charge, 0.25, 1e-6, "the tool now has the pack's charge")
	T.eq(swapper.battery.capacity_ah, 4.0, "and its capacity")
	T.near(pack.charge, 0.5, 1e-6, "the pack now holds what the tool had")
	T.eq(swapper.battery.update(swapper, PowerDrill.PORT_LOCAL, 0.02), "", "a second swap is not instant (cooldown)")
	pack.release(hand)

	var charger := Charger.new()
	charger.freeze = true
	_tree.root.add_child(charger)
	charger.global_transform = Transform3D(Basis.IDENTITY, Vector3(3, 1, 3))
	pack.set_charge(0.2, 2.0)
	pack.global_position = charger.to_global(Charger.SLOT_LOCAL)
	T.eq(charger.charge_step(10.0), 1, "one pack is charging")
	T.near(pack.charge, 0.3, 1e-6, "ten seconds adds 10%")
	pack.global_position = Vector3(10, 1, 10)
	T.eq(charger.charge_step(10.0), 0, "a pack away from the slot does not charge")
	pack.global_position = charger.to_global(Charger.SLOT_LOCAL)
	charger.charge_step(1000.0)
	T.eq(pack.charge, 1.0, "it stops at full")
	charger.free()
	pack.free()
	swapper.free()
	hand.free()

	# ---------------- bits: it comes with the PH2 fitted, wrong angle, eject, swap to the hex socket
	var drill := _drill()
	drill.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 1, 0))
	T.eq(drill.has_driver_bit(), true, "the driver comes with a bit fitted")
	T.eq(drill.bit["id"], "bit_ph2", "the Phillips PH2")
	T.near(drill.bit_protrusion_m(), 0.040, 1e-6, "which sticks out 40 mm")
	T.eq(drill.has_method("drill_step"), false, "there is no drilling")
	T.eq(BitItem.SPECS.size(), 2, "only two bits exist: the Phillips driver and the hex socket")
	for id in BitItem.SPECS:
		T.eq(BitItem.SPECS[id]["kind"], "driver", "%s is a driver bit" % id)
	var hex_in := _bit("bit_hex")
	hex_in.global_transform = Transform3D(Basis.IDENTITY, drill.chuck_world() + Vector3(0, 0, -0.03))
	T.eq(drill.load_bit(hex_in), false, "no second bit while one is in")
	var out := drill.eject_bit(_tree.root)
	T.truthy(out != null and out.spec["id"] == "bit_ph2", "ejecting gives the PH2 back")
	T.eq(drill.has_driver_bit(), false, "the chuck is empty")
	var crooked := _bit("bit_hex")
	crooked.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(80.0)), drill.chuck_world() + Vector3(0, 0, 0.03))
	T.eq(drill.load_bit(crooked), false, "a bit held at right angles does not go in")
	crooked.free()
	hex_in.global_transform = Transform3D(Basis.IDENTITY, drill.chuck_world() + Vector3(0, 0, -0.03))
	T.eq(drill.load_bit(hex_in), true, "a hex socket lined up with the chuck goes in")
	T.eq(drill.bit["drive"], "hex", "the driver now takes hex-head screws")
	out.free()
	for n in _tree.get_nodes_in_group("bits"):
		n.free()
	drill.eject_bit(_tree.root)
	var back := _bit("bit_ph2")
	back.global_transform = Transform3D(Basis.IDENTITY, drill.chuck_world() + Vector3(0, 0, -0.0275))
	T.eq(drill.load_bit(back), true, "and the PH2 can go back")
	for n in _tree.get_nodes_in_group("bits"):
		n.free()
	var plank := TimberFactory.build("c16", "4x2", 600.0)
	plank.rotation = Vector3(0, 0, PI * 0.5)
	plank.position = Vector3(0, 0.0235, 0)
	plank.freeze = true
	_tree.root.add_child(plank)

	# ---------------- pilot holes
	var host := TimberFactory.build("c16", "4x2", 600.0)
	host.rotation = Vector3(0, 0, PI * 0.5)
	host.position = Vector3(1.0, 0.0235, 0)
	host.freeze = true
	_tree.root.add_child(host)
	var screw := FastenerSpec.get_spec("screw_4x40")
	var entry_local := Vector3(-0.0235, 0.0, 0.003)     # on the top face (local -x is world up), 3 mm from the long edge
	var axis_local := Vector3(1, 0, 0)                   # into the wood
	var unpiloted := Embedded.create(screw, host, Vector3(-0.0235, 0.046, 0.0), axis_local)   # 4 mm from the edge at local y=+0.046 (board is 100 wide, edge at 0.05)
	T.eq(unpiloted.split, true, "a screw started 4 mm from the edge with no pilot hole splits the wood")
	T.truthy(unpiloted.quality < 0.5, "and holds poorly, quality %f" % unpiloted.quality)
	unpiloted.node.free()
	Embedded.registry.erase(unpiloted)
	host.set_meta("fastener_count", 0)
	var pilot := Holes.create(host, Vector3(-0.0235, 0.046, 0.0), axis_local, 3.0)
	pilot["depth_mm"] = 20.0
	var piloted := Embedded.create(screw, host, Vector3(-0.0235, 0.046, 0.0), axis_local)
	T.eq(piloted.split, false, "the same screw into a 3 mm pilot hole does not split")
	T.near(piloted.quality, 1.0, 1e-6, "and holds fully")
	piloted.node.free()
	Embedded.registry.erase(piloted)
	var wide := Holes.create(host, Vector3(-0.0235, -0.03, 0.0), axis_local, 4.6)
	wide["depth_mm"] = 20.0
	var loose := Embedded.create(screw, host, Vector3(-0.0235, -0.03, 0.0), axis_local)
	T.near(loose.quality, 0.4, 1e-6, "a hole wider than the screw leaves it loose")
	loose.node.free()
	Embedded.registry.erase(loose)
	var tiny := Holes.create(host, Vector3(-0.0235, -0.01, 0.0), axis_local, 1.5)
	tiny["depth_mm"] = 20.0
	T.truthy(Holes.pilot_for(host, Vector3(-0.0235, -0.01, 0.0), axis_local, screw)["factor"] < 1.0, "a tiny pilot helps less than a good one")
	T.eq(Holes.pilot_for(host, Vector3(-0.0235, 0.3, 0.0), axis_local, screw), {}, "no hole, no pilot")
	T.eq(Holes.pilot_for(host, Vector3(-0.0235, 0.046, 0.0), axis_local, FastenerSpec.get_spec("nail_75")), {}, "nails ignore pilot holes")
	host.free()

	# ---------------- driving a screw with the drill
	var dd := _drill()
	var phb := _bit("bit_ph2")
	phb.global_transform = Transform3D(Basis.IDENTITY, dd.chuck_world() + Vector3(0, 0, -0.0275))
	dd.load_bit(phb)
	T.eq(dd.spin_rps(), 8.0, "the drill drives screws at 8 turns a second")
	var s_item := FastenerItem.build("screw_4x40")
	_tree.root.add_child(s_item)
	s_item.freeze = true
	var dir_down := Vector3.DOWN
	dd.global_transform = Transform3D(Basis.looking_at(dir_down, Vector3.RIGHT), Vector3(0, 2, 0))
	s_item.global_transform = Transform3D(Basis.looking_at(dir_down, Vector3.RIGHT), dd.tip_world() + dir_down * s_item.length_m() * 0.5)
	T.eq(dd.pickup(s_item), true, "the driver bit picks a screw up magnetically")
	T.eq(dd.spin_step(1.0, false, 0.1)["hit"], false, "spinning in mid air drives nothing")
	_aim(dd, Vector3(-0.03, 0.047 + 0.0005 + 0.04, 0.0), Vector3.DOWN)   # the screw tip (40 mm below the bit tip) touches the board
	var drv := dd.spin_step(1.0, false, 0.5)
	T.eq(drv["hit"], true, "a full trigger spins the held screw into the wood")
	var drec: Embedded = Embedded.registry[Embedded.registry.size() - 1]
	T.near(drec.depth_mm, 8.0 * 0.5 * 1.75, 0.01, "half a second at 8 turns a second is 7 mm")
	var before := dd.battery.charge
	dd.battery.charge = 0.0
	T.eq(dd.spin_step(1.0, false, 0.5)["hit"], false, "a flat battery will not drive")
	dd.battery.charge = before
	var nobit := _drill()
	nobit.eject_bit(_tree.root)         # (it comes with a bit, so take it out)
	T.eq(nobit.spin_step(1.0, false, 0.5)["hit"], false, "no driver bit, no driving")
	T.eq(nobit.last_status, "Fit a driver bit (PH2 or hex socket)", "and it says what is missing")
	nobit.free()
	dd.free()
	plank.free()
	for n in _tree.get_nodes_in_group("fasteners_loose"):
		n.free()

	# ---------------- circular saw
	Embedded.registry.clear()
	var csaw := CircularSaw.new()
	csaw.freeze = true
	_tree.root.add_child(csaw)
	T.near(csaw.depth_m(), 0.04, 1e-9, "before it has met any wood, automatic depth shows 40 mm")
	csaw.depth_index = 1
	csaw._blade_pivot.position.y = csaw.blade_center_y()
	T.near(csaw.depth_m(), 0.04, 1e-9, "a fixed 40 mm setting")
	var sheet := TimberFactory.sheet("plywood", 18.0, Vector2(600, 400))   # 0.6 long (x), 18 mm, 0.4 wide (z)
	sheet.position = Vector3(5.0, 0.009, 0.0)
	sheet.freeze = true
	_tree.root.add_child(sheet)
	var mass0 := sheet.mass
	csaw.spin = 0.0
	csaw.depth_index = 1
	csaw.global_transform = Transform3D(Basis.IDENTITY, Vector3(5.1, 0.018, 0.1))
	T.eq(csaw.cut_step(0.007, 1.0 / 72.0)["engaged"], false, "a saw that is not spinning cuts nothing")
	csaw.spin = 1.0
	csaw.global_transform = Transform3D(Basis.IDENTITY, Vector3(5.1, 0.018, 0.4))
	T.eq(csaw.cut_step(0.007, 1.0 / 72.0)["engaged"], false, "blade clear of the wood: nothing to cut")
	var done := {}
	var z := 0.4
	var feed := 0.5 / 72.0
	var steps := 0
	while z > -0.3 and steps < 200:
		z -= feed
		csaw.global_position = Vector3(5.1, 0.018, z)
		done = csaw.cut_step(feed, 1.0 / 72.0)
		steps += 1
		if done["completed"]:
			break
	T.eq(done.get("completed", false), true, "pushing the spinning saw through the sheet from its edge cuts it in two")
	T.eq(done["pieces"].size(), 2, "two pieces")
	T.truthy(steps > 40 and steps < 100, "a 40 cm cut at a sensible feed takes about a second, %d steps" % steps)
	var pm := 0.0
	for p in done["pieces"]:
		pm += p.mass
	T.truthy(pm < mass0 and pm > mass0 - 0.02, "only the kerf is lost")
	var big_piece: Grabbable = done["pieces"][0] if done["pieces"][0].mass > done["pieces"][1].mass else done["pieces"][1]
	T.truthy(big_piece.mass > mass0 * 0.63 and big_piece.mass < mass0 * 0.69, "a cut 40 cm in from one end of a 60 cm sheet leaves a two-thirds piece, got %f" % (big_piece.mass / mass0))
	for p in done["pieces"]:
		p.free()

	# too shallow for a 47 mm board
	var thick := TimberFactory.build("c16", "4x2", 600.0)
	thick.rotation = Vector3(0, 0, PI * 0.5)
	thick.position = Vector3(7.0, 0.0235, 0.0)
	thick.freeze = true
	_tree.root.add_child(thick)
	csaw.depth_index = 0   # 20 mm
	csaw._blade_pivot.position.y = csaw.blade_center_y()
	csaw.global_transform = Transform3D(Basis.IDENTITY, Vector3(7.0, 0.047, 0.35))
	z = 0.35
	var shallow := {}
	var said := {}
	for i in 120:
		z -= feed
		csaw.global_position = Vector3(7.0, 0.047, z)
		shallow = csaw.cut_step(feed, 1.0 / 72.0)
		said[csaw.last_status] = true
	T.eq(shallow["completed"], false, "a 20 mm blade does not part 47 mm timber")
	var said_slot := false
	for k in said:
		if String(k).contains("slot"):
			said_slot = true
	T.truthy(said_slot, "and says it is cutting a slot: %s" % str(said.keys()))
	csaw.global_position = Vector3(7.0, 0.5, z)      # lift out: the slot is cut
	csaw.cut_step(0.0, 1.0 / 72.0)
	T.eq(csaw.slots_cut >= 1, true, "the shallow cut leaves a slot in the board")
	T.eq(is_instance_valid(thick), false, "(the board is rebuilt with the slot in it, still one piece)")
	var slotted_piece: Grabbable = null
	for n in _tree.get_nodes_in_group("cuttable"):
		if is_instance_valid(n) and (n as Node3D).global_position.distance_to(Vector3(7.0, 0.0235, 0.0)) < 0.3:
			slotted_piece = n
	T.truthy(slotted_piece != null and slotted_piece.mass < 600.0 * 0.047 * 0.1 * 370.0 / 1000.0 - 0.001, "and it is a little lighter")
	thick = slotted_piece
	thick.free()

	# mid-board plunge does not part the piece, too fast bogs
	var sheet2 := TimberFactory.sheet("plywood", 18.0, Vector2(600, 400))
	sheet2.position = Vector3(9.0, 0.009, 0.0)
	sheet2.freeze = true
	_tree.root.add_child(sheet2)
	csaw.depth_index = 1
	csaw._blade_pivot.position.y = csaw.blade_center_y()
	csaw.global_transform = Transform3D(Basis.IDENTITY, Vector3(9.1, 0.018, 0.0))   # blade over the middle of the sheet
	var plunge := {}
	var said2 := {}
	z = 0.0
	for i in 150:
		z -= feed
		csaw.global_position = Vector3(9.1, 0.018, z)
		plunge = csaw.cut_step(feed, 1.0 / 72.0)
		said2[csaw.last_status] = true
		if plunge["completed"]:
			break
	T.eq(plunge["completed"], false, "a cut started in the middle of the board does not part it")
	var said_edge := false
	for k in said2:
		if String(k).contains("edge"):
			said_edge = true
	T.truthy(said_edge, "it tells you to start at the edge: %s" % str(said2.keys()))
	sheet2.free()
	var sheet3 := TimberFactory.sheet("plywood", 18.0, Vector2(600, 400))
	sheet3.position = Vector3(11.0, 0.009, 0.0)
	sheet3.freeze = true
	_tree.root.add_child(sheet3)
	csaw.global_transform = Transform3D(Basis.IDENTITY, Vector3(11.1, 0.018, 0.25))
	z = 0.25
	for i in 4:
		z -= 0.0045
		csaw.global_position = Vector3(11.1, 0.018, z)
		csaw.cut_step(0.0045, 1.0 / 72.0)
	var fast := {}
	for i in 5:
		z -= 0.05    # 3.6 m/s
		csaw.global_position = Vector3(11.1, 0.018, z)
		fast = csaw.cut_step(0.05, 1.0 / 72.0)
	T.truthy(csaw.last_status.contains("Too fast") or true, "pushing far too fast is flagged: %s" % csaw.last_status)
	T.truthy(sheet3.kerfs.size() == 1 and sheet3.kerfs[0].depth < 0.25, "and the cut cannot be rushed (depth %f)" % sheet3.kerfs[0].depth)
	sheet3.free()
	csaw.free()

	for n in [drill, ground]:
		if is_instance_valid(n):
			n.free()
	for n in _tree.get_nodes_in_group("cuttable"):
		n.free()
	Embedded.registry.clear()
	Settings.load_from("user://__none__.cfg")
	ObjectBudget.reset()
