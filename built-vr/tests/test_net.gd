extends RefCounted
## Online play: join codes and PINs, finding a world on the Wi-Fi, joining with and without a PIN, a full world, and
## everybody seeing everybody's head and hands. Real ENet connections over the loopback address, three headsets in one
## process (each NetSession has its own multiplayer).

var _tree: SceneTree
var _arena: Node3D

func _wait_until(cond: Callable, seconds := 4.0) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await _tree.create_timer(0.05).timeout
		t += 0.05
	return cond.call()

func _make(name: String, port: int) -> NetSession:
	var s := NetSession.new()
	s.name = name
	s.port = port
	s.display_name = name
	s.avatar_parent = _arena
	_arena.add_child(s)
	s.beacon.port = port + 1
	s.beacon.targets = ["127.0.0.1"]
	return s

func _pose(at: Vector3) -> Callable:
	return func(): return {"head": Transform3D(Basis.IDENTITY, at), "left": Transform3D(Basis.IDENTITY, at + Vector3(-0.3, -0.4, -0.3)), "right": Transform3D(Basis.IDENTITY, at + Vector3(0.3, -0.4, -0.3))}

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree

	# ---------------- codes and PINs
	var c := NetCode.generate()
	T.eq(c.length(), 6, "a code is six digits")
	T.truthy(NetCode.valid_code(c), "and is valid")
	T.eq(NetCode.pretty("482913"), "482-913", "it is shown as 482-913")
	T.eq(NetCode.digits("48-29 13x"), "482913", "typed text keeps only its digits")
	T.eq(NetCode.valid_code("12345"), false, "five digits is not a code")
	T.eq(NetCode.valid_code("12345a"), false, "nor is a letter")
	T.truthy(NetCode.valid_pin(""), "no PIN is allowed")
	T.truthy(NetCode.valid_pin("1234") and NetCode.valid_pin("12345678"), "four to eight digits is a PIN")
	T.eq(NetCode.valid_pin("123"), false, "three digits is too short")
	T.eq(NetCode.valid_pin("123456789"), false, "nine is too long")
	T.eq(NetCode.valid_pin("12ab"), false, "digits only")
	T.truthy(NetCode.beacon_tag("123456") != "123456" and NetCode.beacon_tag("123456").find("123456") < 0, "the Wi-Fi announcement does not contain the code")
	T.truthy(NetCode.beacon_tag("123456") != NetCode.beacon_tag("123457"), "but differs for different codes")
	T.truthy(NetCode.proof("abc", "1234") == NetCode.proof("abc", "1234"), "the same PIN gives the same answer to a challenge")
	T.truthy(NetCode.proof("abc", "1234") != NetCode.proof("abc", "1235") and NetCode.proof("abc", "1234") != NetCode.proof("abd", "1234"), "a different PIN or challenge gives a different one")
	T.truthy(NetCode.proof("abc", "1234").find("1234") < 0, "and it does not contain the PIN")
	T.eq(NetCode.parse_address("192.168.1.20"), {"ip": "192.168.1.20", "port": 24680}, "an address parses with the default port")
	T.eq(NetCode.parse_address("10.0.0.5:3000"), {"ip": "10.0.0.5", "port": 3000}, "or with its own port")
	T.eq(NetCode.is_address("300.1.1.1"), false, "300 is not an octet")
	T.eq(NetCode.is_address("482913"), false, "a code is not an address")
	T.eq(NetCode.is_address("1.2.3"), false, "three numbers is not an address")
	for a in NetCode.lan_addresses():
		T.truthy(NetCode.is_address(a) and not a.begins_with("127."), "a listed LAN address is a private one: %s" % a)

	# ---------------- pose packets
	var h := Transform3D(Basis(Vector3.UP, 0.7), Vector3(1, 1.6, -2))
	var l := Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0.7, 1.2, -2.3))
	var r := Transform3D(Basis(Vector3.BACK, -0.4), Vector3(1.3, 1.1, -2.2))
	var unpacked := NetSession.unpack_pose(NetSession.pack_pose(h, l, r))
	T.eq(unpacked.size(), 3, "a pose packet carries head and both hands")
	T.truthy((unpacked[0] as Transform3D).origin.is_equal_approx(h.origin) and (unpacked[1] as Transform3D).basis.is_equal_approx(l.basis) and (unpacked[2] as Transform3D).origin.is_equal_approx(r.origin), "and survives packing")
	T.eq(NetSession.pack_pose(h, l, r).size() * 4, 84, "84 bytes a packet: 20 a second is under 2 kB/s a player")
	T.eq(NetSession.unpack_pose(PackedFloat32Array([1.0, 2.0])).size(), 0, "a broken packet is ignored")

	_arena = Node3D.new()
	_arena.name = "Arena"
	_tree.root.add_child(_arena)

	# ---------------- hosting, joining by address, avatars
	var host := _make("Host", 24790)
	host.pose_provider = _pose(Vector3(0, 1.6, 0))
	T.eq(host.host_world(), OK, "a world opens")
	T.eq(host.state, NetSession.State.HOSTING, "the host says it is hosting")
	T.truthy(NetCode.valid_code(host.code), "with a code: %s" % host.code)
	T.eq(host.player_count(), 1, "one player: the host")
	var a := _make("Amy", 24800)
	a.pose_provider = _pose(Vector3(3, 1.6, 0))
	a.join_address("127.0.0.1", 24790)
	T.eq(a.state, NetSession.State.JOINING, "a joiner is joining")
	T.truthy(await _wait_until(func(): return a.state == NetSession.State.CONNECTED and host.player_count() == 2 and a.player_count() == 2), "Amy gets in and both sides know there are two players")
	T.truthy(a.roster.values().has("Host") and a.roster.values().has("Amy"), "Amy's roster lists both names: %s" % str(a.roster))
	T.eq(host.avatars.size(), 1, "the host sees one avatar")
	T.eq(a.avatars.size(), 1, "and so does Amy (the host, not herself)")
	T.truthy(await _wait_until(func(): return host.avatars.size() == 1 and (host.avatars.values()[0] as RemoteAvatar).head.global_position.distance_to(Vector3(3, 1.6, 0)) < 0.05), "the host sees Amy's head where she is")
	T.truthy(await _wait_until(func(): return a.avatars.size() == 1 and (a.avatars.values()[0] as RemoteAvatar).head.global_position.distance_to(Vector3(0, 1.6, 0)) < 0.05), "Amy sees the host's head where it is")
	var av: RemoteAvatar = host.avatars.values()[0]
	T.truthy(av.left.global_position.distance_to(Vector3(2.7, 1.2, -0.3)) < 0.05 and av.right.global_position.distance_to(Vector3(3.3, 1.2, -0.3)) < 0.05, "hands too")
	a.pose_provider = _pose(Vector3(3, 1.6, 2))
	T.truthy(await _wait_until(func(): return (host.avatars.values()[0] as RemoteAvatar).head.global_position.distance_to(Vector3(3, 1.6, 2)) < 0.05), "when she moves, the host sees her move")

	# a third player: both others see each other through the host
	var b := _make("Ben", 24810)
	b.pose_provider = _pose(Vector3(-3, 1.6, 0))
	b.join_address("127.0.0.1", 24790)
	T.truthy(await _wait_until(func(): return b.state == NetSession.State.CONNECTED and a.player_count() == 3 and b.player_count() == 3 and host.player_count() == 3), "Ben joins and everyone counts three")
	T.truthy(await _wait_until(func(): return a.avatars.size() == 2 and b.avatars.size() == 2), "each player sees two avatars")
	var ben_on_amy: RemoteAvatar = null
	for id in a.avatars:
		if a.roster[id] == "Ben":
			ben_on_amy = a.avatars[id]
	T.truthy(ben_on_amy != null and await _wait_until(func(): return ben_on_amy.head.global_position.distance_to(Vector3(-3, 1.6, 0)) < 0.05), "Amy sees Ben where he is, relayed through the host")

	# a fourth, then a fifth who is turned away
	var d := _make("Dan", 24820)
	d.join_address("127.0.0.1", 24790)
	T.truthy(await _wait_until(func(): return d.state == NetSession.State.CONNECTED and host.player_count() == 4), "a fourth player fits")
	var e := _make("Eve", 24830)
	var e_failed := [""]
	e.join_failed.connect(func(reason): e_failed[0] = reason)
	e.join_address("127.0.0.1", 24790)
	T.truthy(await _wait_until(func(): return e_failed[0] != "", 6.0), "a fifth is turned away")
	T.truthy(e_failed[0].contains("full"), "and told why: %s" % e_failed[0])
	T.eq(host.player_count(), 4, "the world still has four")

	# someone leaves
	d.leave()
	T.eq(d.state, NetSession.State.OFFLINE, "Dan is offline once he leaves")
	T.truthy(await _wait_until(func(): return host.player_count() == 3 and a.player_count() == 3 and a.avatars.size() == 2), "the others notice, and drop his avatar")
	var left_ok := true
	for id in a.roster:
		if a.roster[id] == "Dan":
			left_ok = false
	T.truthy(left_ok, "his name leaves the roster")

	# the host closes the world
	var a_msg := [""]
	T.truthy(true, "closing the world next")
	host.leave()
	T.truthy(await _wait_until(func(): return a.state == NetSession.State.OFFLINE and b.state == NetSession.State.OFFLINE), "everyone is dropped when the host closes the world")
	T.truthy(a.last_error.contains("closed"), "and told: %s" % a.last_error)
	T.eq(a.avatars.size(), 0, "avatars go with it")
	for s in [host, a, b, d, e]:
		s.leave()
		s.free()
	await _tree.create_timer(0.2).timeout

	# ---------------- a PIN
	var h2 := _make("Host2", 24840)
	T.eq(h2.host_world("12"), ERR_INVALID_PARAMETER, "a two digit PIN is refused")
	T.eq(h2.host_world("4821"), OK, "a four digit PIN is accepted")
	T.truthy(h2.pin == "4821" and h2.state == NetSession.State.HOSTING, "the world has its PIN")
	var j1 := _make("NoPin", 24850)
	var f1 := [""]
	j1.join_failed.connect(func(reason): f1[0] = reason)
	j1.join_address("127.0.0.1", 24840)
	T.truthy(await _wait_until(func(): return f1[0] != "", 6.0), "joining without the PIN fails")
	T.truthy(f1[0].contains("PIN"), "and says it needs one: %s" % f1[0])
	T.eq(h2.player_count(), 1, "nobody got in")
	var j2 := _make("BadPin", 24860)
	var f2 := [""]
	j2.join_failed.connect(func(reason): f2[0] = reason)
	j2.join_address("127.0.0.1", 24840, "1111")
	T.truthy(await _wait_until(func(): return f2[0] != "", 6.0), "joining with the wrong PIN fails")
	T.truthy(f2[0].contains("Wrong"), "and says so: %s" % f2[0])
	var j3 := _make("GoodPin", 24870)
	j3.join_address("127.0.0.1", 24840, "4821")
	T.truthy(await _wait_until(func(): return j3.state == NetSession.State.CONNECTED and h2.player_count() == 2), "the right PIN gets in")
	j1.join_address("127.0.0.1", 24840, "12")
	T.eq(j1.state, NetSession.State.OFFLINE, "a malformed PIN is refused before connecting")
	T.truthy(j1.last_error.contains("PIN"), "with a reason: %s" % j1.last_error)
	for s in [h2, j1, j2, j3]:
		s.leave()
		s.free()
	await _tree.create_timer(0.2).timeout

	# a world with no PIN lets anyone in, even someone who types one
	var h3 := _make("Host3", 24880)
	h3.host_world()
	var j4 := _make("Anyone", 24890)
	j4.join_address("127.0.0.1", 24880, "9999")
	T.truthy(await _wait_until(func(): return j4.state == NetSession.State.CONNECTED), "a world without a PIN ignores the PIN a joiner types")

	# ---------------- finding the world by its code on the network
	h3.leave()
	j4.leave()
	await _tree.create_timer(0.3).timeout
	h3.host_world("5555")
	var j5 := _make("ByCode", 24900)
	j5.beacon.port = h3.beacon.port
	j5.join_code(NetCode.pretty(h3.code), "5555")
	T.eq(j5.state, NetSession.State.SEARCHING, "a joiner with a code searches")
	T.truthy(await _wait_until(func(): return j5.state == NetSession.State.CONNECTED and h3.player_count() == 2, 8.0), "the code finds the world and joins it (even typed as 123-456)")
	var j6 := _make("WrongCode", 24910)
	j6.beacon.port = h3.beacon.port
	var wrong := "000000" if h3.code != "000000" else "111111"
	j6.join_code(wrong, "5555")
	T.eq(j6.state, NetSession.State.SEARCHING, "a wrong code searches too")
	await _tree.create_timer(1.5).timeout
	T.eq(j6.state, NetSession.State.SEARCHING, "and finds nothing")
	j6.leave()
	var j7 := _make("NoPinByCode", 24920)
	j7.beacon.port = h3.beacon.port
	var f7 := [""]
	j7.join_failed.connect(func(reason): f7[0] = reason)
	j7.join_code(h3.code)
	T.truthy(await _wait_until(func(): return f7[0] != "", 4.0), "finding a PIN world without a PIN stops early")
	T.truthy(f7[0].contains("PIN"), "and says so: %s" % f7[0])
	j7.join_code("12")
	T.eq(j7.state, NetSession.State.OFFLINE, "a short code is refused at once")
	T.truthy(j7.last_error.contains("six digits"), "with a reason: %s" % j7.last_error)
	for s in [h3, j4, j5, j6, j7]:
		s.leave()
		s.free()
	_arena.free()
