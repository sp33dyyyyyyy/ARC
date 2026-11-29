extends RefCounted
## The drill bit case: swapping bits by touching the chuck to them, and stowing bits back.

var _tree: SceneTree

func _place_drill_over(drill: PowerDrill, case: BitCase, slot: int) -> void:
	drill.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.RIGHT), Vector3.ZERO)
	var off := drill.chuck_world() - drill.global_position
	drill.global_position = case.shank_world(slot) - off + Vector3(0, 0.01, 0)

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	Settings.set_value("battery_infinite", true)
	var case := ToolFactory.build("bit_case") as BitCase
	case.freeze = true
	_tree.root.add_child(case)
	case.global_position = Vector3(0, 1, 0)
	T.truthy(case != null and case.is_in_group("bit_cases"), "the case builds")
	T.eq(case.slots.size(), 7, "seven slots")
	T.eq(case.present_count(), 7, "all full to start")
	T.eq(BitCase.SLOT_IDS, ["bit_twist_3", "bit_twist_4", "bit_twist_6", "bit_twist_8", "bit_twist_10", "bit_ph2", "bit_hex"], "3, 4, 6, 8, 10 mm, PH2 and hex")
	T.eq(ItemDB.catalogue_entry("tool:bit_case").size() > 0, true, "it is in the catalogue")
	T.truthy(case.find_children("*", "Node3D", true, false).size() >= 20, "with models of the bits standing in it")
	T.truthy(case.shank_world(2).y > case.global_position.y + 0.05, "the bits stand with their shanks above the case")

	var drill: PowerDrill = ToolFactory.build("power_drill")
	drill.freeze = true
	_tree.root.add_child(drill)
	T.truthy(drill.is_in_group("power_drills"), "drills are found by the case")
	T.truthy(drill.bit.is_empty(), "the drill has no bit")

	# an empty chuck takes the 6 mm bit
	_place_drill_over(drill, case, 2)
	var slot := case.try_swap(drill)
	T.eq(slot, 2, "touching the chuck to the 6 mm bit's shank swaps it in")
	T.eq(drill.bit["id"], "bit_twist_6", "the chuck has the 6 mm bit")
	T.eq(case.slots[2]["present"], false, "and its slot is empty")
	T.eq(case.present_count(), 6, "six left in the case")
	T.truthy(drill.last_status.contains("Loaded"), "the drill says what it loaded: %s" % drill.last_status)

	# wear goes with the bit
	drill.bit_wear = 0.4
	_place_drill_over(drill, case, 3)
	var swapped := case.try_swap(drill)
	T.eq(swapped, 3, "touching the 8 mm bit swaps again")
	T.eq(drill.bit["id"], "bit_twist_8", "the chuck now has the 8 mm bit")
	T.eq(case.slots[2]["present"], true, "the 6 mm bit went back into its own slot")
	T.near(float(case.slots[2]["wear"]), 0.4, 1e-9, "with its wear")
	T.near(drill.bit_wear, 0.0, 1e-9, "and the new bit is new")
	T.eq(case.present_count(), 6, "still six in the case")

	# a held-up drill (pointing sideways) does not swap
	drill.global_transform = Transform3D(Basis.looking_at(Vector3.RIGHT, Vector3.UP), Vector3.ZERO)
	var off := drill.chuck_world() - drill.global_position
	drill.global_position = case.shank_world(0) - off
	T.eq(case.try_swap(drill), -1, "a drill held sideways does not pick a bit out")
	# away from the bits does nothing
	_place_drill_over(drill, case, 0)
	drill.global_position += Vector3(0, 0.3, 0)
	T.eq(case.try_swap(drill), -1, "a drill held well above the bits does nothing")
	# an empty slot gives nothing
	case.take(4)
	_place_drill_over(drill, case, 4)
	T.eq(case.try_swap(drill), -1, "the shank of a taken bit is not there to touch")
	T.eq(case.take(4), {}, "taking from an empty slot gives nothing")
	T.eq(case.take(99), {}, "and so does a slot that does not exist")

	# driver bits swap in too
	_place_drill_over(drill, case, 5)
	T.eq(case.try_swap(drill), 5, "the PH2 driver bit swaps in")
	T.eq(drill.has_driver_bit(), true, "and the drill can drive screws")
	_place_drill_over(drill, case, 6)
	T.eq(case.try_swap(drill), 6, "so does the hex socket")
	T.eq(drill.bit.get("drive", ""), "hex", "and it drives hex heads")
	T.eq(case.slots[5]["present"], true, "the PH2 went home")

	# swapping while the old bit's slot is occupied: it drops out beside the case instead of vanishing
	var intruder := BitItem.build("bit_hex")
	_tree.root.add_child(intruder)
	intruder.freeze = true
	intruder.global_position = Vector3(5, 5, 5)
	# fill the hex slot with a second hex bit by hand (so the one in the chuck has nowhere to go)
	case.stow(BitItem.SPECS["bit_hex"], 0.0)
	T.eq(case.slots[6]["present"], true, "the hex slot is occupied again")
	var loose_before := _tree.get_nodes_in_group("bits").size()
	_place_drill_over(drill, case, 0)
	T.eq(case.try_swap(drill), 0, "the 3 mm bit swaps in")
	T.eq(_tree.get_nodes_in_group("bits").size(), loose_before + 1, "the hex bit that had no slot to go to dropped out as a loose bit")
	for b in _tree.get_nodes_in_group("bits"):
		b.free()

	# stowing loose bits
	var loose := BitItem.build("bit_twist_10")
	_tree.root.add_child(loose)
	loose.freeze = true
	loose.wear = 0.7
	loose.global_position = case.global_position + Vector3(case.slot_x(4), BitCase.SLOT_Y + 0.02, 0)
	case._physics_process(0.016)
	T.eq(case.slots[4]["present"], true, "a loose 10 mm bit touched to its slot stows itself")
	T.near(float(case.slots[4]["wear"]), 0.7, 1e-9, "keeping its wear")
	T.eq(_tree.get_nodes_in_group("bits").size(), 0, "and leaves the world")
	var wrong := BitItem.build("bit_twist_4")
	_tree.root.add_child(wrong)
	wrong.freeze = true
	case.take(1)
	wrong.global_position = case.global_position + Vector3(case.slot_x(6), BitCase.SLOT_Y + 0.02, 0)
	case._cool = 0.0
	case._physics_process(0.016)
	T.eq(case.slots[1]["present"], false, "a bit that is not near its own slot does not stow")
	wrong.free()

	# the real physics path with a held drill
	var hand := Node3D.new()
	_tree.root.add_child(hand)
	drill.holders.append(hand)
	case._cool = 0.0
	_place_drill_over(drill, case, 2)
	case._physics_process(0.016)
	T.truthy(drill.bit.get("id", "") == "bit_twist_6" or case._cool > 0.0, "a held drill over the case swaps by itself in the physics step")
	drill.holders.clear()
	hand.free()
	case.free()
	drill.free()
	for n in _tree.get_nodes_in_group("bits"):
		n.free()
