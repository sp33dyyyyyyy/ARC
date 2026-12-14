extends Node
## Recorded voices: every clip listed loads and has an envelope and words, NPCs use the recorded
## line for their sex (with the mouth following its envelope and a subtitle), and categories
## with no recording keep the synthesised voice.
## Run: godot --headless --path . -- --test=voice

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
	await frames(30)
	var env := NpcVoice.envelopes()
	check("the envelope table loaded (%d clips)" % env.size(), env.size() >= 50)
	var missing: Array = []
	for g in NpcVoice.CLIPS:
		for c in NpcVoice.CLIPS[g]:
			if NpcVoice.stream(c) == null:
				missing.append(c)
	check("every clip in every group loads", missing.is_empty(), str(missing))
	var bad: Array = []
	for cat in NpcVoice.SPEECH:
		for sex in NpcVoice.SPEECH[cat]:
			for c in NpcVoice.SPEECH[cat][sex]:
				var info: Dictionary = env.get(c, {})
				if NpcVoice.stream(c) == null or info.is_empty() or float(info.get("dur", 0.0)) < 0.2 or (info["env"] as Array).size() < 5:
					bad.append(c)
	check("every spoken line loads and has a length and an envelope", bad.is_empty(), str(bad))
	var quiet: Array = []
	for c in env:
		if (env[c]["env"] as Array).max() < 0.2:
			quiet.append(c)
	check("no clip is silent", quiet.is_empty(), str(quiet))
	var total_s := 0.0
	for c in env:
		total_s += float(env[c]["dur"])
	check("the new clips total %.0f s (a few minutes at most)" % total_s, total_s > 20.0 and total_s < 200.0)

	for c in Game.npcs_root.get_children():
		c.queue_free()
	await frames(5)
	var fem := Npc.create("neutral", {"female": true, "name": "Test F"})
	Game.npcs_root.add_child(fem)
	fem.global_position = Vector3(0, 0.2, 18)
	var man := Npc.create("neutral", {"female": false, "name": "Test M"})
	Game.npcs_root.add_child(man)
	man.global_position = Vector3(3, 0.2, 18)
	await frames(20)
	Settings.data["subtitles"] = true
	# a woman calling for help: the recorded line plays at least once in 30 tries, with words and a moving mouth
	var rec := 0
	var words_ok := false
	var mouth_ok := false
	for i in 30:
		fem._say_cd = 0.0
		NpcVoice.last_played = ""
		fem.say("help", true)
		if NpcVoice.last_played.begins_with("help_f"):
			rec += 1
			words_ok = fem._subtitle.visible and fem._subtitle.text == "Please help somebody!"
			await frames(30)
			mouth_ok = mouth_ok or fem._speaking_level() > 0.05
		fem._voice.stop()
		fem._voice_t = -1.0
	check("a woman asking for help uses the recording most of the time (%d of 30)" % rec, rec >= 15)
	check("with the words as a subtitle", words_ok)
	check("and the mouth follows the recording", mouth_ok)
	# a man asking for help has no recording of those words: synthesised
	var synth := 0
	for i in 20:
		man._say_cd = 0.0
		NpcVoice.last_played = ""
		man.say("help", true)
		if NpcVoice.last_played == "":
			synth += 1
		man._voice.stop()
		man._voice_t = -1.0
	check("a man asking for help keeps the synthesised voice (%d of 20)" % synth, synth == 20)
	# a man calling for a medic uses a recording
	var medic := 0
	for i in 30:
		man._say_cd = 0.0
		NpcVoice.last_played = ""
		man.say("call_help", true)
		if NpcVoice.last_played in ["medic_m", "backup_m"]:
			medic += 1
		man._voice.stop()
		man._voice_t = -1.0
	check("a man calling for a medic uses the recording (%d of 30)" % medic, medic >= 15)
	# pain: both sexes use real clips; a big hurt can be a scream or a death groan
	var seen_f := {}
	var seen_m := {}
	for i in 80:
		fem._say_cd = 0.0
		fem.set_meta("voice_last", -99.0)
		NpcVoice.pain(fem, true)
		seen_f[NpcVoice.last_played.rstrip("0123456789").rstrip("_")] = true
		man.set_meta("voice_last", -99.0)
		NpcVoice.pain(man, true)
		seen_m[NpcVoice.last_played.rstrip("0123456789").rstrip("_")] = true
	check("a woman's big hurt is a grunt or a scream", seen_f.has("hurt_f") and seen_f.has("scream_f"), str(seen_f.keys()))
	check("a man's big hurt is a grunt, a hurt or a death groan", seen_m.has("death_m") and (seen_m.has("pain_m") or seen_m.has("hurtb_m")), str(seen_m.keys()))
	print("SUMMARY voice %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
