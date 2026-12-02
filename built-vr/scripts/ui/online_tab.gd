class_name OnlineTab
extends VBoxContainer
## The tablet's Online page: start a world (with an optional PIN) or join one by its six-digit code, or by the host's
## address if the Wi-Fi blocks the code lookup. Typing is done on a keypad because a headset has no keyboard.

enum Field { CODE, PIN }

var session: NetSession
var field := Field.CODE
var code_text := ""
var pin_text := ""

var status_label: Label
var world_label: Label
var roster_label: Label
var code_button: Button
var pin_button: Button
var host_button: Button
var join_button: Button
var leave_button: Button
var keys: Dictionary = {}

func setup(net: NetSession) -> void:
	session = net
	add_theme_constant_override("separation", 10)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size.y = 70
	add_child(status_label)
	world_label = Label.new()
	world_label.modulate = UITheme.ORANGE
	world_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(world_label)
	roster_label = Label.new()
	roster_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(roster_label)

	var fields := HBoxContainer.new()
	fields.add_theme_constant_override("separation", 10)
	add_child(fields)
	code_button = UITheme.button("")
	code_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_button.pressed.connect(select_field.bind(Field.CODE))
	fields.add_child(code_button)
	pin_button = UITheme.button("")
	pin_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pin_button.pressed.connect(select_field.bind(Field.PIN))
	fields.add_child(pin_button)

	var pad := GridContainer.new()
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 8)
	pad.add_theme_constant_override("v_separation", 8)
	add_child(pad)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "Del"]:
		var b := UITheme.button(k)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(press.bind(k))
		pad.add_child(b)
		keys[k] = b

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	add_child(actions)
	host_button = UITheme.button("Start a world")
	host_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_button.pressed.connect(start_world)
	actions.add_child(host_button)
	join_button = UITheme.button("Join")
	join_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_button.pressed.connect(join_world)
	actions.add_child(join_button)
	leave_button = UITheme.button("Leave")
	leave_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave_button.pressed.connect(leave_world)
	actions.add_child(leave_button)

	session.state_changed.connect(refresh)
	session.roster_changed.connect(refresh)
	session.join_failed.connect(func(_r): refresh())
	refresh()

func select_field(f: Field) -> void:
	field = f
	refresh()

## A keypad press: a digit, "." (only for an address) or "Del".
func press(key: String) -> void:
	var cur := code_text if field == Field.CODE else pin_text
	if key == "Del":
		cur = cur.substr(0, cur.length() - 1)
	elif field == Field.CODE:
		if key == "." or (key >= "0" and key <= "9"):
			if cur.length() < 21:
				cur += key
	elif key >= "0" and key <= "9" and cur.length() < NetCode.PIN_MAX:
		cur += key
	if field == Field.CODE:
		code_text = cur
	else:
		pin_text = cur
	refresh()

func start_world() -> void:
	session.host_world(pin_text)
	refresh()

## A six-digit code is looked up on the Wi-Fi; anything with dots is taken as the host's address.
func join_world() -> void:
	if NetCode.is_address(code_text):
		var a := NetCode.parse_address(code_text)
		session.join_address(a["ip"], a["port"], pin_text)
	else:
		session.join_code(code_text, pin_text)
	refresh()

func leave_world() -> void:
	session.leave()
	session.last_error = ""
	refresh()

func refresh() -> void:
	var s := session.state
	status_label.text = session.status_text()
	var online := session.is_online()
	var busy := s == NetSession.State.SEARCHING or s == NetSession.State.JOINING
	if s == NetSession.State.HOSTING:
		var addr := NetCode.lan_addresses()
		world_label.text = "Code  %s   %s\nAddress  %s" % [NetCode.pretty(session.code), "PIN set" if session.pin != "" else "no PIN", addr[0] if not addr.is_empty() else "(no Wi-Fi address)"]
	elif s == NetSession.State.CONNECTED:
		world_label.text = "In %s's world" % String(session.roster.get(1, "the host"))
	else:
		world_label.text = ""
	var names: Array = []
	for id in session.roster:
		names.append(String(session.roster[id]) + (" (you)" if id == session.my_id() else ""))
	roster_label.text = ("Players: " + ", ".join(names) + "\n(Everyone sees everyone's head and hands. Loose pieces are not shared yet.)") if online else "Hosting is free: your headset runs the world and friends on the same Wi-Fi join with its code. Everyone sees everyone's head and hands; loose pieces are not shared yet."
	code_button.text = "Code: " + (code_text if code_text != "" else "- - - - - -")
	pin_button.text = "PIN: " + ("*".repeat(pin_text.length()) if pin_text != "" else "none")
	code_button.modulate = UITheme.ORANGE if field == Field.CODE else Color.WHITE
	pin_button.modulate = UITheme.ORANGE if field == Field.PIN else Color.WHITE
	host_button.disabled = online or busy
	join_button.disabled = online or busy
	leave_button.disabled = not (online or busy)
	keys["."].disabled = field == Field.PIN
