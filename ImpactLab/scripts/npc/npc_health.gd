class_name NpcHealth
extends RefCounted
## Location-based damage model: per-region health, bleeding wounds, blood volume,
## fractures, pain and consciousness. Fully fictional medical model for a sandbox.

const REGIONS := ["head", "torso", "arm_l", "arm_r", "leg_l", "leg_r"]
const REGION_NAMES := {"head": "head", "torso": "torso", "arm_l": "left arm", "arm_r": "right arm", "leg_l": "left leg", "leg_r": "right leg"}

var hp: Dictionary = {}
var fractured: Dictionary = {}
var wounds: Array = []      # [{"region": String, "rate": float}]
var blood := 100.0
var consciousness := 100.0
var pain := 0.0
var dead := false
var death_time := 0.0
var stabilised := 0.0
var invulnerable := false

func _init() -> void:
	for r in REGIONS:
		hp[r] = 100.0
		fractured[r] = false

func is_conscious() -> bool:
	return not dead and consciousness > 25.0

func can_stand() -> bool:
	if fractured["leg_l"] and fractured["leg_r"]:
		return false
	return blood > 28.0 and consciousness > 35.0

func is_limping() -> bool:
	return fractured["leg_l"] or fractured["leg_r"] or hp["leg_l"] < 35.0 or hp["leg_r"] < 35.0

func bleed_rate() -> float:
	if stabilised > 0.0:
		return 0.0
	var r := 0.0
	for w in wounds:
		r += float(w["rate"])
	return r

## Applies damage. kind: bullet, slash, blunt, impact. Returns what happened.
func apply(region: String, dmg: float, kind: String) -> Dictionary:
	var res := {"fracture": false, "knockout": false, "bleed": 0.0}
	if dead or invulnerable or dmg <= 0.0:
		return res
	if not hp.has(region):
		region = "torso"
	var mult := 1.0
	if region == "head":
		mult = 2.2 if kind == "bullet" else 1.3
	elif region == "torso":
		mult = 1.0
	else:
		mult = 0.8
	hp[region] = maxf(0.0, float(hp[region]) - dmg * mult)
	pain = minf(100.0, pain + dmg * 0.9)
	var bleed := 0.0
	match kind:
		"bullet": bleed = 0.55 + dmg * 0.012
		"slash": bleed = 0.35 + dmg * 0.03
		"blunt": bleed = 0.12 if dmg > 22.0 else 0.0
		"impact": bleed = 0.08 if dmg > 18.0 else 0.0
	if bleed > 0.0:
		wounds.append({"region": region, "rate": bleed})
		res["bleed"] = bleed
	# Fractures on limbs from heavy blunt force or falls
	if region.begins_with("arm") or region.begins_with("leg"):
		var chance := 0.0
		if kind == "blunt" or kind == "impact":
			chance = clampf((dmg - 14.0) / 28.0, 0.0, 0.9)
		elif kind == "bullet":
			chance = 0.18 if dmg > 25.0 else 0.0
		if not fractured[region] and randf() < chance:
			fractured[region] = true
			res["fracture"] = true
			pain = minf(100.0, pain + 30.0)
	# Consciousness
	if region == "head":
		if kind == "bullet":
			consciousness = 0.0
		elif kind == "blunt" or kind == "impact":
			consciousness -= dmg * 2.6
	elif region == "torso" and kind == "bullet":
		consciousness -= 12.0
	if pain > 95.0:
		consciousness -= 15.0
	consciousness = maxf(consciousness, 0.0)
	if consciousness <= 25.0:
		res["knockout"] = true
	_check_death()
	return res

