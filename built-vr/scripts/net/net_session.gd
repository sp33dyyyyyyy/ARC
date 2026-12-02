class_name NetSession
extends Node
## One online session: this headset either hosts a world (up to four players) or joins someone else's. Hosting needs no
## server: the host's headset is the server, other headsets on the same Wi-Fi find it with the six-digit code (or by typing
## its address). An optional PIN keeps people out; it is checked with a challenge so it never travels over the network.
##
## What is shared in this version: who is in the world, where everybody's head and hands are (drawn as avatars), and the
## loose pieces that came from the tablet (see NetWorld). Cuts, fasteners and what tools do are not shared yet (see
## docs/MULTIPLAYER.md).
##
## The session has its own SceneMultiplayer, rooted at this node, so several sessions can live in one process (the
## tests run a host and two joiners side by side) and the rest of the game never touches the network API.

signal state_changed
signal roster_changed
signal join_failed(reason: String)

enum State { OFFLINE, HOSTING, SEARCHING, JOINING, CONNECTED }

const PORT := 24680
const MAX_PLAYERS := 4
const POSE_HZ := 20.0
const SEARCH_S := 8.0
const CONNECT_S := 6.0

var state := State.OFFLINE
var code := ""
var pin := ""                              # "" = no PIN
var display_name := "Builder"
var roster := {}                           # peer id -> name (the host is 1)
var last_error := ""
var port := PORT
var api: SceneMultiplayer
var beacon: LanBeacon
var avatars := {}                          # peer id -> RemoteAvatar
var avatar_parent: Node3D
var pose_provider := Callable()            # () -> {head, left, right: Transform3D}, or {} when there is no pose yet

var _nonces := {}
var _attempt := 0
var _pose_clock := 0.0
var _rejected := ""

func _ready() -> void:
	api = SceneMultiplayer.new()
	api.auth_callback = _on_auth
	api.auth_timeout = 4.0
	api.peer_authenticating.connect(_on_authenticating)
	api.peer_authentication_failed.connect(_on_auth_failed)
	api.peer_connected.connect(_on_peer_connected)
	api.peer_disconnected.connect(_on_peer_disconnected)
	api.connected_to_server.connect(_on_connected)
	api.connection_failed.connect(_on_connection_failed)
	api.server_disconnected.connect(_on_server_gone)
	get_tree().set_multiplayer(api, get_path())
	beacon = LanBeacon.new()
	beacon.name = "Beacon"
	add_child(beacon)
	beacon.found.connect(_on_beacon_found)
	if avatar_parent == null:
		avatar_parent = get_parent() as Node3D

func is_online() -> bool:
	return state == State.HOSTING or state == State.CONNECTED

func is_host() -> bool:
	return state == State.HOSTING

func my_id() -> int:
	return api.get_unique_id() if api != null and api.multiplayer_peer != null else 0

func player_count() -> int:
	return roster.size()

func status_text() -> String:
	match state:
		State.OFFLINE:
			return last_error if last_error != "" else "Not in a world"
		State.HOSTING:
			return "Hosting - %d player%s" % [roster.size(), "" if roster.size() == 1 else "s"]
		State.SEARCHING:
			return "Looking for world %s on this Wi-Fi..." % NetCode.pretty(code)
		State.JOINING:
			return "Joining..."
		_:
			return "Connected - %d players" % roster.size()

# ------------------------------------------------------------------ hosting
## Starts a world on this headset. `world_pin` empty means anyone with the code can join.
func host_world(world_pin := "") -> Error:
	leave()
	if not NetCode.valid_pin(world_pin):
		last_error = "A PIN is %d to %d digits" % [NetCode.PIN_MIN, NetCode.PIN_MAX]
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)       # one spare connection, so a fifth can be told the world is full
	if err != OK:
		last_error = "Could not open the world (port %d busy?)" % port
		return err
	api.multiplayer_peer = peer
	code = NetCode.generate()
	pin = world_pin
	roster = {1: display_name}
	last_error = ""
	state = State.HOSTING
	beacon.announce(code, port, pin != "", display_name, roster.size())
	state_changed.emit()
	roster_changed.emit()
	return OK

