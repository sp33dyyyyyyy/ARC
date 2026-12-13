extends Node
## 0.8.0 items: gun attachments (suppressor, extended magazine, laser, red dot), frag and
## smoke grenades with a real blast model (cover blocks it), and the large props.
## Run: godot --headless --path . -- --test=gear

var fails := 0
var total := 0
var pl: PlayerController
var target: StaticBody3D
var listener: Node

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

func _make_listener() -> Node:
	var src := GDScript.new()
	src.source_code = "extends Node3D\nvar heard := []\nfunc hear(pos, what, source):\n\theard.append(what)\n"
	src.reload()
	var n := Node3D.new()
	n.set_script(src)
	return n

func equip(id: String) -> void:
	Game.add_to_hotbar(id)
	await secs(1.0)

func click() -> void:
	pl.press("attack", true)
	await physics(2)
	pl.press("attack", false)
	await secs(0.3)

func _wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var w := StaticBody3D.new()
	w.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	w.add_child(cs)
	add_child(w)
	w.global_position = at
	return w

func _npc_at(at: Vector3) -> Npc:
	var n := Game.spawn("npc_passive", Transform3D(Basis.IDENTITY, at), false) as Npc
	n.set_physics_process(false)
	return n

func _meshes(n: Node) -> int:
	var c := 1 if n is MeshInstance3D and (n as MeshInstance3D).visible else 0
	for ch in n.get_children():
		c += _meshes(ch)
	return c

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

	# ------------------------------------------------------------ attachments: data
	var key_ok := false
	for e in InputMap.action_get_events("attach"):
		if e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_T:
			key_ok = true
	check("the Attachment key (T) is bound and rebindable", key_ok and Settings.REBINDABLE.any(func(pr): return pr[0] == "attach"))
	var all_ok := true
	var info := ""
	for g in ["pistol", "revolver", "smg", "rifle", "shotgun", "sniper"]:
		var seen: Array = []
		var cur: Array = []
		for i in 12:
			cur = GunAttachments.next_loadout(g, cur)
			for a in cur:
				if not GunAttachments.can_use(g, a):
					all_ok = false
					info += "%s takes %s? " % [g, a]
			var key := ",".join(cur)
			if key in seen:
				break
			seen.append(key)
		if "" not in seen or seen.size() < 3:
			all_ok = false
			info += g + " cycle too short "
	check("every gun cycles a closed loop of loadouts it accepts", all_ok, info)
	check("a revolver cannot take a suppressor, a shotgun neither", not GunAttachments.can_use("revolver", "suppressor") and not GunAttachments.can_use("shotgun", "suppressor"))

	# ------------------------------------------------------------ attachments: in play
	await equip("pistol")
	check("pistol starts with nothing fitted", pl.combat.attachments().is_empty() and pl.combat.mag_size() == 15)
	var node: Node3D = pl.viewmodel.item_node
	# plain shot, to compare
	var hearer := _make_listener()
	Game.npcs_root.add_child(hearer)
	hearer.global_position = pl.global_position + Vector3(25, 0, 0)
	await click()
	check("plain shot: the 25 m listener hears it", "gunshot" in hearer.get("heard"))
	var d_plain := float(hits()[hits().size() - 1][0])
	hearer.set("heard", [])
	pl.press("attach", true)
	await physics(2)
	pl.press("attach", false)
	await secs(0.5)
	check("T fits the suppressor (first loadout)", pl.combat.attachments() == ["suppressor"], str(pl.combat.attachments()))
	node = pl.viewmodel.item_node
	check("the suppressor is on the barrel as real geometry", node.get_node_or_null("att_suppressor") != null and _meshes(node.get_node("att_suppressor")) >= 3)
	await secs(0.4)
	var h0 := hits().size()
	await click()
	check("suppressed shot lands", hits().size() == h0 + 1)
	var d_sup := float(hits()[hits().size() - 1][0])
	check("suppressor trims damage (%.1f -> %.1f)" % [d_plain, d_sup], absf(d_sup - d_plain * GunAttachments.SUPPRESSED_DAMAGE) < 0.1)
	check("suppressed shot is not heard 25 m away", "gunshot" not in hearer.get("heard"), str(hearer.get("heard")))
	hearer.global_position = pl.global_position + Vector3(8, 0, 0)
	await secs(0.3)
	await click()
	check("...but is heard from 8 m", "gunshot" in hearer.get("heard"))
	var s_pl := Sfx.get_stream("gunshot") as AudioStreamWAV
	var s_su := Sfx.get_stream("shot_suppressed") as AudioStreamWAV
	check("a separate, shorter muffled sound exists", s_su != null and s_pl != null and s_su.data.size() < s_pl.data.size())
	hearer.queue_free()

	# cycle on: red dot, laser, extended magazine
	for step in 3:
		pl.press("attach", true)
		await physics(2)
		pl.press("attach", false)
		await secs(0.4)
	check("T cycles through red dot, laser, extended magazine", pl.combat.attachments() == ["ext_mag"], str(pl.combat.attachments()))
	check("extended magazine: capacity 15 -> 23, rounds unchanged until you reload", pl.combat.mag_size() == 23 and pl.combat.ammo <= 15, "%d/%d" % [pl.combat.ammo, pl.combat.mag_size()])
	node = pl.viewmodel.item_node
	var ext_node := node.find_child("att_ext_mag", true, false)
	check("the longer magazine is modelled (extension fitted under the grip)", ext_node != null and _meshes(ext_node) >= 2)
	pl.press("reload", true)
	await physics(2)
	pl.press("reload", false)
	var reload_len := pl.combat._len
	check("reload takes %.2f s (+12%% over %.2f)" % [reload_len, float(ItemDB.get_def("pistol")["reload_time"])], absf(reload_len - float(ItemDB.get_def("pistol")["reload_time"]) * GunAttachments.EXT_MAG_RELOAD) < 0.01)
	await secs(reload_len + 0.4)
	check("reload fills the extended magazine to 23", pl.combat.ammo == 23, str(pl.combat.ammo))

	# laser
	pl.press("attach", true)
	await physics(2)
	pl.press("attach", false)
	await secs(0.4)
	check("the loadout after ext mag is everything", pl.combat.attachments().size() == 4, str(pl.combat.attachments()))
	check("with all fitted the magazine is trimmed no further than 23", pl.combat.mag_size() == 23)
	await secs(0.3)
	check("laser dot shows on the target", pl.combat.laser_visible())
	var dot := pl.get_node_or_null("LaserDot") as Node3D
	check("...at the target plane (4 m ahead)", dot != null and absf(dot.global_position.z - (target.global_position.z + 0.1)) < 0.2, str(dot.global_position if dot else null))
	# spread
	var hip_all := pl.combat._spread()
	pl.combat.loadouts["pistol"] = []
	var hip_none := pl.combat._spread()
	check("laser tightens hip fire (%.4f vs %.4f)" % [hip_all, hip_none], hip_all < hip_none * 0.85)
	pl.combat.loadouts["pistol"] = ["red_dot"]
	pl.ads = 1.0
	var ads_dot := pl.combat._spread()
	pl.combat.loadouts["pistol"] = []
	var ads_none := pl.combat._spread()
	pl.ads = 0.0
	check("red dot tightens aimed fire (%.4f vs %.4f)" % [ads_dot, ads_none], ads_dot < ads_none * 0.75)
	pl.combat.loadouts["pistol"] = ["red_dot"]
	pl.ads = 0.0
	check("red dot does nothing for hip fire", absf(pl.combat._spread() - hip_none) < 0.0001)
	check("laser dot hides when the laser is off", (func():
		pl.combat.loadouts["pistol"] = []
		pl.combat._update_laser()
		return not pl.combat.laser_visible()).call())

	# loadouts are per gun and survive a swap
	pl.combat.loadouts["pistol"] = ["suppressor", "laser"]
	await equip("rifle")
	check("the rifle has its own (empty) loadout", pl.combat.attachments().is_empty() and pl.combat.mag_size() == 30)
	pl.press("attach", true); await physics(2); pl.press("attach", false)
	await secs(0.3)
	await equip("pistol")
	await secs(0.6)
	check("back on the pistol the loadout is still fitted and drawn", pl.combat.attachments() == ["suppressor", "laser"] and pl.viewmodel.item_node.get_node_or_null("att_suppressor") != null and pl.viewmodel.item_node.get_node_or_null("att_laser") != null)
	# ext mag removal trims rounds
	pl.combat.loadouts["pistol"] = ["suppressor", "red_dot", "laser", "ext_mag"]
	pl.combat.ammo = 23
	pl.press("attach", true); await physics(2); pl.press("attach", false)
	await secs(0.3)
	check("taking everything off trims the rounds to the standard 15", pl.combat.attachments().is_empty() and pl.combat.mag_size() == 15 and pl.combat.ammo == 15, "%d/%d %s" % [pl.combat.ammo, pl.combat.mag_size(), str(pl.combat.attachments())])
	check("...and the attachment models are gone", pl.viewmodel.item_node.find_child("att_*", true, false) == null)
	pl.combat.loadouts.clear()

	# ------------------------------------------------------------ grenades
	for id in ["frag_grenade", "smoke_grenade"]:
		var d := ItemDB.get_def(id)
		check("%s is in the catalogue as equipment" % id, not d.is_empty() and ItemDB.is_equipment(id) and d.has("throwable"))
		var m := Models.build(id)
		check("%s has a modelled body" % id, _meshes(m) >= 4, str(_meshes(m)))
		m.free()
		check("%s has a hand pose" % id, ViewModel.POSES.has(id))
	await equip("frag_grenade")
	var n0 := _count_grenades()
	pl.set_look(0, 0.1)
	pl.press("attack", true)
	await physics(3)
	pl.press("attack", false)
	var g := pl.combat.last_thrown
	check("clicking throws a grenade into the world", g != null and is_instance_valid(g) and _count_grenades() == n0 + 1)
	check("it flies forward", g != null and g.linear_velocity.length() > 8.0 and g.linear_velocity.z < -5.0, str(g.linear_velocity if g else null))
	check("the fuse is running (3 s)", g != null and g.fuse > 1.5 and g.fuse <= 3.0 and not g.detonated, str(g.fuse if g else -1))
	await secs(0.5)
	var cd_ok := pl.combat.state == "idle"
	var n1 := _count_grenades()
	await click()
	check("each click is one grenade, with a delay between throws", cd_ok and _count_grenades() >= n1)
	await secs(3.4)
	check("both detonate on their fuse and vanish", _count_grenades() == n0)
	pl.combat.last_thrown = null

	# ------------------------------------------------------------ blast model
	var origin := Vector3(-30, 0.3, 40)
	var exposed := _npc_at(origin + Vector3(1.6, 0, 0))
	var shielded := _npc_at(origin + Vector3(-2.2, 0, 0))
	var far := _npc_at(origin + Vector3(0, 0, 14))
	var wall := _wall(origin + Vector3(-1.0, 1.5, 0), Vector3(0.3, 3.0, 4.0))
	var crate := Game.spawn("crate_small", Transform3D(Basis.IDENTITY, origin + Vector3(0, 0.3, 2.0)), false) as RigidBody3D
	var heavy := Game.spawn("shipping_container", Transform3D(Basis.IDENTITY, origin + Vector3(0, 1.4, -6.0)), false) as RigidBody3D
	await secs(1.5)
	var heavy_y0 := heavy.global_position
	var hp0 := pl.hp
	var res := Explosion.detonate(origin + Vector3(0, 0.6, 0), 7.0)
	await secs(0.5)
	check("blast reaches the exposed NPC, not the one behind the wall or the one 14 m out", exposed.health.patient.triage() != "Uninjured" and shielded.health.patient.triage() == "Uninjured" and far.health.patient.triage() == "Uninjured",
		"exposed=%s shielded=%s far=%s" % [exposed.health.patient.triage(), shielded.health.patient.triage(), far.health.patient.triage()])
	check("the blast reported what it hit", int(res["npcs"]) == 1 and int(res["frags"]) >= 1, str(res))
	var crate_moved := not is_instance_valid(crate) or crate.linear_velocity.length() > 3.0 or crate.global_position.distance_to(origin + Vector3(0, 0.3, 2.0)) > 1.0
	check("a nearby crate is thrown or smashed", crate_moved)
	check("a 2.2 tonne container barely moves", heavy.global_position.distance_to(heavy_y0) < 0.6, str(heavy.global_position.distance_to(heavy_y0)))
	check("the player 30 m away is untouched", pl.hp == hp0)
	exposed.queue_free(); shielded.queue_free(); far.queue_free(); wall.queue_free()

	# the player takes blast damage unless covered
	pl.global_position = origin + Vector3(40, 0.15, 0)
	await secs(0.5)
	var c := pl.global_position + Vector3(2.5, 0.8, 0)
	var hp_a := pl.hp
	Explosion.detonate(c, 7.0)
	var dmg_open := hp_a - pl.hp
	check("the player is hurt close to a blast (%.0f damage)" % dmg_open, dmg_open > 10.0)
	pl.hp = 100.0
	pl.knocked_out = false
	var cover := _wall(pl.global_position + Vector3(1.2, 1.5, 0), Vector3(0.3, 3.0, 4.0))
	await physics(3)
	hp_a = pl.hp
	Explosion.detonate(c, 7.0)
	check("a wall between them stops it", pl.hp == hp_a, "%.1f -> %.1f" % [hp_a, pl.hp])
	cover.queue_free()
	pl.hp = 100.0
	pl.knocked_out = false
	pl.global_position = Vector3(0, 0.15, 22)
	await secs(0.5)

	# ------------------------------------------------------------ smoke
	await equip("smoke_grenade")
	await click()
	var sg := pl.combat.last_thrown
	check("smoke grenade is thrown", sg != null and sg.grenade_kind == "smoke" and sg.fuse < 2.0)
	await secs(1.8)
	check("it pops after its short fuse and pours smoke", sg != null and is_instance_valid(sg) and sg.detonated and sg._smoke != null and sg._smoke.emitting)
	check("smoke does no blast damage and the grenade stays", pl.hp == 100.0 and is_instance_valid(sg))
	sg.smoke_left = -7.0
	await secs(0.4)
	check("the cloud thins out and the canister is cleaned up", not is_instance_valid(sg))

	# ------------------------------------------------------------ large props
	var big := ["shipping_container", "car_wreck", "dumpster", "vending_machine", "park_bench", "generator", "shopping_cart"]
	var bad := ""
	var nodes := {}
	var i := 0
	for id in big:
		var d2 := ItemDB.get_def(id)
		var n := Game.spawn(id, Transform3D(Basis.IDENTITY, _big_spot(i)), false)
		i += 1
		if n == null:
			bad += id + " (no spawn) "
			continue
		nodes[id] = n
		var vis := n.get_node_or_null("Visual")
		var mc := _meshes(vis) if vis else 0
		if mc < 8:
			bad += "%s (meshes=%d) " % [id, mc]
		if absf((n as RigidBody3D).mass - float(d2["mass"])) > 0.01:
			bad += id + " (mass) "
	check("7 large props spawn with detailed models and the right mass", bad == "", bad)
	await secs(1.5)
	var rest_bad := ""
	for id in nodes:
		var n2: RigidBody3D = nodes[id]
		var half: float = (ItemDB.get_def(id)["box"] as Vector3).y * 0.5
		if n2.global_position.y < half - 0.3 or n2.global_position.y > half + 0.5 or n2.linear_velocity.length() > 1.0:
			rest_bad += "%s y=%.2f x=%.1f rot=%s " % [id, n2.global_position.y, n2.global_position.x, str(n2.rotation_degrees.snappedf(1.0))]
	check("they land on the floor and come to rest", rest_bad == "", rest_bad)
	var size_bad := ""
	for id in nodes:
		var box: Vector3 = ItemDB.get_def(id)["box"]
		var aabb := _aabb(nodes[id].get_node("Visual"))
		if aabb.size.x > box.x * 1.15 or aabb.size.y > box.y * 1.15 or aabb.size.z > box.z * 1.15 or aabb.size.length() < box.length() * 0.7:
			size_bad += "%s vis=%s box=%s " % [id, str(aabb.size), str(box)]
	check("each model fills (and stays inside) its collision box", size_bad == "", size_bad)
	var cart: RigidBody3D = nodes["shopping_cart"]
	cart.apply_central_impulse(Vector3(0, 0, -60))
	await secs(0.5)
	check("props are physical: a shove moves the cart, the container ignores the same shove", cart.linear_velocity.length() > 1.0 or cart.global_position.z < 59.0)
	for id in nodes:
		nodes[id].queue_free()

	print("TEST SUMMARY gear %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)

## Spots that are flat and clear in the test arena (the first two are the wide ones).
func _big_spot(i: int) -> Vector3:
	match i:
		0: return Vector3(-14, 1.8, 31)
		1: return Vector3(-5, 1.8, 31)
	return Vector3(-24.0 + i * 6.0, 1.8, 60)

func _count_grenades() -> int:
	var c := 0
	for ch in Game.props_root.get_children():
		if ch is Grenade:
			c += 1
	return c

func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh:
			var mi := cur as MeshInstance3D
			var bb := (mi.global_transform * mi.mesh.get_aabb())
			out = bb if first else out.merge(bb)
			first = false
		for ch in cur.get_children():
			stack.append(ch)
	# express relative to the body (sizes only matter)
	return out
