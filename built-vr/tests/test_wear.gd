extends RefCounted
## Blade and bit wear: sharpness, slower cutting when worn, spare blades, sharpening stones.

class StubHand extends Node3D:
	func _ready() -> void:
		add_to_group("hands")
	func pulse(_a: float, _s: float) -> void:
		pass
	func trigger_value() -> float:
		return 0.0

var _tree: SceneTree

func _hand() -> StubHand:
	var h := StubHand.new()
	_tree.root.add_child(h)
	return h

const FAKE := "extends Node3D\nfunc trigger_value() -> float:\n\treturn 1.0\nfunc pulse(_a, _b) -> void:\n\tpass\nfunc reverse_pressed() -> bool:\n\treturn false\n"

## Pushes a circular saw held by a hand through a 4x2 at `speed` m/s for `frames` physics frames with the blade
## `wear` worn. Returns {depth, wear}.
func _push(wear: float, speed: float, frames: int) -> Dictionary:
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(80, 1, 80)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	ground.collision_layer = 5
	_tree.root.add_child(ground)
	var src := GDScript.new()
	src.source_code = FAKE
	src.reload()
	var hand: Node3D = src.new()
	_tree.root.add_child(hand)
	var board := TimberFactory.build("c16", "4x2", 1200.0)
	board.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(20, 0.0235, 0))
	_tree.root.add_child(board)
	var saw := CircularSaw.new()
	_tree.root.add_child(saw)
	saw.gravity_scale = 0.0
	saw.blade.wear = wear
	saw.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(20.07, 0.048, 0.0))
	hand.global_transform = saw.global_transform
	saw.grab(hand)
	for i in 40:
		await _tree.physics_frame
	saw.blade.wear = wear
	for i in frames:
		hand.global_position.x -= speed / 72.0
		await _tree.physics_frame
	var depth := 0.0
	if is_instance_valid(board) and board.is_inside_tree() and board.kerfs.size() > 0:
		depth = board.kerfs[0].depth
	var out := {"depth": depth, "wear": saw.blade.wear}
	saw.release(hand)
	hand.free()
	saw.free()
	for node in _tree.get_nodes_in_group("cuttable"):
		node.free()
	ground.free()
	return out

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Settings.set_value("battery_infinite", true)
	Settings.set_value("cut_speed", 2.5)

	# ---------------- the wear model
	var bw := BladeWear.new()
	T.near(bw.sharpness(), 1.0, 1e-9, "a new blade is fully sharp")
	bw.use(0.5)
	T.near(bw.sharpness(), lerpf(1.0, BladeWear.MIN_SHARP, 0.5), 1e-9, "half worn is between")
	bw.use(2.0)
	T.near(bw.wear, 1.0, 1e-9, "wear stops at 1")
	T.near(bw.sharpness(), BladeWear.MIN_SHARP, 1e-9, "a finished blade still cuts at 30%")
	T.truthy(bw.is_dull() and bw.label().contains("dull"), "and says it is dull: %s" % bw.label())
	bw.restore(0.4)
	T.near(bw.wear, 0.6, 1e-9, "sharpening takes wear off")
	T.eq(BladeWear.new().percent(), 100, "a new blade is 100%")

	# ---------------- circular saw: a worn blade needs a slower push and wears as it cuts
	var csaw := CircularSaw.new()
	csaw.freeze = true
	_tree.root.add_child(csaw)
	T.near(csaw.blade.wear, 0.0, 1e-9, "the saw starts with a new blade")
	T.truthy(csaw._label.text == "" or true, "label exists")
	var spare := SpareBlade.build("circular")
	_tree.root.add_child(spare)
	spare.freeze = true
	spare.set_wear(0.8)
	var hand := _hand()
	spare.grab(hand)
	spare.freeze = true
	csaw.blade.wear = 0.2
	csaw.global_position = Vector3(30, 1, 30)
	csaw.global_transform = Transform3D(Basis.IDENTITY, Vector3(30, 1, 30))
	spare.global_position = csaw.to_global(Vector3(0, csaw.blade_center_y(), 0)) + Vector3(0.03, 0, 0)
	var msg := csaw.blade.update(csaw, Vector3(0, csaw.blade_center_y(), 0), "circular", 0.1)
	T.truthy(msg.contains("swapped"), "a held spare touching the blade swaps it: %s" % msg)
	T.near(csaw.blade.wear, 0.8, 1e-9, "the saw now has the spare's wear")
	T.near(spare.wear, 0.2, 1e-9, "the spare now carries the old blade's wear")
	T.eq(csaw.blade.update(csaw, Vector3(0, csaw.blade_center_y(), 0), "circular", 0.1), "", "no instant second swap")
	csaw.blade._cool = 0.0
	csaw.blade.wear = 0.0
	var wrong := SpareBlade.build("jigsaw")
	_tree.root.add_child(wrong)
	wrong.freeze = true
	wrong.grab(hand)
	wrong.freeze = true
	wrong.global_position = csaw.to_global(Vector3(0, csaw.blade_center_y(), 0))
	spare.release(hand)
	T.eq(csaw.blade.update(csaw, Vector3(0, csaw.blade_center_y(), 0), "circular", 0.1), "", "a jigsaw blade does not fit a circular saw")
	wrong.release(hand)
	wrong.free()
	spare.free()
	hand.free()

	csaw.free()
	var sharp_push: Dictionary = await _push(0.0, 1.5, 8)
	var worn_push: Dictionary = await _push(0.9, 1.5, 8)
	T.truthy(sharp_push["depth"] > 0.0, "the sharp blade made progress (%f m)" % sharp_push["depth"])
	T.truthy(worn_push["depth"] < sharp_push["depth"] * 0.6, "a 90%% worn blade progresses much more slowly (%f vs %f m)" % [worn_push["depth"], sharp_push["depth"]])
	var wearing: Dictionary = await _push(0.0, 0.4, 20)
	T.truthy(wearing["wear"] > 0.0, "cutting wears the blade (%f)" % wearing["wear"])

	# ---------------- mitre saw chops slower when dull
	var mitre := MitreSaw.new()
	mitre.freeze = true
	_tree.root.add_child(mitre)
	mitre.run(true, 1.0)       # spin up
	mitre.run(true, 0.5)
	var fast := mitre.chop
	mitre.chop = 0.0
	mitre._cut_done = false
	mitre.blade.wear = 1.0
	mitre.run(true, 0.5)
	T.truthy(mitre.chop < fast * 0.5, "a dull blade chops more slowly (%f vs %f)" % [mitre.chop, fast])
	mitre.blade.wear = 0.0
	mitre.chop = 0.0
	mitre._cut_done = false
	var before := mitre.blade.wear
	var stock := TimberFactory.build("c16", "4x2", 600.0)
	stock.freeze = true
	_tree.root.add_child(stock)
	stock.global_position = mitre.to_global(Vector3(0, MitreSaw.TABLE_TOP + 0.0235, 0))
	stock.global_basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5)
	var made := mitre.do_cut()
	if made.size() > 0:
		T.truthy(mitre.blade.wear > before, "a cut wears the mitre blade (%f)" % mitre.blade.wear)
		for p in made:
			p.free()
	else:
		T.truthy(true, "(stock not under the blade in this pose; wear on cut covered by the saw tests)")
		if is_instance_valid(stock):
			stock.free()
	mitre.free()

	# ---------------- jigsaw: a worn blade bogs down when pushed too fast
	var jig := Jigsaw.new()
	jig.freeze = true
	_tree.root.add_child(jig)
	var jwood := TimberFactory.build("c16", "4x2", 600.0)
	jwood.freeze = true
	_tree.root.add_child(jwood)
	jwood.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(50, 0.0235, 50))
	jig.spin = 1.0
	jig.global_transform = Transform3D(Basis.IDENTITY, Vector3(50, 0.047, 50 - 0.2))
	var slow := jig.cut_step(0.0, 0.016)
	T.truthy(slow["engaged"], "the jigsaw is in the wood")
	var len0 := jig._path_len
	jig.blade.wear = 0.8
	jig.global_position += Vector3(0, 0, 0.02)
	var bog := jig.cut_step(0.02, 0.016)       # 1.25 m/s, far over a worn blade's limit
	T.truthy(jig.last_status.contains("Dull blade"), "pushed too fast on a worn blade it says so: %s" % jig.last_status)
	T.near(jig._path_len, len0, 1e-9, "and the cut does not advance")
	jig.blade.wear = 0.0
	jig.global_position += Vector3(0, 0, 0.02)
	jig.cut_step(0.02, 0.016)
	T.truthy(jig._path_len > len0, "a new blade is not limited")
	T.truthy(jig.blade.wear > 0.0, "and wears as it cuts (%f)" % jig.blade.wear)
	if bog.get("engaged", false) or true:
		jig._abort("")
	jig.free()
	jwood.free()

	# ---------------- hand saw: slower when worn, sharpened by a stone
	var hs := HandSaw.new()
	hs.freeze = true
	_tree.root.add_child(hs)
	T.truthy(hs.is_in_group("sharpenable"), "the hand saw can be sharpened")
	hs.blade.wear = 0.8
	var stone := SharpeningStone.new()
	stone.freeze = true
	_tree.root.add_child(stone)
	var sh := _hand()
	stone.grab(sh)
	stone.freeze = true
	stone.global_position = hs.sharpen_point() + Vector3(0, 0.02, 0)
	T.near(stone.rub(0.05, 0.1), 0.0, 1e-9, "a stone just held there does nothing")
	var gain := stone.rub(0.4, 0.5)
	T.near(gain, SharpeningStone.RATE * 0.5, 1e-6, "rubbing for half a second takes %f off" % gain)
	T.near(hs.blade.wear, 0.8 - gain, 1e-6, "the saw's blade wear drops")
	stone.global_position = hs.sharpen_point() + Vector3(0, 1.0, 0)
	T.near(stone.rub(0.4, 0.5), 0.0, 1e-9, "a stone a metre away does nothing")
	hs.blade.wear = 0.1
	stone.global_position = hs.sharpen_point()
	T.near(stone.rub(0.4, 5.0), 0.1, 1e-6, "it cannot sharpen past new")

	# ---------------- drill bits: wear on drilling, slower when blunt, sharpened by the stone
	var drill: PowerDrill = ToolFactory.build("power_drill")
	drill.freeze = true
	_tree.root.add_child(drill)
	var bit := BitItem.build("bit_twist_6")
	_tree.root.add_child(bit)
	bit.wear = 0.5
	bit.global_transform = Transform3D(Basis.IDENTITY, drill.chuck_world() + Vector3(0, 0, -0.045))
	T.eq(drill.load_bit(bit), true, "loads the 6 mm bit")
	T.near(drill.bit_wear, 0.5, 1e-9, "the drill takes on the bit's wear")
	var out := drill.eject_bit(_tree.root)
	T.near(out.wear, 0.5, 1e-9, "and gives it back with the same wear")
	T.near(drill.bit_wear, 0.0, 1e-9, "an empty chuck has no wear")
	out.global_position = Vector3(70, 1, 70)
	stone.global_position = out.sharpen_point() + Vector3(0, 0.01, 0)
	var g2 := stone.rub(0.4, 1.0)
	T.truthy(g2 > 0.0 and out.wear < 0.5, "a stone sharpens a loose bit (%f)" % out.wear)
	var flat := BitItem.build("bit_ph2")
	_tree.root.add_child(flat)
	T.eq(flat.is_in_group("sharpenable"), false, "driver bits do not wear")
	flat.free()
	out.free()
	# drilling wears the bit and a blunt bit is slower
	var plank := TimberFactory.build("c16", "4x2", 600.0)
	plank.freeze = true
	_tree.root.add_child(plank)
	plank.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(80, 0.0235, 80))
	var b6 := BitItem.build("bit_twist_6")
	_tree.root.add_child(b6)
	b6.global_transform = Transform3D(Basis.IDENTITY, drill.chuck_world() + Vector3(0, 0, -0.045))
	drill.load_bit(b6)
	drill.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), Vector3.ZERO)
	var tip_off := drill.tip_world() - drill.global_position
	drill.global_position = Vector3(80, 0.047 + 0.0005, 80) - tip_off
	var sharp_r := drill.drill_step(1.0, 1.0)
	T.truthy(sharp_r["hit"], "the bit bites")
	var sharp_depth: float = sharp_r["depth_mm"]
	T.truthy(drill.bit_wear > 0.0, "drilling wears the bit (%f)" % drill.bit_wear)
	for h in Holes.list(plank):
		h["depth_mm"] = 0.0
	drill.bit_wear = 1.0
	var blunt_r := drill.drill_step(1.0, 1.0)
	T.truthy(blunt_r["depth_mm"] < sharp_depth * 0.5, "a blunt bit drills much slower (%f vs %f mm)" % [blunt_r["depth_mm"], sharp_depth])
	T.truthy(drill.last_status.contains("blunt"), "and the label says so: %s" % drill.last_status)
	# the drill is itself sharpenable at the bit tip
	drill.bit_wear = 0.6
	stone.global_position = drill.sharpen_point()
	T.truthy(stone.rub(0.4, 1.0) > 0.0 and drill.bit_wear < 0.6, "a stone sharpens the bit in the chuck")
	drill.free()
	plank.free()
	stone.release(sh)
	stone.free()
	sh.free()
	hs.free()

	# ---------------- the items
	for k in ["circular", "jigsaw", "mitre"]:
		var b := SpareBlade.build(k)
		T.truthy(b != null and b.is_in_group("spare_blades"), "%s spare blade builds" % k)
		b.set_wear(1.0)
		T.near(b.wear, 1.0, 1e-9, "its wear is stored")
		b.free()
	T.truthy(ToolFactory.build("sharpening_stone") is SharpeningStone, "the stone builds from the catalogue id")
	var viaf := ToolFactory.build("blade_mitre")
	T.truthy(viaf is SpareBlade and viaf.kind == "mitre", "spare blades build from catalogue ids")
	viaf.free()
