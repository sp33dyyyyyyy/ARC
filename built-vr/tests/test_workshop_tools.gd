extends RefCounted
## Impact driver, nail gun, angle grinder, sander and router.

var _tree: SceneTree

func _ground() -> StaticBody3D:
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(80, 1, 80)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	ground.collision_layer = 5
	_tree.root.add_child(ground)
	return ground

func _flat(at: Vector3, len_mm: float) -> Grabbable:      # a 4x2 lying with its wide face up: 47 mm thick
	var b := TimberFactory.build("c16", "4x2", len_mm)
	b.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), at)
	b.freeze = true
	_tree.root.add_child(b)
	return b

# Puts a tool so that local point `local` is at `world`, with its -Z axis along `dir`.
func _aim(tool: Node3D, local: Vector3, world: Vector3, dir: Vector3) -> void:
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var b := Basis.looking_at(dir, up)
	tool.global_transform = Transform3D(b, world - b * local)

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Embedded.registry.clear()
	Settings.set_value("battery_infinite", false)
	var ground := _ground()
	var mgr := StructureManager.new()
	_tree.root.add_child(mgr)
	var tw := ItemDB.timber_actual_mm("c16", "4x2") / 1000.0

	# ---------------------------------------------------------------- impact driver
	var imp: ImpactDriver = ToolFactory.build("impact_driver")
	imp.freeze = true
	_tree.root.add_child(imp)
	T.eq(imp.spin_rps(), 14.0, "14 turns a second")
	var board := _flat(Vector3(10, tw.x * 0.5, 0), 1200.0)
	var top := tw.x
	var screw_item := FastenerItem.build("screw_4x40")
	_tree.root.add_child(screw_item)
	screw_item.freeze = true
	_aim(imp, ImpactDriver.TIP, Vector3(10, 1.5, 0), Vector3.DOWN)
	screw_item.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), imp.tip_world() + Vector3.DOWN * screw_item.length_m() * 0.5)
	T.eq(imp.pickup(screw_item), true, "its magnetic tip picks a screw up")
	_aim(imp, ImpactDriver.TIP, Vector3(10, top + 0.0005 + 0.04, 0), Vector3.DOWN)
	var r := imp.spin_step(1.0, false, 0.5)
	T.eq(r["hit"], true, "a full trigger drives the screw")
	var rec: Embedded = Embedded.registry[Embedded.registry.size() - 1]
	T.near(rec.depth_mm, 14.0 * 0.5 * 1.75, 0.05, "faster than the drill: 12 mm in half a second, got %f" % rec.depth_mm)
	imp.battery.charge = 0.0
	T.eq(imp.spin_step(1.0, false, 0.5)["hit"], false, "a flat battery drives nothing")
	T.eq(imp.last_status, "Battery flat", "and says so")
	imp.free()
	rec.destroy()
	board.free()
	Embedded.registry.clear()

	# ---------------------------------------------------------------- nail gun
	var gun: NailGun = ToolFactory.build("nail_gun")
	gun.infinite = false       # these tests are about the magazine, which is bottomless by default
	gun.freeze = true
	gun.gravity_scale = 0.0
	_tree.root.add_child(gun)
	var low := _flat(Vector3(12, tw.x * 0.5, 0), 1200.0)
	var up := _flat(Vector3(12, tw.x * 1.5, 0), 1200.0)
	var surface := tw.x * 2.0
	T.eq(gun.rounds, 30, "it starts with 30 nails")
	_aim(gun, NailGun.NOSE_LOCAL, Vector3(12, surface + 0.3, 0), Vector3.DOWN)
	T.eq(gun.fire()["fired"], false, "nothing under the nose: no nail")
	T.truthy(gun.last_status.contains("Press the nose"), "and it says so, got %s" % gun.last_status)
	_aim(gun, NailGun.NOSE_LOCAL, Vector3(12, surface + 0.0005, 0), Vector3.DOWN)
	var shot := gun.fire()
	T.eq(shot["fired"], true, "nose on the wood, trigger: it fires")
	var nrec: Embedded = shot["record"]
	T.near(nrec.depth_mm, 75.0, 0.01, "the nail is driven flush")
	T.eq(gun.rounds, 29, "one nail used")
	T.eq(mgr.connection_count(), 1, "the nail joins the two boards")
	T.eq(gun.fire()["fired"], false, "it will not fire again at once")
	gun._cool = 0.0
	_aim(gun, NailGun.NOSE_LOCAL, Vector3(12, surface + 0.0005, 0.3), Vector3.DOWN)
	gun._cool = 0.0
	gun._cool = 0.0
	var tilted := Basis.looking_at(Vector3(0.0, -1.0, 1.0).normalized(), Vector3.UP)
	gun.global_transform = Transform3D(tilted, Vector3(12, surface + 0.0005, 0.3) - tilted * NailGun.NOSE_LOCAL)
	T.eq(gun.fire()["fired"], false, "held at 45 degrees it will not fire")
	T.truthy(gun.last_status.contains("square"), "and says to hold it square")
	gun.battery.charge = 0.0
	_aim(gun, NailGun.NOSE_LOCAL, Vector3(12, surface + 0.0005, 0.3), Vector3.DOWN)
	T.eq(gun.fire()["fired"], false, "a flat battery will not fire")
	gun.battery.charge = 1.0
	gun.rounds = 0
	T.eq(gun.fire()["fired"], false, "an empty magazine will not fire")
	T.truthy(gun.last_status.contains("Out of nails"), "and says so")
	var loose := FastenerItem.build("nail_50")
	_tree.root.add_child(loose)
	loose.freeze = true
	T.eq(gun.load_nail(loose), true, "a loose nail goes into an empty magazine")
	T.eq(gun.nail_id, "nail_50", "and sets the nail type")
	var other := FastenerItem.build("nail_75")
	_tree.root.add_child(other)
	other.freeze = true
	T.eq(gun.load_nail(other), false, "a different nail will not mix in")
	other.free()
	gun.free()

	# ---------------------------------------------------------------- angle grinder: cut the nail off flush
	var grind: AngleGrinder = ToolFactory.build("angle_grinder")
	grind.freeze = true
	_tree.root.add_child(grind)
	var spec := FastenerSpec.get_spec("nail_75")
	var host := _flat(Vector3(14, tw.x * 0.5, 0), 1200.0)
	var pro := Embedded.create(spec, host, host.to_local(Vector3(14, tw.x, 0)), (host.global_basis.transposed() * Vector3.DOWN).normalized())
	pro.depth_mm = 30.0
	pro.update_visual()
	var head := pro.head_world()
	T.near(head.y, tw.x + 0.045, 0.002, "the nail sticks up 45 mm")
	grind.global_transform = Transform3D(Basis.IDENTITY, head - AngleGrinder.DISC_CENTER)
	grind.spin = 0.0
	T.eq(grind.grind_step(1.0).size(), 0, "a disc that is not spinning cuts nothing")
	grind.spin = 1.0
	T.eq(grind.touches_disc(head), true, "the nail head is inside the disc")
	T.eq(grind.grind_step(0.3).size(), 0, "0.3 s of grinding is not enough")
	T.eq(grind._sparks.emitting, true, "sparks fly meanwhile")
	T.eq(grind.grind_step(0.35).size(), 1, "0.65 s cuts the nail off")
	T.eq(Embedded.registry.has(pro), false, "it is gone from the wood")
	T.eq(int(host.get_meta("fastener_count", 0)), 0, "and the board counts as clear of fasteners again")
	T.eq(grind.touches_disc(head + Vector3(0.1, 0, 0)), false, "a nail 10 cm away is not touched")
	grind.free()

	# ---------------------------------------------------------------- sander
	var sander: Sander = ToolFactory.build("sander")
	sander.freeze = true
	_tree.root.add_child(sander)
	var sb := _flat(Vector3(16, tw.x * 0.5, 0), 1200.0)
	sander.global_transform = Transform3D(Basis.IDENTITY, Vector3(16, tw.x - 0.0005 + 0.003, 0))   # pad underside on the top face
	sander.spin = 0.0
	T.truthy(sander.sand_step(0.12, 0.5) == null, "a sander that is not spinning does nothing")
	sander.spin = 1.0
	T.truthy(sander.piece_under() == sb, "the pad is on the board")
	T.truthy(sander.sand_step(0.0, 0.5) == sb and Sanding.smoothness(sb) == 0.0, "holding it still does not sand")
	sander.sand_step(0.12, 0.5)
	T.near(Sanding.smoothness(sb), 0.125, 0.001, "half a second at a good pace is 12.5%")
	for i in 5:
		sander.sand_step(0.12, 1.0)
	T.near(Sanding.smoothness(sb), 1.0, 0.001, "smoothness tops out at 100%")
	var mi: MeshInstance3D = null
	for c in sb.get_children():
		if c is MeshInstance3D:
			mi = c
	T.truthy(mi.material_override is StandardMaterial3D and (mi.material_override as StandardMaterial3D).roughness < 0.5, "sanded wood is less rough")
	var halves := Cutter.cut(sb, Vector3(1, 0, 0), sb.global_position)
	T.eq(halves.size(), 2, "the sanded board is cut")
	T.near(Sanding.smoothness(halves[0]), 1.0, 0.001, "and both halves stay sanded")
	for h in halves:
		h.free()
	sander.free()

	# ---------------------------------------------------------------- router
	var router: WoodRouter = ToolFactory.build("router")
	router.freeze = true
	_tree.root.add_child(router)
	var ply := TimberFactory.sheet("plywood", 18.0, Vector2(600, 400))
	ply.position = Vector3(18, 0.009, 0)
	ply.freeze = true
	_tree.root.add_child(ply)
	var vol0 := Cutter.solid_of(ply).volume()
	router.spin = 1.0
	router.global_transform = Transform3D(Basis.IDENTITY, Vector3(17.7, 0.018, 0.0))
	for i in 81:
		router.global_position = Vector3(17.8 + i * 0.005, 0.018, 0.0)
		router.route_step(1.0 / 72.0)
	T.eq(router.is_routing(), true, "a groove is being routed")
	router.global_position = Vector3(18.0, 0.3, 0.0)     # lift out
	router.route_step(1.0 / 72.0)
	T.eq(router.is_routing(), false, "lifting out finishes it")
	var grooved: Grabbable = null
	for n in _tree.get_nodes_in_group("cuttable"):
		if n is Grabbable and n.global_position.distance_to(Vector3(18, 0.009, 0)) < 0.2:
			grooved = n
	T.truthy(grooved != null and grooved != ply, "the board was rebuilt with the groove in it")
	if grooved != null:
		var gs: ConvexSolid = Cutter.solid_of(grooved)
		T.truthy(gs is CompoundSolid, "no longer one convex shape")
		var lost := vol0 - gs.volume()
		var expect := WoodRouter.BIT_R * 2.0 * 0.4 * 0.006
		T.truthy(absf(lost - expect) < 0.2 * expect, "the groove took about width x length x depth, lost %f expected %f" % [lost, expect])
		var gw := grooved.to_local(Vector3(18.0, 0.018 - 0.003, 0.0))
		T.eq(gs.contains(gw), false, "air in the groove, 3 mm down")
		T.eq(gs.contains(grooved.to_local(Vector3(18.0, 0.018 - 0.009, 0.0))), true, "wood below the 6 mm groove floor")
		T.eq(gs.contains(grooved.to_local(Vector3(18.0, 0.018 - 0.003, 0.012))), true, "wood beside the groove")
		var halves2 := Cutter.cut(grooved, Vector3.RIGHT, grooved.global_position)
		T.eq(halves2.size(), 2, "a grooved board can still be sawn")
		for h in halves2:
			h.free()
	router.cycle_depth()
	T.near(router.depth_m(), 0.009, 1e-9, "B / Y steps the depth: 9 mm")
	router.cycle_depth()
	router.cycle_depth()
	T.near(router.depth_m(), 0.006, 1e-9, "and round again")
	router.free()

	# a groove all the way round (a circle) leaves an island: the shape is still one piece
	var plate := ConvexSolid.from_box(Vector3(0.6, 0.02, 0.3))
	var circle := PackedVector3Array()
	for i in 33:
		var ang := float(i) / 32.0 * TAU
		circle.append(Vector3(0.08 * cos(ang), 0.0, 0.08 * sin(ang)))
	var ring := PathCut.groove(plate, Vector3.DOWN, circle, 0.006, 0.01)
	T.truthy(ring != null, "a circular groove can be routed")
	if ring != null:
		var circ := 2.0 * PI * 0.08
		var lost2 := plate.volume() - ring.volume()
		T.truthy(absf(lost2 - circ * 0.006 * 0.01) < 0.25 * circ * 0.006 * 0.01, "circumference x width x depth is removed, lost %f" % lost2)
		T.eq(ring.contains(Vector3(0.08, 0.005, 0.0)), false, "the groove is empty on its line, 5 mm down")
		T.eq(ring.contains(Vector3(0.08, -0.005, 0.0)), true, "with wood below its floor")
		T.eq(ring.contains(Vector3.ZERO), true, "the island in the middle is still wood")

	if is_instance_valid(loose):
		loose.free()
	host.free()
	if is_instance_valid(sb):
		sb.free()
	up.free()
	low.free()
	mgr.free()
	ground.free()
	Embedded.registry.clear()
	ObjectBudget.reset()
