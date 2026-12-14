class_name CprRun
extends Node
## A scored CPR run on a resuscitation mannequin. The clock starts at your first compression and
## runs 120 s (setting `cpr_run_seconds`), or ends when the heart restarts. Scored from what was
## actually logged by Patient.compress / rescue_breath, not a checklist:
##   rate    share of compressions at 100 to 120 a minute (95 to 125 allowed)
##   depth   share of compressions 4.8 to 6.3 cm deep
##   hands   share of the run with hands on the chest (gaps over 1 s count as hands off)
##   breaths two breaths per 30 compressions
## The weights (35 / 30 / 20 / 15) are mine, not a guideline. Fictional game content.

static var active: CprRun = null

var patient: Patient
var seconds := 120.0
var elapsed := 0.0
var started := false
var finished := false
var result: Dictionary = {}

static func start(xf: Transform3D, secs: float = -1.0) -> CprRun:
	if is_instance_valid(active):
		active.stop()
	var r := CprRun.new()
	r.name = "CprRun"
	r.seconds = secs if secs > 0.0 else float(Settings.g("cpr_run_seconds", 120.0))
	Game.npcs_root.add_child(r)
	var n := MedScenario.spawn_patient(xf, "lie", "arrest", "mannequin")
	if n != null:
		r.patient = n.health.patient
	MedScenario._prop("medical_bag", xf, Vector3(1.0, 0, 0.3))
	active = r
	Game.say("CPR run: start compressions. Two minutes, 30 compressions to 2 breaths (pocket mask or bag-valve mask).")
	return r

func _process(delta: float) -> void:
	advance(Game.real_delta(delta) if Game.has_method("real_delta") else delta)

## Moves the clock on (tests call this directly).
func advance(dt: float) -> void:
	if finished or patient == null:
		return
	if not started:
		if patient.comp_count > 0:
			started = true
		else:
			return
	elapsed += dt
	if elapsed >= seconds or not patient.arrest:
		stop()

func stop() -> Dictionary:
	if finished:
		return result
	finished = true
	result = evaluate(patient)
	if patient != null and not patient.arrest:
		result["restarted"] = true
		result["lines"].append("The heart restarted.")
	Game.show_reading({"ok": true, "title": "CPR run: %d / 100 (%s)" % [int(result["score"]), result["grade"]], "lines": result["lines"], "log": false})
	Game.say("CPR run finished: %d / 100 (%s)" % [int(result["score"]), result["grade"]])
	if active == self:
		active = null
	return result

## Scores the compressions and breaths logged on a patient.
static func evaluate(p: Patient) -> Dictionary:
	var log: Array = p.comp_log if p != null else []
	var n := log.size()
	if n < 5:
		return {"score": 0.0, "grade": "not enough compressions", "lines": ["Fewer than 5 compressions: nothing to score."], "rate": 0.0, "depth": 0.0, "hands": 0.0, "breaths": 0.0}
	var ok_rate := 0
	var counted := 0
	var off := 0.0
	for i in range(1, n):
		var dt := float(log[i][0]) - float(log[i - 1][0])
		if dt > 1.0:
			off += dt - 0.55
		if dt > 2.0:
			continue
		counted += 1
		var rate := 60.0 / maxf(dt, 0.05)
		if rate >= 95.0 and rate <= 125.0:
			ok_rate += 1
	var ok_depth := 0
	for e in log:
		var d := float(e[1])
		if d >= 4.8 and d <= 6.3:
			ok_depth += 1
	var total := maxf(float(log[n - 1][0]) - float(log[0][0]), 1.0)
	var rate_pct := float(ok_rate) / maxf(float(counted), 1.0)
	var depth_pct := float(ok_depth) / float(n)
	var hands_pct := clampf(1.0 - off / total, 0.0, 1.0)
	var expected := int(n / 30) * 2
	var breath_pct := 1.0 if expected == 0 else clampf(float(p.breath_count) / float(expected), 0.0, 1.0)
	var score := 100.0 * (0.35 * rate_pct + 0.30 * depth_pct + 0.20 * hands_pct + 0.15 * breath_pct)
	var grade := "excellent" if score >= 85.0 else ("good" if score >= 70.0 else ("fair" if score >= 50.0 else "needs work"))
	var lines: Array = [
		"%d compressions in %d s" % [n, int(total)],
		"Rate in range: %d %%" % int(rate_pct * 100.0),
		"Depth in range (4.8 to 6.3 cm): %d %%" % int(depth_pct * 100.0),
		"Hands on chest: %d %%" % int(hands_pct * 100.0),
		"Breaths: %d of %d expected" % [p.breath_count, expected],
	]
	return {"score": score, "grade": grade, "lines": lines, "rate": rate_pct, "depth": depth_pct, "hands": hands_pct, "breaths": breath_pct}
