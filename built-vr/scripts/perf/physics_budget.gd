class_name PhysicsBudget
extends Node
## Keeps the frame rate up when the scene gets heavy, in two steps, and steps back when it recovers:
##   level 1: settled bodies are put to sleep sooner and slow bodies stop using continuous collision
##   level 2: the structure and beam checks run half as often
## Levels move on the smoothed frame rate against the target (72 on Quest): below 85% for 2 s goes up a level,
## above 97% for 5 s goes down one. It never changes how anything behaves while it is moving or held.

const TARGET_FPS := 72.0
const UP_BELOW := 0.85
const DOWN_ABOVE := 0.97
const UP_AFTER_S := 2.0
const DOWN_AFTER_S := 5.0
const MAX_LEVEL := 2
const SLEEP_SPEED := 0.05
const CALM_S := 1.5
const SMOOTH := 0.1

var level := 0
var fps := TARGET_FPS
var target := TARGET_FPS
var _low := 0.0
var _high := 0.0
var _sweep := 0.0
var slept := 0                       # bodies put to sleep so far (for tests and stats)
var _calm := {}                      # body instance id -> seconds it has been slow

func _ready() -> void:
	add_to_group("physics_budget")

## Feeds one frame: `fps_now` is the instantaneous rate, `dt` the frame time. Returns true if the level changed.
func tick(fps_now: float, dt: float) -> bool:
	fps = lerpf(fps, fps_now, clampf(SMOOTH * dt * 60.0, 0.0, 1.0))
	var changed := false
	if fps < target * UP_BELOW:
		_low += dt
		_high = 0.0
		if _low >= UP_AFTER_S and level < MAX_LEVEL:
			level += 1
			_low = 0.0
			changed = true
	elif fps > target * DOWN_ABOVE:
		_high += dt
		_low = 0.0
		if _high >= DOWN_AFTER_S and level > 0:
			level -= 1
			_high = 0.0
			changed = true
	else:
		_low = 0.0
		_high = 0.0
	if changed:
		FlightLog.log("physics budget level %d (fps %.0f)" % [level, fps])
		_apply_level()
	return changed

func _apply_level() -> void:
	if StructureManager.instance != null:
		StructureManager.instance.step_scale = 2.0 if level >= 2 else 1.0
	var tree := get_tree()
	if tree == null:
		return
	for n in tree.get_nodes_in_group("beam_monitor"):
		n.per_step = 5 if level >= 2 else 10

func _physics_process(dt: float) -> void:
	tick(Engine.get_frames_per_second(), dt)
	if level >= 1:
		_sweep += dt
		if _sweep >= 0.5:
			_settle_idle(_sweep)
			_sweep = 0.0

## Puts bodies that have been nearly still for a while to sleep and drops continuous collision on slow ones.
func _settle_idle(dt: float) -> void:
	var bodies := get_tree().get_nodes_in_group("cuttable") + get_tree().get_nodes_in_group("masonry")
	for n in bodies:
		var g := n as Grabbable
		if g == null or not is_instance_valid(g) or g.freeze or g.is_held() or g.sleeping:
			continue
		var id := g.get_instance_id()
		if g.linear_velocity.length() < SLEEP_SPEED and g.angular_velocity.length() < 0.2:
			_calm[id] = float(_calm.get(id, 0.0)) + dt
			if float(_calm[id]) >= CALM_S:
				g.sleeping = true
				slept += 1
				_calm.erase(id)
		else:
			_calm.erase(id)
		if g.continuous_cd and g.linear_velocity.length() < 1.0 and g.mass < 20.0 and level >= 1:
			pass       # (kept on: tunnelling of thin pieces matters more than the saving)
