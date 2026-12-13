class_name Drill
extends Node
## Timed triage drill: casualties lie in a row, the clock runs, then each one is scored on how
## they are doing when it stops. Uses only the public Patient API, so it measures what treatment
## actually did (bleeding controlled, breathing, consciousness), not a checklist.
## Fictional game content.

const PRESETS := ["blood_loss", "chest_trauma", "head_injury", "partial_forearm"]
const POINTS := {"Uninjured": 100, "Minor": 90, "Delayed": 60, "Immediate": 25, "Expectant": 0}
const DEFAULT_SECONDS := 360.0

static var active: Drill = null

var patients: Array = []
var initial: Array = []
var seconds_left := DEFAULT_SECONDS
var finished := false
var result: Dictionary = {}

static func start(xf: Transform3D, seconds: float = -1.0) -> Drill:
	if is_instance_valid(active):
		active.stop()
	var d := Drill.new()
	d.name = "Drill"
	d.seconds_left = seconds if seconds > 0.0 else float(Settings.g("drill_seconds", DEFAULT_SECONDS))
	Game.npcs_root.add_child(d)
	var i := 0
	for preset in PRESETS:
		var at := xf.translated_local(Vector3(-2.1 + i * 1.4, 0, 0))
		var n := MedScenario.spawn_patient(at, "lie", preset)
		if n != null:
			d.patients.append(n)
		i += 1
	MedScenario._prop("medical_bag", xf, Vector3(0, 0, 1.4))
	MedScenario._prop("supply_trolley", xf, Vector3(2.4, 0, 1.4))
	active = d
	Game.toast.emit("Triage drill started: %d casualties, %d s. Treat them before the clock runs out." % [d.patients.size(), int(d.seconds_left)])
	return d

func _ready() -> void:
	call_deferred("_snapshot")

func _snapshot() -> void:
	initial.clear()
	for n in patients:
		initial.append(_rank_of(n))

func _process(delta: float) -> void:
	if finished:
		return
	advance(Game.real_delta(delta) if Game.has_method("real_delta") else delta)

## Moves the clock on (tests call this directly).
func advance(dt: float) -> void:
	if finished:
		return
	seconds_left -= dt
	if seconds_left <= 0.0:
		stop()

## Ends the drill now and returns the result {alive, total, score, max, lines}.
func stop() -> Dictionary:
	if finished:
		return result
	finished = true
	result = evaluate()
	var text := "Drill finished: %d of %d alive, score %d / %d" % [result["alive"], result["total"], result["score"], result["max"]]
	Game.toast.emit(text)
	if active == self:
		active = null
	return result

static func _rank_of(n: Variant) -> String:
	if not is_instance_valid(n):
		return "Expectant"
	var p: Patient = (n as Npc).health.patient
	return p.triage()

## Scores every casualty on how they are now. Dead or in arrest = 0.
func evaluate() -> Dictionary:
	var score := 0
	var alive := 0
	var lines: Array = []
	for k in patients.size():
		var n: Variant = patients[k]
		var now := _rank_of(n)
		var dead := not is_instance_valid(n) or (n as Npc).state == Npc.S.DEAD or (n as Npc).health.patient.arrest
		var pts := 0 if dead else int(POINTS.get(now, 0))
		if not dead:
			alive += 1
		score += pts
		var was := str(initial[k]) if k < initial.size() else "?"
		lines.append("Casualty %d: %s -> %s (%d)" % [k + 1, was, "dead" if dead else now, pts])
	return {"alive": alive, "total": patients.size(), "score": score, "max": patients.size() * 100, "lines": lines}
