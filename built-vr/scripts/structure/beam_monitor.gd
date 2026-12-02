class_name BeamMonitor
extends Node
## Looks at the long pieces in the world a few at a time: bends the ones resting on supports, squashes insulation
## under load, and snaps anything loaded past its strength.

signal snapped(piece_position: Vector3)

const STEP := 0.25
const PER_STEP := 10

var per_step := PER_STEP
var _accum := 0.0
var _cursor := 0
var snaps := 0

func _ready() -> void:
	add_to_group("beam_monitor")

func _physics_process(dt: float) -> void:
	_accum += dt
	if _accum >= STEP:
		_accum = 0.0
		step()

## One pass over up to PER_STEP pieces (round-robin).
func step() -> void:
	var pieces := get_tree().get_nodes_in_group("cuttable")
	if pieces.is_empty():
		return
	var n := mini(per_step, pieces.size())
	for k in n:
		_cursor = (_cursor + 1) % pieces.size()
		var g := pieces[_cursor] as Grabbable
		if g == null or not is_instance_valid(g) or not g.is_inside_tree():
			continue
		check(g)

## Bends, squashes or snaps one piece. Returns true if it snapped.
func check(g: Grabbable) -> bool:
	var material_id := String(g.get_meta("material_id", ""))
	if material_id in Beams.SOFT:
		var s := Beams.squash_strain(g)
		if absf(s - float(g.get_meta("squash", 0.0))) > 0.005:
			Beams.apply_squash(g, s)
		return false
	var info := Beams.analyze(g)
	if not bool(g.get_meta("flex_active", false)):       # a board that is flexing in the hand draws its own bend
		Beams.apply_sag(g, info)
	if info["bends"] and float(info["ratio"]) >= 1.0 and g.mass > 0.5:
		var made := Beams.snap_piece(g, info)
		if made.size() > 0:
			snaps += 1
			FlightLog.log("beam snapped: %s, stress %.1f MPa, span %.2f m" % [material_id, float(info["stress_mpa"]), float(info["span"])])
			var at: Vector3 = info["mid"]
			Sfx.play_at(&"crack", at, 1.0, randf_range(0.85, 1.0))        # the board going
			Sfx.play_at(&"creak", at, 0.7, 0.75)
			if Safety.instance != null:
				Safety.instance.say("Crack! That span was too much for the %s" % String(MaterialDB.get_material(material_id).get("name", "wood")))
			snapped.emit(at)
			return true
	return false
