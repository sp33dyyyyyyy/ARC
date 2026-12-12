extends Node
## Central sandbox state: world references, spawning, undo, time and gravity,
## noise events for NPC awareness, and environment reset.

signal toast(text: String)
signal npc_count_changed(count: int)
signal frozen_changed(frozen: bool)
signal hotbar_changed
signal ui_state_changed(blocking: bool)
signal undo_changed
signal reading(result: Dictionary)    # a diagnostic reading / treatment result to show on the HUD

const DEFAULT_GRAVITY := 9.81
const KILL_Y := -40.0

var main: Node3D
var world: Node3D
var facility: Facility
var player: PlayerController
var props_root: Node3D
var npcs_root: Node3D
var debris_root: Node3D
var blood: BloodSystem
var fx: Fx
var hud: Hud
var placement: Placement
var thumbs: Thumbs
var med_ui: Control             # MedPanel (patient chart, imaging, equipment picker)
var last_patient: Npc = null    # most recently examined patient (monitors and devices link to it)
var world_shot: Image          # last gameplay frame (thumbnail source for saves), taken before a menu opens

var gravity := DEFAULT_GRAVITY
var time_scale := 1.0
var frozen := false
## True while any menu / dialog owns the screen. Owners push themselves with
## `push_ui` and pop with `pop_ui`, so closing one menu can never unblock another.
var ui_blocking: bool:
	get: return not _ui_owners.is_empty()
var _ui_owners: Dictionary = {}
var selected: Node3D = null
var spawn_point := Vector3(0, 0.15, 22)
var undo_stack: Array = []          # {"type": "spawn", "node": Node} | {"type": "remove", "data": Dictionary}
const DEFAULT_HOTBAR: Array[String] = ["pistol", "knife", "bat", "bandage", "physgun"]
var hotbar: Array[String] = ["pistol", "knife", "bat", "bandage", "physgun"]
var hotbar_index := 0
## True while nothing is drawn (VR belt: the item sits in its holster).
var holstered := false

var _kill_timer := 0.0

func register_world(m: Node3D, w: Node3D) -> void:
	main = m
	world = w
	props_root = Node3D.new(); props_root.name = "Props"; w.add_child(props_root)
	npcs_root = Node3D.new(); npcs_root.name = "NPCs"; w.add_child(npcs_root)
	debris_root = Node3D.new(); debris_root.name = "Debris"; w.add_child(debris_root)

func _physics_process(delta: float) -> void:
	if _step_left > 0:
		_step_left -= 1
		if _step_left == 0:
			_set_bodies_frozen(true)
			frozen = true
	_kill_timer += delta
	if _kill_timer < 0.5 or world == null:
		return
	_kill_timer = 0.0
	Debris.tick()
	enforce_ragdoll_limit()
	# Safety net: anything that ever falls through the map is recovered.
	for root in [props_root, debris_root]:
		for c in root.get_children():
			if c is Node3D and c.global_position.y < KILL_Y:
				if root == props_root and c is RigidBody3D:
					c.global_position = spawn_point + Vector3(0, 3, -4)
					c.linear_velocity = Vector3.ZERO
				elif c is RigidBody3D and c.is_in_group("debris"):
					Debris.retire(c)
				else:
					c.queue_free()
	for n in npcs_root.get_children():
		if n.has_method("rescue_if_fallen"):
			n.rescue_if_fallen(KILL_Y, spawn_point + Vector3(2, 2, -6))
	if player and player.global_position.y < KILL_Y:
		player.global_position = spawn_point

# ------------------------------------------------------------------ time / gravity

func set_gravity(g: float) -> void:
	gravity = g
	if world:
		PhysicsServer3D.area_set_param(world.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, g)
	for b in get_tree().get_nodes_in_group("sim_body"):
		if b is RigidBody3D and b.sleeping:
			b.sleeping = false

func set_time_scale(s: float) -> void:
	time_scale = clampf(s, 0.05, 1.0)
	Engine.time_scale = time_scale
	AudioServer.playback_speed_scale = lerpf(0.55, 1.0, time_scale)

## Real-time delta for things that should not slow down (player, UI).
func real_delta(delta: float) -> float:
	return delta / maxf(Engine.time_scale, 0.0001)

