extends RefCounted
## Bricks, blocks, mortar, trowel and insulation.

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

	# ---- units
	var brick: MasonryUnit = ToolFactory.build("brick")
	var block: MasonryUnit = ToolFactory.build("aircrete_block")
	T.truthy(brick != null and block != null, "the factory builds bricks and blocks")
	T.near(brick.mass, 2.6, 0.15, "a brick weighs about 2.6 kg, got %f" % brick.mass)
	T.near(block.mass, 6.6, 0.4, "an aircrete block about 6.6 kg, got %f" % block.mass)
	T.eq(brick.is_in_group("cuttable"), false, "a brick cannot be sawn or nailed")
	T.eq(block.is_in_group("cuttable"), true, "an aircrete block can be sawn")
	T.eq(brick.impact_kind, &"brick", "bricks sound like bricks")
	brick.free()
	block.free()
	ObjectBudget.reset()

	# ---- insulation as sheets
	var wool := TimberFactory.sheet("wool", 100.0)
	T.truthy(wool != null, "a mineral wool batt builds")
	T.near(wool.mass, 40.0 * 1.2 * 0.6 * 0.1, 0.01, "its mass follows the density (about 2.9 kg)")
	T.eq(wool.walkable, false, "you cannot stand on insulation")
	T.eq(wool.is_in_group("cuttable"), true, "but you can saw it")
	tree.root.add_child(wool)
	var halves := Cutter.cut(wool, Vector3(1, 0, 0), wool.global_position)
	T.eq(halves.size(), 2, "a batt can be cut in two")
	for h in halves:
		h.free()
	var pir := TimberFactory.sheet("pir", 50.0)
	T.near(pir.mass, 32.0 * 2.4 * 1.2 * 0.05, 0.01, "a PIR board weighs about 4.6 kg")
	pir.free()
	T.eq(MaterialDB.get_material("wool")["fastener_factor"] < 0.2, true, "nails hold very little in insulation")
	ObjectBudget.reset()

	# ---- mortar: bucket, bag, trowel
	var bucket: MortarBucket = ToolFactory.build("mortar_bucket")
	bucket.position = Vector3(0, 0.0, 3)
	tree.root.add_child(bucket)
	var bag: MortarBag = ToolFactory.build("mortar_bag")
	bag.position = Vector3(2, 0.2, 3)
	tree.root.add_child(bag)
	var trowel: Trowel = ToolFactory.build("trowel")
	trowel.freeze = true
	trowel.position = Vector3(1, 1, 3)
	tree.root.add_child(trowel)
	for i in 5:
		await tree.physics_frame
	T.near(bucket.mass, 25.0, 0.5, "a full bucket is heavy")
	var dip := bucket.global_position + Vector3(0, 0.3, 0)
	T.eq(trowel.click(dip), "loaded", "the blade in the bucket loads the trowel")
	T.near(bucket.level, 1.0 - 1.0 / 12.0, 0.001, "taking one twelfth of the bucket")
	T.truthy(bucket.mass < 25.0, "the bucket gets lighter")
	T.eq(trowel.click(dip), "nothing", "a loaded trowel is not loaded again")
	T.eq(trowel.click(Vector3(10, 1, 10)), "nothing", "mortar on the blade is not laid in mid air")
	for i in 11:
		trowel.loaded = false
		bucket.take_load()
	T.near(bucket.level, 0.0, 0.01, "twelve loads empty the bucket")
	trowel.loaded = false
	T.eq(trowel.click(dip), "nothing", "an empty bucket gives nothing")
	T.truthy(trowel.last_status.contains("empty"), "and says so")
	bag.global_transform = Transform3D(Basis(Vector3.RIGHT, PI), bucket.mouth_world() + Vector3(0.1, 0.15, 0))    # upside down over the bucket
	T.eq(bag.is_tipped(), true, "an upside down bag is tipped")
	T.eq(bag.pour_into(bucket), true, "tipping the bag refills the bucket")
	T.near(bucket.level, 1.0, 0.001, "to the brim")
	T.eq(bag.charges, 3, "one of four buckets used")
	T.eq(bag.pour_into(bucket), false, "a full bucket takes no more")
	bag.charges = 1
	bucket.set_level(0.0)
	bag.pour_into(bucket)
	T.truthy(bag.mass < 1.0, "an empty bag weighs almost nothing, got %f" % bag.mass)
	T.eq(bag.pour_into(bucket), false, "and cannot pour again")

	# ---- laying bricks
	var a: MasonryUnit = ToolFactory.build("brick")
	a.position = Vector3(5, 0.0325, 0)
	tree.root.add_child(a)
	for i in 40:
		await tree.physics_frame
	var b: MasonryUnit = ToolFactory.build("brick")
	b.position = Vector3(5.07, 0.065 + 0.03 + 0.0325, 0.01)
	b.gravity_scale = 0.0
	tree.root.add_child(b)
	T.eq(MasonryBond.try_lay(b), false, "no mortar bed, no bond: a dry brick just sits")
	trowel.loaded = true
	bucket.set_level(1.0)
	var top := a.global_position + Vector3(0, 0.0325 + 0.005, 0)
	T.eq(trowel.click(top), "laid", "the trowel lays a bed on top of the brick")
	T.eq(a.bed_wet(2), true, "which shows on the brick")
	T.eq(trowel.loaded, false, "and uses up the load")
	T.eq(trowel.click(top), "nothing", "an unloaded trowel lays nothing")
	T.eq(MasonryBond.try_lay(b), true, "a brick let go over the bed snaps on")
	var rel := a.global_basis.inverse() * (b.global_position - a.global_position)
	T.near(rel.y, 0.0325 + MasonryUnit.JOINT + 0.0325, 0.0005, "sitting on a 10 mm joint, got %f" % rel.y)
	T.truthy(absf(fposmod(rel.x + 0.1075 * 0.5, 0.1075) - 0.1075 * 0.5) < 0.0005 or absf(rel.x) < 0.0005, "shifted to a half-brick bond, x offset %f" % rel.x)
	T.near(rel.z, 0.0, 0.0005, "centred across the brick below")
	T.eq(a.bed_wet(2), false, "the bed is used up")
	T.eq(Snap.locked_count(b), 1, "and the brick is bonded")
	b.gravity_scale = 1.0
	for i in 60:
		await tree.physics_frame
	var rel2 := a.global_basis.inverse() * (b.global_position - a.global_position)
	T.near(rel2.y, 0.0325 * 2.0 + MasonryUnit.JOINT, 0.003, "the bonded brick stays put under gravity")
	var hs := GDScript.new()
	hs.source_code = HAND_SRC
	hs.reload()
	var hand: Node3D = hs.new()
	tree.root.add_child(hand)
	b.grab(hand)
	T.eq(Snap.locked_count(b), 0, "picking the brick up breaks the bond")
	b.release(hand)
	hand.free()

	# ---- a block laid on a brick-sized bed, crossways, still squares up
	var c: MasonryUnit = ToolFactory.build("aircrete_block")
	c.position = Vector3(8, 0.1075, 0)
	tree.root.add_child(c)
	for i in 30:
		await tree.physics_frame
	c.put_bed(2)
	var d: MasonryUnit = ToolFactory.build("aircrete_block")
	d.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(10.0)), Vector3(8.05, 0.215 + 0.03 + 0.1075, 0.01))
	d.gravity_scale = 0.0
	tree.root.add_child(d)
	T.eq(MasonryBond.try_lay(d), true, "a block 10 degrees out still snaps on")
	T.near(absf(d.global_basis.x.dot(c.global_basis.x)), 1.0, 0.001, "and is squared up to the block below")

	# ---- the mortar shows on the trowel, and the bucket is open (no invisible lid)
	var tr2: Trowel = ToolFactory.build("trowel")
	tr2.freeze = true
	tr2.position = Vector3(70, 1, 0)
	tree.root.add_child(tr2)
	var bk2: MortarBucket = ToolFactory.build("mortar_bucket")
	bk2.position = Vector3(70, 0.0, 2)
	tree.root.add_child(bk2)
	T.eq(tr2._blob.visible, false, "a clean trowel shows no mortar")
	T.eq(tr2.click(bk2.global_position + Vector3(0, 0.3, 0)), "loaded", "dipped in the bucket")
	T.eq(tr2._blob.visible, true, "the mortar can be seen on the blade")
	var dropped: MasonryUnit = ToolFactory.build("brick")
	dropped.position = bk2.global_position + Vector3(0, 1.0, 0)
	tree.root.add_child(dropped)
	for i in 80:
		await tree.physics_frame
	T.truthy(dropped.global_position.y < 0.25, "a brick dropped into the bucket falls inside it, not onto an invisible lid: y = %f" % dropped.global_position.y)
	dropped.free()
	bk2.free()

	# ---- mortar starts drying when it touches the brick, and dried mortar does not hold
	var m1: MasonryUnit = ToolFactory.build("brick")
	m1.position = Vector3(60, 0.0325, 0)
	m1.freeze = true
	tree.root.add_child(m1)
	tr2.loaded = true
	tr2._blob.visible = true
	T.eq(tr2.click(m1.global_position + Vector3(0, 0.0325 + 0.005, 0)), "laid", "mortar goes on the brick")
	T.eq(tr2._blob.visible, false, "and leaves the blade")
	T.eq(m1.bed_wet(2), true, "it is wet")
	for i in 40:
		m1._physics_process(0.5)       # 20 seconds
	T.eq(m1.bed_wet(2), true, "still workable after 20 s")
	for i in 30:
		m1._physics_process(0.5)       # 35 seconds in all
	T.eq(m1.bed_wet(2), false, "dried out after 30 s")
	T.eq(m1.bed_dry(2), true, "and it is marked dry")
	var late: MasonryUnit = ToolFactory.build("brick")
	late.position = Vector3(60.02, 0.065 + 0.01 + 0.0325, 0.0)
	late.gravity_scale = 0.0
	tree.root.add_child(late)
	T.eq(MasonryBond.try_lay(late), false, "a brick set on dried mortar does not bond")
	tr2.loaded = true
	T.eq(tr2.click(m1.global_position + Vector3(0, 0.0325 + 0.005, 0)), "laid", "a dried bed can be scraped off and relaid")
	T.eq(m1.bed_wet(2), true, "fresh mortar, wet again")
	late.free()

	# ---- mortar on the end of a brick: the next brick butts against it and bonds (a perpend joint)
	var e1: MasonryUnit = ToolFactory.build("brick")
	e1.position = Vector3(62, 0.0325, 0)
	e1.freeze = true
	tree.root.add_child(e1)
	tr2.loaded = true
	T.eq(tr2.click(e1.global_position + Vector3(0.1075 + 0.004, 0, 0)), "laid", "mortar goes on the end of a brick")
	T.eq(e1.bed_wet(0), true, "on its +X face")
	var e2: MasonryUnit = ToolFactory.build("brick")
	e2.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(8.0)), Vector3(62 + 0.1075 + 0.1075 + 0.025, 0.0325 + 0.012, 0.015))
	e2.gravity_scale = 0.0
	tree.root.add_child(e2)
	T.eq(MasonryBond.try_lay(e2), true, "a brick put against the mortared end snaps on")
	T.near(e2.global_position.x, 62 + 0.1075 * 2.0 + MasonryUnit.JOINT, 0.002, "a mortar joint from it, x %f" % e2.global_position.x)
	T.near(e2.global_position.y, 0.0325, 0.002, "in the same course")
	T.near(absf(e2.global_basis.x.dot(Vector3.RIGHT)), 1.0, 0.001, "squared up")
	T.eq(Snap.locked_count(e2), 1, "and bonded")
	e2.gravity_scale = 1.0
	e1.freeze = false
	for i in 40:
		await tree.physics_frame
	T.truthy(e2.global_position.distance_to(e1.global_position) < 0.24, "the two bricks stay together, %f m apart" % e2.global_position.distance_to(e1.global_position))
	m1.free()
	e1.free()
	e2.free()
	tr2.free()

	# ---- the Masonry page
	var parent := Node3D.new()
	tree.root.add_child(parent)
	var tab := CatalogueTab.new()
	tab.setup(Spawner.new(), parent, func(): return Vector3(0, 1, -2))
	tab.set_mode("masonry")
	T.eq(tab.visible_entries().size(), 12, "masonry page: brick, block, mortar bag, bucket, trowel, four concretes, the mould and two rebars")
	for id in ["tool:brick", "tool:aircrete_block", "tool:mortar_bag", "tool:mortar_bucket", "tool:trowel"]:
		tab.select_entry(id)
		T.truthy(tab._preview.has_model(), "%s preview builds" % id)
	tab.set_mode("sheets")
	tab.select_entry("sheet:wool:100")
	T.truthy(ItemDB.catalogue_entry("sheet:wool:100").size() > 0, "mineral wool is on the Sheets page")
	T.truthy(ItemDB.catalogue_entry("sheet:pir:50").size() > 0, "and so is PIR board")
	parent.free()
	tab.free()
	var sp := Spawner.new()
	var pile := Node3D.new()
	tree.root.add_child(pile)
	var made := sp.spawn(ItemDB.catalogue_entry("tool:brick"), 0.0, 8, pile, Vector3(12, 0.5, 0))
	T.eq(made.size(), 8, "eight bricks spawn")
	var ys := {}
	for m in made:
		ys[snappedf(m.position.y, 0.001)] = true
	T.truthy(ys.size() >= 2, "stacked in layers, not spread in a line")
	sp.clear_all()
	pile.free()

	for n in [a, b, c, d, bucket, bag, trowel]:
		if is_instance_valid(n):
			n.free()
	ground.free()
	ObjectBudget.reset()
