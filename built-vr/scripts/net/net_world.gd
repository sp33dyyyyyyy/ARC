class_name NetWorld
extends Node
## Shares the loose pieces of a world between the headsets in it: the host's world is the real one. Every piece that
## came from the tablet (timber, sheets, tools, equipment, fasteners) or from a saw cut gets a number, and so does every
## nail, screw and bolt; the host sends where each awake one
## is about 15 times a second and the others show them (frozen, smoothed). Pick a piece up and you simulate it yourself
## while you hold it (so it follows your hand with no delay) and stream where it is; let go and the host takes it over
## with your last speed. Spawning, deleting and clearing from any tablet reaches everybody.
##
## A cut piece is sent as its shape (the faces of the wood), a fastener as where it went in and how deep, and the
## joints are rebuilt on each headset. Not shared yet: what tools are doing (a saw's cut in progress, a winch lifting,
## the nail gun's magazine), pencil marks and sanding made after a piece first appeared. Everything here is a child of the NetSession, so its calls travel on that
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
var fasteners := {}                          # fastener number -> Embedded
var _fast_next := 1                          # host: next fastener number
var _fast_tmp := {}                          # this headset's own numbers for fasteners it drove, until the host numbers them
var _fast_tmp_next := 1
var _fast_depth := {}                        # fastener number -> depth last sent
var _fast_other := {}                        # fastener number -> the second piece's number last sent

func _ready() -> void:
	session = get_parent() as NetSession
	if session != null:
		session.roster_changed.connect(_on_roster)
		session.state_changed.connect(_on_state)

## Leaving a world (or the host closing it): the pieces here stop being copies and become ordinary loose pieces again.
func _on_state() -> void:
	if session == null or session.is_online() or objs.is_empty() and fasteners.is_empty():
		return
	for id in objs.keys():
		var g = objs[id]
		if is_instance_valid(g):
			g.remove_meta("net_id")
			if g.has_meta("net_tmp"):
				g.remove_meta("net_tmp")
			if g.freeze and not g.anchored:
				_to_simulated(g)
	for fid in fasteners.keys():
		var rec = fasteners[fid]
		if rec != null:
			rec.net_id = 0
	objs.clear()
	fasteners.clear()
	held_by.clear()
	_target.clear()
	_mine.clear()
	_sent.clear()
	_synced.clear()
	_fast_depth.clear()
	_fast_other.clear()
	_fast_tmp.clear()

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

func _make_replica(id: int, data: Dictionary) -> void:
	if objs.has(id) and is_instance_valid(objs[id]):
		return
	var g := WorldCodec.make_piece(data)
	if g == null:
		return
	WorldCodec.place_piece(g, data, objects_parent)
	_register(id, g)
	_to_proxy(g, g.transform)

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
		if g == null or not is_instance_valid(g) or known.has(g.get_instance_id()) or not (g.has_meta("net_recipe") or g.has_meta("solid")):
			continue
		if g.has_meta("net_id") or g.has_meta("net_tmp") or not objects_parent.is_ancestor_of(g):
			continue
		var data := WorldCodec.piece_data(g, objects_parent)
		if data.is_empty():
			continue
		if is_host():
			var id := _next_id
			_next_id += 1
			_register(id, g)
			for peer in session.roster:
				if peer != 1:
					_obj_spawn.rpc_id(peer, id, data, 1, 0)
		else:
			var tmp := _tmp
			_tmp += 1
			g.set_meta("net_tmp", tmp)
			_req_spawn.rpc_id(1, tmp, data)
	_scan_fasteners()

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
		if is_instance_valid(g):
			var data := WorldCodec.piece_data(g, objects_parent)
			if not data.is_empty():
				list.append([id, data])
	var fast: Array = []
	for fid in fasteners.keys():
		var rec: Embedded = fasteners[fid]
		if rec != null and is_instance_valid(rec.host) and id_of(rec.host) != 0:
			fast.append([fid, id_of(rec.host), id_of(rec.other) if is_instance_valid(rec.other) else 0, WorldCodec.fastener_core(rec)])
	_sync_all.rpc_id(peer, list, fast)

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
func _obj_spawn(id: int, data: Dictionary, origin: int, tmp: int) -> void:
	if not active():
		return
	if origin == session.my_id() and tmp != 0:
		for g in get_tree().get_nodes_in_group("grabbables"):
			if is_instance_valid(g) and int(g.get_meta("net_tmp", 0)) == tmp and not g.has_meta("net_id"):
				_register(id, g)
				return
		return
	_make_replica(id, data)

