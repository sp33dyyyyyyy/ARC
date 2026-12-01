class_name NetWorld
extends Node
## Shares the loose pieces of a world between the headsets in it: the host's world is the real one. Every piece that
## came from the tablet (timber, sheets, tools, equipment, fasteners) gets a number; the host sends where each awake one
## is about 15 times a second and the others show them (frozen, smoothed). Pick a piece up and you simulate it yourself
## while you hold it (so it follows your hand with no delay) and stream where it is; let go and the host takes it over
## with your last speed. Spawning, deleting and clearing from any tablet reaches everybody.
##
## Not shared yet: pieces made by cutting, what is nailed to what, and what tools do (a saw cuts, a winch lifts, only
## on the headset whose hand is on it). Everything here is a child of the NetSession, so its calls travel on that
## session's own multiplayer.

const HZ := 15.0
const SCAN_S := 0.25
const SMOOTH := 0.35

var session: NetSession
var objects_parent: Node3D                   # the node pieces live under (positions are sent relative to it)
var objs := {}                               # net id -> Grabbable
var held_by := {}                            # host: net id -> the peer holding it
var last_sync_count := 0

var _next_id := 1                            # host: next number to hand out
var _tmp := 1                                # this headset's own numbers for pieces it spawned, until the host numbers them
var _clock := 0.0
var _scan := 0.0
var _target := {}                            # id -> Transform3D (parent space) a replica is heading for
var _mine := {}                              # id -> true while this headset holds a replica
var _sent := {}                              # id -> last transform sent (host)
var _synced := {}                            # host: peers that have the full list
var _remote_free := {}                       # ids freed because the network said so (do not report them back)

func _ready() -> void:
	session = get_parent() as NetSession
	if session != null:
		session.roster_changed.connect(_on_roster)

func setup(parent: Node3D) -> void:
	objects_parent = parent

func active() -> bool:
	return session != null and session.is_online() and objects_parent != null and is_instance_valid(objects_parent)

func is_host() -> bool:
	return session != null and session.is_host()

# ------------------------------------------------------------------ helpers
func _local_xf(g: Node3D) -> Transform3D:
	return objects_parent.global_transform.affine_inverse() * g.global_transform

static func _pack(xf: Transform3D) -> Array:
	return [xf.origin, xf.basis.get_rotation_quaternion()]

static func _unpack(a: Array) -> Transform3D:
	return Transform3D(Basis(a[1] as Quaternion), a[0] as Vector3)

func _make(entry_id: String, length_mm: float) -> Grabbable:
	var entry := ItemDB.catalogue_entry(entry_id)
	if entry.is_empty():
		return null
	var g := Spawner.build_entry(entry, length_mm)
	if g != null:
		g.set_meta("net_recipe", {"entry_id": entry_id, "length_mm": length_mm})
	return g

func _free_node(g) -> void:
	if not is_instance_valid(g):
		return
	if g.is_inside_tree():
		g.get_parent().remove_child(g)
	g.free()

func id_of(g: Node) -> int:
	return int(g.get_meta("net_id", 0)) if is_instance_valid(g) else 0

func _register(id: int, g: Grabbable) -> void:
	g.set_meta("net_id", id)
	objs[id] = g

func _make_replica(id: int, entry_id: String, length_mm: float, xf: Transform3D) -> void:
	if objs.has(id) and is_instance_valid(objs[id]):
		return
	var g := _make(entry_id, length_mm)
	if g == null:
		return
	objects_parent.add_child(g)
	g.transform = xf
	_register(id, g)
	_to_proxy(g, xf)

## A replica is a frozen copy that follows the host.
func _to_proxy(g: Grabbable, xf: Transform3D) -> void:
	g.linear_velocity = Vector3.ZERO
	g.angular_velocity = Vector3.ZERO
	g.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	g.freeze = true
	_target[id_of(g)] = xf

func _to_simulated(g: Grabbable) -> void:
	g.freeze = false
	g.sleeping = false

# ------------------------------------------------------------------ the loop
func _physics_process(dt: float) -> void:
	if not active():
		return
	_scan += dt
	if _scan >= SCAN_S:
		_scan = 0.0
		_scan_pieces()
	_clock += dt
	var send := _clock >= 1.0 / HZ
	if send:
		_clock = 0.0
	if is_host():
		if send:
			_send_states()
	else:
		_follow(dt)
		if send:
			_stream_held()

