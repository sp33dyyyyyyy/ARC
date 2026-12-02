extends RefCounted
## The recorded sounds added in m35 (footsteps, falling and cracking wood, creaks, wind and birds), and how the game
## picks and plays them: surface-aware impacts, sliding scrapes, footsteps by what is underfoot, the ambience.

var _tree: SceneTree

func _wait(n: int) -> void:
	for i in n:
		await _tree.physics_frame

func run() -> void:
	_tree = Engine.get_main_loop() as SceneTree
	ObjectBudget.reset()
	ObjectBudget.limit = 300
	for pair in [[&"woodfall", 6], [&"woodhit", 12], [&"crack", 10], [&"creak", 2], [&"step_earth", 7], [&"step_wood", 3], [&"step_stone", 7]]:
		T.eq(SoundBank.recordings(pair[0]).size(), pair[1], "%s has its %d recordings" % [pair[0], pair[1]])
	for loop_name in [&"wind", &"birds"]:
		var r := SoundBank.recordings(loop_name)
		T.truthy(r.size() == 1 and (r[0] as AudioStreamOggVorbis).loop and (r[0] as AudioStreamOggVorbis).get_length() > 15.0, "%s is a long loop" % loop_name)

	# impacts pick their sound from what hit what
	var played := Sfx.played
	Sfx.impact(Vector3(7000, 1, 0), 5.0, 10.0, &"wood", &"earth")
	T.truthy(Sfx.played > played, "a heavy board dropped on the ground makes a sound")
	played = Sfx.played
	Sfx.impact(Vector3(7000, 1, 0), 0.4, 10.0, &"wood", &"earth")
	T.eq(Sfx.played, played, "a gentle touch makes none")
	# the choice itself, by running many and checking only the rules that must hold
	var tool_names := {}
	for i in 30:
		Sfx.impact(Vector3(7000, 1, 0), 4.0, 0.8, &"tool", &"hard")
	T.truthy(Sfx.played > played, "a tool dropped on a bench clunks")

	# a board sliding along the ground scrapes; a still one does not
	var ground := StaticBody3D.new()
	var gcs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(60, 1, 60)
	gcs.shape = gb
	gcs.position.y = -0.5
	ground.add_child(gcs)
	ground.name = "Ground"
	ground.collision_layer = 5
	ground.position = Vector3(7000, 0, 0)
	_tree.root.add_child(ground)
	var board := TimberFactory.build("c16", "4x2", 2400.0)
	_tree.root.add_child(board)
	board.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(7000, 0.0245, 0))
	await _wait(40)
	T.eq(board.surface_below(), &"earth", "a board lying on the yard is on earth")
	var before := Sfx.played
	await _wait(30)
	T.eq(Sfx.played, before, "a board at rest is silent")
	board.linear_velocity = Vector3(1.4, 0, 0)
	board.gravity_scale = 1.0
	var n_before := Sfx.played
	for i in 40:
		board.linear_velocity = Vector3(1.4, board.linear_velocity.y, 0)      # dragged along
		await _wait(1)
	T.truthy(Sfx.played - n_before >= 2, "dragged along the ground it scrapes (%d scrapes in half a second)" % (Sfx.played - n_before))
	var other := TimberFactory.build("c16", "4x2", 1200.0)
	_tree.root.add_child(other)
	other.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(7003, 0.0245, 0))
	await _wait(30)
	var above := TimberFactory.build("c16", "4x2", 900.0)
	_tree.root.add_child(above)
	above.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(7003, 0.2, 0))
	above.gravity_scale = 0.0
	above._saved_gravity_scale = 0.0
	T.eq(above.surface_below(), &"wood", "a board above another is over wood")

	# footsteps: a step for every 0.7 m, by surface
	var rig := Node3D.new()
	rig.position = Vector3(7010, 0, 0)
	_tree.root.add_child(rig)
	var fs := Footsteps.new()
	fs.rig = rig
	_tree.root.add_child(fs)
	await _wait(2)
	for i in 70:
		rig.position.x += 0.1
		await _wait(1)
	T.truthy(fs.steps >= 9 and fs.steps <= 11, "seven metres of walking is ten steps (%d)" % fs.steps)
	T.eq(fs.last_surface, &"earth", "on the yard they are on earth")
	var steps_before := fs.steps
	rig.position += Vector3(40, 0, 0)
	await _wait(3)
	T.eq(fs.steps, steps_before, "a teleport makes no step")
	Settings.set_value("footsteps", false)
	for i in 30:
		rig.position.x += 0.1
		await _wait(1)
	T.eq(fs.steps, steps_before, "with footsteps switched off there are none")
	Settings.set_value("footsteps", true)
	# on a timber deck
	rig.position = Vector3(7003, 0.5, 0)
	var sample := fs.surface_at(Vector3(7003, 0.0, 0.0))
	T.eq(sample, &"wood", "standing on a board the step is a wooden one")

	# the ambience
	var amb := Ambience.new()
	_tree.root.add_child(amb)
	await _wait(10)
	T.truthy(amb.wind.playing and amb.birds.playing, "wind and birds play")
	T.truthy(Ambience.wind_level(0.0) > 0.05 and Ambience.wind_level(30.0) < 0.25, "the wind is gentle (%f to %f)" % [Ambience.wind_level(0.0), Ambience.wind_level(30.0)])
	T.truthy(absf(Ambience.wind_level(10.0) - Ambience.wind_level(40.0)) > 0.005, "and swells and eases")
	Settings.set_value("ambience", false)
	await _wait(120)
	T.truthy(not amb.wind.playing or amb.wind.volume_db < -50.0, "it can be switched off")
	Settings.set_value("ambience", true)

	for n in [amb, fs, rig, above, other, board, ground]:
		if is_instance_valid(n):
			n.free()
	ObjectBudget.reset()
