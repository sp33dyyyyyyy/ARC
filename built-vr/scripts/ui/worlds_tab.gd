class_name WorldsTab
extends VBoxContainer
## The tablet's Worlds page: three slots to save into by hand, and the three newest autosaves. Saving over something,
## loading (which replaces everything in the world) and deleting each ask first. Loading saves the world you are leaving
## as an autosave, so it can be undone.

signal toast(text: String)

var root: Node3D
var spawner: Spawner
var saver: Autosaver
var session: NetSession

var rows := {}                 # name -> {label, save, load, delete}
var question: Label
var yes_button: Button
var no_button: Button
var status_label: Label
var _pending := {}             # {"action": String, "name": String}

func setup(world_root: Node3D, spawn: Spawner, auto: Autosaver, net: NetSession = null) -> void:
	root = world_root
	spawner = spawn
	saver = auto
	session = net
	add_theme_constant_override("separation", 8)
	var head := Label.new()
	head.text = "Save your build, and come back to it later"
	head.modulate = UITheme.ORANGE
	add_child(head)
	for name in WorldStore.SLOTS:
		_add_row(name, true)
	var sep := Label.new()
	sep.text = "Autosaves (every two minutes, and when you take the headset off)"
	sep.add_theme_font_size_override("font_size", 24)
	sep.modulate = Color(0.8, 0.8, 0.8)
	add_child(sep)
	for name in WorldStore.AUTOS:
		_add_row(name, false)
	var ask := HBoxContainer.new()
	ask.add_theme_constant_override("separation", 10)
	question = Label.new()
	question.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.modulate = UITheme.ORANGE
	ask.add_child(question)
	yes_button = UITheme.button("Yes", 150)
	yes_button.pressed.connect(confirm)
	no_button = UITheme.button("No", 150)
	no_button.pressed.connect(cancel)
	ask.add_child(yes_button)
	ask.add_child(no_button)
	add_child(ask)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 24)
	status_label.modulate = Color(0.8, 0.8, 0.8)
	add_child(status_label)
	cancel()
	refresh()

func _add_row(name: String, manual: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 26)
	row.add_child(label)
	var r := {"label": label}
	if manual:
		var s := UITheme.button("Save", 120)
		s.pressed.connect(ask.bind("save", name))
		row.add_child(s)
		r["save"] = s
	var l := UITheme.button("Load", 120)
	l.pressed.connect(ask.bind("load", name))
	row.add_child(l)
	r["load"] = l
	if manual:
		var d := UITheme.button("Delete", 140)
		d.pressed.connect(ask.bind("delete", name))
		row.add_child(d)
		r["delete"] = d
	add_child(row)
	rows[name] = r

func refresh() -> void:
	for name in rows:
		var r: Dictionary = rows[name]
		var has := WorldStore.exists(name)
		(r["label"] as Label).text = "%s: %s" % [WorldStore.label(name), WorldStore.summary(name)]
		(r["load"] as Button).disabled = not has
		if r.has("delete"):
			(r["delete"] as Button).disabled = not has

func can_load() -> bool:
	return session == null or not session.is_online() or session.is_host()

## Starts an action: asks first when it would replace or remove something.
func ask(action: String, name: String) -> void:
	_pending = {"action": action, "name": name}
	match action:
		"save":
			if WorldStore.exists(name):
				_show_question("Replace %s with the world as it is now?" % WorldStore.label(name))
			else:
				confirm()
		"load":
			if not can_load():
				_say("Only the host can load a world")
				cancel()
				return
			_show_question("Loading replaces everything in the world. The world you have now is autosaved first. Load %s?" % WorldStore.label(name))
		"delete":
			_show_question("Delete %s for good?" % WorldStore.label(name))

func _show_question(text: String) -> void:
	question.text = text
	question.visible = true
	yes_button.visible = true
	no_button.visible = true

func cancel() -> void:
	_pending = {}
	question.text = ""
	question.visible = false
	yes_button.visible = false
	no_button.visible = false

func confirm() -> void:
	if _pending.is_empty():
		return
	var action: String = _pending["action"]
	var name: String = _pending["name"]
	cancel()
	match action:
		"save":
			do_save(name)
		"load":
			do_load(name)
		"delete":
			WorldStore.delete(name)
			_say("Deleted %s" % WorldStore.label(name))
			refresh()

func do_save(name: String) -> bool:
	var data := WorldCodec.encode(root)
	if (data["pieces"] as Array).is_empty():
		_say("Nothing to save: the world is empty")
		return false
	var ok := WorldStore.save(name, data)
	_say(("Saved %s: %d pieces, %d nails and screws" % [WorldStore.label(name), (data["pieces"] as Array).size(), (data["fasteners"] as Array).size()]) if ok else "Could not save")
	if int(data.get("skipped", 0)) > 0:
		status_label.text += "  (%d loose items such as nuts and washers are not saved)" % int(data["skipped"])
	refresh()
	return ok

## A coroutine: await it. Returns true when the world was replaced.
func do_load(name: String) -> bool:
	if not can_load():
		_say("Only the host can load a world")
		return false
	var data := WorldStore.load_world(name)
	if data.is_empty():
		_say("%s is empty or damaged" % WorldStore.label(name))
		return false
	if saver != null:
		saver.save_now()
	var made: int = await WorldCodec.decode(data, root, spawner)
	if made < 0:
		_say("That world is from another version of the game")
		return false
	_say("Loaded %s: %d pieces" % [WorldStore.label(name), made])
	refresh()
	return true

func _say(text: String) -> void:
	if status_label != null:
		status_label.text = text
	toast.emit(text)