func set_frozen(f: bool) -> void:
	if f == frozen:
		return
	frozen = f
	_step_left = 0
	_set_bodies_frozen(f)
	frozen_changed.emit(frozen)
	toast.emit("Simulation frozen" if frozen else "Simulation resumed")

var _step_left := 0
var steps_taken := 0

## Frame-by-frame: freezes the simulation if it is running, otherwise advances exactly one physics tick.
func step_frame() -> void:
	if not frozen:
		set_frozen(true)
		toast.emit("Simulation paused: press the step key to advance one frame")
		return
	if _step_left > 0:
		return
	frozen = false
	_set_bodies_frozen(false)
	_step_left = 2
	steps_taken += 1

func _set_bodies_frozen(f: bool) -> void:
	for b in get_tree().get_nodes_in_group("sim_body"):
		if not (b is RigidBody3D) or not is_instance_valid(b):
			continue
		if f:
			if b.freeze:
				continue
			b.set_meta("fz_lv", b.linear_velocity)
			b.set_meta("fz_av", b.angular_velocity)
			b.set_meta("fz", true)
			b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			b.freeze = true
		elif b.has_meta("fz"):
			b.remove_meta("fz")
			b.freeze = false
			b.linear_velocity = b.get_meta("fz_lv", Vector3.ZERO)
			b.angular_velocity = b.get_meta("fz_av", Vector3.ZERO)

# ------------------------------------------------------------------ spawning

func npc_count() -> int:
	var c := 0
	for n in npcs_root.get_children():
		if not n.is_queued_for_deletion():
			c += 1
	return c

func spawn(id: String, xf: Transform3D, record_undo: bool = true) -> Node3D:
	var def: Dictionary = ItemDB.get_def(id)
	if def.is_empty():
		return null
	var node: Node3D = null
	match def["kind"]:
		"prop":
			node = Prop.create(id)
			props_root.add_child(node)
			node.global_transform = xf
		"rope":
			node = Rope.create_hanging(xf.origin)
			props_root.add_child(node)
		"target":
			node = RangeTarget.create_spawned(id, str(def.get("target", "paper")))
			props_root.add_child(node)
			node.global_transform = Transform3D(Basis(Vector3.UP, xf.basis.get_euler().y), xf.origin)
		"npc":
			if npc_count() >= int(Settings.g("max_npcs", 10)):
				toast.emit("NPC limit reached (%d). Raise it in Settings > Performance." % int(Settings.g("max_npcs", 10)))
				return null
			var nn := Npc.create(def.get("npc_kind", "neutral"))
			nn.start_pose = str(def.get("pose", "stand"))
			nn.start_preset = str(def.get("preset", ""))
			node = nn
			npcs_root.add_child(node)
			node.global_transform = Transform3D(Basis(Vector3.UP, xf.basis.get_euler().y), xf.origin)
			npc_count_changed.emit(npc_count())
		"scenario":
			node = MedScenario.spawn(id, xf)
			Sfx.play3d("spawn", xf.origin, -8.0)
			return node
		_:
			return null
	if node:
		node.set_meta("spawn_xf", node.global_transform)
	if record_undo and node:
		record_spawn(node)
	Sfx.play3d("spawn", xf.origin, -8.0)
	return node

## R: puts the held / selected / aimed object back where it was spawned (characters are healed and stood up).
func reset_aimed_object() -> void:
	var t: Node = null
	if player and player.tools and player.tools.held and is_instance_valid(player.tools.held):
		t = owner_root(player.tools.held)
	elif selected and is_instance_valid(selected):
		t = selected
	elif player and player.aim_target and is_instance_valid(player.aim_target):
		t = owner_root(player.aim_target)
	if t == null or t.is_in_group("map_fixture"):
		toast.emit("Aim at an object (or grab it) to reset it")
		return
	selected = t as Node3D
	reset_node(t)

