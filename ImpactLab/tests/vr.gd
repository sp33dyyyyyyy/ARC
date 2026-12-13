extends Node
## VR layer test (headless, simulated headset): controller mapping, locomotion, turning,
## room-scale walking, the menu laser, the wrist HUD, comfort and the Quest settings.
## It drives the same functions the OpenXR controller signals call, so it proves the
## game-side logic, not the OpenXR runtime or the headset.
## Run: godot --headless --path . -- --test=vr --vrsim

var fails := 0
var total := 0

func check(name: String, ok: bool, info: String = "") -> void:
	total += 1
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	_go.call_deferred()

func _go() -> void:
	await physics(40)
	var pl: PlayerController = Game.player
	var rig: VrRig = Vr.rig
	var ui: VrUi = Vr.ui
	var main = Game.main
	check("VR is active in the simulation", Vr.active and Vr.simulated)
	check("rig, ui and player are wired", rig != null and ui != null and pl.vr and pl.cam.top_level and pl.viewmodel.vr)
	check("tracked head is the current camera", rig.head.current and not pl.cam.current)
	check("HUD draws on the wrist panel, not the screen", Game.hud.get_viewport() == ui.hud_vp and not Game.hud.touch_ui())
	check("menus live in the panel viewport", main.menu.get_viewport() == ui.menu_vp and main.settings_panel.get_viewport() == ui.menu_vp)
	check("render scale is not applied as 3D scaling in VR", is_equal_approx(get_tree().root.scaling_3d_scale, 1.0))

	# clear space to work in
	pl.global_position = Vector3(0, 0.15, 30)
	rig.head.position = Vector3(0, 1.62, 0)
	rig.turn_yaw = 0.0
	await physics(30)
	var off := rig.off()
	var dom := rig.dom()
	check("default hands: right dominant", dom == "right" and off == "left")

	# ---------------- the head sits above the capsule
	await frames(3)
	var hp := rig.head.global_position
	check("head is above the body", absf(hp.x - pl.global_position.x) < 0.05 and absf(hp.z - pl.global_position.z) < 0.05, "%.3f %.3f" % [hp.x - pl.global_position.x, hp.z - pl.global_position.z])
	check("head height ~ real head height", absf(hp.y - (pl.global_position.y + 1.62)) < 0.08, "%.3f" % (hp.y - pl.global_position.y))

	# ---------------- locomotion follows the head
	var p0 := pl.global_position
	rig.stick(off, Vector2(0, 1))
	await physics(60)
	var p1 := pl.global_position
	check("left stick forward walks forward (-Z)", p1.z < p0.z - 2.0 and absf(p1.x - p0.x) < 0.3, "dz=%.2f dx=%.2f" % [p1.z - p0.z, p1.x - p0.x])
	check("yaw follows the head", absf(pl.yaw) < 0.05, "%.3f" % pl.yaw)
	rig.stick(off, Vector2.ZERO)
	await physics(40)
	check("releasing the stick stops", pl.horizontal_speed() < 0.2)
	# turn the head 90 degrees to the left: forward becomes -X
	rig.head.rotation.y = PI / 2.0
	pl.global_position = Vector3(0, 0.15, 30)
	await physics(10)
	p0 = pl.global_position
	rig.stick(off, Vector2(0, 1))
	await physics(50)
	p1 = pl.global_position
	check("walking goes where the head looks", p1.x < p0.x - 1.5 and absf(p1.z - p0.z) < 0.4, "dx=%.2f dz=%.2f" % [p1.x - p0.x, p1.z - p0.z])
	rig.stick(off, Vector2(1, 0))
	p0 = pl.global_position
	await physics(40)
	p1 = pl.global_position
	check("stick right strafes right of the head (head -X -> right is -Z... forward -X, right = -Z)", p1.z < p0.z - 1.0, "dz=%.2f" % (p1.z - p0.z))
	rig.stick(off, Vector2.ZERO)
	await physics(30)
	rig.head.rotation.y = 0.0
	pl.global_position = Vector3(0, 0.15, 30)
	await physics(10)

	# ---------------- turning
	var ty0 := rig.turn_yaw
	rig.stick(dom, Vector2(1, 0))
	await frames(2)
	check("snap turn right by the snap angle", absf(rig.turn_yaw - (ty0 - deg_to_rad(30.0))) < 0.01, "%.1f deg" % rad_to_deg(rig.turn_yaw))
	await frames(10)
	check("holding the stick does not keep turning", absf(rig.turn_yaw - (ty0 - deg_to_rad(30.0))) < 0.01)
	rig.stick(dom, Vector2.ZERO)
	await frames(2)
	rig.stick(dom, Vector2(-1, 0))
	await frames(2)
	check("snap turn left again", absf(rig.turn_yaw - ty0) < 0.01)
	rig.stick(dom, Vector2.ZERO)
	await frames(2)
	check("head stays over the body after turning", absf(rig.head.global_position.x - pl.global_position.x) < 0.05 and absf(rig.head.global_position.z - pl.global_position.z) < 0.05)
	Settings.data["vr_turn"] = 1
	rig.stick(dom, Vector2(-1, 0))
	await frames(30)
	var turned := rig.turn_yaw - ty0
	check("smooth turn rotates continuously", turned > deg_to_rad(15.0), "%.1f deg" % rad_to_deg(turned))
	rig.stick(dom, Vector2.ZERO)
	Settings.data["vr_turn"] = 0
	rig.turn_yaw = 0.0
	await frames(3)

	# ---------------- buttons -> actions
	pl.global_position = Vector3(0, 0.15, 30)
	await physics(20)
	rig.analog(dom, "trigger", 1.0)
	await frames(3)
	check("right trigger = attack", pl.attack_held)
	rig.analog(dom, "trigger", 0.5)
	await frames(2)
	check("trigger hysteresis keeps it held at 0.5", pl.attack_held)
	rig.analog(dom, "trigger", 0.1)
	await frames(3)
	check("trigger release stops attack", not pl.attack_held)
	rig.analog(off, "trigger", 1.0)
	await frames(3)
	check("free-hand trigger does not fire", not pl.attack_held and not bool(pl._state.get("aim", false)))
	rig.analog(off, "trigger", 0.0)
	await frames(3)
	rig.analog(dom, "grip", 1.0)
	await frames(3)
	check("right grip = grab", bool(pl._state.get("grab", false)))
	rig.analog(dom, "grip", 0.0)
	await frames(3)
	rig.button(dom, "ax_button", true)
	await frames(3)
	check("A = jump", bool(pl._state.get("jump", false)))
	rig.button(dom, "ax_button", false)
	await frames(3)
	check("A release", not bool(pl._state.get("jump", false)))
	rig.button(off, "ax_button", true)
	await frames(3)
	check("X = reload", bool(pl._state.get("reload", false)))
	rig.button(off, "ax_button", false)
	await frames(3)
	rig.analog(off, "grip", 1.0)
	await frames(2)
	check("left grip opens the second layer", rig.chord)
	rig.button(dom, "ax_button", true)
	await frames(3)
	check("grip + A = reset object (not jump)", bool(pl._state.get("reset", false)) and not bool(pl._state.get("jump", false)))
	rig.button(dom, "ax_button", false)
	await frames(3)
	check("second layer release", not bool(pl._state.get("reset", false)))
	rig.button(dom, "by_button", true)
	await frames(3)
	check("grip + B = undo", bool(pl._state.get("undo", false)))
	rig.button(dom, "by_button", false)
	rig.analog(off, "grip", 0.0)
	await frames(3)
	check("grip released closes the layer", not rig.chord)
	rig.button(dom, "primary_click", true)
	await frames(3)
	check("right stick click = crouch", bool(pl._state.get("crouch", false)))
	rig.button(dom, "primary_click", false)
	await frames(3)
	rig.button(off, "primary_click", true)
	await frames(3)
	check("left stick click = sprint", bool(pl._state.get("sprint", false)))
	rig.button(off, "primary_click", false)
	await frames(3)

	# ---------------- item switching with the stick
	var idx := Game.hotbar_index
	var n := Game.hotbar.size()
	rig.stick(dom, Vector2(0, 1))
	await frames(2)
	check("stick up = next item", Game.hotbar_index == (idx + 1) % n, "%d -> %d" % [idx, Game.hotbar_index])
	await frames(5)
	check("holding does not cycle again", Game.hotbar_index == (idx + 1) % n)
	rig.stick(dom, Vector2.ZERO)
	await frames(2)
	rig.stick(dom, Vector2(0, -1))
	await frames(2)
	check("stick down = previous item", Game.hotbar_index == idx)
	rig.stick(dom, Vector2.ZERO)
	await frames(2)

	# ---------------- the aim camera is the controller
	Game.select_slot(0)
	await physics(50)
	var aim: XRNode3D = rig.aims[dom]
	aim.position = Vector3(0.3, 1.25, -0.4)
	aim.rotation = Vector3(deg_to_rad(-20.0), deg_to_rad(15.0), 0)
	await frames(3)
	await physics(3)      # a physics tick must not move the camera (SpringArm3D used to)
	check("aim camera sits at the controller", pl.cam_origin().distance_to(aim.global_position) < 0.002, "%.4f" % pl.cam_origin().distance_to(aim.global_position))
	check("aim direction is the controller direction", pl.cam_forward().distance_to(-aim.global_basis.z) < 0.002)
	check("item is in the hand", pl.viewmodel.item_node != null and pl.viewmodel.item_node.global_position.distance_to(aim.global_position) < 0.2, "%.3f" % pl.viewmodel.item_node.global_position.distance_to(aim.global_position))
	check("arms are not drawn in VR", not pl.viewmodel._hand_r.visible)
	var hit := pl.ray(30.0, Layers.WORLD_ALL)
	check("ray from the hand hits the world", not hit.is_empty() and (hit["from"] as Vector3).distance_to(aim.global_position) < 0.002, str(hit.get("from", "none")))
	check("controller model hidden while it holds an item", not (rig._visual[dom] as Node3D).visible and (rig._visual[off] as Node3D).visible)
	check("laser sight is shown", (rig._laser[dom] as Node3D).visible)
	aim.position = Vector3(0.2, 1.2, -0.3)
	aim.rotation = Vector3.ZERO

	# ---------------- walking around the room pushes the body, walls stop it
	pl.global_position = Vector3(0, 0.15, 30)
	rig.head.position = Vector3(0, 1.62, 0)
	await physics(20)
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.4, 3.0, 6.0)
	cs.shape = bx
	wall.add_child(cs)
	get_tree().root.add_child(wall)
	wall.global_position = Vector3(3.0, 1.5, 30.0)
	await physics(5)
	p0 = pl.global_position
	rig.head.position.x += 1.0
	await frames(3)
	var moved := pl.global_position - p0
	check("walking 1 m in the room moves the body 1 m", absf(moved.x - 1.0) < 0.05 and absf(moved.z) < 0.05, "dx=%.3f" % moved.x)
	check("head is over the body again", absf(rig.head.global_position.x - pl.global_position.x) < 0.05, "%.3f" % (rig.head.global_position.x - pl.global_position.x))
	rig.head.position.x += 4.0
	await frames(4)
	check("a wall stops physical walking", pl.global_position.x < 3.0 - 0.2 - 0.25, "x=%.2f" % pl.global_position.x)
	check("head is held back at the wall", rig.head.global_position.x < 2.7, "%.2f" % rig.head.global_position.x)
	await physics(15)
	check("comfort vignette rises when the head is blocked", rig.comfort > 0.05, "%.2f" % rig.comfort)
	wall.queue_free()
	rig.head.position = Vector3(0, 1.62, 0)
	pl.global_position = Vector3(0, 0.15, 30)
	await physics(90)
	check("vignette fades out at rest", rig.comfort < 0.05, "%.3f" % rig.comfort)

	# ---------------- the wrist HUD
	var hand: XRController3D = rig.hands[off]
	var hpos := Vector3(-0.15, 1.15, -0.35) + pl.global_position
	var head_w := rig.head.global_position
	var yv := (head_w - hpos).normalized()
	var xv := yv.cross(Vector3.FORWARD).normalized()
	hand.global_transform = Transform3D(Basis(xv, yv, xv.cross(yv).normalized()), hpos)
	await frames(4)
	check("wrist panel shows when it faces you", ui.hud_alpha > 0.6, "alpha %.2f" % ui.hud_alpha)
	hand.global_transform = Transform3D(Basis(xv, -yv, -xv.cross(yv).normalized()), hpos)
	await frames(4)
	check("wrist panel hides when turned away", ui.hud_alpha < 0.05, "alpha %.2f" % ui.hud_alpha)
	Game.reading.emit({"title": "Pulse", "ok": true, "lines": ["72 bpm"]})
	await frames(6)
	check("a medical reading pops the panel out in front of you", ui.popped and ui.hud_alpha > 0.99)
	var d := (ui.hud_quad.global_position - rig.head.global_position)
	check("pop-out is about 1 m ahead", d.length() > 0.5 and d.length() < 1.6, "%.2f" % d.length())
	Game.hud._reading_t = 0.0
	await frames(4)
	check("panel returns to the wrist when the reading ends", not ui.popped)
	hand.transform = Transform3D(Basis.IDENTITY, Vector3(-0.2, 1.0, -0.3))

	# ---------------- menus on the floating panel + laser
	check("menu panel hidden in play", not ui.menu_quad.visible)
	main.menu.open()
	await frames(4)
	check("opening the menu blocks the game and shows the panel", Game.ui_blocking and ui.menu_quad.visible)
	var qpos := ui.menu_quad.global_position
	var dist_head := qpos.distance_to(rig.head.global_position)
	check("panel is ~1.35 m away, level with the eyes", absf(dist_head - 1.37) < 0.15 and absf(qpos.y - rig.head.global_position.y) < 0.15, "%.2f" % dist_head)
	var facing := ui.menu_quad.global_basis.z.dot((rig.head.global_position - qpos).normalized())
	check("panel faces the player", facing > 0.95, "%.3f" % facing)
	var btn := Button.new()
	btn.text = "TEST"
	btn.position = Vector2(500, 300)
	btn.size = Vector2(300, 100)
	var clicked := [0]
	btn.pressed.connect(func(): clicked[0] += 1)
	ui.menu_root.add_child(btn)
	await frames(2)
	var target_px := btn.get_global_rect().get_center()
	var wp := ui.menu_quad.global_transform * Vector3((target_px.x / 1280.0 - 0.5) * VrUi.MENU_SIZE.x, (0.5 - target_px.y / 720.0) * VrUi.MENU_SIZE.y, 0)
	var origin_pt := wp + ui.menu_quad.global_basis.z * 1.0 + Vector3(0.1, -0.1, 0)
	var ray_xf := Transform3D(Basis.looking_at(wp - origin_pt, Vector3.UP), origin_pt)
	var info := ui.pointer_hit(ray_xf)
	check("laser maps to panel pixels", not info.is_empty() and (info["px"] as Vector2).distance_to(target_px) < 1.5, str(info.get("px", "miss")))
	var miss_xf := Transform3D(Basis.looking_at(Vector3.UP, Vector3.BACK), origin_pt)
	check("a ray that misses the panel reports a miss", ui.pointer_hit(miss_xf).is_empty())
	(rig.aims[rig.pointer_hand] as XRNode3D).global_transform = ray_xf
	await frames(3)
	check("hovering the button highlights it", btn.is_hovered())
	check("laser is drawn in menus", (rig._laser[rig.pointer_hand] as Node3D).visible)
	rig.analog(rig.pointer_hand, "trigger", 1.0)
	await frames(3)
	rig.analog(rig.pointer_hand, "trigger", 0.0)
	await frames(3)
	check("trigger clicks the button", clicked[0] == 1, str(clicked[0]))
	# off-hand trigger switches the pointer hand
	rig.analog(off, "trigger", 1.0)
	rig.analog(off, "trigger", 0.0)
	check("pulling the other trigger picks that hand as the pointer", rig.pointer_hand == off)
	btn.queue_free()
	# B closes the menu
	rig.button(dom, "by_button", true)
	await frames(3)
	check("B closes the menu", not main.menu.is_open() and not Game.ui_blocking)
	# Y opens it again, Y closes it
	rig.button(off, "by_button", true)
	await frames(3)
	check("Y opens the spawn menu", main.menu.is_open())
	rig.button(off, "by_button", false)
	rig.button(off, "by_button", true)
	await frames(3)
	check("Y closes it again", not main.menu.is_open())
	rig.button(off, "by_button", false)
	rig.button(off, "menu_button", true)
	await frames(3)
	check("left menu button pauses", main.pause_menu.is_open() and Game.ui_blocking)
	rig.button(off, "menu_button", false)
	rig.button(off, "menu_button", true)
	await frames(3)
	check("pressing it again closes the pause menu", not main.pause_menu.is_open())
	rig.button(off, "menu_button", false)
	await frames(2)
	# settings page for VR exists
	main.settings_panel.open()
	await frames(3)
	var has_vr_tab := false
	for c in main.settings_panel._tabs.get_children():
		if c.name == "VR":
			has_vr_tab = true
	check("settings has a VR page", has_vr_tab)
	main.settings_panel.close()
	await frames(2)

	# ---------------- toasts and prompts are in the world
	Game.say("Hello headset")
	await frames(3)
	check("toast caption floats in the world", ui.toast_label.visible and ui.toast_label.text == "Hello headset")

	# ---------------- left-handed swap
	Game.holster()
	await frames(2)
	Settings.data["vr_lefty"] = true
	check("left-handed play swaps the dominant hand", rig.dom() == "left")
	rig.analog("left", "trigger", 1.0)
	await frames(3)
	check("left trigger attacks when left-handed", pl.attack_held)
	rig.analog("left", "trigger", 0.0)
	await frames(3)
	await frames(2)
	check("wrist panel moves to the other hand", ui.hud_quad.get_parent() == rig.hands["right"], str(ui.hud_quad.get_parent().name))
	Settings.data["vr_lefty"] = false
	await frames(3)
	check("and back", ui.hud_quad.get_parent() == rig.hands["left"])

	# ---------------- quest preset
	Settings.apply_preset("quest")
	Settings.apply()
	check("Quest preset: no shadows, 2 lights, MSAA 2x", int(Settings.g("shadows")) == 0 and int(Settings.g("max_lights")) == 2 and get_tree().root.msaa_3d == Viewport.MSAA_2X)
	check("Quest preset limits characters, ragdolls, debris", int(Settings.g("max_npcs")) <= 4 and int(Settings.g("max_ragdolls")) <= 3 and int(Settings.g("max_debris")) <= 24)
	check("Quest preset renders at 72 Hz target without 3D scaling", int(Settings.g("target_fps")) == 72 and is_equal_approx(get_tree().root.scaling_3d_scale, 1.0) and Engine.max_fps == 0)
	check("preset is recorded", str(Settings.g("preset")) == "quest")

	# ---------------- knocked out fades to black, haptics are safe without a runtime
	pl.haptic(40, 0.6)
	rig.pulse("right", 0.5, 0.05)
	check("haptics without a runtime do not fail", true)
	pl._ko_t = 100.0
	pl.knocked_out = true
	await physics(60)
	check("knocked out fades the view to black", rig.fade > 0.8, "%.2f" % rig.fade)
	pl._ko_t = 0.0
	await physics(120)
	check("and back", rig.fade < 0.1, "%.2f" % rig.fade)

	Settings.set_value("hand_opacity", 0.35)
	check("controller models are see-through too", rig._ctrl_mats.size() >= 2 and rig._ctrl_mats.all(func(m): return absf(m.albedo_color.a - 0.35) < 0.01 and m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA))
	Settings.set_value("hand_opacity", 1.0)
	check("and solid again at 1.0", rig._ctrl_mats.all(func(m): return m.albedo_color.a > 0.99))
	Settings.set_value("hand_opacity", 0.35)

	print("VR TESTS: %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
