extends Node
## Automated traversal test: teleports the player to the start of each route leg, then walks it
## with real controller input (set_move / set_look / jump) and checks it arrives.
## Run: godot --headless --path . -- --test=walk

var _pl: PlayerController
var _fails := 0
var _runs := 0

func _ready() -> void:
	_go.call_deferred()

func _stairs() -> Array:
	# [name, from, dir_deg, rise]  (mirrors the MapBuilder.stairs() calls in scripts/world/map_*.gd)
	return [
		["plaza ziggurat 1", Vector3(0, 0, 5.0), 0.0, 1.2],
		["plaza ziggurat 2", Vector3(0, 1.2, 0.96), 0.0, 1.2],
		["plaza ledge steps", Vector3(22, 0, -12), 0.0, 2.0],
		["skywalk stair", Vector3(24.2, 0, 12.0), 180.0, 4.5],
		["block A west", Vector3(-6.1, 0, -33.5), 0.0, 4.5],
		["block A upper", Vector3(6.1, 4.5, -44.0), 180.0, 4.5],
		["block A east 1", Vector3(25.7, 4.5, -41.0), 0.0, 4.5],
		["block A east 2", Vector3(25.7, 9.0, -35.0), 0.0, 4.5],
		["hall B catwalk E", Vector3(25.2, 0, 46.0), 0.0, 4.5],
		["hall B catwalk W", Vector3(-25.2, 0, 46.0), 0.0, 4.5],
		["hall B mezzanine", Vector3(14.0, 0, 46.0), 0.0, 3.0],
		["hall B roof 1", Vector3(-28.5, 0, 28.6), 270.0, 5.5],
		["hall B roof 2", Vector3(-19.9, 5.5, 26.2), 90.0, 5.5],
		["range canopy", Vector3(35.0, 0, -29.5), 180.0, 4.5],
		["bunker down", Vector3(50.0, -6.0, 16.0), 270.0, 6.0],
		["sublevel Block A", Vector3(-24.0, -6.0, -46.0), 270.0, 6.0],
		["sublevel Hall B", Vector3(-24.0, -6.0, 46.0), 270.0, 6.0],
		["street clinic", Vector3(-39.5, 0, -192.0), 0.0, 3.4],
		["street warehouse", Vector3(40.0, 0, -203.5), 90.0, 3.2],
		["street apartments", Vector3(-5.0, 0, -134.5), 0.0, 3.4],
	]

func _go() -> void:
	for i in 40:
		await get_tree().physics_frame
	_pl = Game.player
	if _pl == null:
		print("TEST FAIL no player")
		get_tree().quit(1)
		return
	Settings.data["auto_sprint"] = false
	await _basic()
	for s in _stairs():
		var from: Vector3 = s[1]
		var rise: float = s[3]
		var n := maxi(int(round(rise / 0.18)), 2)
		var run := 0.28 * n
		var d := deg_to_rad(float(s[2]))
		var fwd := Vector3(-sin(d), 0, -cos(d))
		var start := from - fwd * 1.0
		var goal := from + fwd * (run + 1.2) + Vector3(0, rise, 0)
		await _leg(s[0], start, goal, 14.0)
	await _medical_wing()
	print("TEST SUMMARY %d legs, %d failed" % [_runs, _fails])
	get_tree().quit(1 if _fails > 0 else 0)

## Every room of the medical wing, entered from a corridor, the range or Hall B.
func _medical_wing() -> void:
	var legs := [
		["med: range door -> ED", Vector3(56, 0, 27), Vector3(56, 0, 36)],
		["med: ED -> corridor 1", Vector3(56, 0, 36), Vector3(56, 0, 43.5)],
		["med: Hall B -> ambulance bay", Vector3(28.5, 0, 36.75), Vector3(40, 0, 36.75)],
		["med: bay -> ED", Vector3(40, 0, 36.2), Vector3(46, 0, 36.2)],
		["med: corridor 1 -> bay", Vector3(41.2, 0, 43.5), Vector3(41.2, 0, 38.0)],
		["med: Hall B -> west passage", Vector3(28.5, 0, 46.5), Vector3(32.5, 0, 46.5)],
		["med: west passage N-S", Vector3(32.5, 0, 44.0), Vector3(32.5, 0, 64.0)],
		["med: corridor 1 -> exam 1", Vector3(37.7, 0, 43.5), Vector3(37.7, 0, 47.4)],
		["med: corridor 1 -> exam 2", Vector3(45.7, 0, 43.5), Vector3(45.7, 0, 47.4)],
		["med: corridor 1 -> radiology", Vector3(55.2, 0, 43.5), Vector3(55.2, 0, 47.6)],
		["med: radiology -> corridor 2", Vector3(54.2, 0, 47.6), Vector3(54.2, 0, 56.5)],
		["med: corridor 1 -> theatre", Vector3(65.2, 0, 43.5), Vector3(65.2, 0, 47.4)],
		["med: theatre -> corridor 2", Vector3(64.7, 0, 47.4), Vector3(64.7, 0, 56.5)],
		["med: corridor 1 -> storage", Vector3(74.7, 0, 43.5), Vector3(74.7, 0, 48.4)],
		["med: corridor 1 -> observation 1", Vector3(69.7, 0, 43.5), Vector3(69.7, 0, 38.5)],
		["med: corridor 1 -> observation 2", Vector3(76.2, 0, 43.5), Vector3(76.2, 0, 38.5)],
		["med: corridor 1 -> ED (2nd door)", Vector3(63.2, 0, 43.5), Vector3(63.2, 0, 39.5)],
		["med: corridor 2 -> rehab", Vector3(39.2, 0, 56.5), Vector3(39.2, 0, 60.4)],
		["med: corridor 2 -> ward", Vector3(55.5, 0, 56.5), Vector3(55.5, 0, 61.4)],
		["med: corridor 2 -> anatomy lab", Vector3(71.2, 0, 56.5), Vector3(71.2, 0, 60.0)],
	]
	for l in legs:
		await _leg(l[0], l[1], l[2], 9.0)