func reset_node(t: Node) -> void:
	if player and player.tools and player.tools.held and owner_root(player.tools.held) == t:
		player.tools.release(false)
	if t is Npc:
		(t as Npc).reset_character()
		toast.emit("Character reset")
		return
	if t is RigidBody3D:
		var rb := t as RigidBody3D
		var xf: Transform3D = rb.get_meta("spawn_xf", Transform3D(Basis.IDENTITY, rb.global_position + Vector3(0, 0.5, 0)))
		rb.freeze = false
		rb.remove_meta("fz")
		rb.global_transform = xf
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
		rb.sleeping = false
		if frozen:
			rb.set_meta("fz", true)
			rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			rb.freeze = true
		toast.emit("Object reset")
	elif t is Node3D:
		if t.has_meta("spawn_xf"):
			(t as Node3D).global_transform = t.get_meta("spawn_xf")
		toast.emit("Object reset")

func show_reading(result: Dictionary) -> void:
	reading.emit(result)

## Opens the patient chart for an NPC (no-op until the UI exists, e.g. in headless tests).
func open_patient(npc: Npc) -> void:
	last_patient = npc
	if med_ui and med_ui.has_method("open_patient"):
		med_ui.call("open_patient", npc)

func push_ui(owner_: Object) -> void:
	var was := ui_blocking
	_ui_owners[owner_.get_instance_id()] = true
	if not was:
		ui_state_changed.emit(true)

func pop_ui(owner_: Object) -> void:
	var was := ui_blocking
	_ui_owners.erase(owner_.get_instance_id())
	if was and not ui_blocking:
		ui_state_changed.emit(false)

func clear_ui_owners() -> void:
	var was := ui_blocking
	_ui_owners.clear()
	if was:
		ui_state_changed.emit(false)

func snap_world() -> void:
	var img := get_viewport().get_texture().get_image()
	if img:
		img.resize(320, 180, Image.INTERPOLATE_BILINEAR)
		world_shot = img

func record_spawn(node: Node) -> void:
	undo_stack.append({"type": "spawn", "node": node})
	if undo_stack.size() > 100:
		undo_stack.pop_front()
	undo_changed.emit()

func can_undo() -> bool:
	return not undo_stack.is_empty()

## Undoes the last spawn (removes it) or the last removal (puts it back).
func undo() -> void:
	while not undo_stack.is_empty():
		var a: Dictionary = undo_stack.pop_back()
		undo_changed.emit()
		if a["type"] == "spawn":
			var n = a["node"]
			if is_instance_valid(n) and not n.is_queued_for_deletion():
				remove_object(n, false)
				toast.emit("Undid spawn")
				return
		elif a["type"] == "remove":
			var node := SaveSystem.restore_node(a["data"])
			if node:
				if fx:
					fx.puff(node.global_position)
				Sfx.play3d("spawn", node.global_position, -8.0)
				toast.emit("Restored removed object")
				_emit_npc_count.call_deferred()
				return
	toast.emit("Nothing to undo")

## Ragdolls that have come to rest as casualties sleep (cost nothing) once more than
## `max_ragdolls` are on the floor; the oldest go first. Any hit or grab wakes them.
func enforce_ragdoll_limit(newest: Npc = null) -> void:
	if npcs_root == null:
		return
	var limit := int(Settings.g("max_ragdolls", 8))
	var live: Array = []
	for n in npcs_root.get_children():
		var npc := n as Npc
		if npc and npc.guard != null and not npc.guard.asleep and not npc.is_queued_for_deletion():
			live.append(npc)
	if live.size() <= limit:
		return
	live.sort_custom(func(a, b): return a.ragdoll_since < b.ragdoll_since)
	var excess := live.size() - limit
	for npc2 in live:
		if excess <= 0:
			break
		if npc2 == newest or (npc2.health.is_conscious() and npc2.kind != "dummy"):
			continue
		npc2.guard.sleep()
		excess -= 1

func ragdoll_counts() -> Vector2i:
	var total := 0
	var awake := 0
	if npcs_root:
		for n in npcs_root.get_children():
			var npc := n as Npc
			if npc and npc.guard != null:
				total += 1
				if not npc.guard.asleep:
					awake += 1
	return Vector2i(total, awake)

func undo_spawn() -> void:
	undo()

