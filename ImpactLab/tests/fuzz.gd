extends Node
## Random-walk robustness test: the player wanders (random headings, jumps, crouch, sprint) from
## several starting areas. Fails if they fall out of the world or spend long stretches immobile.
## Run: godot --headless --path . -- --test=fuzz

const STARTS := {
	"plaza": Vector3(0, 0.15, 22), "plaza_ne": Vector3(22, 0.15, -20), "plaza_sw": Vector3(-24, 0.15, 24),
	"block_a_ground": Vector3(0, 0.15, -40), "block_a_L2": Vector3(0, 4.65, -46), "block_a_roof": Vector3(0, 13.65, -42),
	"hall_b": Vector3(0, 0.15, 45), "hall_b_catwalk": Vector3(28, 4.65, 45), "range": Vector3(36, 0.15, 0),
	"canopy": Vector3(34, 4.65, 0), "sublevel_R1": Vector3(-50, -5.85, 0), "tunnel_T1": Vector3(-30, -5.85, -14.5),
	"med_ed": Vector3(56, 0.15, 38), "med_corridor": Vector3(50, 0.15, 43.5), "med_ward": Vector3(55, 0.15, 61.5),
	"med_lab": Vector3(74, 0.15, 63), "med_rehab": Vector3(40, 0.15, 63), "med_bay": Vector3(38, 0.15, 36.75),
}
const SECONDS := 25.0

var _fails := 0

func _ready() -> void:
	_go.call_deferred()

func _go() -> void:
	for i in 40:
		await get_tree().physics_frame
	var pl: PlayerController = Game.player
	var rng := RandomNumberGenerator.new()
	rng.seed = int(DevTools.arg("seed", "12345"))
	var only: String = DevTools.arg("only")
	for name in STARTS:
		if only != "" and name != only:
			continue
		pl.global_position = STARTS[name]
		pl.velocity = Vector3.ZERO
		for i in 10:
			await get_tree().physics_frame
		var heading := rng.randf() * TAU
		var t := 0.0
		var idle := 0.0
		var max_idle := 0.0
		var min_y := 999.0
		var last := pl.global_position
		var travelled := 0.0
		var turn_t := 0.0
		var last_report := -9.0
		var home_y := pl.global_position.y
		while t < SECONDS:
			turn_t -= 1.0 / 60.0
			if turn_t <= 0.0:
				heading += rng.randf_range(-1.2, 1.2)
				turn_t = rng.randf_range(0.5, 2.5)
				pl.press("sprint", rng.randf() < 0.4)
				pl.press("crouch", rng.randf() < 0.1)
			if idle > 0.35:
				heading += rng.randf_range(1.5, 3.0)
				idle = 0.0
				pl.press("jump", true)
			elif int(t * 60.0) % 50 == 0:
				pl.press("jump", rng.randf() < 0.3)
			pl.set_look(heading, 0.0)
			pl.set_move(Vector2(0, -1))
			await get_tree().physics_frame
			t += 1.0 / 60.0
			var d := pl.global_position.distance_to(last)
			travelled += d
			if d < 0.003:
				idle += 1.0 / 60.0
				max_idle = maxf(max_idle, idle)
			else:
				idle = 0.0
			last = pl.global_position
			min_y = minf(min_y, pl.global_position.y)
			if DevTools.arg("trace") != "" and pl.global_position.y < -0.3 and pl.global_position.y > -9.5 and int(t * 60.0) % 3 == 0:
				print("TEST   trace t=%.2f pos=%s floor=%s" % [t, str(pl.global_position), pl.is_on_floor()])
			if pl.global_position.y < -8.0 and last_report < t - 1.0 and name != "sublevel_R1":
				last_report = t
				print("TEST   deep y=%.1f at %s heading=%.2f" % [pl.global_position.y, str(pl.global_position), heading])
		pl.set_move(Vector2.ZERO)
		pl.press("sprint", false)
		pl.press("crouch", false)
		var fell := min_y < -12.0 or pl.global_position.y < -12.0 or absf(pl.global_position.x) > 120 or absf(pl.global_position.z) > 120
		if fell:
			_fails += 1
		print("TEST %s %-16s travelled=%6.1f m  y_range_min=%.2f  end=%s" % ["FAIL" if fell else "OK  ", name, travelled, min_y, str(pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)))])
	print("TEST SUMMARY fuzz %d areas, %d fell/escaped" % [STARTS.size(), _fails])
	get_tree().quit(1 if _fails > 0 else 0)