# ------------------------------------------------------------------ joining
## Looks for the world with this code on the local network, then joins it.
func join_code(code_text: String, join_pin := "") -> void:
	leave()
	var c := NetCode.digits(code_text)
	if not NetCode.valid_code(c):
		_fail("The code is six digits")
		return
	if not NetCode.valid_pin(join_pin):
		_fail("A PIN is %d to %d digits" % [NetCode.PIN_MIN, NetCode.PIN_MAX])
		return
	code = c
	pin = join_pin
	var err := beacon.search(c)
	if err != OK:
		_fail("Could not listen on the network")
		return
	state = State.SEARCHING
	state_changed.emit()
	_attempt += 1
	var mine := _attempt
	get_tree().create_timer(SEARCH_S).timeout.connect(func():
		if mine == _attempt and state == State.SEARCHING:
			_fail("No world with that code on this Wi-Fi. Is the host on the same network? You can type their address instead."))

## Joins a host at a known address (the host's tablet shows it).
func join_address(ip: String, host_port := PORT, join_pin := "") -> void:
	leave()
	if not NetCode.valid_pin(join_pin):
		_fail("A PIN is %d to %d digits" % [NetCode.PIN_MIN, NetCode.PIN_MAX])
		return
	pin = join_pin
	_connect_to(ip, host_port)

func _connect_to(ip: String, host_port: int) -> void:
	beacon.stop()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, host_port)
	if err != OK:
		_fail("Could not start connecting")
		return
	api.multiplayer_peer = peer
	state = State.JOINING
	_rejected = ""
	state_changed.emit()
	_attempt += 1
	var mine := _attempt
	get_tree().create_timer(CONNECT_S).timeout.connect(func():
		if mine == _attempt and state == State.JOINING:
			_fail(_rejected if _rejected != "" else "The host did not answer"))

func _on_beacon_found(ip: String, host_port: int, has_pin: bool, _host_name: String) -> void:
	if state != State.SEARCHING:
		return
	if has_pin and pin == "":
		_fail("That world has a PIN: type it, then join again")
		return
	_connect_to(ip, host_port)

## Leaves whatever world this is, and goes quiet.
func leave() -> void:
	_attempt += 1
	if beacon != null:
		beacon.stop()
	if api != null and api.multiplayer_peer != null and not (api.multiplayer_peer is OfflineMultiplayerPeer):
		api.multiplayer_peer.close()
	if api != null:
		api.multiplayer_peer = OfflineMultiplayerPeer.new()
	for id in avatars.keys():
		_drop_avatar(id)
	roster.clear()
	_nonces.clear()
	code = ""
	var was := state
	state = State.OFFLINE
	if was != State.OFFLINE:
		state_changed.emit()
		roster_changed.emit()

func _fail(reason: String) -> void:
	leave()
	last_error = reason
	state_changed.emit()
	join_failed.emit(reason)

# ------------------------------------------------------------------ the PIN check
func _on_authenticating(id: int) -> void:
	if api.is_server():
		if roster.size() + _nonces.size() >= MAX_PLAYERS:
			api.send_auth(id, "X:This world is full".to_utf8_buffer())
			_kick_soon(id)
			return
		var nonce := NetCode.new_nonce()
		_nonces[id] = nonce
		api.send_auth(id, ("N:" + nonce).to_utf8_buffer())

func _on_auth(id: int, data: PackedByteArray) -> void:
	var text := data.get_string_from_utf8()
	if api.is_server():
		if not text.begins_with("P:") or not _nonces.has(id):
			_kick_soon(id)
			return
		var nonce: String = _nonces[id]
		_nonces.erase(id)
		if pin == "" or text.substr(2) == NetCode.proof(nonce, pin):
			api.complete_auth(id)
		else:
			api.send_auth(id, ("X:" + ("Wrong PIN" if text.substr(2) != NetCode.proof(nonce, "") else "That world has a PIN")).to_utf8_buffer())
			_kick_soon(id)
	else:
		if text.begins_with("N:"):
			api.send_auth(1, ("P:" + NetCode.proof(text.substr(2), pin)).to_utf8_buffer())
			api.complete_auth(1)
		elif text.begins_with("X:"):
			_rejected = text.substr(2)
			_fail.call_deferred(_rejected)

func _kick_soon(id: int) -> void:
	await get_tree().create_timer(0.3).timeout
	if api != null and api.multiplayer_peer != null and not (api.multiplayer_peer is OfflineMultiplayerPeer) and id in api.get_peers():
		api.disconnect_peer(id)

func _on_auth_failed(_id: int) -> void:
	if not api.is_server():
		_fail(_rejected if _rejected != "" else "Could not join (wrong PIN?)")

# ------------------------------------------------------------------ connection events
func _on_connected() -> void:
	state = State.CONNECTED
	last_error = ""
	state_changed.emit()
	_hello.rpc_id(1, display_name)

func _on_connection_failed() -> void:
	if state == State.JOINING:
		_fail(_rejected if _rejected != "" else "Could not connect to the host")

