class_name ScaffoldSection
extends Grabbable
## Scaffold tower section: 1.2 x 0.7 x 2.0 m steel frame with four posts, ladder rungs on both ends and
## deck ledgers every 0.5 m. Stands on its own, climbs like a ladder, stacks (sections snap and lock onto each
## other when let go close by) and takes decks (they lock onto the ledgers). Pick one up to pull it free.

const WIDTH := 1.2
const DEPTH := 0.7
const HEIGHT := 2.0
const LEDGER_LEVELS := [0.5, 1.0, 1.5, 2.0]
const POST := 0.048

func _init() -> void:
	super._init()
	mass = 32.0
	impact_kind = &"metal"
	climbable = true
	walkable = true
	snap_kind = "section"
	smooth_hold = true
	linear_damp = 0.08
	angular_damp = 0.8
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	physics_material_override = pm
	add_to_group("scaffold_sections")
	var hx := WIDTH * 0.5 - POST * 0.5
	var hz := DEPTH * 0.5 - POST * 0.5
	var boxes: Array = []
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			boxes.append([Transform3D(Basis.IDENTITY, Vector3(sx * hx, HEIGHT * 0.5, sz * hz)), Vector3(POST, HEIGHT, POST)])
			boxes.append([Transform3D(Basis.IDENTITY, Vector3(sx * hx, 0.006, sz * hz)), Vector3(0.12, 0.012, 0.12)])   # base plates
	for sx in [-1, 1]:
		for k in range(1, 7):
			boxes.append([Transform3D(Basis.IDENTITY, Vector3(sx * hx, k * 0.3, 0)), Vector3(0.03, 0.03, DEPTH - POST)])   # rungs
	for sz in [-1, 1]:
		for lv in LEDGER_LEVELS:
			boxes.append([Transform3D(Basis.IDENTITY, Vector3(0, lv - 0.02, sz * hz)), Vector3(WIDTH - POST, 0.04, 0.04)])   # ledgers
		var run := WIDTH - POST
		var rise := 1.0
		var ang := atan2(rise, run)
		var len := sqrt(run * run + rise * rise)
		boxes.append([Transform3D(Basis(Vector3(0, 0, 1), ang), Vector3(0, 0.5, sz * hz)), Vector3(len, 0.03, 0.03)])     # cross braces
		boxes.append([Transform3D(Basis(Vector3(0, 0, 1), -ang), Vector3(0, 1.5, sz * hz)), Vector3(len, 0.03, 0.03)])
	ToolModels.merged_boxes(self, boxes, ToolModels.material(Color(0.72, 0.74, 0.77), 0.55, 0.5))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			ToolModels.collider_box(self, Vector3(POST, HEIGHT, POST), Vector3(sx * hx, HEIGHT * 0.5, sz * hz))
	for sx in [-1, 1]:
		ToolModels.collider_box(self, Vector3(0.05, HEIGHT, DEPTH - POST), Vector3(sx * hx, HEIGHT * 0.5, 0))   # solid ends: a hand can grab anywhere
	for sz in [-1, 1]:
		for lv in LEDGER_LEVELS:
			ToolModels.collider_box(self, Vector3(WIDTH - POST, 0.05, 0.05), Vector3(0, lv - 0.02, sz * hz))

## Where a deck sits when locked at ledger `lv` (section space).
static func deck_seat(lv: float) -> Vector3:
	return Vector3(0, lv + 0.04, 0)
