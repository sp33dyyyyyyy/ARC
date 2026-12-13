extends Node
## PC sandbox features test (headless): frame-by-frame stepping, slow motion, gravity, R reset,
## F grab / release, Q tool selection, debris pooling, the developer overlay, and the
## keyboard / mouse action routing of the player.
## Run: godot --headless --path . -- --test=pc

var fails := 0
var total := 0

func check(name: String, ok: bool, info: String = "") -> void:
	total += 1
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	_go.call_deferred()

func _go() -> void:
	await frames(40)
	var pl: PlayerController = Game.player
	var base := Vector3(0, 0.1, 22)
	pl.global_position = Vector3(0, 0.15, 30)

	# ---------------- frame-by-frame simulation
	var ball := Game.spawn("barrel", Transform3D(Basis.IDENTITY, base + Vector3(4, 6, 0)), false) as RigidBody3D
	await frames(10)
	var y0 := ball.global_position.y
	Game.step_frame()    # first press pauses
	await frames(3)
	check("step key pauses a running simulation", Game.frozen)
	var yp := ball.global_position.y
	await frames(30)
	check("paused bodies do not move", absf(ball.global_position.y - yp) < 0.001, "%.4f" % absf(ball.global_position.y - yp))
	var ticks0 := Engine.get_physics_frames()
	Game.step_frame()
	await frames(1)
	await frames(3)
	var yq := ball.global_position.y
	check("one step advances the simulation a little", yq < yp - 0.0005 and yq > yp - 0.2, "%.5f" % (yp - yq))
	check("and pauses again", Game.frozen)
	var yr := ball.global_position.y
	await frames(20)
	check("stays paused after the step", absf(ball.global_position.y - yr) < 0.001)
	var steps := 0
	var ys := ball.global_position.y
	for i in 6:
		Game.step_frame()
		await frames(4)
		steps += 1
	check("six steps move it further, monotonically", ball.global_position.y < ys - 0.002, "%.4f" % (ys - ball.global_position.y))
	check("step counter", Game.steps_taken >= 7, str(Game.steps_taken))
	Game.set_frozen(false)
	await frames(30)
	check("resume works", not Game.frozen and ball.global_position.y < yq - 0.05)

	# ---------------- time scale and gravity
	Game.set_time_scale(0.25)
	check("slow motion", is_equal_approx(Engine.time_scale, 0.25))
	Game.set_time_scale(1.0)
	var b2 := Game.spawn("barrel", Transform3D(Basis.IDENTITY, base + Vector3(6, 3, 0)), false) as RigidBody3D
	Game.set_gravity(0.0)
	await frames(40)
	check("zero gravity: a barrel hangs in the air", b2.global_position.y > 2.6, "%.2f" % b2.global_position.y)
	Game.set_gravity(Game.DEFAULT_GRAVITY)
	await frames(80)
	check("gravity restored: it falls", b2.global_position.y < 1.5, "%.2f" % b2.global_position.y)

	# ---------------- R: reset the selected / held / aimed object
	var spawn_xf := b2.get_meta("spawn_xf") as Transform3D
	check("spawned props remember where they were spawned", spawn_xf.origin.distance_to(base + Vector3(6, 3, 0)) < 0.01)
	b2.global_position += Vector3(0, 0, 4)
	Game.selected = b2
	Game.reset_aimed_object()
	await frames(2)
	check("R puts the selected object back", b2.global_position.distance_to(spawn_xf.origin) < 0.3, str(b2.global_position))
	var npc := Game.spawn("npc_neutral", Transform3D(Basis.IDENTITY, base + Vector3(-5, 0.1, 0)), false) as Npc
	await frames(30)
	npc.health.patient.set_fracture_type("tibia_l", "complete", 1.5)
	npc.go_ragdoll(Vector3(3, 2, 0))
	await frames(40)
	Game.selected = npc
	Game.reset_aimed_object()
	await frames(30)
	check("R heals and stands up a character", not npc.health.patient.fx.has("tibia_l") and not npc.is_ragdoll(), str(npc.state))
	check("the character is back where it was", npc.global_position.distance_to(base + Vector3(-5, 0.1, 0)) < 1.0, str(npc.global_position))

	# ---------------- F grab / release, Q tool selection
	pl.global_position = base + Vector3(14, 0.15, 6)
	await frames(30)
	pl.set_look(0.0, -0.45)
	await frames(8)
	var floor_hit := pl.ray(10.0, Layers.WORLD)
	var crate := Game.spawn("crate", Transform3D(Basis.IDENTITY, (floor_hit["position"] as Vector3) + Vector3(0, 0.45, 0)), false) as RigidBody3D
	await frames(40)
	pl.toggle_grab()
	check("F grabs the object in front of the player", pl.tools.held != null and pl.tools.held is RigidBody3D, str(pl.tools.held))
	pl.toggle_grab()
	check("F again releases it", pl.tools.held == null)
	Game.hotbar = ["pistol", "knife", "physgun", "bandage", "remover"] as Array[String]
	Game.hotbar_index = 0
	pl.cycle_tool()
	check("Q selects the next tool", Game.current_item() == "physgun", Game.current_item())
	pl.cycle_tool()
	check("Q cycles on to the removal tool", Game.current_item() == "remover", Game.current_item())
	pl.cycle_tool()
	check("and wraps around", Game.current_item() == "physgun")

	# ---------------- action routing: mouse / keyboard drive the player
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	Input.parse_input_event(press)
	await frames(2)
	check("left mouse button counts as the primary action", Input.is_action_pressed("attack"))
	press.pressed = false
	Input.parse_input_event(press)
	await frames(2)
	check("and releases", not Input.is_action_pressed("attack"))
	var rk := InputEventKey.new()
	rk.physical_keycode = KEY_F
	rk.pressed = true
	Input.parse_input_event(rk)
	await frames(2)
	check("F key is the grab action", Input.is_action_pressed("grab") and not Input.is_action_pressed("attack"))
	rk.pressed = false
	Input.parse_input_event(rk)
	await frames(2)

	# ---------------- debris pooling
	Game.clear_debris()
	await frames(2)
	var before_spawned := Debris.spawned_total
	var glass := Game.spawn("glass_pane", Transform3D(Basis.IDENTITY, base + Vector3(-8, 1.0, 10)), false) as Prop
	await frames(5)
	glass.shatter(Vector3(0, 0, -3))
	await frames(5)
	var made_first := Debris.spawned_total - before_spawned
	check("breaking glass makes debris", Debris.active_count() > 5, "%d active, %d new" % [Debris.active_count(), made_first])
	Game.clear_debris()
	await frames(2)
	check("clearing returns debris to the pool", Debris.active_count() == 0 and Debris.pooled_count() > 5, "%d pooled" % Debris.pooled_count())
	var sp1 := Debris.spawned_total
	var rp1 := Debris.reused_total
	var glass2 := Game.spawn("glass_pane", Transform3D(Basis.IDENTITY, base + Vector3(-8, 1.0, 10)), false) as Prop
	await frames(5)
	glass2.shatter(Vector3(0, 0, -3))
	await frames(5)
	check("the next break reuses pooled bodies", Debris.spawned_total == sp1 and Debris.reused_total > rp1, "new %d reused %d" % [Debris.spawned_total - sp1, Debris.reused_total - rp1])
	Settings.data["max_debris"] = 6
	var crate2 := Game.spawn("crate", Transform3D(Basis.IDENTITY, base + Vector3(-10, 1.0, 10)), false) as Prop
	await frames(5)
	crate2.shatter(Vector3(0, 2, 0))
	await frames(5)
	check("debris limit holds", Debris.active_count() <= 6, str(Debris.active_count()))
	Settings.data["max_debris"] = 80
	Game.clear_debris()

	# ---------------- developer overlay
	var ov: PerfOverlay = Game.main.overlay
	check("overlay exists and starts hidden", ov != null and not ov.visible)
	Settings.set_value("perf_overlay", true)
	await frames(30)
	check("overlay shows when enabled", ov.visible)
	var st := ov.snapshot()
	for k in ["fps", "fps_avg", "frame_ms", "cpu_main_ms", "gpu_ms", "ram_mb", "physics_objects", "characters", "ragdolls", "fragments", "physics_ms", "draw_calls"]:
		check("overlay reports %s" % k, st.has(k) and is_finite(float(st[k])), str(st.get(k)))
	check("RAM reading is plausible", float(st["ram_mb"]) > 20.0 and float(st["ram_mb"]) < 4000.0, "%.0f MB" % float(st["ram_mb"]))
	check("overlay counts characters", int(st["characters"]) == Game.npc_count(), "%d vs %d" % [int(st["characters"]), Game.npc_count()])
	var fn := Game.spawn("npc_neutral", Transform3D(Basis.IDENTITY, base + Vector3(-5, 0.1, 6)), false) as Npc
	await frames(10)
	fn.health.patient.set_fracture_type("femur_l", "comminuted", 2.0)
	fn.health.patient.fx["femur_l"]["disp"] = fn.health.patient.fx["femur_l"]["nat_disp"]
	fn.health.patient.displaced["femur_l"] = true
	var st2 := ov.snapshot()
	check("overlay counts bone fragments", int(st2["fragments"]) >= 3 and int(st2["fragments_moving"]) >= 3, "%d / %d" % [int(st2["fragments"]), int(st2["fragments_moving"])])
	Settings.set_value("perf_overlay", false)
	await frames(5)
	check("overlay hides again", not ov.visible)

	# ---------------- visual injury effects setting
	var vn := Game.spawn("npc_neutral", Transform3D(Basis.IDENTITY, base + Vector3(-7, 0.1, 6)), false) as Npc
	await frames(10)
	var vp: Patient = vn.health.patient
	vp.bruise["arm_l_f"] = 0.8
	vp.swell["arm_l_f"] = 0.6
	vp.cast["arm_l_f"] = true
	Settings.data["visual_injuries"] = true
	vn.inj.rebuild(vp)
	var on_nodes: int = vn.inj._nodes.size()
	Settings.data["visual_injuries"] = false
	vn.inj.rebuild(vp)
	var off_nodes: int = vn.inj._nodes.size()
	Settings.data["visual_injuries"] = true
	check("visual injury effects draw bruise / swelling / cast meshes", on_nodes > 0, str(on_nodes))
	check("turning visual injury effects off removes them", off_nodes < on_nodes, "%d -> %d" % [on_nodes, off_nodes])

	# ---------------- HUD on desktop
	check("touch controls are hidden without a touch screen", not Game.hud.touch_ui() or DisplayServer.is_touchscreen_available())
	Settings.data["touch_ui"] = 1
	check("touch controls can be forced on", Game.hud.touch_ui())
	Settings.data["touch_ui"] = 2
	check("touch controls can be forced off", not Game.hud.touch_ui())
	Settings.data["touch_ui"] = 0

	# see-through hands
	var vm: ViewModel = Game.player.viewmodel
	check("hands are see-through by default (opacity 0.35)", absf(vm.hand_alpha() - 0.35) < 0.01 and vm._glove_mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and vm._sleeve_mat.albedo_color.a < 0.4, str(vm.hand_alpha()))
	Settings.set_value("hand_opacity", 1.0)
	check("opacity 1 makes them solid again (no alpha pass)", vm.hand_alpha() > 0.99 and vm._glove_mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED)
	Settings.set_value("hand_opacity", 0.0)
	check("opacity 0 hides them completely", vm.hand_alpha() < 0.01 and vm._sleeve_mat.albedo_color.a < 0.01)
	Settings.set_value("hand_opacity", 0.35)

	print("TEST SUMMARY pc %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