func remove_object(n: Node, record_undo: bool = true) -> void:
	if not is_instance_valid(n):
		return
	var root := owner_root(n)
	if root == null:
		return
	if root.is_in_group("map_fixture"):
		toast.emit("Map structure can't be removed")
		return
	if fx and root is Node3D:
		fx.puff((root as Node3D).global_position)
	Sfx.play3d("remove", (root as Node3D).global_position, -6.0)
	if root == selected:
		selected = null
	if record_undo:
		var data := SaveSystem.serialize_node(root)
		if not data.is_empty():
			undo_stack.append({"type": "remove", "data": data})
			if undo_stack.size() > 100:
				undo_stack.pop_front()
			undo_changed.emit()
	var was_npc := root.is_in_group("npc")
	root.queue_free()
	if was_npc:
		_emit_npc_count.call_deferred()

## Climbs from a collider / hitbox / ragdoll part to the removable object root.
func owner_root(n: Node) -> Node:
	var cur := n
	while cur != null:
		if cur.is_in_group("npc") or cur.is_in_group("spawnable") or cur.is_in_group("map_fixture"):
			return cur
		cur = cur.get_parent()
	return null

func delete_selected() -> void:
	if selected and is_instance_valid(selected):
		remove_object(selected)
	else:
		toast.emit("Nothing selected. Aim at an object with the physics or removal tool first.")

func remove_all_npcs() -> void:
	for n in npcs_root.get_children():
		n.queue_free()
	_emit_npc_count.call_deferred()
	toast.emit("Removed all NPCs")

func remove_all_props() -> void:
	for c in props_root.get_children():
		c.queue_free()
	undo_stack.clear()
	undo_changed.emit()
	selected = null
	toast.emit("Removed all props")

func clear_blood() -> void:
	if blood:
		blood.clear_all()
	for n in npcs_root.get_children():
		if n.has_method("clear_wound_marks"):
			n.clear_wound_marks()
	toast.emit("Blood cleared")

func clear_debris() -> void:
	for c in debris_root.get_children():
		if c is RigidBody3D and c.is_in_group("debris"):
			Debris.retire(c)
		else:
			c.queue_free()

func reset_environment(respawn_defaults: bool = true) -> void:
	set_frozen(false)
	for c in props_root.get_children():
		c.queue_free()
	for c in npcs_root.get_children():
		c.queue_free()
	clear_debris()
	if blood:
		blood.clear_all()
	if facility and facility.has_method("reset_fixtures"):
		facility.reset_fixtures(respawn_defaults)
	undo_stack.clear()
	undo_changed.emit()
	selected = null
	set_gravity(DEFAULT_GRAVITY)
	set_time_scale(1.0)
	if player and player.has_method("respawn"):
		player.respawn()
	_emit_npc_count.call_deferred()
	toast.emit("Environment reset")

# ------------------------------------------------------------------ hotbar

func add_to_hotbar(id: String) -> void:
	var i := hotbar.find(id)
	if i == -1:
		if hotbar.size() >= 8:
			hotbar[hotbar_index] = id
			i = hotbar_index
		else:
			hotbar.append(id)
			i = hotbar.size() - 1
	hotbar_index = i
	holstered = false
	hotbar_changed.emit()

func remove_from_hotbar(index: int) -> void:
	if index >= 0 and index < hotbar.size() and hotbar.size() > 1:
		hotbar.remove_at(index)
		hotbar_index = clampi(hotbar_index, 0, hotbar.size() - 1)
		hotbar_changed.emit()

func select_slot(i: int) -> void:
	if i >= 0 and i < hotbar.size():
		hotbar_index = i
		holstered = false
		hotbar_changed.emit()

## Puts the drawn item back into its belt holster.
func holster() -> void:
	if holstered:
		return
	holstered = true
	hotbar_changed.emit()

func current_item() -> String:
	if hotbar.is_empty() or holstered:
		return ""
	return hotbar[clampi(hotbar_index, 0, hotbar.size() - 1)]

# ------------------------------------------------------------------ awareness

## A loud or alarming event that NPCs within radius react to.
func emit_noise(pos: Vector3, radius: float, kind: String, source: Node = null) -> void:
	if npcs_root == null:
		return
	for n in npcs_root.get_children():
		if n.has_method("hear") and n.global_position.distance_to(pos) <= radius:
			n.hear(pos, kind, source)

func say(text: String) -> void:
	toast.emit(text)

func _emit_npc_count() -> void:
	npc_count_changed.emit(npc_count())
