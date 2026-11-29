class_name SharpeningStone
extends Grabbable
## A whetstone. Hold it against a hand saw's teeth, or against a drill bit (in the chuck or loose), and rub it
## back and forth: the edge comes back at about 25% a second. Powered saw blades are swapped, not sharpened.

const REACH := 0.07
const RATE := 0.25            # wear removed per second of rubbing
const MIN_SPEED := 0.15       # m/s: it has to be rubbed, not just held there

var last_gain := 0.0
var _prev := Vector3.ZERO
var _prev_valid := false
var _scrape_cool := 0.0

func _init() -> void:
	super._init()
	mass = 0.35
	impact_kind = &"brick"
	smooth_hold = false
	ToolModels.box(self, Vector3(0.20, 0.03, 0.06), Vector3(0, 0.015, 0), ToolModels.material(Color(0.55, 0.55, 0.52), 0.0, 1.0))
	ToolModels.box(self, Vector3(0.20, 0.006, 0.06), Vector3(0, 0.006, 0), ToolModels.material(Color(0.36, 0.34, 0.3), 0.0, 1.0))
	ToolModels.collider_box(self, Vector3(0.20, 0.03, 0.06), Vector3(0, 0.015, 0))

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	_scrape_cool = maxf(_scrape_cool - dt, 0.0)
	var speed := 0.0
	if _prev_valid:
		speed = global_position.distance_to(_prev) / maxf(dt, 0.001)
	_prev = global_position
	_prev_valid = true
	last_gain = 0.0
	if is_held():
		last_gain = rub(speed, dt)
		if last_gain > 0.0:
			if _scrape_cool <= 0.0:
				Sfx.play_at(&"scrape", global_position, 0.4, randf_range(1.2, 1.6))
				_scrape_cool = 0.3
			if holders[0].has_method("pulse"):
				holders[0].pulse(0.1, 0.02)

## Rubbing at `speed` m/s for `dt` seconds: sharpens whatever sharpenable edge is within reach. Returns the wear removed.
func rub(speed: float, dt: float) -> float:
	if speed < MIN_SPEED:
		return 0.0
	var gained := 0.0
	for n in get_tree().get_nodes_in_group("sharpenable"):
		if not is_instance_valid(n) or not n.has_method("sharpen_point") or not n.has_method("sharpen"):
			continue
		if global_position.distance_to(n.sharpen_point()) <= REACH:
			gained += n.sharpen(RATE * dt * clampf(speed / 0.4, 0.5, 1.5))
	return gained
