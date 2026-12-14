extends Node
## Developer / CI helper. Does nothing unless launched with user args:
##   godot --path . -- --shot=/tmp/a.png --frames=120 [--pos=x,y,z --yaw=deg --pitch=deg]
## Used to take screenshots and run automated tests (see tests/).

var _frames := 0
var _shot := ""
var _wait := 90
var _args := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv := a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1]
	if OS.get_cmdline_user_args().has("--vrsim"):
		Vr.simulate(true)      # build the VR rig without a headset (tests, screenshots)
	if _args.has("shot") or _args.has("test"):
		Settings.data["first_run"] = false
		Settings.set_process(false)
		Settings.persist = false
	_shot = str(_args.get("shot", ""))
	_wait = int(_args.get("frames", 90))
	if _args.has("test"):
		var s := load("res://tests/%s.gd" % _args["test"])
		if s:
			var t: Node = s.new()
			t.name = "Test"
			add_child(t)
	elif _shot == "":
		set_process(false)

func arg(k: String, d: String = "") -> String:
	return str(_args.get(k, d))

func _process(_d: float) -> void:
	_frames += 1
	if _frames == 5 and (_args.has("pos") or _args.has("yaw")):
		var p = Game.player
		if p:
			if _args.has("pos"):
				var v := str(_args["pos"]).split(",")
				p.global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
			if p.has_method("set_look"):
				p.set_look(deg_to_rad(float(_args.get("yaw", "0"))), deg_to_rad(float(_args.get("pitch", "0"))))
	if _frames == 8 and _args.has("open"):
		_open_ui(str(_args["open"]))
	if _shot != "" and _frames == _wait:
		if _args.has("dbg") and Game.hud:
			print("HUD size ", Game.hud.size, " vis ", Game.hud.visible, " parent ", Game.hud.get_parent().size, " touch ", DisplayServer.is_touchscreen_available())
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot)
		print("SHOT saved ", _shot, " ", img.get_size())
		get_tree().quit()

