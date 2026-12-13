class_name CprController
extends RefCounted
## Hands-on CPR. Two ways to give compressions:
##  - VR: pump with your hands over a patient's chest. A stroke down and back up is one
##    compression, its depth is how far the hand travelled (centimetres), and the controller
##    buzzes on every one. No item is needed.
##  - Flat: hold "Chest compressions" and click, one click per compression. Clicking faster
##    than about 140 a minute gives shallower presses.
## Both feed Patient.compress(), which scores rate and depth. A metronome ticks at 110 a minute
## beside a patient in arrest (setting "cpr_metronome").

const BPM := 110.0
const REACH := 0.38          # horizontal distance of the hand from the chest, metres
const MIN_STROKE := 0.02     # metres of travel that count as a press
const MAX_STROKE := 0.14     # larger moves are just waving a hand about
const FLAT_DEPTH := 5.5

var p: PlayerController
var npc: Npc = null          # the patient being worked on
var clock_override := -1.0   # tests give a fake clock; < 0 means real time
var count := 0               # compressions given this session
var last_result: Dictionary = {}
var _tick := 0.0
var _last_click := -10.0
var _toast_n := 0
var _stroke: Dictionary = {}  # per-hand state machine
var _lock := 0.0              # two hands on one chest count as one press

func _init(player: PlayerController) -> void:
	p = player

func now() -> float:
	return clock_override if clock_override >= 0.0 else Time.get_ticks_msec() / 1000.0

## The nearest patient in cardiac arrest within reach of the player, or null.
func find_patient(max_dist: float = 1.8) -> Npc:
	var best: Npc = null
	var bd := max_dist
	if Game.npcs_root == null:
		return null
	for c in Game.npcs_root.get_children():
		var n := c as Npc
		if n == null or n.health == null or n.health.patient == null:
			continue
		if not n.health.patient.arrest:
			continue
		var d := n.global_position.distance_to(p.global_position)
		if d < bd:
			bd = d
			best = n
	return best

## World position of the patient's chest.
func chest_of(n: Npc) -> Vector3:
	if n.rig != null and n.rig.bones.has("spine"):
		return (n.rig.bones["spine"] as Node3D).global_position
	return n.global_position + Vector3(0, 0.9, 0)

# ------------------------------------------------------------------ flat play

## One click of "Chest compressions". Returns the MedActions result.
func click(target: Npc) -> Dictionary:
	var t := now()
	var dt := t - _last_click
	_last_click = t
	var depth := FLAT_DEPTH
	if dt < 0.43:
		depth = FLAT_DEPTH * clampf(dt / 0.43, 0.45, 1.0)
	return give(target, depth)

## One compression of the given depth (cm) on a patient.
func give(target: Npc, depth_cm: float, hand: String = "") -> Dictionary:
	var pat := target.health.patient
	var res := MedActions.cprpump(pat, depth_cm, now())
	npc = target
	last_result = res
	if not bool(res.get("ok", false)):
		if res.get("msg", "") != "Too shallow to count.":
			Game.say(str(res.get("msg", "")))
		return res
	count += 1
	_toast_n += 1
	Sfx.play3d("cpr_thump", chest_of(target), -3.0, 1.0, "Medical")
	if hand != "" and Vr.rig != null:
		Vr.rig.pulse(hand, 0.55, 0.06)
	if _toast_n >= 5 or int(res.get("count", 0)) == 1:
		_toast_n = 0
		var lines: Array = res["lines"]
		Game.say("CPR  " + "  |  ".join(PackedStringArray(lines)))
	if pat.comp_since_breath == 30:
		Game.say("30 compressions: give 2 rescue breaths (pocket mask)")
	if not pat.arrest and pat.hr > 0.0:
		Game.say("Pulse back!")
	return res

# ------------------------------------------------------------------ VR pumping

func update(rd: float) -> void:
	var target := find_patient(1.8) if (p.vr or _holding_cpr()) else null
	if target == null:
		_stroke.clear()
		return
	npc = target
	if bool(Settings.g("cpr_metronome", true)):
		_tick -= rd
		if _tick <= 0.0:
			_tick = 60.0 / BPM
			Sfx.play3d("ui_click", chest_of(target), -9.0, 0.75, "Medical")
	if p.vr and Vr.rig != null:
		_vr_pump(target, rd)

func _holding_cpr() -> bool:
	var def := ItemDB.get_def(p.item)
	return str(def.get("med", "")) == "cprpump"

func _vr_pump(target: Npc, rd: float) -> void:
	var chest := chest_of(target)
	_lock = maxf(0.0, _lock - rd)
	for h in ["left", "right"]:
		var hp: Vector3 = Vr.rig.hand_pos(h)
		var rel := hp - chest
		var flat := Vector2(rel.x, rel.z).length()
		var st: Dictionary = _stroke.get(h, {})
		if flat > REACH or rel.y < -0.15 or rel.y > 0.55:
			_stroke.erase(h)
			continue
		if st.is_empty():
			st = {"peak": hp.y, "trough": hp.y, "down": false}
		if not bool(st["down"]):
			if hp.y > float(st["peak"]):
				st["peak"] = hp.y
			elif hp.y < float(st["peak"]) - MIN_STROKE * 0.5:
				st["down"] = true
				st["trough"] = hp.y
		else:
			if hp.y < float(st["trough"]):
				st["trough"] = hp.y
			elif hp.y > float(st["trough"]) + 0.012:
				var stroke := float(st["peak"]) - float(st["trough"])
				st["down"] = false
				st["peak"] = hp.y
				if stroke >= MIN_STROKE and stroke <= MAX_STROKE and _lock <= 0.0:
					_lock = 0.25
					give(target, stroke * 100.0, h)
		_stroke[h] = st
