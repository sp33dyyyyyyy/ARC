class_name ToolFactory
extends RefCounted
## Builds tools, equipment and power gear by id. Each takes one ObjectBudget slot (the tape's hook rides along free).

static func _instance(tool_id: String) -> Grabbable:
	match tool_id:
		"hand_saw": return HandSaw.new()
		"tape": return TapeMeasure.new()
		"pencil": return PencilTool.new()
		"spirit_level": return SpiritLevelTool.new()
		"workbench": return Workbench.new()
		"sawhorse": return Sawhorse.new()
		"hammer": return Hammer.new()
		"screwdriver": return Screwdriver.new()
		"power_drill": return PowerDrill.new()
		"circular_saw": return CircularSaw.new()
		"jigsaw": return Jigsaw.new()
		"impact_driver": return ImpactDriver.new()
		"nail_gun": return NailGun.new()
		"angle_grinder": return AngleGrinder.new()
		"sander": return Sander.new()
		"router": return WoodRouter.new()
		"charger": return Charger.new()
		"scaffold_section": return ScaffoldSection.new()
		"scaffold_deck": return ScaffoldDeck.new()
		"tie_strap": return TieStrap.new()
		"brick", "aircrete_block":
			var mu := MasonryUnit.new()
			mu.setup(tool_id)
			return mu
		"concrete_15", "concrete_20", "concrete_30", "concrete_40":
			var cb := ConcreteBucket.new()
			cb.setup(tool_id)
			return cb
		"concrete_mould": return ConcreteMould.new()
		"clamp": return Clamp.new()
		"hand_plane": return HandPlane.new()
		"mitre_saw": return MitreSaw.new()
		"tool_cart", "hand_truck":
			var ct := Cart.new()
			ct.setup(tool_id)
			return ct
		"rebar_1m2", "rebar_2m4":
			var rb := Rebar.new()
			rb.setup(1.2 if tool_id == "rebar_1m2" else 2.4)
			return rb
		"mortar_bag": return MortarBag.new()
		"mortar_bucket": return MortarBucket.new()
		"trowel": return Trowel.new()
		"broom": return Broom.new()
		"bit_case": return BitCase.new()
		"rope": return Rope.new()
		"paint_roller": return PaintRoller.new()
		"ratchet", "spanner":
			var wr := Wrench.new()
			wr.setup(tool_id)
			return wr
		"joist_hanger", "angle_bracket", "strap_300", "gusset_plate":
			var cn := Connector.new()
			cn.setup(tool_id)
			return cn
		"sharpening_stone": return SharpeningStone.new()
		"blade_circular", "blade_jigsaw", "blade_mitre":
			var sb := SpareBlade.new()
			sb.setup(tool_id.trim_prefix("blade_"))
			return sb
		"ladder_step_1m3", "ladder_step_1m7", "ladder_straight_2m1":
			var lad := Ladder.new()
			lad.setup(tool_id)
			return lad
		"battery_2ah":
			var b := BatteryPack.new()
			b.setup(2.0)
			return b
		"battery_4ah":
			var b4 := BatteryPack.new()
			b4.setup(4.0)
			return b4
	if tool_id.begins_with("nut_m") or tool_id.begins_with("washer_m"):
		var hw := Hardware.new()
		hw.setup("nut" if tool_id.begins_with("nut_") else "washer", int(tool_id.split("_m")[1]))
		return hw
	if tool_id.begins_with("paint_") and Paint.COLOURS.has(tool_id.trim_prefix("paint_")):
		var tin := PaintTin.new()
		tin.setup(tool_id.trim_prefix("paint_"))
		return tin
	if tool_id.begins_with("safety_"):
		var si := SafetyItem.new()
		si.setup(tool_id.trim_prefix("safety_"))
		return si
	if tool_id.begins_with("test_weight_"):
		var w := TestWeight.new()
		w.setup(int(tool_id.trim_prefix("test_weight_")))
		return w
	if BitItem.SPECS.has(tool_id):
		var bit := BitItem.new()
		bit.setup(BitItem.SPECS[tool_id])
		return bit
	return null

static func build(tool_id: String) -> Grabbable:
	var g := _instance(tool_id)
	if g == null:
		return null
	if not ObjectBudget.try_acquire():
		g.free()
		return null
	g.set_meta("tool_id", tool_id)
	g.tree_exiting.connect(ObjectBudget.release, CONNECT_ONE_SHOT)
	if g is Ladder:
		g.apply_spawn_pose()
	return g

## A frozen, non-simulated copy of a tool for the catalogue preview (no budget slot, no physics).
static func build_preview(tool_id: String) -> Node3D:
	var g := _instance(tool_id)
	if g == null:
		return null
	g.freeze = true
	g.gravity_scale = 0.0
	g.process_mode = Node.PROCESS_MODE_DISABLED
	for c in g.get_children():
		if c is CollisionShape3D:
			c.disabled = true
	if g is TapeMeasure:
		g.hook.free()
		g.hook = null
	return g
