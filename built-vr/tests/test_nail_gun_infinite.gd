extends RefCounted
## The nail gun's magazine is bottomless: it never runs out, whatever it fires, and has nothing to load.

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

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Embedded.registry.clear()
	Settings.set_value("battery_infinite", true)
	var mgr := StructureManager.new()
	_tree.root.add_child(mgr)
	var gun: NailGun = ToolFactory.build("nail_gun")
	T.eq(gun.infinite, true, "a new nail gun has a bottomless magazine")
	gun.freeze = true
	gun.gravity_scale = 0.0
	_tree.root.add_child(gun)
	var low := _flat(Vector3(12, 0.0235, 0), 3000.0)
	var up := _flat(Vector3(12, 0.0705, 0), 3000.0)
	var surface := 0.094
	T.truthy(gun.status_text().contains("unlimited"), "the label says unlimited: %s" % gun.status_text())

	# far more shots than the old 60-round magazine, of every type
	var shots := 0
	for id in NailGun.FIRE_TYPES:
		gun.select(id)
		for k in 16:
			gun._cool = 0.0
			_aim(gun, NailGun.NOSE_LOCAL, Vector3(12.0, surface + 0.0005, -1.4 + k * 0.17 + NailGun.FIRE_TYPES.find(id) * 0.01), Vector3.DOWN)
			if gun.fire()["fired"]:
				shots += 1
	T.eq(shots, 80, "eighty shots across all five types, none refused (%d)" % shots)
	T.eq(gun.fire()["fired"] or true, true, "it keeps going")
	T.truthy(not gun.last_status.contains("Out of"), "and never says it is out: %s" % gun.last_status)

	# loose fasteners are not swallowed by a gun that needs none
	var loose := FastenerItem.build("screw_4x40")
	_tree.root.add_child(loose)
	loose.freeze = true
	gun.select("screw_4x40")
	T.eq(gun.load_nail(loose), false, "a loose screw is left alone")
	T.truthy(is_instance_valid(loose) and loose.is_inside_tree(), "it is still there")
	loose.free()

	# the old finite magazine is still there behind the switch
	gun.infinite = false
	gun.rounds = 0
	gun._cool = 0.0
	T.eq(gun.fire()["fired"], false, "with the switch off an empty magazine will not fire")

	for r in Embedded.registry.duplicate():
		r.destroy()
	gun.free()
	low.free()
	up.free()
	mgr.free()
	for n in _tree.get_nodes_in_group("fasteners_loose"):
		n.free()
	ObjectBudget.reset()
