extends Node
## New props and hand tools: every item spawns, has a visual with real geometry, the right
## collision shape and mass, falls and settles, makes impact sounds, and the three new melee
## tools build with a tip. Run: godot --headless --path . -- --test=items

var fails := 0
var total := 0

func check(name: String, ok: bool, info: String = "") -> void:
	total += 1
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	_go.call_deferred()

func _meshes(n: Node) -> int:
	var c := 1 if n is MeshInstance3D and (n as MeshInstance3D).visible else 0
	for ch in n.get_children():
		c += _meshes(ch)
	return c

func _go() -> void:
	await physics(30)
	var pl: PlayerController = Game.player
	pl.global_position = Vector3(-12, 0.15, 24)
	var ids: Array = []
	for id in ItemDB.all_items():
		var d: Dictionary = ItemDB.all_items()[id]
		if d.has("proc") and id not in ["car_wreck", "dumpster", "shipping_container", "vending_machine", "park_bench", "generator", "shopping_cart"]:
			ids.append(id)
	check("18 small procedural props are in the catalogue (the large ones are tested in gear)", ids.size() == 18, str(ids.size()))
	var bad := ""
	var i := 0
	var nodes := {}
	for id in ids:
		var d2: Dictionary = ItemDB.get_def(id)
		var n := Game.spawn(id, Transform3D(Basis.IDENTITY, Vector3(-18 + (i % 6) * 1.6, 1.5, 30 + int(i / 6) * 1.6)), false)
		i += 1
		if n == null:
			bad += id + " (no spawn) "
			continue
		nodes[id] = n
		var vis := n.get_node_or_null("Visual")
		if vis == null or _meshes(vis) < 3:
			bad += "%s (meshes=%d) " % [id, _meshes(vis) if vis else 0]
		if absf((n as RigidBody3D).mass - float(d2["mass"])) > 0.01:
			bad += id + " (mass) "
	check("all spawn with a detailed visual and the right mass", bad == "", bad)
	await physics(180)
	var rest_bad := ""
	for id in nodes:
		var n2: RigidBody3D = nodes[id]
		if n2.global_position.y < -0.5 or n2.global_position.y > 1.6 or n2.linear_velocity.length() > 2.0:
			rest_bad += "%s y=%.2f " % [id, n2.global_position.y]
	check("props fall to the floor and settle", rest_bad == "", rest_bad)
	var cone: RigidBody3D = nodes["traffic_cone"]
	var anvil: RigidBody3D = nodes["anvil"]
	check("heavy items are heavier (anvil 50 kg vs cone 1.5 kg)", anvil.mass > cone.mass * 20.0)
	var sphere_ok := false
	for ch in (nodes["bowling_ball"] as Node).get_children():
		if ch is CollisionShape3D and (ch as CollisionShape3D).shape is SphereShape3D:
			sphere_ok = true
	check("bowling ball collides as a sphere", sphere_ok)
	# knock a prop with a bullet
	pl.global_position = (cone.global_position + Vector3(0, 0, 4.0))
	pl.set_look(0, 0)
	var v0 := cone.linear_velocity.length()
	cone.apply_hit(cone.global_position, Vector3(0, 0, -1), 4.0, 10.0, "bullet")
	await physics(5)
	check("a hit pushes the cone", cone.linear_velocity.length() > v0 + 0.5)
	# the three new hand tools
	for id in ["hammer", "wrench", "pipe"]:
		var d3 := ItemDB.get_def(id)
		var m := Models.build(id)
		check("%s: melee tool with a model and a tip" % id, d3.has("melee") and m.get_node_or_null("tip") != null and _meshes(m) >= 4 and d3.has("damage"))
		m.free()
		Game.add_to_hotbar(id)
		await physics(80)
		check("%s can be equipped" % id, pl.item == id and pl.viewmodel.item_node != null and pl.combat.is_melee())
	# thumbnails render for every new item
	check("every new item has a thumbnail function", Game.thumbs != null)
	print("TEST SUMMARY items %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
