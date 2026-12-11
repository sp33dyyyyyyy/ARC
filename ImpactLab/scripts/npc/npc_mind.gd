class_name NpcMind
extends RefCounted
## Emotional and behavioural state of an NPC, as smoothly changing 0..100 values:
## calmness, awareness, surprise, fear, panic, confusion, fatigue, distress, recovery and
## reassurance. The NPC's decision code reads these to choose between seeking help,
## moving away from danger, sitting to rest, talking to others and getting back up.
## Values glide toward their targets so behaviour never flips abruptly.

const KEYS := ["calm", "awareness", "surprise", "fear", "panic", "confusion", "fatigue", "distress", "recovery", "reassurance"]
const LABELS := {"calm": "Calm", "awareness": "Awareness", "surprise": "Surprise", "fear": "Fear", "panic": "Panic", "confusion": "Confusion",
	"fatigue": "Fatigue", "distress": "Distress", "recovery": "Recovery", "reassurance": "Reassurance"}

var v := {"calm": 80.0, "awareness": 90.0, "surprise": 0.0, "fear": 0.0, "panic": 0.0, "confusion": 0.0, "fatigue": 0.0,
	"distress": 0.0, "recovery": 0.0, "reassurance": 0.0}
var _was_injured := false

func get_v(k: String) -> float:
	return float(v.get(k, 0.0))

## Instant stimulus (a shot, a shout, a crash).
func startle(amount: float) -> void:
	v["surprise"] = clampf(float(v["surprise"]) + amount, 0.0, 100.0)

func reassure(amount: float) -> void:
	v["reassurance"] = clampf(float(v["reassurance"]) + amount, 0.0, 100.0)

## Advance toward the targets given by the NPC's fear and its patient state.
func update(dt: float, fear: float, p: Patient, treated: bool) -> void:
	var sev := p.severity()
	var pain := clampf(p.pain, 0.0, 100.0)
	var conscious := p.is_conscious()
	var injured := sev > 0.08 or p.total_bleed_rate() > 0.0
	if injured:
		_was_injured = true
	var t := {}
	t["fear"] = fear
	v["reassurance"] = maxf(0.0, float(v["reassurance"]) - 3.0 * dt)
	var scare := maxf(fear, float(v["surprise"]) * 0.6)
	t["panic"] = clampf((scare - 55.0) * 2.2 + pain * 0.25 + (1.0 - p.volume_fraction()) * 80.0, 0.0, 100.0) * (1.0 - float(v["reassurance"]) * 0.006)
	t["distress"] = clampf(pain * 0.8 + sev * 55.0 + float(v["panic"]) * 0.3, 0.0, 100.0)
	t["confusion"] = clampf(p.concussion * 100.0 + maxf(0.0, 70.0 - p.consciousness) * 0.9, 0.0, 100.0) if conscious else 100.0
	t["awareness"] = clampf(p.consciousness - float(v["confusion"]) * 0.3, 0.0, 100.0)
	var fat := 0.0
	for r in ["leg_l_u", "leg_l_l", "leg_r_u", "leg_r_l"]:
		fat += float(p.fatigue.get(r, 0.0))
	t["fatigue"] = clampf(fat * 25.0 + (100.0 - p.spo2) * 4.0 + p.stress * 20.0, 0.0, 100.0)
	t["calm"] = clampf(100.0 - maxf(maxf(float(v["fear"]), float(v["panic"])), float(v["distress"]) * 0.8) + float(v["reassurance"]) * 0.4, 0.0, 100.0)
	if _was_injured:
		t["recovery"] = clampf((1.0 - sev) * 100.0 * (1.0 if (treated or sev < 0.15) else 0.45), 0.0, 100.0)
	else:
		t["recovery"] = 0.0
	# surprise decays on its own
	v["surprise"] = move_toward(float(v["surprise"]), 0.0, 35.0 * dt)
	var rates := {"fear": 60.0, "panic": 35.0, "distress": 25.0, "confusion": 12.0, "awareness": 40.0,
		"fatigue": 6.0, "calm": 15.0, "recovery": 4.0}
	for k in t:
		v[k] = move_toward(float(v[k]), float(t[k]), float(rates.get(k, 20.0)) * dt)

func serialize() -> Dictionary:
	return {"v": v.duplicate(), "inj": _was_injured}

func deserialize(d: Dictionary) -> void:
	var src: Dictionary = d.get("v", {})
	for k in KEYS:
		if src.has(k):
			v[k] = float(src[k])
	_was_injured = bool(d.get("inj", false))
