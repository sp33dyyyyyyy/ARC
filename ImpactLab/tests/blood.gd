extends Node
## Blood test: sprays, satellite splatters, arterial spurts, pools, caps and clean-up.
## Run: godot --headless --path . -- --test=blood

var fails := 0
var total := 0

func check(name: String, ok: bool, info: String = "") -> void:
	total += 1
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	_go.call_deferred()

func _alive(b: BloodSystem) -> int:
	var n := 0
	for a in b._drops_alive:
		n += int(a)
	return n

func _decals(b: BloodSystem) -> int:
	var n := 0
	for d in b._decals:
		if is_instance_valid(d) and d.visible:
			n += 1
	return n

func _go() -> void:
	await physics(30)
	var b: BloodSystem = Game.blood
	var pl: PlayerController = Game.player
	pl.global_position = Vector3(-12, 0.15, 24)
	Settings.data["blood_amount"] = 1.0
	b.clear_all()
	var at := Vector3(-12, 1.2, 18)
	b.spray(at, Vector3(0, 0, -1), "bullet", 40.0)
	var n0 := _alive(b)
	check("a bullet wound throws drops (mist and spray)", n0 >= 8, str(n0))
	await physics(120)
	check("the drops land and leave decals", _decals(b) >= 3 and _alive(b) < n0, "decals=%d alive=%d" % [_decals(b), _alive(b)])
	var before := _decals(b)
	for k in 10:
		b.spray(at, Vector3(0, 0, -1), "bullet", 80.0)
	await physics(150)
	check("satellite spots add decals beyond one per drop", _decals(b) > before + 10, "%d -> %d" % [before, _decals(b)])
	# arterial spurt
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = Vector3(-12, 1.4, 20)
	b.clear_all()
	b.spurt(holder, Vector3.ZERO, Vector3(0, 0.3, -1), 1.0, 3.0)
	await physics(20)
	var first := _alive(b)
	await physics(60)
	check("an arterial wound spurts in pulses", first >= 4 and b._spurts.size() == 1, "alive=%d spurts=%d" % [first, b._spurts.size()])
	holder.queue_free()
	await physics(5)
	await physics(10)
	check("the spurt stops when its body goes away", b._spurts.is_empty())
	b.spurt(null, Vector3.ZERO, Vector3.UP, 1.0, 3.0)
	await physics(10)
	check("a spurt with no body is dropped", b._spurts.is_empty())
	# no blood when the setting is zero
	Settings.data["blood_amount"] = 0.0
	b.clear_all()
	b.spray(at, Vector3(0, 0, -1), "bullet", 60.0)
	b.spurt(pl, Vector3.ZERO, Vector3.UP, 1.0, 3.0)
	check("blood amount 0 spawns nothing", _alive(b) == 0 and b._spurts.is_empty())
	Settings.data["blood_amount"] = 1.0
	# pool grows under a lying body
	var floor_pos := Vector3(-10.3, 0.15, 23.4)
	for k in 30:
		b.pool(floor_pos, 0.07)
	await physics(240)
	check("a pool forms and grows", b._pools.size() >= 1 and float(b._pools[0][1]) > 0.3, str(b._pools.size()))
	# cap
	b.clear_all()
	for k in 80:
		b.spray(at + Vector3(randf() * 3.0, 0, 0), Vector3(0, 0, -1), "bullet", 200.0)
	await physics(2)
	check("live drops never exceed the cap", _alive(b) <= b._max_drops, "%d / %d" % [_alive(b), b._max_drops])
	await physics(300)
	check("decal count stays within the setting", _decals(b) <= int(Settings.g("max_decals", 220)) + 2, str(_decals(b)))
	b.clear_all()
	check("clear_all empties drops, decals, pools, streaks", _alive(b) == 0 and _decals(b) == 0 and b._pools.is_empty())
	# real NPC bullet hit does not break the chain
	var npc := Game.spawn("npc_neutral", Transform3D(Basis.IDENTITY, Vector3(-12, 0.1, 20)), false) as Npc
	await physics(40)
	var any_spurt := false
	for k in 30:
		npc.on_hit("thigh_l", npc.global_position + Vector3(0, 0.6, 0), Vector3(0, 0, -1), 5.0, 50.0, "bullet")
		if not b._spurts.is_empty():
			any_spurt = true
			break
		await physics(2)
	check("shooting a leg can cut an artery and spurt", any_spurt)
	print("TEST SUMMARY blood %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