func update(delta: float) -> void:
	if dead:
		return
	if stabilised > 0.0:
		stabilised -= delta
		blood = maxf(blood, 35.0)
	else:
		blood -= bleed_rate() * delta
		# Small wounds slowly clot
		for w in wounds:
			if float(w["rate"]) < 0.4:
				w["rate"] = maxf(0.0, float(w["rate"]) - 0.004 * delta)
		wounds = wounds.filter(func(w): return float(w["rate"]) > 0.005)
	pain = maxf(0.0, pain - 2.5 * delta)
	if blood < 40.0:
		consciousness = minf(consciousness, lerpf(0.0, 60.0, (blood - 15.0) / 25.0))
	var can_recover := blood > 42.0 and float(hp["head"]) > 20.0 and pain < 90.0
	if can_recover:
		consciousness = minf(100.0, consciousness + 3.5 * delta)
	_check_death()

func _check_death() -> void:
	if dead:
		return
	if blood <= 0.0 or float(hp["head"]) <= 0.0 or float(hp["torso"]) <= 0.0:
		dead = true
		consciousness = 0.0
		death_time = Time.get_ticks_msec() / 1000.0

func can_revive() -> bool:
	return dead and (Time.get_ticks_msec() / 1000.0 - death_time) < 90.0

# ------------------------------------------------------------------ treatment

func bandage() -> bool:
	if wounds.is_empty():
		return false
	var best := 0
	for i in wounds.size():
		if float(wounds[i]["rate"]) > float(wounds[best]["rate"]):
			best = i
	wounds.remove_at(best)
	pain = maxf(0.0, pain - 8.0)
	return true

func stabilise() -> void:
	wounds.clear()
	stabilised = 60.0
	blood = minf(100.0, blood + 10.0)
	consciousness = maxf(consciousness, 30.0)

func heal(amount: float) -> void:
	for r in REGIONS:
		hp[r] = minf(100.0, float(hp[r]) + amount)
	pain = maxf(0.0, pain - 40.0)
	blood = minf(100.0, blood + 8.0)

func wake() -> void:
	if not dead:
		consciousness = 100.0
		pain = maxf(0.0, pain - 30.0)
		blood = maxf(blood, 45.0)

func revive() -> bool:
	if not can_revive():
		return false
	dead = false
	blood = maxf(blood, 50.0)
	for r in REGIONS:
		hp[r] = maxf(float(hp[r]), 30.0)
	wounds.clear()
	consciousness = 30.0
	pain = 50.0
	return true

func full_treat() -> void:
	if dead:
		return
	for r in REGIONS:
		hp[r] = 100.0
		fractured[r] = false
	wounds.clear()
	blood = 100.0
	pain = 0.0
	consciousness = maxf(consciousness, 60.0)

# ------------------------------------------------------------------ info / save

func condition_lines() -> Array:
	var out: Array = []
	if dead:
		out.append("Not responding")
		return out
	if not is_conscious():
		out.append("Unconscious")
	if bleed_rate() > 0.0:
		out.append("Bleeding (%s)" % ("heavy" if bleed_rate() > 1.2 else "light"))
	if stabilised > 0.0:
		out.append("Stabilised")
	for r in REGIONS:
		if fractured[r]:
			out.append("Fractured " + REGION_NAMES[r])
	if blood < 60.0:
		out.append("Blood loss %d%%" % int(100.0 - blood))
	if pain > 50.0:
		out.append("In pain")
	if out.is_empty():
		out.append("Stable")
	return out

func serialize() -> Dictionary:
	return {"hp": hp.duplicate(), "fr": fractured.duplicate(), "wounds": wounds.duplicate(true), "blood": blood,
		"con": consciousness, "pain": pain, "dead": dead}

func deserialize(d: Dictionary) -> void:
	var h: Dictionary = d.get("hp", {})
	for r in REGIONS:
		hp[r] = float(h.get(r, 100.0))
	var f: Dictionary = d.get("fr", {})
	for r in REGIONS:
		fractured[r] = bool(f.get(r, false))
	wounds = d.get("wounds", [])
	blood = float(d.get("blood", 100.0))
	consciousness = float(d.get("con", 100.0))
	pain = float(d.get("pain", 0.0))
	dead = bool(d.get("dead", false))
	if dead:
		death_time = Time.get_ticks_msec() / 1000.0 - 1000.0
