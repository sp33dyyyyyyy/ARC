extends Node
## VR hands: throwing by hand motion, holding things in the hand, hold-then-release grenades.
## Hands are moved by script frame by frame (simulated headset), so this proves the game-side
## logic (velocity from motion, hand-held distance, release speed), not how it feels with real controllers.
## Run: godot --headless --path . -- --test=vrhands --vrsim

var fails := 0
var total := 0
var pl: PlayerController
var rig: VrRig
var home := Vector3.ZERO

func check(name: String, ok: bool, info: String = "") -> void:
	total += 1
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func secs(t: float) -> void:
	await physics(int(t * 60.0))

func _ready() -> void:
	_go.call_deferred()

func hand_to(h: String, pos: Vector3) -> void:
	(rig.hands[h] as Node3D).global_position = pos
	(rig.aims[h] as Node3D).global_position = pos
	(rig.hands[h] as Node3D).global_basis = Basis.IDENTITY
	(rig.aims[h] as Node3D).global_basis = Basis.IDENTITY

func rest(h: String) -> Vector3:
	return home + Vector3(-0.22 if h == "left" else 0.22, 1.15, -0.3)

## Moves a hand at a steady velocity (m/s) for `t` seconds, one step per rendered frame.
func sweep(h: String, v: Vector3, t: float) -> void:
	var left := t
	while left > 0.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		hand_to(h, rig.hand_pos(h) + v * dt)
		left -= dt

