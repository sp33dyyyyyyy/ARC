extends RefCounted
## Safety kit: wearing and taking off, each hazard with and without its protection, muffled hearing, splinters,
## kickback, and the kit items with their premade models.

class FakeHand extends Node3D:
	var pulses := 0
	var grip_now := false
	var held_item: Grabbable = null
	func _ready() -> void:
		add_to_group("hands")
	func pulse(_a: float, _s: float) -> void:
		pulses += 1
	func gripped_this_frame() -> bool:
		return grip_now
	func held() -> Grabbable:
		return held_item
	func grab_object(g: Grabbable) -> void:
		held_item = g
		g.grab(self)
	func trigger_value() -> float:
		return 0.0

var _tree: SceneTree

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var cam := Camera3D.new()
	_tree.root.add_child(cam)
	cam.global_position = Vector3(0, 1.6, 0)
	cam.current = true
	var sf := Safety.new()
	_tree.root.add_child(sf)
	T.truthy(Safety.instance == sf, "the safety node is the instance")

	# ---------------- wearing
	T.eq(Safety.has("helmet"), false, "nothing is worn at the start")
	T.eq(sf.put_on("helmet"), true, "the hard hat goes on")
	T.eq(sf.put_on("helmet"), false, "and cannot go on twice")
	T.eq(Safety.has("helmet"), true, "has() sees it")
	sf.put_on("gloves")
	T.eq(sf.worn_text(), "Hard hat, Work gloves", "the worn list reads in a fixed order")
	T.eq(sf.last_worn(), "gloves", "the last item put on comes off first")
	T.eq(sf.take_off("gloves"), true, "gloves come off")
	T.eq(sf.take_off("gloves"), false, "not twice")
	T.eq(sf.put_on("wellies"), false, "unknown kit is refused")
	sf.take_off("helmet")

	# ---------------- dust
	sf.dust = 0.0
	sf.add_dust(0.5)
	T.near(sf.dust, 0.5, 1e-6, "dust adds up")
	sf.dust = 0.0
	sf.put_on("mask")
	sf.add_dust(0.5)
	T.near(sf.dust, 0.5 * Safety.MASK_DUST, 1e-6, "a dust mask lets only a small share through")
	sf.take_off("mask")
	sf.dust = 0.0
	Safety.dust_burst(Vector3(0, 1.6, -0.3), 0.4)
	T.truthy(sf.dust > 0.1, "a cut close to your head fills the air (%f)" % sf.dust)
	var near_dust := sf.dust
	sf.dust = 0.0
	Safety.dust_burst(Vector3(0, 1.6, -3.0), 0.4)
	T.near(sf.dust, 0.0, 1e-9, "a cut across the room does not reach you")
	sf.dust = 0.5
	sf._physics_process(2.0)
	T.truthy(sf.dust < 0.5 and sf.dust > 0.4, "the haze clears slowly (%f)" % sf.dust)
	T.truthy(near_dust > 0.0, "near dust recorded")

	# ---------------- noise and muffled hearing
	sf.hearing = 0.0
	sf.add_noise(0.2, 10.0)
	T.near(sf.hearing, 0.0, 1e-9, "quiet sounds do no harm")
	sf.add_noise(0.8, 1.0)
	T.near(sf.hearing, (0.8 - Safety.NOISE_FLOOR) * Safety.HEARING_GAIN, 1e-6, "loud noise muffles hearing")
	sf.hearing = 0.0
	sf.put_on("ear")
	sf.add_noise(0.8, 1.0)
	T.near(sf.hearing, 0.0, 1e-9, "ear defenders bring 0.8 below the harm threshold")
	sf.take_off("ear")
	sf.hearing = 0.0
	T.near(sf.cutoff_hz(), 20000.0, 0.01, "normal hearing: no filtering")
	sf.hearing = 1.0
	T.near(sf.cutoff_hz(), Safety.LOWPASS_MIN_HZ, 0.01, "worst muffling is a little, not total")
	T.truthy(Safety.LOWPASS_MIN_HZ >= 2000.0, "speech frequencies stay audible")
	sf._physics_process(0.016)
	var found_lp := false
	for i in AudioServer.get_bus_effect_count(0):
		var fx := AudioServer.get_bus_effect(0, i)
		if fx is AudioEffectLowPassFilter:
			found_lp = true
			T.truthy((fx as AudioEffectLowPassFilter).cutoff_hz < 20000.0, "the master bus filter follows the hearing (%f Hz)" % (fx as AudioEffectLowPassFilter).cutoff_hz)
	T.truthy(found_lp, "a low-pass filter sits on the master bus")
	sf.hearing = 0.0
	# a running saw next to the head muffles hearing over time
	var saw := CircularSaw.new()
	saw.freeze = true
	_tree.root.add_child(saw)
	saw.global_position = Vector3(0, 1.4, -0.4)
	saw.spin = 1.0
	T.truthy(saw.is_in_group("noisy"), "the circular saw is a noise source")
	T.near(saw.noise_now(), 1.0, 1e-6, "spun up it is as loud as it gets")
	for i in 120:
		sf._physics_process(0.1)
		saw.spin = 1.0
	T.truthy(sf.hearing > 0.05, "twelve seconds beside a running saw muffles hearing (%f)" % sf.hearing)
	var bare := sf.hearing
	sf.hearing = 0.0
	sf.put_on("ear")
	for i in 120:
		sf._physics_process(0.1)
		saw.spin = 1.0
	T.truthy(sf.hearing < bare * 0.2, "with ear defenders much less (%f vs %f)" % [sf.hearing, bare])
	sf.take_off("ear")
	saw.free()
	for tool_id in ["jigsaw", "mitre_saw", "angle_grinder", "router", "sander", "nail_gun", "power_drill", "impact_driver", "screwdriver"]:
		var t := ToolFactory.build(tool_id)
		T.truthy(t != null and t.is_in_group("noisy") and t.noise_now() >= 0.0, "%s is a noise source that is quiet when idle" % tool_id)
		if t != null:
			T.eq(t.noise_now(), 0.0, "%s is silent when idle" % tool_id)
			t.free()

	# ---------------- flash from sparks
	sf.flash = 0.0
	Safety.spark_burst(Vector3(0, 1.6, -0.3), 0.5)
	T.truthy(sf.flash > 0.3, "sparks in your face dazzle you (%f)" % sf.flash)
	sf.flash = 0.0
	sf.put_on("goggles")
	Safety.spark_burst(Vector3(0, 1.6, -0.3), 0.5)
	T.truthy(sf.flash < 0.05, "goggles stop it (%f)" % sf.flash)
	sf.take_off("goggles")
	sf.flash = 0.0
	Safety.spark_burst(Vector3(0, 1.6, -2.0), 0.5)
	T.near(sf.flash, 0.0, 1e-9, "sparks across the room do nothing")
	sf.flash = 1.0
	sf._physics_process(0.5)
	T.truthy(sf.flash < 0.6, "the flash fades quickly")

	# ---------------- knocks on the head
	sf.knock = 0.0
	T.near(sf.bonk(0.5, 0.2), 0.0, 1e-9, "a feather landing is not a knock")
	var hard := sf.bonk(6.0, 4.0)
	T.truthy(hard > 0.9, "a 4 kg piece at 6 m/s is a proper knock (%f)" % hard)
	sf.knock = 0.0
	sf.put_on("helmet")
	var soft := sf.bonk(6.0, 4.0)
	T.truthy(soft < 0.2 and soft > 0.0, "a hard hat reduces it to a clonk (%f)" % soft)
	sf.take_off("helmet")
	# a falling board that really lands on the head
	sf.knock = 0.0
	var plank := TimberFactory.build("c16", "4x2", 1800.0)
	_tree.root.add_child(plank)
	plank.global_position = Vector3(0, 1.7, 0)
	plank.linear_velocity = Vector3(0, -4.0, 0)
	sf._check_head_hits(Vector3(0, 1.6, 0))
	T.truthy(sf.knock > 0.2, "the head check picks up a falling board (%f)" % sf.knock)
	var again := sf.knock
	sf._check_head_hits(Vector3(0, 1.6, 0))
	T.near(sf.knock, again, 1e-9, "and does not hit twice for the same board")
	plank.free()

	# ---------------- splinters
	var h1 := FakeHand.new()
	_tree.root.add_child(h1)
	var rough := TimberFactory.build("c16", "4x2", 600.0)
	_tree.root.add_child(rough)
	rough.freeze = true
	rough.grab(h1)
	T.eq(sf.splinters, 1, "gripping rough timber bare-handed gives a splinter")
	T.truthy(h1.pulses >= 1, "and stings the hand")
	T.truthy(sf.message.contains("splinter"), "and says so: %s" % sf.message)
	rough.release(h1)
	rough.grab(h1)
	T.eq(sf.splinters, 1, "not again straight away")
	rough.release(h1)
	var h2 := FakeHand.new()
	_tree.root.add_child(h2)
	sf.put_on("gloves")
	rough.grab(h2)
	T.eq(sf.splinters, 1, "gloves stop splinters")
	rough.release(h2)
	sf.take_off("gloves")
	Sanding.set_smoothness(rough, 0.6)
	var h3 := FakeHand.new()
	_tree.root.add_child(h3)
	rough.grab(h3)
	T.eq(sf.splinters, 1, "sanded wood does not splinter")
	rough.release(h3)
	var steel := Rebar.new()
	steel.setup(1.2)
	steel.freeze = true
	_tree.root.add_child(steel)
	var h4 := FakeHand.new()
	_tree.root.add_child(h4)
	steel.grab(h4)
	T.eq(sf.splinters, 1, "steel does not splinter")
	steel.free()
	rough.free()
	for h in [h1, h2, h3, h4]:
		h.free()

	# ---------------- kickback
	T.near(Safety.kickback_factor(), 1.0, 1e-9, "bare hands take the full jolt")
	sf.put_on("gloves")
	T.near(Safety.kickback_factor(), 0.5, 1e-9, "gloves halve the jolt")
	sf.take_off("gloves")
	var ks := CircularSaw.new()
	ks.freeze = true
	_tree.root.add_child(ks)
	var kh := FakeHand.new()
	_tree.root.add_child(kh)
	ks.holders.append(kh)
	var piece := TimberFactory.build("c16", "4x2", 600.0)
	_tree.root.add_child(piece)
	ks._kickback(piece)
	T.truthy(kh.pulses >= 1, "a kickback jolts the hand")
	T.truthy(ks.status_text().contains("KICKBACK"), "and says so: %s" % ks.status_text())
	T.truthy(ks._locked_out == piece, "the saw is thrown out of the cut and must be pulled clear")
	ks.holders.clear()
	ks.free()
	piece.free()
	kh.free()

	# ---------------- overlay colours
	sf.dust = 0.0
	sf.flash = 0.0
	sf.knock = 0.0
	T.near(sf.overlay_colour().a, 0.0, 1e-9, "nothing wrong, no overlay")
	sf.dust = 1.0
	T.near(sf.overlay_colour().a, 0.55, 1e-6, "full dust is a 55% tan haze")
	sf.flash = 0.9
	T.truthy(sf.overlay_colour().r > 0.99 and sf.overlay_colour().a > 0.89, "a flash goes white")
	sf.flash = 0.0
	sf.dust = 0.0

	# ---------------- the kit items
	for kind in Safety.KINDS:
		var it := SafetyItem.build(kind)
		T.truthy(it != null, "%s builds" % kind)
		T.truthy(it.get_child_count() >= 2, "%s has a model and a collider" % kind)
		if SafetyItem.MODELS.has(kind):
			T.truthy(it.find_children("*", "MeshInstance3D", true, false).size() > 0, "%s uses the premade model" % kind)
		it.free()
	var ppe_entries := ItemDB.catalogue().filter(func(e): return e["category"] == "Safety")
	T.eq(ppe_entries.size(), 6, "five kit items and the broom on the Safety page")
	var viaf := ToolFactory.build("safety_goggles")
	T.truthy(viaf is SafetyItem and viaf.kind == "goggles", "the tool factory builds the goggles")
	viaf.free()

	# put on by bringing to the head
	var hat := SafetyItem.build("helmet")
	_tree.root.add_child(hat)
	var hh := FakeHand.new()
	_tree.root.add_child(hh)
	hh.grab_object(hat)
	hat.freeze = true
	hat.global_position = Vector3(0, 0.5, -1.0)
	hat._try_wear()
	T.eq(Safety.has("helmet"), false, "far from the head it stays in the hand")
	hat.global_position = Vector3(0, 1.62, -0.05)
	hat._try_wear()
	T.eq(Safety.has("helmet"), true, "brought to the head it goes on")
	T.eq(hat.is_inside_tree(), false, "and the item leaves the world")
	hat.free()
	T.truthy(hh.held_item == null or not is_instance_valid(hh.held_item) or not hh.held_item.is_held(), "the hand lets go")

	# take off by gripping at the head with an empty hand
	hh.held_item = null
	hh.global_position = Vector3(0, 1.62, -0.1)
	hh.grip_now = true
	sf._check_take_off(Vector3(0, 1.6, 0))
	T.eq(Safety.has("helmet"), false, "gripping at the head with an empty hand takes the hat off")
	T.truthy(hh.held_item is SafetyItem and hh.held_item.kind == "helmet", "and puts it in that hand")
	hh.held_item.release(hh)
	hh.held_item.free()
	hh.grip_now = false

	# gloves go on at the other hand
	var gl := SafetyItem.build("gloves")
	_tree.root.add_child(gl)
	var left := FakeHand.new()
	_tree.root.add_child(left)
	var right := FakeHand.new()
	_tree.root.add_child(right)
	left.global_position = Vector3(-0.3, 1.0, -0.3)
	right.global_position = Vector3(0.3, 1.0, -0.3)
	right.grab_object(gl)
	gl.freeze = true
	gl.global_position = Vector3(0.3, 1.0, -0.3)
	gl._try_wear()
	T.eq(Safety.has("gloves"), false, "gloves far from the other hand do not go on")
	left.global_position = Vector3(0.38, 1.0, -0.3)
	gl._try_wear()
	T.eq(Safety.has("gloves"), true, "bring the other hand to them and they go on")
	gl.free()
	right.grip_now = true
	left.grip_now = false
	right.held_item = null
	left.global_position = Vector3(0.35, 1.0, -0.3)
	right.global_position = Vector3(0.3, 1.0, -0.3)
	sf._check_take_off(Vector3(0, 1.6, 0))
	T.eq(Safety.has("gloves"), false, "gripping at the other hand takes the gloves off")
	if right.held_item != null:
		right.held_item.release(right)
		right.held_item.free()
	for h in [hh, left, right]:
		h.free()
	sf.free()
	cam.free()
	T.truthy(Safety.instance == null, "removing the safety node clears the instance")
	for i in AudioServer.get_bus_effect_count(0):
		T.truthy(not (AudioServer.get_bus_effect(0, i) is AudioEffectLowPassFilter), "the filter is removed with it")
