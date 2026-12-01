class_name BarClamp
extends Clamp
## A bar (sash) clamp: a long steel bar with a fixed jaw at one end and a sliding jaw. B / Y with it in the hand steps
## the opening through 150, 300, 450 and 600 mm. Let it go with the work between the jaws and it grips like the G-clamp
## (two pieces held together exactly as they are, or one piece to the bench).
## Local frame: the bar runs along Y, the jaws reach out along +Z, the fixed jaw is at the bottom.

const OPENINGS := [0.15, 0.3, 0.45, 0.6]
const BAR_HALF := 0.36
const FIXED_Y := -0.30

var opening_index := 1
var _slide: Node3D
var _slide_shape: CollisionShape3D
var _btn_prev := false

func opening_m() -> float:
	return float(OPENINGS[opening_index])

func _build() -> void:
	mass = 1.5
	impact_kind = &"metal"
	var steel := ShapeKit.steel()
	var red := ShapeKit.plastic(Color(0.85, 0.12, 0.1))
	var black := ShapeKit.rubber()
	ToolModels.box(self, Vector3(0.012, 0.72, 0.026), Vector3(0, 0.0, 0), steel)                   # the bar (a flat section)
	ToolModels.box(self, Vector3(0.024, 0.03, 0.11), Vector3(0, FIXED_Y, 0.06), steel)           # the fixed jaw
	ToolModels.box(self, Vector3(0.026, 0.006, 0.09), Vector3(0, FIXED_Y + 0.018, 0.07), black)  # its pad
	ShapeKit.cylinder(self, 0.018, 0.1, ShapeKit.AX, Vector3(0, BAR_HALF - 0.01, 0), red)       # the handle on the screw end
	_slide = Node3D.new()
	_slide.name = "Slide"
	add_child(_slide)
	ToolModels.box(_slide, Vector3(0.024, 0.04, 0.11), Vector3.ZERO, steel)                       # the sliding jaw
	ToolModels.box(_slide, Vector3(0.026, 0.006, 0.09), Vector3(0, -0.023, 0.01), black)         # its pad (faces down)
	ToolModels.box(_slide, Vector3(0.03, 0.05, 0.034), Vector3(0, 0.0, -0.01), ShapeKit.plastic(Color(0.15, 0.15, 0.17)))   # the housing round the bar
	ToolModels.collider_box(self, Vector3(0.02, 0.72, 0.03), Vector3(0, 0, 0))
	ToolModels.collider_box(self, Vector3(0.03, 0.03, 0.11), Vector3(0, FIXED_Y, 0.06))
	_slide_shape = ToolModels.collider_box(self, Vector3(0.03, 0.04, 0.11), Vector3.ZERO)
	_place_slide()

func _place_slide() -> void:
	var y := FIXED_Y + 0.015 + opening_m() + 0.02
	_slide.position = Vector3(0, y, 0.06)
	if _slide_shape != null:
		_slide_shape.position = Vector3(0, y, 0.06)

func jaw_local() -> Vector3:
	return Vector3(0.0, FIXED_Y + 0.03 + opening_m() * 0.5, 0.05)

func jaw_reach() -> float:
	return opening_m() * 0.5 + 0.02

func cycle_opening() -> void:
	opening_index = (opening_index + 1) % OPENINGS.size()
	_place_slide()
	Sfx.play_at(&"click", global_position, 0.5, 1.0)

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if not is_held():
		_btn_prev = false
		return
	var h := holders[0]
	var btn: bool = h.has_method("reverse_pressed") and h.reverse_pressed()
	if btn and not _btn_prev:
		cycle_opening()
	_btn_prev = btn
