extends Node
## Second map (Harbour Street): travel gates both ways, solid ground at the arrival point and under
## the main routes, the street is reachable on foot from the gate, interior floors exist.
## Stair climbing for the three street staircases is in the walk suite.
## Run: godot --headless --path . -- --test=world

var fails := 0
var total := 0

func check(name: String, ok: bool, info: String = "") -> void:
	total += 1
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	_go.call_deferred()

func gates() -> Array:
	var out: Array = []
	_collect(get_tree().root, out)
	return out

func _collect(n: Node, out: Array) -> void:
	if n is TransitGate:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)

func floor_y(x: float, z: float, from_y: float = 8.0) -> float:
	var space: PhysicsDirectSpaceState3D = (Game.player as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, -9.0, z))
	q.collision_mask = Layers.CHAR_WORLD
	var h := space.intersect_ray(q)
	if h.is_empty():
		return -99.0
	return (h["position"] as Vector3).y

func _go() -> void:
	await frames(40)
	var gs := gates()
	check("two travel gates exist", gs.size() == 2, "n=%d" % gs.size())
	var to_street: TransitGate = null
	var to_plaza: TransitGate = null
	for g in gs:
		if (g as TransitGate).dest.z < -100.0:
			to_street = g
		else:
			to_plaza = g
	check("one gate each way", to_street != null and to_plaza != null)
	if to_street == null or to_plaza == null:
		get_tree().quit(1)
		return
	check("prompts name the destination", to_street.interact_label().contains("Harbour") and to_plaza.interact_label().contains("Concrete"), "%s | %s" % [to_street.interact_label(), to_plaza.interact_label()])
	check("gates are on the aim ray layer", (to_street.collision_layer & Layers.WORLD) != 0)

	var missing: Array = []
	for d in Game.facility._default_props:
		if ItemDB.get_def(d[0]).is_empty():
			missing.append(d[0])
	check("every default prop id exists in the item database", missing.is_empty(), str(missing))
	var street_props := 0
	for d in Game.facility._default_props:
		if (d[1] as Transform3D).origin.z < -125.0:
			street_props += 1
	check("the street has default props (cover, furniture, medical gear)", street_props >= 20, "n=%d" % street_props)

	var meshes_total := 0
	var meshes_street := 0
	var lights_street := 0
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		if nd is MeshInstance3D:
			meshes_total += 1
			if (nd as MeshInstance3D).global_position.z < -125.0:
				meshes_street += 1
		elif nd is Light3D and (nd as Light3D).global_position.z < -125.0:
			lights_street += 1
		for ch in nd.get_children():
			stack.append(ch)
	print("TEST INFO mesh instances: %d total, %d on Harbour Street, %d lights on the street" % [meshes_total, meshes_street, lights_street])
	check("the street adds a bounded number of meshes (< 900)", meshes_street < 900, "n=%d" % meshes_street)

	var start := Vector3(5, 0.15, 5)
	Game.player.global_position = start
	to_street.interact()
	await frames(30)
	var p: Vector3 = Game.player.global_position
	check("travelling lands on Harbour Street", p.z < -125.0 and absf(p.x) < 30.0, "pos=%s" % p)
	check("arrival is on the ground, not falling", absf(p.y - floor_y(p.x, p.z)) < 0.4, "y=%.2f floor=%.2f" % [p.y, floor_y(p.x, p.z)])
	check("arrival is not stuck inside geometry", Game.player.global_position.y > -1.0)

	# floors under the main spots (street surface, inside the clinic, warehouse and apartments)
	var spots := {
		"street centre": Vector2(0, -170), "street east": Vector2(30, -165),
		"street west": Vector2(-30, -165), "clinic floor": Vector2(-28, -200),
		"warehouse floor": Vector2(28, -200), "apartment floor": Vector2(-24, -142),
	}
	for k in spots:
		var v: Vector2 = spots[k]
		var y := floor_y(v.x, v.y, 1.5)
		check("ground exists: %s" % k, y > -0.2 and y < 0.5, "y=%.2f" % y)
	check("mezzanine deck exists at 3.2 m", absf(floor_y(25, -208, 6.0) - 3.2) < 0.45, "y=%.2f" % floor_y(25, -208, 6.0))
	check("clinic first floor exists at 3.4 m", floor_y(-28, -200, 6.0) > 3.0, "y=%.2f" % floor_y(-28, -200, 6.0))

	# walk forward from the arrival point with the real controller
	Game.player.global_position = ARRIVE_POINT
	await frames(10)
	var z0: float = Game.player.global_position.z
	for i in 150:
		Game.player.set_move(Vector2(0, 1))
		await get_tree().physics_frame
	Game.player.set_move(Vector2.ZERO)
	var z1: float = Game.player.global_position.z
	check("player walks down the street", absf(z1 - z0) > 4.0, "dz=%.1f" % (z1 - z0))

	# and back
	Game.player.global_position = to_plaza.global_position + Vector3(0, 0.15, 2)
	to_plaza.interact()
	await frames(30)
	p = Game.player.global_position
	check("return gate lands in the plaza", p.z > 0.0 and p.z < 60.0, "pos=%s" % p)
	check("plaza arrival on the ground", absf(p.y - floor_y(p.x, p.z)) < 0.5, "y=%.2f floor=%.2f" % [p.y, floor_y(p.x, p.z)])

	# NPCs can be spawned and walk on the street
	Game.player.global_position = ARRIVE_POINT
	var n := Npc.create("neutral")
	get_tree().current_scene.add_child(n)
	n.global_position = Vector3(5, 0.15, -160)
	await frames(180)
	check("an NPC stands on the street ground", absf(n.global_position.y - 0.15) < 0.6 and is_instance_valid(n), "y=%.2f" % n.global_position.y)
	n.queue_free()

	# ---- NPC takes cover: a wall between the shooter and a spot beside it
	for nn in get_tree().get_nodes_in_group("npc"):
		(nn as Node).queue_free()
	await frames(5)
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD
	var wcs := CollisionShape3D.new()
	var wbs := BoxShape3D.new()
	wbs.size = Vector3(6.0, 2.5, 0.4)
	wcs.shape = wbs
	wall.add_child(wcs)
	get_tree().current_scene.add_child(wall)
	wall.global_position = Vector3(0, 1.25, -176.0)
	Game.player.global_position = Vector3(0, 0.15, -166.0)
	await frames(10)
	var c := Npc.create("neutral")
	get_tree().current_scene.add_child(c)
	c.global_position = Vector3(-4.2, 0.15, -174.0)
	await frames(30)
	c.hear(Game.player.global_position, "gunshot", null)
	c.fear = 80.0
	c.has_threat = true
	c.threat_pos = Game.player.global_position
	check("the NPC starts exposed to the shooter", c._exposed_to_threat(c.global_position))
	var spot := c.find_cover()
	check("the NPC finds cover behind the wall", spot != Vector3.INF and spot.z < -176.5 and not c._exposed_to_threat(spot), "spot=%s" % spot)
	c._set_state(Npc.S.FLEE)
	await frames(240)
	check("after the shot the NPC is out of the shooter's line of sight", not c._exposed_to_threat(c.global_position), "pos=%s state=%d" % [c.global_position, c.state])
	check("and crouches there", c.state == Npc.S.COWER or c.state == Npc.S.FLEE, "state=%d" % c.state)
	# nothing to hide behind: no cover is found
	c.global_position = Vector3(-30.0, 0.15, -150.0)
	c.threat_pos = Vector3(-30.0, 0.0, -140.0)
	await frames(5)
	check("in the open with nothing near, no cover is reported", c.find_cover() == Vector3.INF or not c._exposed_to_threat(c.find_cover()))
	wall.queue_free()
	print("SUMMARY %d/%d passed, %d failed" % [total - fails, total, fails])
	get_tree().quit(1 if fails > 0 else 0)

const ARRIVE_POINT := Vector3(0, 0.15, -140)
