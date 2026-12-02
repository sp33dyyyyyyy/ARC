extends RefCounted
## The tablet's Online page: the keypad, starting a world, joining by code or by address, leaving.

var _tree: SceneTree

func _wait_until(cond: Callable, seconds := 4.0) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await _tree.create_timer(0.05).timeout
		t += 0.05
	return cond.call()

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	var arena := Node3D.new()
	arena.name = "OnlineArena"
	_tree.root.add_child(arena)
	var s1 := NetSession.new()
	s1.name = "UiHost"
	s1.avatar_parent = arena
	arena.add_child(s1)
	s1.beacon.port = 24951
	s1.beacon.targets = ["127.0.0.1"]
	var tab := OnlineTab.new()
	tab.setup(s1)
	arena.add_child(tab)

	T.eq(tab.leave_button.disabled, true, "nothing to leave yet")
	T.eq(tab.host_button.disabled, false, "a world can be started")
	T.truthy(tab.pin_button.text.contains("none"), "no PIN by default")
	for k in ["4", "8", "2", "9", "1", "3"]:
		tab.press(k)
	T.eq(tab.code_text, "482913", "the keypad types a code")
	tab.press("7")
	T.eq(tab.code_text, "4829137", "(the code field takes up to an address's length)")
	tab.press("Del")
	T.eq(tab.code_text, "482913", "Del removes a digit")
	tab.select_field(OnlineTab.Field.PIN)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "."]:
		tab.press(k)
	T.eq(tab.pin_text, "12345678", "a PIN stops at eight digits and takes no dot")
	T.truthy(tab.keys["."].disabled, "the dot key is off while typing a PIN")
	T.truthy(tab.pin_button.text.contains("********") and not tab.pin_button.text.contains("1234"), "the PIN is hidden: %s" % tab.pin_button.text)
	for i in 4:
		tab.press("Del")
	T.eq(tab.pin_text, "1234", "four left")

	tab.start_world()
	T.eq(s1.state, NetSession.State.HOSTING, "Start a world starts one, with the typed PIN")
	T.eq(s1.pin, "1234", "using that PIN")
	T.truthy(tab.world_label.text.contains(NetCode.pretty(s1.code)) and tab.world_label.text.contains("PIN set"), "the tablet shows the code and that a PIN is set: %s" % tab.world_label.text)
	T.truthy(tab.roster_label.text.contains("(you)"), "and you in the player list")
	T.eq(tab.host_button.disabled, true, "can't start a second world")
	T.eq(tab.leave_button.disabled, false, "but can leave")

	# a second headset joins by address through its own tab
	var s2 := NetSession.new()
	s2.name = "UiGuest"
	s2.avatar_parent = arena
	s2.display_name = "Guest"
	arena.add_child(s2)
	s2.beacon.port = 24951
	s2.beacon.targets = ["127.0.0.1"]
	var tab2 := OnlineTab.new()
	tab2.setup(s2)
	arena.add_child(tab2)
	for k in ["1", "2", "7", ".", "0", ".", "0", ".", "1"]:
		tab2.press(k)
	T.eq(tab2.code_text, "127.0.0.1", "an address is typed with the dot key")
	T.truthy(NetCode.is_address(tab2.code_text), "and is recognised as one")
	tab2.select_field(OnlineTab.Field.PIN)
	for k in ["9", "9", "9", "9"]:
		tab2.press(k)
	tab2.join_world()
	T.eq(s2.state, NetSession.State.JOINING, "Join with an address connects")
	await _wait_until(func(): return s2.state != NetSession.State.JOINING, 4.0)
	T.truthy(s2.state == NetSession.State.OFFLINE and s2.last_error.contains("Wrong"), "the wrong PIN is refused with a reason: %s" % s2.last_error)
	T.truthy(tab2.status_label.text == s2.last_error, "which the tablet shows")
	tab2.pin_text = "1234"
	tab2.refresh()
	tab2.join_world()
	T.truthy(await _wait_until(func(): return s2.state == NetSession.State.CONNECTED and s1.player_count() == 2), "the right address and PIN gets in")
	T.truthy(tab.roster_label.text.contains("Guest"), "the host's tablet lists Guest: %s" % tab.roster_label.text)
	T.truthy(tab2.world_label.text.contains("world"), "the guest's tablet says whose world it is: %s" % tab2.world_label.text)
	tab2.leave_world()
	T.eq(s2.state, NetSession.State.OFFLINE, "Leave leaves")
	T.truthy(await _wait_until(func(): return s1.player_count() == 1), "and the host notices")
	tab.leave_world()
	T.eq(s1.state, NetSession.State.OFFLINE, "the host can close its world")
	T.eq(tab.leave_button.disabled, true, "and Leave greys out")

	# a wrist panel carries the page
	var rail_has_online := false
	for r in WristPanel.RAIL:
		if r[0] == "online":
			rail_has_online = true
	T.truthy(rail_has_online, "the tablet's rail has an Online button")
	for n in [tab, tab2, s1, s2]:
		if is_instance_valid(n):
			n.free()
	arena.free()