## Numbers pieces that are new, and notices pieces that have gone.
func _scan_pieces() -> void:
	for id in objs.keys():
		if not is_instance_valid(objs[id]):
			objs.erase(id)
			_target.erase(id)
			_mine.erase(id)
			_sent.erase(id)
			held_by.erase(id)
			if _remote_free.has(id):
				_remote_free.erase(id)
			elif is_host():
				for peer in session.roster:
					if peer != 1:
						_obj_free.rpc_id(peer, id)
			else:
				_req_free.rpc_id(1, id)
	var known := {}
	for g in objs.values():
		known[g.get_instance_id()] = true
	for node in get_tree().get_nodes_in_group("grabbables"):
		var g := node as Grabbable
		if g == null or not is_instance_valid(g) or known.has(g.get_instance_id()) or not g.has_meta("net_recipe"):
			continue
		if g.has_meta("net_id") or g.has_meta("net_tmp") or not objects_parent.is_ancestor_of(g):
			continue
		var r: Dictionary = g.get_meta("net_recipe")
		if is_host():
			var id := _next_id
			_next_id += 1
			_register(id, g)
			for peer in session.roster:
				if peer != 1:
					_obj_spawn.rpc_id(peer, id, String(r["entry_id"]), float(r["length_mm"]), _pack(_local_xf(g)), 1, 0)
		else:
			var tmp := _tmp
			_tmp += 1
			g.set_meta("net_tmp", tmp)
			_req_spawn.rpc_id(1, tmp, String(r["entry_id"]), float(r["length_mm"]), _pack(_local_xf(g)))

# ------------------------------------------------------------------ host: sending
func _send_states() -> void:
	var batch: Array = []
	for id in objs.keys():
		var g = objs[id]
		if not is_instance_valid(g):
			continue
		var xf := _local_xf(g)
		if _sent.has(id):
			var prev: Transform3D = _sent[id]
			if prev.origin.distance_to(xf.origin) < 0.001 and prev.basis.get_rotation_quaternion().angle_to(xf.basis.get_rotation_quaternion()) < 0.002:
				continue
		_sent[id] = xf
		batch.append([id, xf.origin, xf.basis.get_rotation_quaternion()])
		if batch.size() >= 60:
			_broadcast_states(batch)
			batch = []
	if not batch.is_empty():
		_broadcast_states(batch)

func _broadcast_states(batch: Array) -> void:
	for peer in session.roster:
		if peer != 1 and _synced.has(peer):
			_obj_state.rpc_id(peer, batch)

func _on_roster() -> void:
	if not is_host() or session == null:
		return
	for peer in _synced.keys():
		if not session.roster.has(peer):
			_synced.erase(peer)
	for id in held_by.keys():
		if not session.roster.has(held_by[id]):
			_let_go_of(id, Vector3.ZERO, Vector3.ZERO)
	for peer in session.roster:
		if peer != 1 and not _synced.has(peer):
			_synced[peer] = true
			_send_all(peer)

func _send_all(peer: int) -> void:
	var list: Array = []
	for id in objs.keys():
		var g = objs[id]
		if is_instance_valid(g) and g.has_meta("net_recipe"):
			var r: Dictionary = g.get_meta("net_recipe")
			list.append([id, String(r["entry_id"]), float(r["length_mm"]), _pack(_local_xf(g))])
	_sync_all.rpc_id(peer, list)

func _let_go_of(id: int, lin: Vector3, ang: Vector3) -> void:
	held_by.erase(id)
	if objs.has(id) and is_instance_valid(objs[id]):
		var g = objs[id]
		_to_simulated(g)
		g.linear_velocity = lin
		g.angular_velocity = ang

