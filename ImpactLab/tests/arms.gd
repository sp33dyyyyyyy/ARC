extends Node
## Arms test (headless, simulated headset): the new guns, melee weapons and flashlight, the
## virtual belt (draw / holster / swap hands), per-gun ammo, two-handed aiming, swing-speed
## melee damage and the VR-required screen. Hands are placed by script and the grip /
## trigger go through the same VrRig functions the OpenXR signals call, so this proves the
## game-side logic, not the headset or the controllers.
## Run: godot --headless --path . -- --test=arms --vrsim

var fails := 0
var total := 0
var pl: PlayerController
var rig: VrRig
var belt: VrBelt
var target: StaticBody3D

func check(name: String, ok: bool, info: String = "") -> void:
	total += 1
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func secs(t: float) -> void:
	await physics(int(t * 60.0))

func _ready() -> void:
	_go.call_deferred()

func hand_to(h: String, pos: Vector3) -> void:
	(rig.hands[h] as Node3D).global_position = pos
	(rig.aims[h] as Node3D).global_position = pos

func aim_level(h: String) -> void:
	(rig.hands[h] as Node3D).global_basis = Basis.IDENTITY
	(rig.aims[h] as Node3D).global_basis = Basis.IDENTITY

func squeeze(h: String) -> void:
	rig.analog(h, "grip", 1.0)
	await physics(3)

func release(h: String) -> void:
	rig.analog(h, "grip", 0.0)
	await physics(3)

func rest_hands() -> void:
	hand_to("left", rest("left"))
	hand_to("right", rest("right"))

func rest(h: String) -> Vector3:
	return home + Vector3(-0.22 if h == "left" else 0.22, 1.15, -0.3)

var home := Vector3.ZERO

## Draws belt slot i into hand h exactly like a player would.
func draw(i: int, h: String) -> void:
	if not Game.holstered and rig.item_hand == h:
		await holster(h)      # put the current item away first, as in the real game
	hand_to(h, belt.slot_world(i))
	await physics(2)
	await squeeze(h)
	await release(h)
	hand_to(h, rest(h))
	aim_level(h)
	await secs(0.3)

func holster(h: String) -> void:
	hand_to(h, belt.slot_world(3))
	await physics(2)
	await squeeze(h)
	await release(h)
	hand_to(h, rest(h))
	await physics(3)

func _make_target(at: Vector3) -> StaticBody3D:
	var src := GDScript.new()
	src.source_code = "extends StaticBody3D\nvar hits := []\nfunc apply_hit(pos, dir, impulse, damage, kind):\n\thits.append([damage, kind, impulse])\n"
	src.reload()
	var t := StaticBody3D.new()
	t.set_script(src)
	t.collision_layer = Layers.PROP
	t.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.0, 3.0, 0.2)
	cs.shape = bx
	t.add_child(cs)
	add_child(t)
	t.global_position = at
	return t

func hits() -> Array:
	return target.get("hits")