@rpc("authority", "call_remote", "reliable")
func _sync_all(list: Array, fast: Array) -> void:
	if not active():
		return
	last_sync_count = list.size()
	for e in list:
		_make_replica(int(e[0]), e[1])
	for f in fast:
		_make_fastener(int(f[0]), int(f[1]), int(f[2]), f[3])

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
func _req_spawn(tmp: int, data: Dictionary) -> void:
	if not active() or not is_host():
		return
	var sender := session.api.get_remote_sender_id()
	var g := WorldCodec.make_piece(data)
	if g == null:
		return
	WorldCodec.place_piece(g, data, objects_parent)
	var id := _next_id
	_next_id += 1
	_register(id, g)
	for peer in session.roster:
		if peer != 1:
			_obj_spawn.rpc_id(peer, id, data, sender, tmp)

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

# ------------------------------------------------------------------ fasteners
func _mine_fasteners() -> Array:
	var out: Array = []
	for rec in Embedded.registry:
		if is_instance_valid(rec.host) and objects_parent.is_ancestor_of(rec.host):
			out.append(rec)
	return out

## Numbers fasteners that are new, sends how far the others have been driven, and reports ones that are gone.
func _scan_fasteners() -> void:
	var mine := _mine_fasteners()
	var live := {}
	for rec in mine:
		live[rec.get_instance_id()] = true
		if rec.net_id != 0:
			var last: float = float(_fast_depth.get(rec.net_id, rec.depth_mm))
			var oid_now := id_of(rec.other) if is_instance_valid(rec.other) else 0
			if absf(rec.depth_mm - last) > 0.4 or oid_now != int(_fast_other.get(rec.net_id, oid_now)):
				_fast_depth[rec.net_id] = rec.depth_mm
				_fast_other[rec.net_id] = oid_now
				_send_fastener_state(rec)
			continue
		if _fast_tmp.values().has(rec):
			continue
		var hid := id_of(rec.host)
		if hid == 0:
			continue                          # its piece has no number yet: next time
		var oid := id_of(rec.other) if is_instance_valid(rec.other) else 0
		if is_instance_valid(rec.other) and oid == 0:
			continue
		if is_host():
			var fid := _fast_next
			_fast_next += 1
			rec.net_id = fid
			fasteners[fid] = rec
			_fast_depth[fid] = rec.depth_mm
			for peer in session.roster:
				if peer != 1:
					_fast_add.rpc_id(peer, fid, hid, oid, WorldCodec.fastener_core(rec), 1, 0)
		else:
			var tmp := _fast_tmp_next
			_fast_tmp_next += 1
			_fast_tmp[tmp] = rec
			_req_fast.rpc_id(1, tmp, hid, oid, WorldCodec.fastener_core(rec))
	for fid in fasteners.keys():
		var rec: Embedded = fasteners[fid]
		if rec == null or not Embedded.registry.has(rec) or not is_instance_valid(rec.host):
			fasteners.erase(fid)
			_fast_depth.erase(fid)
			if _remote_free.has(-fid):
				_remote_free.erase(-fid)
			elif is_host():
				for peer in session.roster:
					if peer != 1:
						_fast_remove.rpc_id(peer, fid)
			else:
				_req_fast_remove.rpc_id(1, fid)

func _send_fastener_state(rec: Embedded) -> void:
	var core := WorldCodec.fastener_core(rec)
	var oid := id_of(rec.other) if is_instance_valid(rec.other) else 0
	if is_host():
		for peer in session.roster:
			if peer != 1:
				_fast_state.rpc_id(peer, rec.net_id, core, oid)
	else:
		_req_fast_state.rpc_id(1, rec.net_id, core, oid)