# ------------------------------------------------------------------ clients: following and holding
func _follow(dt: float) -> void:
	for id in objs.keys():
		var g = objs[id]
		if not is_instance_valid(g):
			continue
		if _mine.has(id):
			if not g.is_held():
				_mine.erase(id)                      # let go: hand it back
				var xf := _local_xf(g)
				_drop.rpc_id(1, id, _pack(xf), g.linear_velocity, g.angular_velocity)
				_to_proxy(g, xf)
			continue
		if g.is_held():
			_mine[id] = true                         # picked up here: simulate it myself
			_to_simulated(g)
			_grab.rpc_id(1, id)
			continue
		if _target.has(id):
			var t: Transform3D = _target[id]
			var now: Transform3D = g.transform
			g.transform = now if now.is_equal_approx(t) else now.interpolate_with(t, clampf(SMOOTH * dt * 60.0, 0.0, 1.0))

func _stream_held() -> void:
	for id in _mine.keys():
		if objs.has(id) and is_instance_valid(objs[id]):
			_hold.rpc_id(1, id, _pack(_local_xf(objs[id])))

# ------------------------------------------------------------------ calls: host to clients
@rpc("authority", "call_remote", "reliable")
func _obj_spawn(id: int, entry_id: String, length_mm: float, xf: Array, origin: int, tmp: int) -> void:
	if not active():
		return
	if origin == session.my_id() and tmp != 0:
		for g in get_tree().get_nodes_in_group("grabbables"):
			if is_instance_valid(g) and int(g.get_meta("net_tmp", 0)) == tmp and not g.has_meta("net_id"):
				_register(id, g)
				return
		return
	_make_replica(id, entry_id, length_mm, _unpack(xf))

@rpc("authority", "call_remote", "reliable")
func _sync_all(list: Array) -> void:
	if not active():
		return
	last_sync_count = list.size()
	for e in list:
		_make_replica(int(e[0]), String(e[1]), float(e[2]), _unpack(e[3]))

@rpc("authority", "call_remote", "reliable")
func _obj_free(id: int) -> void:
	if objs.has(id):
		_remote_free[id] = true
		_free_node(objs[id])

@rpc("authority", "call_remote", "unreliable_ordered")
func _obj_state(batch: Array) -> void:
	if not active():
		return
	for e in batch:
		var id := int(e[0])
		if _mine.has(id) or not objs.has(id):
			continue
		_target[id] = Transform3D(Basis(e[2] as Quaternion), e[1] as Vector3)

# ------------------------------------------------------------------ calls: clients to host
@rpc("any_peer", "call_remote", "reliable")
func _req_spawn(tmp: int, entry_id: String, length_mm: float, xf: Array) -> void:
	if not active() or not is_host():
		return
	var sender := session.api.get_remote_sender_id()
	var g := _make(entry_id, length_mm)
	if g == null:
		return
	objects_parent.add_child(g)
	g.transform = _unpack(xf)
	var id := _next_id
	_next_id += 1
	_register(id, g)
	for peer in session.roster:
		if peer != 1:
			_obj_spawn.rpc_id(peer, id, entry_id, length_mm, xf, sender, tmp)

@rpc("any_peer", "call_remote", "reliable")
func _req_free(id: int) -> void:
	if not active() or not is_host() or not objs.has(id):
		return
	_remote_free[id] = true
	var sender := session.api.get_remote_sender_id()
	_free_node(objs[id])
	for peer in session.roster:
		if peer != 1 and peer != sender:
			_obj_free.rpc_id(peer, id)

@rpc("any_peer", "call_remote", "reliable")
func _grab(id: int) -> void:
	if not active() or not is_host() or not objs.has(id) or not is_instance_valid(objs[id]):
		return
	held_by[id] = session.api.get_remote_sender_id()
	var g = objs[id]
	g.linear_velocity = Vector3.ZERO
	g.angular_velocity = Vector3.ZERO
	g.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	g.freeze = true

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _hold(id: int, xf: Array) -> void:
	if not active() or not is_host() or held_by.get(id, 0) != session.api.get_remote_sender_id() or not objs.has(id):
		return
	var g = objs[id]
	if is_instance_valid(g):
		g.global_transform = objects_parent.global_transform * _unpack(xf)

@rpc("any_peer", "call_remote", "reliable")
func _drop(id: int, xf: Array, lin: Vector3, ang: Vector3) -> void:
	if not active() or not is_host() or held_by.get(id, 0) != session.api.get_remote_sender_id() or not objs.has(id):
		return
	var g = objs[id]
	if is_instance_valid(g):
		g.global_transform = objects_parent.global_transform * _unpack(xf)
	_let_go_of(id, lin, ang)
