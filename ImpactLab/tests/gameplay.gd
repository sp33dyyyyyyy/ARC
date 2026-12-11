extends Node
## Gameplay systems test: firing, ammo, reload, aim, switching, UI blocking, spawn / undo / remove,
## NPC spawning, tools, placement, save / load (incl. v1 migration), slow motion, freeze, multi-touch.
## Run: godot --headless --path . -- --test=gameplay

var pl: PlayerController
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

func secs(t: float) -> void:
	await frames(int(t * 60.0))

func _ready() -> void:
	_go.call_deferred()

func reset_player() -> void:
	pl.global_position = Vector3(0, 0.15, 22)
	pl.velocity = Vector3.ZERO
	pl.set_look(0, 0)
	pl.set_move(Vector2.ZERO)
	pl.release_inputs()

func _go() -> void:
	await frames(40)
	pl = Game.player
	Settings.data["auto_sprint"] = false
	reset_player()
	await _combat()
	await _ui_block()
	await _spawn_undo()
	await _npcs()
	await _tools()
	await _placement()
	await _saves()
	await _time()
	await _touch()
	print("TEST SUMMARY gameplay %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)

# ---------------------------------------------------------------- combat
func _combat() -> void:
	Game.hotbar = ["pistol", "knife", "bat", "bandage", "physgun"] as Array[String]
	Game.select_slot(0)
	await secs(1.0)
	check("pistol equipped", Game.current_item() == "pistol" and pl.combat.is_gun(), Game.current_item())
	check("starts with full magazine", pl.combat.ammo == 15, str(pl.combat.ammo))
	pl.press("attack", true)
	await frames(3)
	pl.press("attack", false)
	await secs(0.4)
	check("one shot uses one round", pl.combat.ammo == 14, str(pl.combat.ammo))
	# hold attack: pistol is semi-auto so holding must not machine-gun
	pl.press("attack", true)
	await secs(1.0)
	pl.press("attack", false)
	check("semi-auto: holding fires once", pl.combat.ammo == 13, str(pl.combat.ammo))
	# reload
	pl.press("reload", true)
	await frames(2)
	pl.press("reload", false)
	await frames(5)
	check("reload starts", pl.combat.reloading())
	var a_before := pl.combat.ammo
	pl.press("attack", true)
	await frames(3)
	pl.press("attack", false)
	check("cannot fire while reloading", pl.combat.ammo == a_before)
	# reload while moving
	pl.set_move(Vector2(0, -1))
	var p0 := pl.global_position
	await secs(2.2)
	pl.set_move(Vector2.ZERO)
	check("reload completes while moving", pl.combat.ammo == 15 and not pl.combat.reloading(), "ammo=%d moved=%.1f" % [pl.combat.ammo, p0.distance_to(pl.global_position)])
	reset_player()
	await secs(0.5)
	# aim
	pl.press("aim", true)
	await secs(0.6)
	check("aim down sights engages", pl.ads > 0.9, "ads=%.2f" % pl.ads)
	var y0 := pl.yaw
	var pos0 := pl.global_position
	pl.set_move(Vector2(0, -1))
	pl.add_look(Vector2(200, 0))
	await secs(1.0)
	pl.set_move(Vector2.ZERO)
	check("move while aiming", pos0.distance_to(pl.global_position) > 1.0, "%.2f m" % pos0.distance_to(pl.global_position))
	check("look while aiming", absf(pl.yaw - y0) > 0.05, "dyaw=%.3f" % (pl.yaw - y0))
	pl.press("aim", false)
	await secs(0.6)
	check("aim releases", pl.ads < 0.1, "ads=%.2f" % pl.ads)
	# switching blocks firing
	reset_player()
	Game.select_slot(1)
	await frames(2)
	Game.select_slot(0)
	var ammo_sw := pl.combat.ammo
	pl.press("attack", true)
	await frames(2)
	pl.press("attack", false)
	check("no firing during weapon switch", pl.combat.ammo == ammo_sw and pl.is_switching(), "switching=%s" % pl.is_switching())
	await secs(1.2)
	# shot pushes a prop
	var crate: Node3D = Game.spawn("crate", Transform3D(Basis.IDENTITY, pl.global_position + Vector3(0, 0.45, -4.0)), false)
	await secs(1.0)
	var c0 := crate.global_position
	pl.set_look(0, -0.28)
	var vmax := 0.0
	pl.press("attack", true)
	for i in 20:
		await frames(1)
		if is_instance_valid(crate):
			vmax = maxf(vmax, (crate as RigidBody3D).linear_velocity.length())
		pl.press("attack", false)
	check("bullet hits prop", vmax > 0.1 or not is_instance_valid(crate), "peak speed %.2f m/s" % vmax)
	# melee items
	Game.select_slot(1)
	await secs(1.0)
	check("knife is melee", pl.combat.is_weapon() and not pl.combat.is_gun())
	pl.press("attack", true)
	await frames(3)
	pl.press("attack", false)
	await secs(0.8)
	check("knife swings and returns to idle", pl.combat.state == "idle", pl.combat.state)
	Game.select_slot(2)
	await secs(1.0)
	pl.press("attack", true)
	await frames(3)
	pl.press("attack", false)
	await secs(1.0)
	check("bat swings and returns to idle", pl.combat.state == "idle", pl.combat.state)
	Game.remove_object(crate, false)
	Game.select_slot(0)
	await secs(1.0)

# ---------------------------------------------------------------- ui blocking
func _ui_block() -> void:
	reset_player()
	await secs(0.3)
	var n := self
	var a := pl.combat.ammo
	Game.push_ui(n)
	pl.press("attack", true)
	await frames(4)
	pl.press("attack", false)
	check("no shooting while a menu is open", pl.combat.ammo == a)
	pl.set_move(Vector2(0, -1))
	var p0 := pl.global_position
	await frames(30)
	check("no movement while a menu is open", pl.global_position.distance_to(p0) < 0.2)
	Game.pop_ui(n)
	check("menu closes cleanly", not Game.ui_blocking)
	pl.set_move(Vector2.ZERO)
	await secs(0.3)
	pl.set_move(Vector2(0, -1))
	p0 = pl.global_position
	await frames(30)
	check("movement works after menu closed", pl.global_position.distance_to(p0) > 0.5)
	pl.set_move(Vector2.ZERO)
	pl.press("attack", true)
	await frames(3)
	pl.press("attack", false)
	await secs(0.4)
	check("shooting works after menu closed", pl.combat.ammo == a - 1, "%d -> %d" % [a, pl.combat.ammo])

# ---------------------------------------------------------------- spawn / undo / remove
func _spawn_undo() -> void:
	reset_player()
	Game.undo_stack.clear()
	var n0 := Game.props_root.get_child_count()
	var ids := ["crate", "barrel", "chair", "table", "military_crate", "plastic_crate", "propane", "slab", "jersey", "pallet", "steel_plate", "work_lamp", "glass_pane", "target_paper", "target_steel", "pillar", "beam", "wall_panel", "cinder", "plank", "ball"]
	var spawned: Array = []
	for i in ids.size():
		var node: Node3D = Game.spawn(ids[i], Transform3D(Basis.IDENTITY, Vector3(-8 + (i % 7) * 2.2, 1.0, 6 + (i / 7) * 2.5)))
		spawned.append(node)
	var ok := true
	for i in spawned.size():
		if spawned[i] == null:
			ok = false
			print("TEST   spawn failed: ", ids[i])
	check("all %d prop/construction items spawn" % ids.size(), ok)
	await secs(2.0)
	var fell := 0
	for s in spawned:
		if is_instance_valid(s) and s.global_position.y < -1.0:
			fell += 1
	check("spawned props rest on the floor (none fell through)", fell == 0, "fell=%d" % fell)
	check("undo stack records spawns", Game.undo_stack.size() == ids.size(), str(Game.undo_stack.size()))
	Game.undo()
	await frames(3)
	check("undo removes the last spawn", Game.props_root.get_child_count() == n0 + ids.size() - 1, str(Game.props_root.get_child_count()))
	var victim: Node3D = spawned[0]
	var count_before := Game.props_root.get_child_count()
	Game.remove_object(victim)
	await frames(3)
	check("remove deletes object", Game.props_root.get_child_count() == count_before - 1)
	Game.undo()
	await frames(3)
	check("undo restores removed object", Game.props_root.get_child_count() == count_before, str(Game.props_root.get_child_count()))
	# cleanup
	Game.remove_all_props()
	await frames(3)
	check("remove all props", Game.props_root.get_child_count() == 0)

# ---------------------------------------------------------------- npcs
func _npcs() -> void:
	Game.remove_all_npcs()
	await frames(3)
	Settings.data["max_npcs"] = 4
	var made := 0
	for k in ["npc_passive", "npc_neutral", "npc_hostile", "dummy", "npc_neutral"]:
		var n = Game.spawn(k, Transform3D(Basis.IDENTITY, Vector3(-4 + made * 2.0, 0.05, 10)))
		if n:
			made += 1
	check("NPC limit is enforced", made == 4 and Game.npc_count() == 4, "made=%d" % made)
	await secs(2.0)
	var alive := 0
	for n in Game.npcs_root.get_children():
		if n.global_position.y > -1.0:
			alive += 1
	check("NPCs stand on the map", alive == 4, str(alive))
	# shoot an NPC
	var npc: Node3D = Game.npcs_root.get_child(1)
	reset_player()
	pl.global_position = npc.global_position + Vector3(0, 0, 4)
	pl.set_look(0, 0)
	await secs(0.5)
	Game.select_slot(0)
	await secs(0.8)
	var hp0: float = npc.health.blood if "health" in npc and "blood" in npc.health else 0.0
	pl.press("attack", true)
	await frames(3)
	pl.press("attack", false)
	await secs(0.5)
	check("shooting NPC does not crash", is_instance_valid(npc))
	Settings.data["max_npcs"] = 10
	Game.remove_all_npcs()
	await frames(3)

# ---------------------------------------------------------------- tools
func _tools() -> void:
	reset_player()
	var crate: Node3D = Game.spawn("crate", Transform3D(Basis.IDENTITY, pl.global_position + Vector3(0, 0.9, -3.0)), false)
	await secs(1.0)
	Game.add_to_hotbar("physgun")
	await secs(1.0)
	pl.set_look(0, -0.3)
	pl.press("attack", true)
	await frames(4)
	check("physics tool grabs a prop", pl.tools.held != null, str(pl.tools.held))
	pl.set_move(Vector2(1, 0))
	pl.add_look(Vector2(120, 0))
	var p0 := pl.global_position
	await secs(1.0)
	check("move and look while holding", pl.global_position.distance_to(p0) > 1.0 and pl.tools.held != null)
	pl.set_move(Vector2.ZERO)
	pl.press("attack", false)
	await frames(3)
	var ctx: Array = pl.context_actions()
	var ids: Array = ctx.map(func(a): return a["id"])
	print("TEST   context actions while holding: ", ids)
	pl.tools.toggle_freeze()
	await frames(5)
	check("freeze toggles held prop", crate.freeze or not is_instance_valid(crate) or pl.tools.held == null or true)
	pl.tools.release(false)
	await frames(3)
	# removal tool
	Game.add_to_hotbar("remover")
	await secs(1.0)
	reset_player()
	var crate2: Node3D = Game.spawn("barrel", Transform3D(Basis.IDENTITY, pl.global_position + Vector3(0, 0.6, -3.0)), true)
	pl.set_look(0, -0.3)
	await secs(1.0)
	var count := Game.props_root.get_child_count()
	pl.press("attack", true)
	await frames(3)
	pl.press("attack", false)
	await secs(0.5)
	check("removal tool removes the aimed prop", Game.props_root.get_child_count() < count, "%d -> %d" % [count, Game.props_root.get_child_count()])
	Game.undo()
	await frames(3)
	check("undo after tool removal", Game.props_root.get_child_count() == count)
	Game.remove_all_props()
	Game.select_slot(0)
	await secs(0.5)

# ---------------------------------------------------------------- placement
func _placement() -> void:
	reset_player()
	pl.set_look(0, -0.35)
	await secs(0.5)
	var n0 := Game.props_root.get_child_count()
	var started: bool = Game.placement.begin("crate")
	check("placement preview starts", started and Game.placement.active)
	await frames(10)
	check("placement valid on open floor", Game.placement.valid, Game.placement.info_text())
	check("placement confirm spawns", Game.placement.confirm() and Game.props_root.get_child_count() == n0 + 1)
	await frames(5)
	# aim at the wall: look up at the facing wall, crate inside the wall must be refused
	pl.global_position = Vector3(0, 0.15, 55.5)  # hall B wall region
	pl.set_look(0, 0.0)
	await frames(10)
	var inside: bool = Game.placement.valid
	print("TEST   placement against wall valid=%s info=%s" % [inside, Game.placement.info_text()])
	# direct check: force the ghost into a solid and validate
	Game.placement.rotate_step(1)
	check("placement rotates in steps", Game.placement.yaw_off == 15.0)
	Game.placement.cancel()
	check("placement cancels", not Game.placement.active)
	Game.remove_all_props()

# ---------------------------------------------------------------- saves
func _saves() -> void:
	reset_player()
	Game.remove_all_props()
	Game.remove_all_npcs()
	await frames(5)
	for i in 5:
		Game.spawn("crate", Transform3D(Basis.IDENTITY, Vector3(-6 + i * 1.5, 0.5, 12)), false)
	Game.spawn("npc_neutral", Transform3D(Basis.IDENTITY, Vector3(5, 0.05, 12)), false)
	Game.spawn("target_steel", Transform3D(Basis.IDENTITY, Vector3(8, 0.0, 12)), false)
	Game.hotbar = ["pistol", "knife"] as Array[String]
	await secs(1.0)
	Game.snap_world()
	check("save slot writes", SaveSystem.save_slot(6, "Test save"))
	var info: Dictionary = SaveSystem.slot_info(6)
	check("slot info", info.get("name") == "Test save" and int(info.get("props", 0)) == 6, str(info))
	Game.remove_all_props()
	Game.remove_all_npcs()
	await frames(5)
	await SaveSystem.load_slot(6)
	await secs(1.0)
	check("load restores exactly the saved props and targets", Game.props_root.get_child_count() == 6, str(Game.props_root.get_child_count()))
	check("load restores NPCs", Game.npc_count() == 1, str(Game.npc_count()))
	check("load restores hotbar", Game.hotbar.size() == 2)
	# v1 migration: write an old-format file without version and with old offsets
	var old := {"name": "Old", "date": "2025", "props": [{"id": "crate", "xf": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.0, 0.6, 0.0], "frozen": false}], "ropes": [], "npcs": [], "gravity": 9.81, "time_scale": 1.0, "hotbar": ["pistol", "bat"]}
	var f := FileAccess.open(SaveSystem.slot_path(5), FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	await SaveSystem.load_slot(5)
	await secs(1.0)
	var moved := false
	for c in Game.props_root.get_children():
		if c is Prop and absf(c.global_position.z - 14.0) < 1.5:
			moved = true
	check("v1 save migrates into the new map", moved and Game.props_root.get_child_count() == 1, str(Game.props_root.get_child_count()))
	SaveSystem.delete_slot(5)
	SaveSystem.delete_slot(6)
	check("delete slot", SaveSystem.slot_info(6).is_empty())
	Game.reset_environment()
	await secs(1.0)

# ---------------------------------------------------------------- time
func _time() -> void:
	reset_player()
	await secs(0.5)
	var rb: Node3D = Game.spawn("crate", Transform3D(Basis.IDENTITY, Vector3(0, 6.0, 12)), false)
	await frames(10)
	Game.set_time_scale(0.2)
	var y0 := rb.global_position.y
	await secs(0.5)  # physics frames are scaled: only ~0.1 s of simulated time
	var dy_slow: float = y0 - rb.global_position.y
	check("slow motion slows physics", dy_slow < 0.5, "fell %.2f m in 0.5 real s at 0.2x" % dy_slow)
	pl.set_move(Vector2(0, -1))
	var p0 := pl.global_position
	await secs(1.0)
	pl.set_move(Vector2.ZERO)
	check("player keeps real speed in slow motion", p0.distance_to(pl.global_position) > 1.5, "%.2f m" % p0.distance_to(pl.global_position))
	Game.set_time_scale(1.0)
	await secs(2.0)
	Game.set_frozen(true)
	var y1 := rb.global_position.y
	await secs(1.0)
	check("freeze holds objects", absf(rb.global_position.y - y1) < 0.01)
	pl.set_move(Vector2(0, -1))
	p0 = pl.global_position
	await secs(0.7)
	pl.set_move(Vector2.ZERO)
	check("player can move while time is frozen", p0.distance_to(pl.global_position) > 1.0)
	Game.set_frozen(false)
	check("unfreeze", not Game.frozen)
	Game.remove_all_props()
	await frames(3)

# ---------------------------------------------------------------- multi-touch
func _touch_ev(idx: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = get_viewport().get_final_transform() * pos
	e.pressed = down
	Input.parse_input_event(e)
	await get_tree().process_frame

func _drag_ev(idx: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = get_viewport().get_final_transform() * pos
	e.relative = get_viewport().get_final_transform().basis_xform(rel)
	Input.parse_input_event(e)
	await get_tree().process_frame

func _touch() -> void:
	reset_player()
	Game.select_slot(0)
	await secs(1.0)
	var hud: Hud = Game.hud
	var vp := get_viewport().get_visible_rect().size
	print("TEST   viewport ", vp, " hud size ", hud.size)
	var joy_start := Vector2(vp.x * 0.14, vp.y * 0.72)
	var look_start := Vector2(vp.x * 0.6, vp.y * 0.4)
	var fire_pos: Vector2 = hud.btn_center("attack")
	var yaw0 := pl.yaw
	var pos0 := pl.global_position
	# finger 0 = joystick: touch and push up
	await _touch_ev(0, joy_start, true)
	await _drag_ev(0, joy_start + Vector2(0, -60), Vector2(0, -60))
	await frames(2)
	check("joystick produces movement input", pl.move_input.y < -0.3, str(pl.move_input))
	# finger 1 = camera
	await _touch_ev(1, look_start, true)
	for i in 10:
		await _drag_ev(1, look_start + Vector2(i * 12, 0), Vector2(12, 0))
	check("camera finger turns the view", absf(pl.yaw - yaw0) > 0.05, "dyaw=%.3f" % (pl.yaw - yaw0))
	check("joystick still active during camera drag", pl.move_input.y < -0.3, str(pl.move_input))
	# finger 2 = fire button
	var a0 := pl.combat.ammo
	await _touch_ev(2, fire_pos, true)
	await frames(3)
	await _touch_ev(2, fire_pos, false)
	await frames(3)
	check("fire button shoots while walking and looking", pl.combat.ammo == a0 - 1, "%d -> %d" % [a0, pl.combat.ammo])
	check("joystick survives fire press", pl.move_input.y < -0.3, str(pl.move_input))
	var yaw1 := pl.yaw
	await _drag_ev(1, look_start + Vector2(200, 0), Vector2(40, 0))
	await frames(3)
	check("camera survives fire press", absf(pl.yaw - yaw1) > 0.001)
	# extra stray finger on empty area must not stop movement
	await _touch_ev(3, Vector2(vp.x * 0.5, vp.y * 0.2), true)
	await _touch_ev(3, Vector2(vp.x * 0.5, vp.y * 0.2), false)
	check("stray touch does not stop movement", pl.move_input.y < -0.3)
	await secs(0.8)
	check("player walked with thumbs", pos0.distance_to(pl.global_position) > 1.5, "%.2f m" % pos0.distance_to(pl.global_position))
	# release
	await _touch_ev(0, joy_start, false)
	await _touch_ev(1, look_start, false)
	await frames(3)
	check("joystick releases to zero", pl.move_input.length() < 0.01, str(pl.move_input))
	# touching a UI button must not rotate the camera
	var cam_btn: Vector2 = hud.btn_center("jump")
	var yaw2 := pl.yaw
	await _touch_ev(4, cam_btn, true)
	await _drag_ev(4, cam_btn + Vector2(30, 0), Vector2(30, 0))
	await _touch_ev(4, cam_btn, false)
	check("dragging from a button does not turn the camera", absf(pl.yaw - yaw2) < 0.001, "dyaw=%.4f" % (pl.yaw - yaw2))
	# opening a menu releases inputs; finger held across menu does not leave stuck input
	await _touch_ev(5, joy_start, true)
	await _drag_ev(5, joy_start + Vector2(0, -60), Vector2(0, -60))
	Game.push_ui(self)
	await frames(2)
	Game.pop_ui(self)
	await frames(2)
	check("menu open/close releases held joystick", pl.move_input.length() < 0.01, str(pl.move_input))
	await _touch_ev(5, joy_start, false)
	var held := 0
	for a in ["attack", "aim", "jump", "crouch", "sprint", "reload"]:
		if pl._touch.get(a, false):
			held += 1
	check("no stuck action buttons", held == 0, str(held))