func _go() -> void:
	await physics(40)
	pl = Game.player
	rig = Vr.rig
	check("simulated VR rig exists", Vr.active and rig != null and pl.vr)
	pl.global_position = Vector3(0, 0.15, 30)
	rig.head.position = Vector3(0, 1.62, 0)
	await physics(40)
	home = rig.head.global_position - Vector3(0, rig.head.position.y, 0)
	home.y = rig.origin.global_position.y
	hand_to("left", rest("left"))
	hand_to("right", rest("right"))
	await physics(10)
	var aim := rig.aim_hand()

	# ---- velocity from motion
	hand_to(aim, rest(aim))
	await secs(0.3)
	check("a still hand has no velocity", rig.hand_velocity(aim).length() < 0.2, str(rig.hand_velocity(aim)))
	await sweep(aim, Vector3(3, 0, 0), 0.3)
	var v := rig.hand_velocity(aim)
	check("a hand moving 3 m/s sideways reads about 3 m/s (%.2f)" % v.x, absf(v.x - 3.0) < 0.7 and absf(v.y) < 0.4 and absf(v.z) < 0.4, str(v))
	await sweep(aim, Vector3(0, 0, -5), 0.25)
	v = rig.hand_velocity(aim)
	check("a forward swing at 5 m/s reads along -Z (%.2f)" % v.z, v.z < -3.8 and absf(v.x) < 0.6, str(v))
	var ts := Engine.time_scale
	Engine.time_scale = 0.5
	var scaled := rig.hand_velocity(aim)
	Engine.time_scale = ts
	check("slow motion is undone (doubles the number at half speed)", absf(scaled.length() - v.length() * 2.0) < 1.0, "%.1f vs %.1f" % [scaled.length(), v.length()])

	# ---- holding in the hand
	hand_to(aim, rest(aim))
	await secs(0.3)
	var crate := Game.spawn("crate_small", Transform3D(Basis.IDENTITY, rig.hand_pos(aim) + Vector3(0, 0, -0.3)), false) as RigidBody3D
	crate.gravity_scale = 0.0
	await physics(5)
	rig.analog(aim, "grip", 1.0)
	await physics(4)
	var held: RigidBody3D = pl.tools.held
	check("squeezing the grip grabs the crate in front of the hand", held == crate)
	check("it is held close to the hand (%.2f m), not pushed out to 1.2 m" % pl.tools.hold_dist, pl.tools.hold_dist < 0.6)
	await secs(0.4)
	check("and it comes to the hand (%.2f m away)" % crate.global_position.distance_to(rig.hand_pos(aim)), crate.global_position.distance_to(rig.hand_pos(aim)) < 0.7)
	# throw it
	await sweep(aim, Vector3(4, 0, 0), 0.3)
	var hv := rig.hand_velocity(aim)
	rig.analog(aim, "grip", 0.0)
	await physics(1)
	check("letting go while moving throws it at hand speed (%.1f vs hand %.1f)" % [crate.linear_velocity.length(), hv.length()], pl.tools.held == null and crate.linear_velocity.x > 2.5 and absf(crate.linear_velocity.length() - hv.length()) < 1.5)
	crate.queue_free()

	# a heavy object keeps less of it
	hand_to(aim, rest(aim))
	await secs(0.3)
	var barrel := Game.spawn("barrel", Transform3D(Basis.IDENTITY, rig.hand_pos(aim) + Vector3(0, 0, -0.35)), false) as RigidBody3D
	barrel.gravity_scale = 0.0
	await physics(5)
	rig.analog(aim, "grip", 1.0)
	await physics(4)
	var held_b := pl.tools.held == barrel
	await sweep(aim, Vector3(4, 0, 0), 0.3)
	hv = rig.hand_velocity(aim)
	rig.analog(aim, "grip", 0.0)
	await physics(1)
	check("a 40 kg barrel leaves slower than the hand (%.1f vs %.1f)" % [barrel.linear_velocity.length(), hv.length()], held_b and barrel.linear_velocity.length() < hv.length() * 0.9 and barrel.linear_velocity.length() > 1.0)
	barrel.queue_free()

	# ---- grenade: hold, then throw on release
	hand_to(aim, rest(aim))
	Game.add_to_hotbar("frag_grenade")
	await secs(0.5)
	var idx := Game.hotbar.find("frag_grenade")
	var belt: VrBelt = Vr.belt
	if not Game.holstered:
		Game.holster()
		await physics(3)
	rig.item_hand = aim
	hand_to(aim, belt.slot_world(idx))
	await physics(2)
	rig.analog(aim, "grip", 1.0)
	await physics(3)
	rig.analog(aim, "grip", 0.0)
	hand_to(aim, rest(aim))
	await secs(0.4)
	check("the grenade is drawn from the belt", Game.current_item() == "frag_grenade" and not Game.holstered, "idx=%d item=%s holstered=%s hotbar=%s" % [idx, Game.current_item(), str(Game.holstered), str(Game.hotbar)])
	var count0 := _nades()
	rig.analog(aim, "trigger", 1.0)
	await secs(0.3)
	check("squeezing the trigger holds it: nothing is thrown yet", _nades() == count0 and pl.combat._nade_ready)
	await sweep(aim, Vector3(0, 1.5, -9), 0.25)
	hv = rig.hand_velocity(aim)
	rig.analog(aim, "trigger", 0.0)
	await physics(2)
	var g := pl.combat.last_thrown
	check("letting go throws it along the swing (%.1f m/s)" % (g.linear_velocity.length() if g else -1.0), g != null and _nades() == count0 + 1 and g.linear_velocity.z < -5.0 and g.linear_velocity.length() > 5.0, str(g.linear_velocity if g else null))
	check("it left from the hand, not from a metre in front", g != null and g.global_position.distance_to(rig.hand_pos(aim)) < 0.6)
	await secs(3.6)
	check("and it still blows up on its fuse", _nades() == count0)
	# a still hand just drops it
	await secs(1.0)
	rig.analog(aim, "trigger", 1.0)
	await secs(0.3)
	rig.analog(aim, "trigger", 0.0)
	await physics(2)
	var g2 := pl.combat.last_thrown
	check("a still hand lets it drop (%.1f m/s)" % (g2.linear_velocity.length() if g2 else -1.0), g2 != null and is_instance_valid(g2) and g2.linear_velocity.length() < 3.0)
	await secs(3.6)

	# ---- seated play: raise the view
	pl.velocity = Vector3.ZERO
	await secs(0.3)
	var y0 := rig.origin.global_position.y
	Settings.set_value("vr_height", 0.45)
	await secs(0.2)
	var y1 := rig.origin.global_position.y
	check("the view height setting lifts the play space (%.2f -> %.2f)" % [y0, y1], absf((y1 - y0) - 0.45) < 0.03)
	check("and the head with it", rig.head.global_position.y - y0 > 1.9)
	Settings.set_value("vr_height", 0.0)
	await secs(0.2)
	check("back to normal at 0", absf(rig.origin.global_position.y - y0) < 0.03)

	print("TEST SUMMARY vrhands %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)

func _nades() -> int:
	var c := 0
	for ch in Game.props_root.get_children():
		if ch is Grenade:
			c += 1
	return c