func _teleport(p: Vector3) -> void:
	_pl.global_position = p + Vector3(0, 0.1, 0)
	_pl.velocity = Vector3.ZERO
	if "_vel" in _pl:
		_pl._vel = Vector3.ZERO
	for i in 6:
		await get_tree().physics_frame

func _leg(name: String, start: Vector3, goal: Vector3, timeout: float, sprint: bool = false) -> void:
	_runs += 1
	await _teleport(start)
	var t := 0.0
	var ok := false
	var stuck_t := 0.0
	var last := _pl.global_position
	while t < timeout:
		var to := goal - _pl.global_position
		var flat := Vector2(to.x, to.z)
		if flat.length() < 0.6 and absf(to.y) < 0.9:
			ok = true
			break
		_pl.set_look(atan2(-to.x, -to.z), 0.0)
		_pl.set_move(Vector2(0, -1))
		_pl.press("sprint", sprint)
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		if _pl.global_position.distance_to(last) < 0.004:
			stuck_t += 1.0 / 60.0
		else:
			stuck_t = 0.0
		last = _pl.global_position
		if stuck_t > 0.4:
			_pl.press("jump", true)
			await get_tree().physics_frame
			_pl.press("jump", false)
			stuck_t = 0.0
	_pl.set_move(Vector2.ZERO)
	var res := "OK  " if ok else "FAIL"
	if not ok:
		_fails += 1
	print("TEST %s %-22s t=%.1fs end=%s goal=%s" % [res, name, t, str(_pl.global_position.snapped(Vector3(0.01, 0.01, 0.01))), str(goal.snapped(Vector3(0.01, 0.01, 0.01)))])

func _basic() -> void:
	# flat walk: 3 s walking should be ~4 m/s, sprint ~6.4
	await _teleport(Vector3(0, 0.15, 22))
	_pl.set_look(0.0, 0.0)
	var p0 := _pl.global_position
	_pl.set_move(Vector2(0, -1))
	for i in 80:
		await get_tree().physics_frame
	var walked := p0.distance_to(_pl.global_position)
	_pl.set_move(Vector2.ZERO)
	_runs += 1
	var ok := walked > 3.0 and walked < 5.5
	if not ok:
		_fails += 1
	print("TEST %s walk 1.3s distance=%.2f m (expect ~4)" % ["OK  " if ok else "FAIL", walked])
	# sprint
	await _teleport(Vector3(0, 0.15, 22))
	p0 = _pl.global_position
	_pl.set_move(Vector2(0, -1))
	_pl.press("sprint", true)
	for i in 80:
		await get_tree().physics_frame
	var sprinted := p0.distance_to(_pl.global_position)
	_pl.press("sprint", false)
	_pl.set_move(Vector2.ZERO)
	_runs += 1
	ok = sprinted > walked + 2.0
	if not ok:
		_fails += 1
	print("TEST %s sprint 1.3s distance=%.2f m (> walk)" % ["OK  " if ok else "FAIL", sprinted])
	# jump
	await _teleport(Vector3(0, 0.15, 22))
	for i in 20:
		await get_tree().physics_frame
	var y0 := _pl.global_position.y
	_pl.press("jump", true)
	var peak := y0
	for i in 40:
		await get_tree().physics_frame
		peak = maxf(peak, _pl.global_position.y)
		_pl.press("jump", false)
	_runs += 1
	ok = peak - y0 > 0.5 and peak - y0 < 1.6
	if not ok:
		_fails += 1
	print("TEST %s jump height=%.2f m" % ["OK  " if ok else "FAIL", peak - y0])
	# crouch
	var h_stand: float = _pl._cap.height
	_pl.press("crouch", true)
	for i in 40:
		await get_tree().physics_frame
	var h_c: float = _pl._cap.height
	_pl.press("crouch", false)
	_runs += 1
	ok = h_c < h_stand - 0.3
	if not ok:
		_fails += 1
	print("TEST %s crouch capsule %.2f -> %.2f" % ["OK  " if ok else "FAIL", h_stand, h_c])
	for i in 40:
		await get_tree().physics_frame
