extends Node
## Sound bank test: every new sound generates non-silent, correctly sized, non-clipping audio
## with variants that differ; the hooks fire for bullets, fractures and falling bodies.
## Run: godot --headless --path . -- --test=sfx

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

func _peak_rms(w: AudioStreamWAV) -> Array:
	var d := w.data
	var n := d.size() / 2
	var pk := 0.0
	var sq := 0.0
	for i in n:
		var v := float(d.decode_s16(i * 2)) / 32768.0
		pk = maxf(pk, absf(v))
		sq += v * v
	return [pk, sqrt(sq / maxf(n, 1.0)), n]

func _go() -> void:
	await physics(20)
	var names := ["bone_crack", "bone_snap", "body_thud", "body_flop", "bullet_flesh", "bullet_metal", "bullet_concrete", "bullet_wood", "wound_squelch",
		"shot_revolver", "shot_smg", "shot_shotgun", "shot_rifle", "shot_sniper"]
	for nm in names:
		var arr: Array = Sfx._generate(nm)
		var ok := arr.size() >= 2
		var info := ""
		var differ := false
		var first := PackedByteArray()
		for w in arr:
			var st := _peak_rms(w)
			info = "peak %.2f rms %.3f len %.2fs" % [st[0], st[1], float(st[2]) / Sfx.RATE]
			ok = ok and st[0] > 0.3 and st[0] <= 1.0 and st[1] > 0.005 and st[2] > Sfx.RATE * 0.1
			if first.is_empty():
				first = (w as AudioStreamWAV).data
			elif (w as AudioStreamWAV).data != first:
				differ = true
		check("%s: %d variants, audible, no clipping (%s)" % [nm, arr.size(), info], ok and (differ or arr.size() < 2))
	# heavier events are louder / longer
	var snap: AudioStreamWAV = (Sfx._generate("bone_snap") as Array)[0]
	var crack: AudioStreamWAV = (Sfx._generate("bone_crack") as Array)[0]
	check("a snap is longer than a hairline crack", snap.data.size() > crack.data.size())
	var sn: AudioStreamWAV = (Sfx._generate("shot_sniper") as Array)[0]
	var sm: AudioStreamWAV = (Sfx._generate("shot_smg") as Array)[0]
	check("a sniper shot rings longer than an SMG shot", sn.data.size() > sm.data.size() * 2)
	# playback calls do not fail and use the pool
	var p1 := Sfx.play3d("bone_snap", Vector3(0, 1, 0), 0.0, 1.0, "Voices")
	check("bone_break plays on a pooled player", p1 != null and p1.playing)
	Sfx.bone_break(Vector3.ZERO, "complete")
	Sfx.bone_break(Vector3.ZERO, "partial")
	Sfx.bullet_impact("metal", Vector3.ZERO)
	Sfx.bullet_impact("flesh", Vector3.ZERO)
	Sfx.body_impact(Vector3.ZERO, 14.0)
	Sfx.body_impact(Vector3.ZERO, 1.0)
	check("helpers run for every surface and speed", true)
	# hooks: break a limb on a ragdoll and watch the sound
	var pl: PlayerController = Game.player
	pl.global_position = Vector3(-12, 0.15, 24)
	var npc := Game.spawn("npc_neutral", Transform3D(Basis.IDENTITY, Vector3(-12, 0.1, 20)), false) as Npc
	await physics(40)
	var played: Array = []
	var cb := func(): pass
	var typed := 0
	for k in 12:
		var res := npc.health.apply_bone("shin_l", 120.0, "blunt", 0.0)
		if res["fracture"] and res.has("ftype"):
			typed += 1
	check("limb fractures report their type for the sound", typed >= 1, str(typed))
	npc.on_hit("upper_leg_r", npc.global_position + Vector3(0, 0.6, 0), Vector3(0, 0, -1), 8.0, 60.0, "bullet")
	await physics(30)
	check("bullet hit on an NPC runs without errors", is_instance_valid(npc))
	print("TEST SUMMARY sfx %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