## Opens a UI page for screenshots: menu[:category] | settings | pause | place:<item> | editor | item:<hotbar id> | aim | tp
func _open_ui(what: String) -> void:
	var m = Game.main
	var parts := what.split(":")
	match parts[0]:
		"menu":
			m.menu.open(parts[1] if parts.size() > 1 else "")
		"settings":
			m.settings_panel.open()
			if parts.size() > 1:
				m.settings_panel._tabs.current_tab = int(parts[1])
		"overlay":
			Settings.data["perf_overlay"] = true
			Settings.changed.emit()
		"pause":
			m.pause_menu.open()
		"npc":
			# npc:<dist>:<female 0/1>  one frozen NPC facing the player (appearance review)
			var dd := float(parts[1]) if parts.size() > 1 else 1.8
			var fem := parts.size() > 2 and parts[2] == "1"
			var pl5: Node3D = Game.player
			var n5 := Npc.create("neutral", {"female": fem, "name": "Review"})
			Game.npcs_root.add_child(n5)
			n5.global_position = pl5.global_position + Vector3(0, 0, -dd)
			n5.rotation.y = PI
			await get_tree().create_timer(0.6).timeout
			n5.set_physics_process(false)
			n5.set_process(false)
		"warning":
			m.show_content_warning()
		"vig":
			Vr.rig.debug_comfort = float(parts[1]) if parts.size() > 1 else 0.6
		"place":
			Game.placement.begin(parts[1])
		"row":
			# row:<id,id,...>  frozen props in a line in front of the player (model review)
			var ids := parts[1].split(",")
			var pl: Node3D = Game.player
			var gap := float(parts[2]) if parts.size() > 2 else 0.75
			var depth := float(parts[3]) if parts.size() > 3 else 2.6
			for k in ids.size():
				var at := pl.global_position + Vector3((k - (ids.size() - 1) * 0.5) * gap, 0.2, -depth)
				var n := Game.spawn(ids[k], Transform3D(Basis.IDENTITY.rotated(Vector3.UP, 0.5), at), false)
				if n is RigidBody3D:
					(n as RigidBody3D).freeze = false
		"att":
			# att:<gun>:<attachment,attachment>  equips the gun with those attachments fitted
			var atts: Array = []
			if parts.size() > 2:
				for a in parts[2].split(","):
					atts.append(a)
			Game.player.combat.loadouts[parts[1]] = atts
			Game.add_to_hotbar(parts[1])
			await get_tree().create_timer(1.2).timeout
			GunAttachments.apply_visuals(Game.player.viewmodel.item_node, atts)
		"editor":
			Game.hud.start_editing()
		"item":
			Game.add_to_hotbar(parts[1])
		"aim":
			Game.player.press("aim", true)
		"tp":
			Settings.set_value("camera_mode", 1)
		"med":
			# med:<preset>[:xray|view]  spawns a patient in front of the player and opens the chart
			var pl: Node3D = Game.player
			var at := pl.global_position + Vector3(0, 0, -2.5)
			var n := Game.spawn("mannequin_standing", Transform3D(Basis.IDENTITY, at), false) as Npc
			if parts.size() > 1 and parts[1] != "":
				MedScenario.apply_preset(n.health.patient, parts[1])
			n.health.sync()
			m.med_panel.open_patient(n, parts[2] if parts.size() > 2 and parts[2] == "xray" else "")
			if parts.size() > 2 and parts[2] != "xray":
				m.med_panel._set_view(parts[2])
		"inj":
			var pl2: Node3D = Game.player
			var at2 := pl2.global_position + Vector3(0, 0, -1.7)
			var n2 := Game.spawn("mannequin_standing", Transform3D(Basis(Vector3.UP, PI), at2), false) as Npc
			var pp := n2.health.patient
			pp.set_bruise("arm_r_u", 0.8)
			pp.swell["arm_r_f"] = 0.6
			pp.set_bruise("thorax", 0.5)
			pp.add_wound("leg_l_u", 2, 3.0, "cut")
			pp.add_wound("head", 1, 2.0, "cut")
			pp.add_wound("arm_l_f", 1, 0.0, "cut")
			pp.dressing["arm_l_u"] = {"type": "bandage", "t": 0.0}
			pp.dressing["leg_r_u"] = {"type": "dressing", "t": 0.0}
			pp.splint["leg_r_l"] = true
			pp.collar = true
			pp.oxygen_flow = 10.0
			pp.iv_active = true
			pp._dirty_visual = true
		"gait":
			# gait:<mode>,<mode>... shows each mode frozen at a few phases, side by side (for review)
			await get_tree().create_timer(0.8).timeout
			var pl4: Node3D = Game.player
			var modes: PackedStringArray = (parts[1] if parts.size() > 1 else "walk,run,fall,land").split(",")
			var x0 := -float(modes.size() - 1) * 0.6
			for mi in modes.size():
				for ph in [0.0, 0.25, 0.5, 0.75]:
					if modes[mi] in ["fall", "land"] and ph > 0.0 and ph != 0.5:
						continue
					var pos4 := pl4.global_position + Vector3(x0 + mi * 1.2, 0, -2.6 - float(ph) * 3.0)
					var n4 := Game.spawn("npc_neutral", Transform3D(Basis(Vector3.UP, -PI * 0.5), pos4), false) as Npc
					if n4 == null:
						continue
					n4.set_physics_process(false)
					n4.set_process(false)
					var cyc := float(ph) * TAU if modes[mi] in ["walk", "run"] else (float(ph) * 2.0 if modes[mi] == "land" else 0.4)
					n4.rig.animate(modes[mi], cyc, 0.8 if modes[mi] == "land" else 3.0, {}, 0.4, 1.0, 1.0)
					n4.rig.animate(modes[mi], cyc, 0.8 if modes[mi] == "land" else 3.0, {}, 0.4, 1.0, 1.0)
		"wounds":
			var pl3: Node3D = Game.player
			var n3 := Game.spawn("mannequin_standing", Transform3D(Basis(Vector3.UP, PI), pl3.global_position + Vector3(0, 0, -1.6)), false) as Npc
			var p3 := n3.health.patient
			p3._add_wound("thorax", 3, 60.0, "bullet", 0.6)
			p3._add_wound("abdomen", 2, 30.0, "stab", 0.5)
			p3._add_wound("arm_l_f", 2, 40.0, "slash", 0.7)
			p3._add_wound("leg_l_u", 3, 40.0, "open_fracture", 0.6)
			p3._add_wound("leg_r_l", 3, 60.0, "bullet", 0.5)
			p3._add_wound("head", 1, 20.0, "laceration", 0.4)
			p3._dirty_visual = true
		"atlas":
			m.med_panel.open_atlas(parts[1] if parts.size() > 1 else "combined")
