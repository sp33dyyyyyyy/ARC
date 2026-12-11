extends Node
func _ready() -> void:
	_go.call_deferred()
func _go() -> void:
	for i in 120:
		await get_tree().physics_frame
	Game.remove_all_props()
	Game.remove_all_npcs()
	await get_tree().physics_frame
	var n: Npc = Game.spawn("npc_neutral", Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 10)), false)
	await get_tree().create_timer(1.0).timeout
	var t0 := Time.get_ticks_usec()
	for i in 1000:
		n.rig.animate("walk", float(i) * 0.1, 1.5, {"leg_l": false, "leg_r": false, "arm_l": false, "arm_r": false}, float(i) * 0.016, 2.0, 0.016)
	print("TEST rig.animate: %.1f us/call" % ((Time.get_ticks_usec() - t0) / 1000.0))
	t0 = Time.get_ticks_usec()
	for i in 1000:
		n.rig.update_face(0.016, 0.0)
	print("TEST rig.update_face: %.1f us/call" % ((Time.get_ticks_usec() - t0) / 1000.0))
	t0 = Time.get_ticks_usec()
	for i in 200:
		n._think(0.3)
	print("TEST npc._think: %.1f us/call" % ((Time.get_ticks_usec() - t0) / 200.0))
	t0 = Time.get_ticks_usec()
	for i in 200:
		n._move(0.016)
	print("TEST npc._move: %.1f us/call" % ((Time.get_ticks_usec() - t0) / 200.0))
	t0 = Time.get_ticks_usec()
	for i in 200:
		n._update_health(0.016)
	print("TEST npc._update_health: %.1f us/call" % ((Time.get_ticks_usec() - t0) / 200.0))
	t0 = Time.get_ticks_usec()
	for i in 200:
		n._update_voice(0.016)
	print("TEST npc._update_voice: %.1f us/call" % ((Time.get_ticks_usec() - t0) / 200.0))
	get_tree().quit()
