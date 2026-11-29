extends RefCounted
## Sounds are synthesised in code: each must build, be audible, loop cleanly, and play within the voice budget.

func _peak(w: AudioStreamWAV) -> float:
	var p := 0.0
	for i in w.data.size() / 2:
		p = maxf(p, absf(w.data.decode_s16(i * 2)) / 32768.0)
	return p

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	# ---- the bank: recordings where we have them, synthesis for the rest
	var synth_only := [&"pop", &"beep", &"creak"]
	for n in SoundBank.names():
		var w := SoundBank.get_stream(n)
		T.truthy(w != null, "sound %s exists" % n)
		if w == null:
			continue
		T.eq(SoundBank.is_recorded(n), not synth_only.has(n), "sound %s is %s" % [n, "synthesised" if synth_only.has(n) else "a recording"])
		if w is AudioStreamWAV:
			T.truthy(_peak(w) > 0.3, "sound %s is audible, peak %f" % [n, _peak(w)])
			T.eq(w.loop_mode == AudioStreamWAV.LOOP_FORWARD, SoundBank.is_loop(n), "sound %s loops only if it is a loop" % n)
			if SoundBank.is_loop(n):
				T.eq(w.loop_end, w.data.size() / 2, "loop %s covers the whole clip" % n)
			else:
				T.truthy(w.data.size() / 2 < SoundBank.RATE, "one-shot %s is under a second" % n)
		else:
			T.truthy(w is AudioStreamOggVorbis, "recording %s is an ogg" % n)
			T.truthy(w.get_length() > 0.1, "recording %s has some length, %f s" % [n, w.get_length()])
			if SoundBank.is_loop(n):
				T.eq(w.loop, true, "recorded loop %s repeats" % n)
				T.truthy(w.get_length() > 0.3, "and is long enough not to buzz, %f s" % w.get_length())
			else:
				T.eq(w.loop, false, "one-shot %s does not repeat" % n)
				T.truthy(w.get_length() < 3.2, "one-shot %s is under 3.2 s" % n)
	for n in SoundBank.RECORDED:
		T.eq(SoundBank.recordings(n).size(), int(SoundBank.RECORDED[n]), "all %d variations of %s load" % [int(SoundBank.RECORDED[n]), n])
	T.truthy(SoundBank.get_stream(&"no_such_sound") == null, "unknown sound gives null")
	var seen := {}
	for i in 60:
		seen[SoundBank.get_stream(&"knock")] = true
	T.truthy(seen.size() >= 4, "a sound that has variations plays different ones, %d seen" % seen.size())

	# ---- the voice pool never exceeds its budget
	Sfx.played = 0
	Sfx.stolen = 0
	for i in 20:
		Sfx.play_at(&"clang", Vector3(i * 0.1, 1, 0), 1.0)
	T.eq(Sfx.played, 20, "twenty sounds requested")
	var live := 0
	for p in Sfx._voices:
		if p.playing:
			live += 1
	T.truthy(live <= Sfx.MAX_VOICES, "no more than %d voices at once, got %d" % [Sfx.MAX_VOICES, live])
	T.truthy(Sfx.stolen >= 8, "excess sounds took over old voices, stolen %d" % Sfx.stolen)
	Sfx.played = 0
	Sfx.play_at(&"thud", Vector3.ZERO, 0.0)
	T.eq(Sfx.played, 0, "a silent sound is not played")
	Sfx.impact(Vector3.ZERO, 0.2, 5.0)
	T.eq(Sfx.played, 0, "a feather-light bump is not played")
	Sfx.impact(Vector3.ZERO, 6.0, 5.0)
	T.eq(Sfx.played, 1, "a proper knock plays")
	Sfx.ui(&"click")
	T.eq(Sfx.played, 2, "interface clicks play")

	# ---- motors follow the trigger
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var loop := Sfx.make_loop(holder, &"drill")
	Sfx.drive(loop, true, 0.8, 1.0)
	T.truthy(loop.playing, "a motor loop starts when on")
	T.truthy(loop.volume_db > -4.0, "and is audible, %f dB" % loop.volume_db)
	for i in 40:
		Sfx.drive(loop, false, 0.0, 1.0)
	T.truthy(not loop.playing, "it fades out and stops when off")
	holder.free()

	# ---- a dropped board knocks
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(20, 1, 20)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	ground.collision_layer = 5
	tree.root.add_child(ground)
	var bar := TimberFactory.build("c16", "4x2", 1200.0)
	bar.position = Vector3(0, 1.2, 0)
	tree.root.add_child(bar)
	Sfx.played = 0
	for i in 90:
		await tree.physics_frame
	T.truthy(Sfx.played >= 1, "a board dropped from 1.2 m makes a sound when it lands, played %d" % Sfx.played)
	bar.free()
	ground.free()

	# ---- the volume setting
	T.near(float(Settings.DEFAULTS["volume"]), 0.8, 0.001, "default volume 0.8")
	Settings.set_value("volume", 0.5)
	Sfx.apply_volume()
	T.near(db_to_linear(AudioServer.get_bus_volume_db(0)), 0.5, 0.01, "master bus follows the volume setting")
	Settings.set_value("volume", 0.8)
	Sfx.apply_volume()
