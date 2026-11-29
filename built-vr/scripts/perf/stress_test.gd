class_name StressTest
extends Node
## An on-device physics stress test: builds a brick wall, a tall stack of plywood sheets and a pile of timber right
## in front of you, runs for a while measuring frame rate and physics time, writes the numbers to the flight log
## and removes everything again. Run it from Settings in the headset, then "Save debug log" and send that file.

static var last_summary := "Stress test not run yet"
static var running_now := false

var duration := 12.0
var scale := 1.0
var elapsed := 0.0
var running := false
var result := {}
var _bodies: Array = []
var _fps: Array = []
var _phys_ms: Array = []
var _done_callable := Callable()

## Spawns the test pieces around `origin` (world, on the floor) and starts measuring.
func start(parent: Node, origin: Vector3) -> int:
	if running:
		return 0
	running = true
	running_now = true
	elapsed = 0.0
	_fps.clear()
	_phys_ms.clear()
	var saved_limit := ObjectBudget.limit
	ObjectBudget.limit = maxi(saved_limit, 400)
	var bricks := int(40 * scale)
	var courses := maxi(bricks / 4, 1)
	for c in courses:
		for k in 4:
			var b := MasonryUnit.new()
			b.setup("brick")
			if not ObjectBudget.try_acquire():
				b.free()
				continue
			b.tree_exiting.connect(ObjectBudget.release, CONNECT_ONE_SHOT)
			parent.add_child(b)
			b.global_position = origin + Vector3(-1.2 + k * 0.2155 + (0.1075 if c % 2 == 1 else 0.0), 0.0325 + c * 0.0655, 0.0)
			_bodies.append(b)
	for i in int(12 * scale):
		var s := TimberFactory.sheet("plywood", 18.0, Vector2(1200, 600))
		if s == null:
			continue
		parent.add_child(s)
		s.global_position = origin + Vector3(0.4, 0.009 + i * 0.0182, 0.0)
		_bodies.append(s)
	for i in int(30 * scale):
		var t := TimberFactory.build("c16", "4x2", 1200.0)
		if t == null:
			continue
		parent.add_child(t)
		t.global_position = origin + Vector3(-0.6 + (i % 5) * 0.3, 1.0 + (i / 5) * 0.12, 0.8 + (i % 3) * 0.05)
		t.rotation = Vector3(0, (i % 4) * 0.4, 0)
		_bodies.append(t)
	ObjectBudget.limit = saved_limit
	FlightLog.log("stress test started: %d bodies" % _bodies.size())
	return _bodies.size()

func _physics_process(dt: float) -> void:
	if not running:
		return
	elapsed += dt
	_fps.append(Engine.get_frames_per_second())
	_phys_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	if elapsed >= duration:
		finish()

## Ends the test: computes the numbers, logs them and removes the pieces.
func finish() -> Dictionary:
	if not running:
		return result
	running = false
	running_now = false
	var n := _fps.size()
	var fps_sum := 0.0
	var fps_min := 1.0e9
	var ph_sum := 0.0
	var ph_max := 0.0
	for i in n:
		fps_sum += float(_fps[i])
		fps_min = minf(fps_min, float(_fps[i]))
		ph_sum += float(_phys_ms[i])
		ph_max = maxf(ph_max, float(_phys_ms[i]))
	var asleep := 0
	for b in _bodies:
		if is_instance_valid(b) and (b as RigidBody3D).sleeping:
			asleep += 1
	var budget := get_tree().get_nodes_in_group("physics_budget")
	result = {
		"bodies": _bodies.size(), "frames": n, "asleep": asleep,
		"fps_avg": fps_sum / maxf(n, 1), "fps_min": fps_min if n > 0 else 0.0,
		"physics_ms_avg": ph_sum / maxf(n, 1), "physics_ms_max": ph_max,
		"budget_level": (budget[0] as PhysicsBudget).level if budget.size() > 0 else 0,
	}
	last_summary = summary()
	FlightLog.log("stress test finished: " + last_summary)
	for b in _bodies:
		if is_instance_valid(b):
			if b.get_parent() != null:
				b.get_parent().remove_child(b)
			b.free()
	_bodies.clear()
	if Safety.instance != null:
		Safety.instance.say("Stress test done: " + last_summary, 8.0)
	return result

func summary() -> String:
	if result.is_empty():
		return "Stress test not run yet"
	return "%d bodies, %d s: fps avg %.0f min %.0f, physics avg %.1f ms max %.1f ms, %d asleep, budget level %d" % [
		int(result["bodies"]), roundi(elapsed), float(result["fps_avg"]), float(result["fps_min"]),
		float(result["physics_ms_avg"]), float(result["physics_ms_max"]), int(result["asleep"]), int(result["budget_level"])]