func _go() -> void:
	await physics(40)
	pl = Game.player
	rig = Vr.rig
	belt = Vr.belt
	var main = Game.main
	check("VR rig and belt exist in the simulation", Vr.active and rig != null and belt != null)
	pl.global_position = Vector3(0, 0.15, 30)
	rig.head.position = Vector3(0, 1.62, 0)
	rig.turn_yaw = 0.0
	await physics(40)
	home = Vector3(0, 0, 30)
	home = rig.head.global_position - Vector3(0, rig.head.position.y, 0)
	home.y = rig.origin.global_position.y
	rest_hands()
	aim_level("left")
	aim_level("right")
	await physics(10)

	# ---------------- content: every new item exists, is modelled and sounds
	var gun_ids := ["revolver", "smg", "shotgun", "rifle", "sniper", "lever_rifle"]
	var melee_ids := ["crowbar", "machete", "axe", "sledge"]
	for id in gun_ids:
		var d := ItemDB.get_def(id)
		var m := Models.build(id)
		check("%s: gun with a model, muzzle and no pistol 'mag' node" % id, bool(d.get("gun", false)) and m.get_node_or_null("muzzle") != null and m.get_node_or_null("mag") == null and m.get_child_count() > 6)
		check("%s: has its own gunshot sound" % id, Sfx._generate(str(d["sound"])).size() > 0, str(d["sound"]))
		check("%s: appears in the spawn catalogue" % id, ItemDB.get_def(id).has("category") and ItemDB.ids_in(str(d["category"])).has(id))
		m.free()
	for id in melee_ids:
		var d2 := ItemDB.get_def(id)
		var m2 := Models.build(id)
		check("%s: melee weapon with a model and a tip" % id, d2.has("melee") and m2.get_node_or_null("tip") != null and m2.get_child_count() > 3)
		m2.free()
	var fl := Models.build("flashlight")
	check("flashlight model has a lens and a spot light", fl.get_node_or_null("lens") != null and fl.get_node_or_null("light") is SpotLight3D)
	fl.free()
	check("revolver / smg / shotgun / rifle / sniper differ in stats", ItemDB.get_def("shotgun").get("pellets", 1) == 9 and ItemDB.get_def("smg").get("auto", false) and ItemDB.get_def("sniper")["damage"] > ItemDB.get_def("rifle")["damage"] and ItemDB.get_def("revolver")["mag"] == 6)

	# ---------------- the belt
	check("starts holstered, nothing in the hands", Game.holstered and pl.item == "" and pl.viewmodel.item_node == null, "item='%s'" % pl.item)
	check("belt shows the VR loadout", belt.slot_count() == Vr.LOADOUT.size() and belt.slot_id(0) == "pistol" and belt.slot_id(4) == "smg")
	var hip := belt.slot_world(0)
	var head_xz := Vector2(rig.head.global_position.x, rig.head.global_position.z)
	check("holsters sit around the waist, 0.2 m out", absf(Vector2(hip.x, hip.z).distance_to(head_xz) - VrBelt.RADIUS) < 0.02 and hip.y < rig.head.global_position.y - 0.4 and hip.y > rig.head.global_position.y - 0.9, "%.2f" % Vector2(hip.x, hip.z).distance_to(head_xz))
	var xs: Array[float] = []
	for i in belt.slot_count():
		xs.append(belt.slot_world(i).x)
	check("slot 0 is on the right hip, slot 1 on the left", belt.slot_world(0).x > head_xz.x + 0.1 and belt.slot_world(1).x < head_xz.x - 0.1)
	var spread_ok := true
	for i in belt.slot_count():
		for j in range(i + 1, belt.slot_count()):
			if belt.slot_world(i).distance_to(belt.slot_world(j)) < 0.09:
				spread_ok = false
	check("holsters do not overlap", spread_ok)

	# reaching to the hip draws
	hand_to("right", hip)
	await physics(3)
	check("hand at a holster is detected", belt.nearest_slot("right") == 0 and belt.nearest_slot("left") != 0)
	hand_to("right", rest("right"))
	await physics(2)
	check("hand away from the belt: no holster", belt.nearest_slot("right") == -1)
	await squeeze("right")
	check("grip away from the belt grabs (no draw)", Game.holstered and bool(pl._state.get("grab", false)))
	await release("right")
	await draw(0, "right")
	check("grip at the hip draws the pistol into the right hand", not Game.holstered and Game.current_item() == "pistol" and pl.item == "pistol" and rig.item_hand == "right")
	check("the viewmodel is the pistol and is in the hand", pl.viewmodel.item_node != null and pl.viewmodel.item_id == "pistol" and pl.viewmodel.item_node.global_position.distance_to(rig.hand_pos("right")) < 0.2)
	check("drawing does not also grab", not bool(pl._state.get("grab", false)))
	check("the drawn item's holster is empty", not (belt.get_node("Slot0") as Node3D).visible and (belt.get_node("Slot1") as Node3D).visible)

	# aiming and firing from the item hand
	target = _make_target(Vector3(rest("right").x, 1.1, home.z - 3.5))
	await physics(10)
	var pistol_ammo0: int = pl.combat.ammo
	rig.analog("right", "trigger", 1.0)
	await physics(4)
	rig.analog("right", "trigger", 0.0)
	await secs(0.5)
	check("pistol: one shot, one hit", pl.combat.ammo == pistol_ammo0 - 1 and hits().size() == 1, "ammo %d -> %d hits=%d" % [pistol_ammo0, pl.combat.ammo, hits().size()])
	check("shot is a bullet with the pistol's damage", hits().size() == 1 and hits()[0][1] == "bullet" and is_equal_approx(float(hits()[0][0]), 34.0))
	rig.analog("left", "trigger", 1.0)
	await physics(4)
	rig.analog("left", "trigger", 0.0)
	await secs(0.3)
	check("the other hand's trigger does nothing", hits().size() == 1)

	# holster
	hand_to("right", belt.slot_world(0))
	await physics(2)
	check("holster prompt is near", belt.nearest_slot("right") == 0)
	await squeeze("right")
	await release("right")
	hand_to("right", rest("right"))
	await secs(0.3)
	check("grip near a holster puts the item back", Game.holstered and pl.item == "" and pl.viewmodel.item_node == null and (belt.get_node("Slot0") as Node3D).visible)
	rig.analog("right", "trigger", 1.0)
	await physics(4)
	rig.analog("right", "trigger", 0.0)
	await physics(10)
	check("a holstered hand cannot shoot", hits().size() == 1)

	# swap hands
	await draw(1, "left")
	check("knife draws into the left hand", pl.item == "knife" and rig.item_hand == "left" and rig.aim_hand() == "left")
	check("aim camera follows the left hand", pl.cam.global_position.distance_to(rig.hand_pos("left")) < 0.01)
	check("left controller hidden, right visible", not (rig._visual["left"] as Node3D).visible and (rig._visual["right"] as Node3D).visible)
	await draw(0, "right")
	check("drawing with the other hand swaps the item over", pl.item == "pistol" and rig.item_hand == "right" and pl.cam.global_position.distance_to(rig.hand_pos("right")) < 0.01)
	rig.analog("right", "trigger", 1.0)
	await physics(4)
	rig.analog("right", "trigger", 0.0)
	await secs(0.5)
	check("right-hand pistol fires after the swap", hits().size() == 2 and pl.combat.ammo == pistol_ammo0 - 2)

	# per-gun ammo
	await draw(2, "right")
	check("revolver drawn with its own full cylinder", pl.item == "revolver" and pl.combat.ammo == 6, str(pl.combat.ammo))
	rig.analog("right", "trigger", 1.0)
	await physics(4)
	rig.analog("right", "trigger", 0.0)
	await secs(0.6)
	check("revolver: .44-class hit, 5 left", pl.combat.ammo == 5 and hits().size() == 3 and is_equal_approx(float(hits()[2][0]), 62.0), "ammo=%d hits=%d" % [pl.combat.ammo, hits().size()])
	await draw(0, "right")
	check("pistol keeps its own ammo", pl.item == "pistol" and pl.combat.ammo == pistol_ammo0 - 2, str(pl.combat.ammo))
	await draw(2, "right")
	check("revolver still has 5", pl.combat.ammo == 5)

	# every gun fires its own way
	var h0 := hits().size()
	await draw(4, "right")
	check("SMG drawn, 30 rounds", pl.item == "smg" and pl.combat.ammo == 30)
	rig.analog("right", "trigger", 1.0)
	await secs(0.5)
	rig.analog("right", "trigger", 0.0)
	await physics(10)
	var smg_shots := 30 - pl.combat.ammo
	check("SMG is full-auto: holding the trigger fires a burst", smg_shots >= 5 and hits().size() - h0 == smg_shots, "shots=%d hits=%d" % [smg_shots, hits().size() - h0])
	h0 = hits().size()
	await draw(5, "right")
	rig.analog("right", "trigger", 1.0)
	await physics(4)
	rig.analog("right", "trigger", 0.0)
	await secs(0.5)
	check("shotgun: one shell fires nine pellets", pl.item == "shotgun" and pl.combat.ammo == 7 and hits().size() - h0 == 9, "pellets=%d" % (hits().size() - h0))
	check("pellets are weak, a sniper round is not", float(hits()[h0][0]) <= 13.0 + 0.01)
	h0 = hits().size()
	await draw(6, "right")
	rig.analog("right", "trigger", 1.0)
	await secs(0.4)
	rig.analog("right", "trigger", 0.0)
	await physics(10)
	check("rifle: automatic, 29 damage", pl.item == "rifle" and hits().size() - h0 >= 3 and is_equal_approx(float(hits()[h0][0]), 29.0), "hits=%d" % (hits().size() - h0))

	# two-handed aiming
	check("not steadied while the free hand is away", not pl.two_handed)
	var main_p := rig.hand_pos("right")
	hand_to("left", main_p + Vector3(-0.1, -0.08, -0.4))
	await squeeze("left")
	check("free hand on a long gun steadies it", pl.two_handed and rig.two_hand_aiming())
	check("steadying does not open the button layer", not rig.chord)
	var want: Vector3 = (rig.hand_pos("left") - (rig.aims["right"] as Node3D).global_position).normalized()
	check("the aim runs along both hands", pl.cam_forward().dot(want) > 0.999, "%.4f" % pl.cam_forward().dot(want))
	check("the laser hides while two-handed", not (rig._laser["right"] as Node3D).visible)
	var sp2 := pl.combat._spread()
	await release("left")
	await physics(3)
	check("releasing the free hand drops the steady aim", not pl.two_handed and pl.combat._spread() > sp2 * 1.5)
	hand_to("left", rest("left"))
	aim_level("left")
	await physics(3)
	# a pistol is not two-handed: the free grip is the chord layer
	await draw(0, "right")
	await squeeze("left")
	check("free-hand grip with a pistol is the button chord", rig.chord and not pl.two_handed)
	await release("left")
	check("chord released", not rig.chord)

	# sniper and melee are added to belt slots through the hotbar
	Game.hotbar[7] = "sniper"
	Game.hotbar_changed.emit()
	await physics(3)
	check("belt rebuilds when the hotbar changes", belt.slot_id(7) == "sniper")
	h0 = hits().size()
	await draw(7, "right")
	rig.analog("right", "trigger", 1.0)
	await physics(4)
	rig.analog("right", "trigger", 0.0)
	await secs(0.5)
	check("sniper: one big hit", pl.item == "sniper" and hits().size() - h0 == 1 and is_equal_approx(float(hits()[h0][0]), 96.0) and pl.combat.ammo == 4)

	# ---------------- melee: hit strength follows swing speed
	target.global_position = Vector3(rest("right").x, 1.1, home.z - 1.45)
	for id in melee_ids:
		Game.hotbar[7] = id
		Game.hotbar_changed.emit()
		await physics(3)
		await draw(7, "right")
		check("%s drawn" % id, pl.item == id and pl.viewmodel.item_node != null)
		var base := ItemDB.get_def(id)
		var start := rest("right")
		hand_to("right", start)
		await secs(0.4)
		target.set("hits", [])
		# slow poke: no damage
		for k in 30:
			hand_to("right", start + Vector3(0, 0, -0.012 * k))
			await physics(1)
		check("%s: a slow push does no damage" % id, hits().size() == 0, "hits=%d" % hits().size())
		hand_to("right", start)
		await secs(0.5)
		# fast swing
		for k in 14:
			hand_to("right", start + Vector3(0, 0, -0.09 * k))
			await physics(1)
		var fast := hits().size()
		check("%s: a fast swing hits once" % id, fast >= 1 and str(hits()[0][1]) == str(base["melee"]), "hits=%d kind=%s" % [fast, str(hits()[0][1]) if fast > 0 else "-"])
		if fast > 0:
			check("%s: swing damage is within range" % id, float(hits()[0][0]) >= float(base["damage"]) * 0.45 - 0.01 and float(hits()[0][0]) <= float(base["damage"]) * 1.7 + 0.01, "%.1f of %.1f" % [float(hits()[0][0]), float(base["damage"])])
		hand_to("right", start)
		await secs(0.4)
	# fast beats medium
	Game.hotbar[7] = "bat"
	Game.hotbar_changed.emit()
	await physics(3)
	await draw(7, "right")
	var start2 := rest("right")
	var dmg := []
	for speed in [0.05, 0.12]:
		target.set("hits", [])
		hand_to("right", start2)
		await secs(0.6)
		for k in 14:
			hand_to("right", start2 + Vector3(0, 0, -speed * k))
			await physics(1)
		dmg.append(float(hits()[0][0]) if hits().size() > 0 else 0.0)
	check("a faster swing hits harder", dmg.size() == 2 and dmg[1] > dmg[0] and dmg[0] > 0.0, str(dmg))
	hand_to("right", start2)

	# ---------------- flashlight
	Game.hotbar[7] = "flashlight"
	Game.hotbar_changed.emit()
	await physics(3)
	await draw(7, "right")
	var light := pl.viewmodel.item_node.get_node_or_null("light") as Light3D
	check("flashlight drawn, off", pl.item == "flashlight" and light != null and not light.visible)
	rig.analog("right", "trigger", 1.0)
	await physics(4)
	rig.analog("right", "trigger", 0.0)
	await physics(4)
	check("trigger switches the flashlight on", light.visible and pl._flash_on)
	rig.analog("right", "trigger", 1.0)
	await physics(4)
	rig.analog("right", "trigger", 0.0)
	await physics(4)
	check("and off again", not light.visible and not pl._flash_on)
	rig.analog("right", "trigger", 1.0)
	await physics(4)
	rig.analog("right", "trigger", 0.0)
	await physics(4)
	await draw(0, "right")
	await draw(7, "right")
	var light2 := pl.viewmodel.item_node.get_node_or_null("light") as Light3D
	check("the light stays on when re-drawn", light2 != null and light2.visible)

	# ---------------- belt behaviour with the body
	var y0 := belt.slot_world(0)
	rig.head.position = Vector3(0, 1.0, 0)
	await physics(5)
	check("belt follows when you crouch", belt.slot_world(0).y < y0.y - 0.15, "%.2f -> %.2f" % [y0.y, belt.slot_world(0).y])
	rig.head.position = Vector3(0, 1.62, 0)
	await physics(5)
	var s_before := belt.slot_world(0)
	rig.head.rotation_degrees = Vector3(0, 12, 0)
	await secs(0.5)
	check("a small head turn does not drag the belt", belt.slot_world(0).distance_to(s_before) < 0.01)
	rig.head.rotation_degrees = Vector3(0, 90, 0)
	await secs(2.0)
	check("turning the body brings the belt round", absf(angle_difference(belt.yaw, rig.head.rotation.y)) < deg_to_rad(40.0), "%.0f deg off" % rad_to_deg(angle_difference(belt.yaw, rig.head.rotation.y)))
	rig.head.rotation_degrees = Vector3.ZERO
	await secs(2.0)

	# ---------------- menus block the belt
	hand_to("left", belt.slot_world(1))
	Game.holster()
	await physics(3)
	main.toggle_menu()
	await physics(6)
	await squeeze("left")
	await release("left")
	check("grip does not draw while a menu is open", Game.holstered)
	main.toggle_menu()
	await physics(6)
	hand_to("left", rest("left"))

	print("TEST SUMMARY arms %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
