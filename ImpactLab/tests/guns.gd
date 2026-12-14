extends Node
## Flat (PC) test of the new guns, melee weapons and the flashlight through the normal input
## actions: per-gun magazines, fire modes, pellets, reload, ADS, melee hits and the light.
## Run: godot --headless --path . -- --test=guns

var fails := 0
var total := 0
var pl: PlayerController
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
	bx.size = Vector3(4.0, 4.0, 0.2)
	cs.shape = bx
	t.add_child(cs)
	add_child(t)
	t.global_position = at
	return t

func hits() -> Array:
	return target.get("hits")

func equip(id: String) -> void:
	Game.add_to_hotbar(id)
	await secs(1.0)

func click() -> void:
	pl.press("attack", true)
	await physics(2)
	pl.press("attack", false)
	await secs(0.3)

func _go() -> void:
	await physics(40)
	pl = Game.player
	pl.global_position = Vector3(0, 0.15, 22)
	pl.velocity = Vector3.ZERO
	pl.set_look(0, 0)
	pl.release_inputs()
	await secs(1.0)
	target = _make_target(pl.global_position + Vector3(0, 1.0, -4.0))
	await secs(0.3)
	var def_ids := ["revolver", "smg", "shotgun", "rifle", "sniper", "lever_rifle"]
	# ---- every gun: its own magazine, fire, damage
	for id in def_ids:
		var d := ItemDB.get_def(id)
		await equip(id)
		check("%s equipped as a gun with a full magazine" % id, Game.current_item() == id and pl.combat.is_gun() and pl.combat.ammo == int(d["mag"]), str(pl.combat.ammo))
		check("%s: viewmodel and pose exist" % id, pl.viewmodel.item_node != null and pl.viewmodel.item_id == id and ViewModel.POSES.has(id))
		var h0 := hits().size()
		var a0: int = pl.combat.ammo
		await click()
		await secs(float(d["fire_delay"]) + 0.2)
		var pel := int(d.get("pellets", 1))
		check("%s: one click, one round, %d hit(s)" % [id, pel], pl.combat.ammo == a0 - 1 and hits().size() - h0 == pel, "ammo %d->%d hits=%d" % [a0, pl.combat.ammo, hits().size() - h0])
		check("%s: damage per hit %.0f" % [id, float(d["damage"])], hits().size() > h0 and is_equal_approx(float(hits()[h0][0]), float(d["damage"])))
	# ---- fire modes
	await equip("smg")
	var h1 := hits().size()
	var a1: int = pl.combat.ammo
	pl.press("attack", true)
	await secs(0.5)
	pl.press("attack", false)
	await secs(0.2)
	check("SMG: holding the button is full-auto", a1 - pl.combat.ammo >= 5 and hits().size() - h1 == a1 - pl.combat.ammo, "shots=%d" % (a1 - pl.combat.ammo))
	await equip("revolver")
	var a2: int = pl.combat.ammo
	pl.press("attack", true)
	await secs(1.2)
	pl.press("attack", false)
	await secs(0.2)
	check("revolver: holding the button fires once", a2 - pl.combat.ammo == 1, "shots=%d" % (a2 - pl.combat.ammo))
	# ---- per gun ammo
	var rev_left: int = pl.combat.ammo
	await equip("rifle")
	check("rifle has its own magazine (29 left after its test shot)", pl.combat.ammo == 29, str(pl.combat.ammo))
	await equip("revolver")
	check("revolver kept its rounds (%d)" % rev_left, pl.combat.ammo == rev_left, str(pl.combat.ammo))
	# ---- reload
	pl.press("reload", true)
	await physics(2)
	pl.press("reload", false)
	check("reload starts", pl.combat.reloading())
	await secs(float(ItemDB.get_def("revolver")["reload_time"]) + 0.5)
	check("revolver reloads to 6", pl.combat.ammo == 6 and not pl.combat.reloading(), str(pl.combat.ammo))
	# ---- ADS tightens spread; threat check
	await equip("rifle")
	pl.press("aim", true)
	await secs(0.6)
	var sp_ads := pl.combat._spread()
	pl.press("aim", false)
	await secs(0.6)
	var sp_hip := pl.combat._spread()
	check("aiming down sights tightens the spread", sp_ads < sp_hip * 0.5, "%.4f vs %.4f" % [sp_ads, sp_hip])
	# ---- empty magazine clicks and auto reloads
	await equip("sniper")
	for k in 5:
		await click()
		await secs(1.2)
	check("sniper emptied after 5 shots (auto reload starts)", pl.combat.ammo == 0 or pl.combat.reloading(), str(pl.combat.ammo))
	await secs(4.0)
	check("sniper auto-reloaded", pl.combat.ammo == 5, str(pl.combat.ammo))
	# ---- melee
	target.global_position = pl.global_position + Vector3(0, 1.0, -1.2)
	await secs(0.3)
	for id in ["crowbar", "machete", "axe", "sledge"]:
		var d2 := ItemDB.get_def(id)
		await equip(id)
		target.set("hits", [])
		await click()
		await secs(1.2)
		check("%s: a swing hits (%s, %.0f)" % [id, str(d2["melee"]), float(d2["damage"])], hits().size() >= 1 and str(hits()[0][1]) == str(d2["melee"]) and is_equal_approx(float(hits()[0][0]), float(d2["damage"])), "hits=%d" % hits().size())
	# ---- flashlight
	await equip("flashlight")
	var light := pl.viewmodel.item_node.get_node_or_null("light") as Light3D
	check("flashlight starts off", light != null and not light.visible)
	await click()
	check("click turns the flashlight on", light.visible and pl._flash_on)
	await click()
	check("click turns it off", not light.visible)
	await click()
	await equip("pistol")
	await equip("flashlight")
	var light2 := pl.viewmodel.item_node.get_node_or_null("light") as Light3D
	check("the light is still on after switching away and back", light2 != null and light2.visible)
	print("TEST SUMMARY guns %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
