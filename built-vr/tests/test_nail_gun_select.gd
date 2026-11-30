extends RefCounted
## Choosing what the nail gun fires: nails or collated screws, each with its own magazine.

class StubHand extends Node3D:
	var trig := 0.0
	var rev := false
	func _ready() -> void:
		add_to_group("hands")
	func pulse(_a: float, _s: float) -> void:
		pass
	func trigger_value() -> float:
		return trig
	func reverse_pressed() -> bool:
		return rev

var _tree: SceneTree

func _flat(at: Vector3, len_mm: float) -> Grabbable:
	var b := TimberFactory.build("c16", "4x2", len_mm)
	b.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), at)
	b.freeze = true
	_tree.root.add_child(b)
	return b

func _aim(tool: Node3D, local: Vector3, world: Vector3, dir: Vector3) -> void:
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var b := Basis.looking_at(dir, up)
	tool.global_transform = Transform3D(b, world - b * local)

func _loose(id: String) -> FastenerItem:
	var f := FastenerItem.build(id)
	_tree.root.add_child(f)
	f.freeze = true
	return f

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Embedded.registry.clear()
	Settings.set_value("battery_infinite", true)
	var mgr := StructureManager.new()
	_tree.root.add_child(mgr)
	var gun: NailGun = ToolFactory.build("nail_gun")
	gun.infinite = false       # these tests are about the magazine, which is bottomless by default
	gun.freeze = true
	gun.gravity_scale = 0.0
	_tree.root.add_child(gun)
	var low := _flat(Vector3(12, 0.0235, 0), 1200.0)
	var up := _flat(Vector3(12, 0.0705, 0), 1200.0)
	var surface := 0.094

	# ---------------- the list and the cycling
	T.eq(NailGun.FIRE_TYPES.size(), 5, "five things it can fire: two nails and three screws")
	T.eq(gun.nail_id, "nail_75", "it starts on 75 mm nails")
	T.eq(gun.select("nail_75"), false, "selecting what is already selected does nothing")
	T.eq(gun.select("lag_10x120"), false, "a lag screw is not on the list")
	T.eq(gun.select("bolt_m8x100"), false, "nor is a bolt")
	T.eq(gun.select("rubbish"), false, "nor is something that does not exist")
	T.eq(gun.rounds_of("nail_75"), 30, "30 nails to start")
	T.eq(gun.select("screw_4x40"), true, "it switches to 4 x 40 screws")
	T.eq(gun.nail_id, "screw_4x40", "and that is what it fires")
	T.eq(gun.rounds, 0, "none loaded yet")
	T.eq(gun.rounds_of("nail_75"), 30, "the nails are kept for when you switch back")
	T.truthy(gun.status_text().contains("Wood screw 4.0 x 40") and gun.status_text().contains("+ 30 x Round wire nail 75"), "the label shows what it fires and what else it holds: %s" % gun.status_text())
	T.truthy(gun.last_status.contains("Now firing"), "and says it switched: %s" % gun.last_status)
	gun.select("nail_75")
	T.eq(gun.rounds, 30, "switching back gives the nails back")
	var seen := []
	for i in 5:
		seen.append(gun.nail_id)
		gun.cycle_type()
	T.eq(gun.nail_id, "nail_75", "five presses of B / Y come all the way round")
	T.eq(seen.size(), 5, "visiting every type")
	T.truthy(seen.has("nail_50") and seen.has("screw_35x35") and seen.has("screw_5x60"), "including all the screws: %s" % str(seen))

	# ---------------- loading screws
	gun.select("screw_4x40")
	var s1 := _loose("screw_4x40")
	T.eq(gun.load_nail(s1), true, "a loose 4 x 40 screw goes into the screw magazine")
	T.eq(gun.rounds, 1, "one loaded")
	var s2 := _loose("screw_5x60")
	T.eq(gun.load_nail(s2), false, "a different screw will not mix in")
	T.truthy(gun.last_status.contains("B / Y"), "and it says how to switch: %s" % gun.last_status)
	s2.free()
	var lag := _loose("lag_10x120")
	T.eq(gun.load_nail(lag), false, "lag screws do not go in the gun")
	lag.free()
	var bolt := _loose("bolt_m6x80")
	T.eq(gun.load_nail(bolt), false, "nor do bolts")
	bolt.free()
	var nail := _loose("nail_50")
	T.eq(gun.load_nail(nail), false, "nails will not go into the screw magazine")
	nail.free()
	gun.rounds = 20
	gun.rounds = NailGun.MAX_ROUNDS
	var s3 := _loose("screw_4x40")
	T.eq(gun.load_nail(s3), false, "a full magazine takes no more")
	s3.free()
	gun.rounds = 3

	# ---------------- firing a screw
	_aim(gun, NailGun.NOSE_LOCAL, Vector3(12, surface + 0.0005, 0), Vector3.DOWN)
	var shot := gun.fire()
	T.eq(shot["fired"], true, "the gun fires a screw")
	var rec: Embedded = shot["record"]
	T.eq(rec.kind(), "screw", "it is a screw in the wood")
	T.near(rec.depth_mm, 40.0, 0.01, "driven flush")
	T.truthy(rec.spin > 10.0, "having made its turns (%f rad)" % rec.spin)
	T.eq(gun.rounds, 2, "one used from the screw magazine")
	T.eq(gun.rounds_of("nail_75"), 30, "and the nails untouched")
	T.truthy(mgr.conn_between(up, low) == null, "a 40 mm screw stays in the 47 mm top board, so it joins nothing")
	T.truthy(gun._cool > NailGun.COOLDOWN * 1.5, "a screw takes longer than a nail before the next shot (%f s)" % gun._cool)
	gun._cool = 0.0
	# a 5 x 60 screw also goes through both boards
	gun.select("screw_5x60")
	gun.rounds = 2
	_aim(gun, NailGun.NOSE_LOCAL, Vector3(12, surface + 0.0005, 0.3), Vector3.DOWN)
	var shot2 := gun.fire()
	T.eq(shot2["fired"], true, "a 5 x 60 decking screw fires")
	T.near((shot2["record"] as Embedded).depth_mm, 60.0, 0.01, "all 60 mm in")
	T.truthy(mgr.conn_between(up, low) != null, "and, being longer than the top board is thick, it joins the two boards")
	gun._cool = 0.0
	# empty magazine messages
	gun.select("screw_35x35")
	_aim(gun, NailGun.NOSE_LOCAL, Vector3(12, surface + 0.0005, -0.3), Vector3.DOWN)
	T.eq(gun.fire()["fired"], false, "an empty screw magazine will not fire")
	T.truthy(gun.last_status.contains("Out of screws") and gun.last_status.contains("B / Y"), "and says so: %s" % gun.last_status)
	gun.select("nail_50")
	gun.rounds = 0
	T.eq(gun.fire()["fired"], false, "an empty nail magazine will not fire")
	T.truthy(gun.last_status.contains("Out of nails"), "and calls them nails: %s" % gun.last_status)

	# ---------------- B / Y on the controller
	var hand := StubHand.new()
	_tree.root.add_child(hand)
	gun.select("nail_75")
	gun.grab(hand)
	gun.freeze = true
	_aim(gun, NailGun.NOSE_LOCAL, Vector3(12, 5, 0), Vector3.DOWN)
	hand.rev = true
	gun._physics_process(0.016)
	T.eq(gun.nail_id, "screw_35x35", "pressing B / Y once changes the type to the next in the list")
	gun._physics_process(0.016)
	T.eq(gun.nail_id, "screw_35x35", "holding it does not keep cycling")
	hand.rev = false
	gun._physics_process(0.016)
	hand.rev = true
	gun._physics_process(0.016)
	T.eq(gun.nail_id, "screw_4x40", "pressing again moves to the next")
	hand.rev = false
	hand.trig = 1.0
	gun._physics_process(0.016)
	hand.rev = true
	gun._physics_process(0.016)
	T.eq(gun.nail_id, "screw_4x40", "B / Y does nothing while the trigger is down")
	gun.release(hand)
	hand.free()
	for r in Embedded.registry.duplicate():
		r.destroy()
	gun.free()
	low.free()
	up.free()
	mgr.free()
	for n in _tree.get_nodes_in_group("fasteners_loose"):
		n.free()
