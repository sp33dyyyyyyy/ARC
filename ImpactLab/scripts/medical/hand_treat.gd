class_name HandTreat
extends RefCounted
## Treatments done with hand motion in VR, using the item in the item hand:
##  * Tourniquet: hold the tourniquet and wrap your hand around an arm or leg, about one full turn.
##  * Needle decompression: hold the needle kit and jab it into the chest. Where it lands decides the
##    result (see ChestSite): the right space on the affected side relieves the tension, a rib hurts,
##    the wrong side can puncture a healthy lung.
## The aim-and-trigger route still works for both; both end in the same MedActions.

const WRAP_RADIUS := 0.13       # metres from the limb axis
const WRAP_MIN := 0.025         # closer than this is inside the limb
const WRAP_TURN := TAU * 0.85   # how much of a full turn counts as wrapped
const JAB_SPEED := 0.9          # m/s along the needle
const NEEDLE_LEN := 0.185
const SURFACE := 0.105          # the chest surface in front of the body axis, per unit of height
const LIMBS := {                 # bone -> [region, length of the segment along the bone's own -Y per unit of height]
	"upper_arm_l": ["arm_l_u", 0.28], "lower_arm_l": ["arm_l_f", 0.27],
	"upper_arm_r": ["arm_r_u", 0.28], "lower_arm_r": ["arm_r_f", 0.27],
	"thigh_l": ["leg_l_u", 0.42], "shin_l": ["leg_l_l", 0.4],
	"thigh_r": ["leg_r_u", 0.42], "shin_r": ["leg_r_l", 0.4],
}

var p: PlayerController
var wrap := {}                  # hand -> {npc, bone, last, sweep, idle, axis_t, e1}
var last_result: Dictionary = {}
var count := 0
var _cool := 0.0

func _init(player: PlayerController) -> void:
	p = player

func update(rd: float) -> void:
	_cool = maxf(0.0, _cool - rd)
	if not p.vr or Vr.rig == null or Game.npcs_root == null or Game.holstered:
		wrap.clear()
		return
	var def := ItemDB.get_def(p.item)
	var action := str(def.get("med", "")) if str(def.get("kind", "")) == "medical" else ""
	var h: String = Vr.rig.item_hand
	if h == "" or not (action in ["tourniquet", "needle"]):
		wrap.clear()
		return
	if action == "needle":
		wrap.clear()
		_needle(h)
	else:
		_tourniquet(h, rd)

func tip(h: String) -> Vector3:
	var a := Vr.rig.aims[h] as Node3D
	return a.global_position - a.global_basis.z * NEEDLE_LEN

func _needle(h: String) -> void:
	if _cool > 0.0:
		return
	var a := Vr.rig.aims[h] as Node3D
	var fwd := -a.global_basis.z
	var speed := Vr.rig.hand_velocity(h).dot(fwd)
	if speed < JAB_SPEED:
		return
	var t := tip(h)
	for c in Game.npcs_root.get_children():
		var n := c as Npc
		if n == null or n.rig == null or n.kind == "dummy" or n.global_position.distance_to(t) > 2.5:
			continue
		var site := ChestSite.assess(n, t)
		if not bool(site["on_chest"]) or float(site["fwd"]) > SURFACE:
			continue                       # not on the chest, or the needle has not reached the skin yet
		_cool = 2.5
		last_result = MedActions.perform("needle", n.health.patient, "thorax", {"site": site["site"], "side": site["side"]})
		count += 1
		n.after_med_action(last_result)
		Game.show_reading(last_result)
		Sfx.play3d("inject", t, -4.0, 1.0, "Medical")
		Vr.rig.pulse(h, 0.7, 0.15)
		return

func _tourniquet(h: String, rd: float) -> void:
	var hp: Vector3 = Vr.rig.hand_pos(h)
	var best := {}
	var bd := WRAP_RADIUS
	for c in Game.npcs_root.get_children():
		var n := c as Npc
		if n == null or n.rig == null or n.kind == "dummy" or n.global_position.distance_to(hp) > 2.5 and n.body_position().distance_to(hp) > 2.5:
			continue
		var hs := maxf(n.rig.hs, 0.1)
		for b in LIMBS:
			if not n.rig.bones.has(b):
				continue
			var node: Node3D = n.rig.bones[b]
			var a: Vector3 = node.global_position
			var e: Vector3 = node.to_global(Vector3(0, -float(LIMBS[b][1]) * hs, 0))
			var ab := e - a
			var tt := clampf((hp - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			var d := hp.distance_to(a + ab * tt)
			if d < bd and d > WRAP_MIN:
				bd = d
				best = {"npc": n, "bone": b, "a": a, "ab": ab, "t": tt}
	if best.is_empty():
		for k in wrap.keys():
			var w: Dictionary = wrap[k]
			w["idle"] = float(w["idle"]) + rd
			if float(w["idle"]) > 1.2:
				wrap.erase(k)
		return
	var n2: Npc = best["npc"]
	var region: String = LIMBS[best["bone"]][0]
	var pat := n2.health.patient
	if pat.tourniquet.has(region):
		wrap.erase(h)
		return
	var axis: Vector3 = (best["ab"] as Vector3).normalized()
	var w2: Dictionary = wrap.get(h, {})
	if w2.is_empty() or w2["npc"] != n2 or w2["bone"] != best["bone"]:
		var e1 := axis.cross(Vector3.UP)
		if e1.length() < 0.2:
			e1 = axis.cross(Vector3.RIGHT)
		w2 = {"npc": n2, "bone": best["bone"], "last": NAN, "sweep": 0.0, "idle": 0.0, "t0": float(best["t"]), "e1": e1.normalized(), "mark": 0}
	w2["idle"] = 0.0
	var e1v: Vector3 = w2["e1"]
	var e2v := axis.cross(e1v)
	var r: Vector3 = hp - ((best["a"] as Vector3) + (best["ab"] as Vector3) * float(best["t"]))
	var ang := atan2(r.dot(e2v), r.dot(e1v))
	if not is_nan(float(w2["last"])):
		var dl := angle_difference(float(w2["last"]), ang)
		if absf(dl) < 1.2:
			w2["sweep"] = float(w2["sweep"]) + dl
		# staying roughly in one place along the limb: sliding along it resets the wrap
		if absf(float(best["t"]) - float(w2["t0"])) > 0.45:
			w2["sweep"] = 0.0
			w2["t0"] = float(best["t"])
	w2["last"] = ang
	wrap[h] = w2
	var quarter := int(absf(float(w2["sweep"])) / (TAU * 0.25))
	if quarter > int(w2["mark"]):
		w2["mark"] = quarter
		Vr.rig.pulse(h, 0.2, 0.04)
	if absf(float(w2["sweep"])) >= WRAP_TURN:
		wrap.erase(h)
		last_result = MedActions.perform("tourniquet", pat, region, {})
		count += 1
		n2.after_med_action(last_result)
		Game.show_reading(last_result)
		Sfx.play3d("velcro", hp, -4.0, 1.0, "Medical")
		Vr.rig.pulse(h, 0.6, 0.12)