func _on_server_gone() -> void:
	var msg := "The host closed the world"
	leave()
	last_error = msg
	state_changed.emit()

func _on_peer_connected(_id: int) -> void:
	pass

func _on_peer_disconnected(id: int) -> void:
	if api.is_server() and roster.has(id):
		roster.erase(id)
		_drop_avatar(id)
		_set_roster.rpc(roster)
		beacon.update_players(roster.size())
		roster_changed.emit()

# ------------------------------------------------------------------ roster
@rpc("any_peer", "call_remote", "reliable")
func _hello(player_name: String) -> void:
	if not api.is_server():
		return
	var id := api.get_remote_sender_id()
	roster[id] = _unique_name(_clean_name(player_name), id)
	_set_roster.rpc(roster)
	_apply_roster()
	beacon.update_players(roster.size())

@rpc("authority", "call_remote", "reliable")
func _set_roster(r: Dictionary) -> void:
	roster = r.duplicate()
	_apply_roster()

func _apply_roster() -> void:
	var me := my_id()
	for id in roster.keys():
		if id == me:
			continue
		if not avatars.has(id):
			_make_avatar(id, String(roster[id]))
		else:
			(avatars[id] as RemoteAvatar).set_name_text(String(roster[id]))
	for id in avatars.keys():
		if not roster.has(id):
			_drop_avatar(id)
	roster_changed.emit()

static func _clean_name(n: String) -> String:
	var t := n.strip_edges().substr(0, 16)
	return t if t != "" else "Builder"

func _unique_name(n: String, id: int) -> String:
	var taken := {}
	for k in roster:
		if k != id:
			taken[roster[k]] = true
	if not taken.has(n):
		return n
	var i := 2
	while taken.has("%s %d" % [n, i]):
		i += 1
	return "%s %d" % [n, i]

# ------------------------------------------------------------------ avatars and poses
func _make_avatar(id: int, nm: String) -> void:
	if avatar_parent == null or not is_inside_tree():
		return
	var a := RemoteAvatar.new()
	a.name = "Avatar%d" % id
	avatar_parent.add_child(a)
	a.setup(id, nm)
	avatars[id] = a

func _drop_avatar(id: int) -> void:
	if avatars.has(id):
		if is_instance_valid(avatars[id]):
			(avatars[id] as Node).queue_free()
		avatars.erase(id)

static func pack_pose(head: Transform3D, left: Transform3D, right: Transform3D) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for t in [head, left, right]:
		var q: Quaternion = (t as Transform3D).basis.get_rotation_quaternion()
		out.append_array([t.origin.x, t.origin.y, t.origin.z, q.x, q.y, q.z, q.w])
	return out

static func unpack_pose(p: PackedFloat32Array) -> Array:
	if p.size() != 21:
		return []
	var out := []
	for i in 3:
		var o := i * 7
		out.append(Transform3D(Basis(Quaternion(p[o + 3], p[o + 4], p[o + 5], p[o + 6]).normalized()), Vector3(p[o], p[o + 1], p[o + 2])))
	return out

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _pose_up(p: PackedFloat32Array) -> void:
	if not api.is_server():
		return
	var id := api.get_remote_sender_id()
	_show_pose(id, p)
	for other in roster:
		if other != id and other != 1:
			_pose_down.rpc_id(other, id, p)

@rpc("authority", "call_remote", "unreliable_ordered")
func _pose_down(id: int, p: PackedFloat32Array) -> void:
	_show_pose(id, p)

func _show_pose(id: int, p: PackedFloat32Array) -> void:
	var t := unpack_pose(p)
	if t.is_empty() or not avatars.has(id):
		return
	var a: RemoteAvatar = avatars[id]
	var first: bool = not bool(a.get_meta("seen", false))
	a.set_meta("seen", true)
	a.set_pose(t[0], t[1], t[2], first)

func _process(dt: float) -> void:
	if not is_online() or roster.size() < 2 or not pose_provider.is_valid():
		return
	_pose_clock += dt
	if _pose_clock < 1.0 / POSE_HZ:
		return
	_pose_clock = 0.0
	var pose: Dictionary = pose_provider.call()
	if pose.is_empty():
		return
	var packed := pack_pose(pose["head"], pose["left"], pose["right"])
	if api.is_server():
		for other in roster:
			if other != 1:
				_pose_down.rpc_id(other, 1, packed)
	else:
		_pose_up.rpc_id(1, packed)

func _exit_tree() -> void:
	if api != null and api.multiplayer_peer != null and not (api.multiplayer_peer is OfflineMultiplayerPeer):
		api.multiplayer_peer.close()
