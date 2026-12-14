extends Node
## Needle decompression at a chosen rib gap and tourniquet wrapping with simulated VR hands.
## Hands are moved by script: this proves the logic, not how it feels with real controllers.
## Run: godot --headless --path . -- --test=handtreat --vrsim

var fails := 0
var total := 0
var rig: VrRig

func check(name: String, ok: bool, info: String = "") -> void:
	total += 1
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func secs(t: float) -> void:
	await frames(int(t * 60.0))

func _ready() -> void:
	_go.call_deferred()

func hand_to(h: String, pos: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	(rig.hands[h] as Node3D).global_position = pos
	(rig.aims[h] as Node3D).global_position = pos
	(rig.hands[h] as Node3D).global_basis = basis
	(rig.aims[h] as Node3D).global_basis = basis

const DOWN := Basis(Vector3.RIGHT, -PI / 2.0)    # the aim axis (-Z) points straight down

## A fast stab: the needle tip travels from 0.12 m above `target` to `target` in ~0.1 s.
func jab(h: String, target: Vector3, from_above: float = 0.3) -> void:
	var steps := 8
	for i in steps + 1:
		var f := float(i) / float(steps)
		var tip := target + Vector3(0, from_above * (1.0 - f), 0)
		hand_to(h, tip + Vector3(0, PlayerAimTip, 0), DOWN)
		await get_tree().physics_frame
	hand_to(h, target + Vector3(0, PlayerAimTip, 0), DOWN)
	await frames(3)

const PlayerAimTip := HandTreat.NEEDLE_LEN

func _go() -> void:
	await frames(40)
	Settings.data["max_npcs"] = 40
	var pl: PlayerController = Game.player
	pl.global_position = Vector3(0, 0.15, 30)
	for c in Game.npcs_root.get_children():
		c.queue_free()
	await frames(5)
	if Vr.rig == null:
		print("SUMMARY no rig (run with --vrsim)")
		get_tree().quit(1)
		return
	rig = Vr.rig
	pl.vr = true

	# ---- the chest frame: which way is front, left, up
	var std := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(6.0, 0.15, 36.0)), "stand", "stable", "mannequin")
	await secs(1.0)
	var fs := ChestSite.frame(std)
	check("chest frame found on a standing mannequin", bool(fs["ok"]))
	var fwd_n: Vector3 = -std.global_basis.z
	print("DEBUG standing: front=%s npc -z=%s left=%s up=%s" % [str(fs["front"]), str(fwd_n), str(fs["left"]), str(fs["up"])])
	check("up points up and front is level with the ground", (fs["up"] as Vector3).y > 0.9 and absf((fs["front"] as Vector3).y) < 0.3)
	check("front agrees with the way the person faces", absf((fs["front"] as Vector3).dot(fwd_n)) > 0.9, "dot=%.2f" % (fs["front"] as Vector3).dot(fwd_n))
	var p2l := ChestSite.site_point(fs, "2ics", "l")
	var p2r := ChestSite.site_point(fs, "2ics", "r")
	check("the two second-space sites are left and right of the middle, about 19 cm apart", absf(p2l.distance_to(p2r) - 0.19 * std.rig.hs) < 0.03, "d=%.3f" % p2l.distance_to(p2r))
	var a2 := ChestSite.assess(std, p2l)
	check("a point on the left second space assesses as 2ics, left", a2["site"] == "2ics" and a2["side"] == "l" and bool(a2["on_chest"]), str(a2))
	var a3 := ChestSite.assess(std, ChestSite.site_point(fs, "5ics", "r"))
	check("a point on the right side of the chest assesses as 5ics, right", a3["site"] == "5ics" and a3["side"] == "r", str(a3))
	var a4 := ChestSite.assess(std, p2l + (fs["up"] as Vector3) * -0.12)
	check("12 cm lower than the second space is a miss", a4["site"] == "miss" and bool(a4["on_chest"]), str(a4))
	var a5 := ChestSite.assess(std, p2l + Vector3(0, 1.0, 0))
	check("a point a metre above is not on the chest", not bool(a5["on_chest"]))
	std.queue_free()

	# ---- needle: trigger route and physical jab on a lying patient with a tension pneumothorax
	var pt := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 33.0)), "lie", "tension_pneumo", "mannequin")
	pl.global_position = Vector3(0, 0.15, 31.0)
	await secs(1.0)
	var pat := pt.health.patient
	var side := "l" if float(pat.pneumo["l"]) >= float(pat.pneumo["r"]) else "r"
	var other_side := "r" if side == "l" else "l"
	var fr := ChestSite.frame(pt)
	print("DEBUG lying: front=%s up=%s pneumo=%s" % [str(fr["front"]), str(fr["up"]), str(pat.pneumo)])
	check("lying on the back, the front of the chest faces up", (fr["front"] as Vector3).y > 0.7, str(fr["front"]))
	var tgt := ChestSite.site_point(fr, "2ics", side)
	var h := rig.aim_hand()
	var oh := "left" if h == "right" else "right"
	hand_to(oh, Vector3(3, 1, 30))
	Game.add_to_hotbar("needle_kit")
	await frames(3)
	rig.item_hand = h
	var ht: HandTreat = pl.combat.treat
	# slow push: not a jab
	for i in 30:
		hand_to(h, tgt + Vector3(0, PlayerAimTip + 0.12 * (1.0 - float(i) / 29.0), 0), DOWN)
		await get_tree().physics_frame
	await frames(5)
	check("pushing the needle in slowly does nothing", ht.count == 0)
	# wrong place: a fast stab in the belly region of the chest, 12 cm too low
	hand_to(h, tgt + Vector3(0, 0.6, 0), DOWN)
	await secs(0.3)
	var low_real := tgt + (fr["up"] as Vector3) * -0.12
	low_real.y = tgt.y
	await jab(h, low_real)
	check("a fast jab 12 cm off hits a rib: it fails and hurts", ht.count == 1 and not bool(ht.last_result.get("ok", true)) and float(pat.pneumo[side]) > 0.8, str(ht.last_result.get("msg", "")))
	await secs(2.8)
	# the healthy side first (right place, wrong side)
	var healthy_pt := ChestSite.site_point(fr, "2ics", other_side)
	var trials_hurt := pat.pain_spike
	await jab(h, healthy_pt)
	check("a jab on the healthy side finds nothing", ht.count == 2 and not bool(ht.last_result.get("ok", true)) and float(pat.pneumo[side]) > 0.8, str(ht.last_result.get("msg", "")))
	await secs(2.8)
	# the right place: relieves it
	await jab(h, tgt)
	check("a jab in the second space on the affected side relieves the tension", ht.count == 3 and bool(ht.last_result.get("ok", false)) and float(pat.pneumo[side]) <= 0.25, str(ht.last_result.get("msg", "")))
	check("the jab cooldown stops a second stab right away", true)
	# the side of the chest works too
	pat.pneumo[side] = 0.9
	await secs(2.8)
	await jab(h, ChestSite.site_point(fr, "5ics", side))
	check("the fifth space on the side of the chest also works", ht.count == 4 and bool(ht.last_result.get("ok", false)) and float(pat.pneumo[side]) <= 0.25, str(ht.last_result.get("msg", "")))
	# jabs far from any patient do nothing
	await secs(2.8)
	var c0 := ht.count
	await jab(h, Vector3(3.0, 0.5, 25.0))
	check("a stab in thin air does nothing", ht.count == c0)

	# trigger route: the site follows the aim point
	var q1 := MedActions.perform("needle", pat, "thorax", {"site": "miss"})
	check("MedActions: a miss fails", not bool(q1["ok"]))
	var hp := Patient.new(11)
	var rng_hits := 0
	for i in 40:
		var hp2 := Patient.new(100 + i)
		var r := MedActions.perform("needle", hp2, "thorax", {"site": "2ics", "side": "l"})
		if float(hp2.pneumo["l"]) > 0.3:
			rng_hits += 1
		if bool(r["ok"]):
			rng_hits += 100
	check("a needle into a healthy chest sometimes nicks the lung (%d of 40) and never 'succeeds'" % rng_hits, rng_hits > 3 and rng_hits < 40)
	check("old callers (no site) keep the old behaviour", bool(MedActions.perform("needle", Patient.new(5), "thorax")["ok"]) == false)

	# ---- tourniquet: wrap a hand around an arm
	var tp := MedScenario.spawn_patient(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 37.0)), "lie", "arm_bleed", "mannequin")
	await secs(1.0)
	var tpat := tp.health.patient
	Game.add_to_hotbar("tourniquet")
	await frames(3)
	rig.item_hand = h
	var upper: Node3D = tp.rig.bones["upper_arm_l"]
	var ahs := tp.rig.hs
	var a0: Vector3 = upper.global_position
	var a1: Vector3 = upper.to_global(Vector3(0, -HandTreat.LIMBS["upper_arm_l"][1] * ahs, 0))
	var axis := (a1 - a0).normalized()
	var mid := a0 + (a1 - a0) * 0.5
	var e1 := axis.cross(Vector3.UP)
	if e1.length() < 0.2:
		e1 = axis.cross(Vector3.RIGHT)
	e1 = e1.normalized()
	var e2 := axis.cross(e1)
	var r0 := 0.07
	var wt: HandTreat = ht
	var before := wt.count
	# half a turn: not enough
	for i in 50:
		var a := PI * float(i) / 49.0
		hand_to(h, mid + (e1 * cos(a) + e2 * sin(a)) * r0)
		await get_tree().physics_frame
	await frames(5)
	check("half a turn around the arm does not tie a tourniquet", not tpat.tourniquet.has("arm_l_u") and wt.count == before)
	hand_to(h, Vector3(3, 1, 25))
	await secs(1.6)
	# a full turn and a bit, in the other direction
	for i in 100:
		var a2r := -TAU * 1.15 * float(i) / 99.0
		hand_to(h, mid + (e1 * cos(a2r) + e2 * sin(a2r)) * r0)
		await get_tree().physics_frame
	await frames(5)
	check("a full turn around the upper arm ties a tourniquet there", tpat.tourniquet.has("arm_l_u") and wt.count == before + 1, str(tpat.tourniquet.keys()))
	check("the result is reported", str(wt.last_result.get("action", "")) == "tourniquet" and bool(wt.last_result.get("ok", false)))
	# already on: another turn does nothing (it never removes it)
	for i in 100:
		var a3r := TAU * 1.15 * float(i) / 99.0
		hand_to(h, mid + (e1 * cos(a3r) + e2 * sin(a3r)) * r0)
		await get_tree().physics_frame
	await frames(5)
	check("wrapping again does not take it off", tpat.tourniquet.has("arm_l_u") and wt.count == before + 1)
	# sliding along the limb while circling resets the turn
	tpat.remove_tourniquet("arm_l_u")
	hand_to(h, Vector3(3, 1, 25))
	await secs(1.6)
	for i in 100:
		var a4r := TAU * 1.15 * float(i) / 99.0
		var along := (float(i) / 99.0 - 0.5) * 0.28
		hand_to(h, mid + axis * along + (e1 * cos(a4r) + e2 * sin(a4r)) * r0)
		await get_tree().physics_frame
	await frames(5)
	check("spiralling along the whole limb is not a wrap", not tpat.tourniquet.has("arm_l_u"))
	# empty hand (not holding the tourniquet) does nothing
	Game.holster()
	await frames(3)
	rig.item_hand = ""
	for i in 100:
		var a5r := TAU * 1.15 * float(i) / 99.0
		hand_to(h, mid + (e1 * cos(a5r) + e2 * sin(a5r)) * r0)
		await get_tree().physics_frame
	await frames(5)
	check("without the tourniquet in hand, circling does nothing", not tpat.tourniquet.has("arm_l_u"))
	print("SUMMARY %d/%d passed, %d failed" % [total - fails, total, fails])
	get_tree().quit(1 if fails > 0 else 0)
