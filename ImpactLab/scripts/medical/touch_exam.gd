class_name TouchExam
extends RefCounted
## Hands-on examination in VR. Hold a diagnostic tool (stethoscope, pulse oximeter, thermometer,
## torch, ECG, reflex hammer) against a patient's body for about a second and it takes the
## reading for the region it touches. With an empty hand, hold two fingers on the neck or
## the wrist for about 1.2 s to feel a pulse. A short buzz marks the start and the finish.
## Uses the same MedActions as the aim-and-click route, so results are identical.

const TOOLS := ["stethoscope", "oximeter", "thermometer", "torch", "ecg", "neuro", "bp"]
const REACH := 0.2
const DWELL_TOOL := 0.9
const DWELL_PULSE := 1.2
const ANCHOR := {   # bone -> a point on the body part, in the bone's own frame, per unit of height scale
	"head": Vector3(0, 0.1, 0), "spine": Vector3(0, 0.3, 0), "pelvis": Vector3(0, 0, 0),
	"upper_arm_l": Vector3(0, -0.14, 0), "lower_arm_l": Vector3(0, -0.16, 0), "upper_arm_r": Vector3(0, -0.14, 0), "lower_arm_r": Vector3(0, -0.16, 0),
	"thigh_l": Vector3(0, -0.21, 0), "shin_l": Vector3(0, -0.2, 0), "thigh_r": Vector3(0, -0.21, 0), "shin_r": Vector3(0, -0.2, 0),
}

var p: PlayerController
var dwell := {}                 # hand -> {npc, region, action, t}
var last_result: Dictionary = {}
var count := 0
var _cool := {}                 # npc id -> seconds left

func _init(player: PlayerController) -> void:
	p = player

func update(rd: float) -> void:
	for k in _cool.keys():
		_cool[k] = float(_cool[k]) - rd
		if float(_cool[k]) <= 0.0:
			_cool.erase(k)
	if not p.vr or Vr.rig == null or Game.npcs_root == null:
		dwell.clear()
		return
	var item_def := ItemDB.get_def(p.item) if not Game.holstered else {}
	var tool_action := str(item_def.get("med", "")) if str(item_def.get("kind", "")) == "medical" else ""
	for h in ["left", "right"]:
		var hp: Vector3 = Vr.rig.hand_pos(h)
		var hit := nearest_part(hp)
		if hit.is_empty():
			dwell.erase(h)
			continue
		var npc: Npc = hit["npc"]
		var region: String = hit["region"]
		var action := ""
		var need := DWELL_TOOL
		if h == Vr.rig.item_hand and tool_action in TOOLS:
			action = tool_action
		elif region in ["neck", "arm_l_f", "arm_r_f"] and not (h == Vr.rig.item_hand and tool_action != ""):
			action = "pulse"
			need = DWELL_PULSE
		if action == "" or _cool.has(npc.get_instance_id()):
			dwell.erase(h)
			continue
		var d: Dictionary = dwell.get(h, {})
		if d.is_empty() or d["npc"] != npc or d["region"] != region or d["action"] != action:
			d = {"npc": npc, "region": region, "action": action, "t": 0.0}
			Vr.rig.pulse(h, 0.25, 0.04)
		d["t"] = float(d["t"]) + rd
		dwell[h] = d
		if float(d["t"]) >= need:
			dwell.erase(h)
			_cool[npc.get_instance_id()] = 3.0
			last_result = MedActions.perform(action, npc.health.patient, region, {"dt": 3.0})
			count += 1
			npc.after_med_action(last_result)
			Game.show_reading(last_result)
			Vr.rig.pulse(h, 0.6, 0.12)

## The NPC body part nearest to a world point, within reach: {npc, bone, region} or {}.
func nearest_part(point: Vector3) -> Dictionary:
	var best := {}
	var bd := REACH
	for c in Game.npcs_root.get_children():
		var n := c as Npc
		if n == null or n.rig == null or n.kind == "dummy":
			continue
		if n.global_position.distance_to(point) > 2.2 and n.body_position().distance_to(point) > 2.2:
			continue
		var hs := maxf(n.rig.hs, 0.1)
		for b in ANCHOR:
			if not n.rig.bones.has(b):
				continue
			var node: Node3D = n.rig.bones[b]
			var wp: Vector3 = node.to_global(ANCHOR[b] * hs)
			var d := wp.distance_to(point)
			if d < bd:
				bd = d
				var ly := node.to_local(point).y / hs
				best = {"npc": n, "bone": b, "region": AnatomyDB.region_of_bone(b, ly)}
	return best