## Links a fastener to the second piece it has reached, and rebuilds the joint.
func _link_other(rec: Embedded, oid: int, core: Dictionary) -> void:
	if rec.other != null or oid == 0 or not objs.has(oid) or not is_instance_valid(objs[oid]):
		return
	rec.other = objs[oid]
	rec.found_at_mm = float(core["found"])
	rec.scan_mm = rec.depth_mm
	if StructureManager.instance != null:
		StructureManager.instance.restore_fastener(rec)

func _make_fastener(fid: int, host_id: int, other_id: int, core: Dictionary) -> Embedded:
	if fasteners.has(fid):
		return fasteners[fid]
	var host = objs.get(host_id)
	if not is_instance_valid(host):
		return null
	var other = objs.get(other_id) if other_id != 0 else null
	var rec := WorldCodec.restore_fastener_between(core, host, other if is_instance_valid(other) else null)
	if rec == null:
		return null
	rec.net_id = fid
	fasteners[fid] = rec
	_fast_depth[fid] = rec.depth_mm
	return rec

func _remove_fastener(fid: int) -> void:
	if not fasteners.has(fid):
		return
	var rec: Embedded = fasteners[fid]
	_remote_free[-fid] = true
	if rec != null and Embedded.registry.has(rec):
		rec.destroy()

@rpc("authority", "call_remote", "reliable")
func _fast_add(fid: int, host_id: int, other_id: int, core: Dictionary, origin: int, tmp: int) -> void:
	if not active():
		return
	if origin == session.my_id() and tmp != 0:
		if _fast_tmp.has(tmp):
			var rec: Embedded = _fast_tmp[tmp]
			_fast_tmp.erase(tmp)
			if rec != null and Embedded.registry.has(rec):
				rec.net_id = fid
				fasteners[fid] = rec
				_fast_depth[fid] = rec.depth_mm
		return
	_make_fastener(fid, host_id, other_id, core)

@rpc("authority", "call_remote", "reliable")
func _fast_remove(fid: int) -> void:
	_remove_fastener(fid)

@rpc("authority", "call_remote", "reliable")
func _fast_state(fid: int, core: Dictionary, oid: int) -> void:
	if fasteners.has(fid) and fasteners[fid] != null:
		WorldCodec.apply_fastener_state(fasteners[fid], core)
		_fast_depth[fid] = float(core["depth"])
		_fast_other[fid] = oid
		_link_other(fasteners[fid], oid, core)

@rpc("any_peer", "call_remote", "reliable")
func _req_fast(tmp: int, host_id: int, other_id: int, core: Dictionary) -> void:
	if not active() or not is_host():
		return
	var sender := session.api.get_remote_sender_id()
	var rec := _make_fastener(_fast_next, host_id, other_id, core)
	if rec == null:
		return
	_fast_next += 1
	for peer in session.roster:
		if peer != 1:
			_fast_add.rpc_id(peer, rec.net_id, host_id, other_id, core, sender, tmp)

@rpc("any_peer", "call_remote", "reliable")
func _req_fast_remove(fid: int) -> void:
	if not active() or not is_host() or not fasteners.has(fid):
		return
	var sender := session.api.get_remote_sender_id()
	_remove_fastener(fid)
	for peer in session.roster:
		if peer != 1 and peer != sender:
			_fast_remove.rpc_id(peer, fid)

@rpc("any_peer", "call_remote", "reliable")
func _req_fast_state(fid: int, core: Dictionary, oid: int) -> void:
	if not active() or not is_host() or not fasteners.has(fid) or fasteners[fid] == null:
		return
	var sender := session.api.get_remote_sender_id()
	WorldCodec.apply_fastener_state(fasteners[fid], core)
	_fast_depth[fid] = float(core["depth"])
	_fast_other[fid] = oid
	_link_other(fasteners[fid], oid, core)
	for peer in session.roster:
		if peer != 1 and peer != sender:
			_fast_state.rpc_id(peer, fid, core, oid)
