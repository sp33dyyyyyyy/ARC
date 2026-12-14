class_name ChestSite
extends RefCounted
## Where on a patient's chest a point is, for needle decompression. Two sites work:
## the 2nd intercostal space on the mid-clavicular line (just below the collarbone, in line with
## the nipple) and the 5th intercostal space on the anterior axillary line (the side of the chest,
## level with the nipple). The frame comes from the rig's bones (shoulders, head, pelvis), so it
## follows the pose: standing, lying on the back or on the side.
## `side` is the patient's own left or right ("l" / "r").

const TOL := 0.045             # metres of tolerance around a site, at average height
const SITES := {
	# lateral from the midline, down from the shoulder line, forward from the body axis (x height scale)
	"2ics": Vector3(0.095, 0.10, 0.085),
	"5ics": Vector3(0.17, 0.27, 0.03),
}

## Frame of the torso in world space: {ok, mid, left, up, front, hs}.
static func frame(n: Npc) -> Dictionary:
	if n == null or n.rig == null:
		return {"ok": false}
	var b: Dictionary = n.rig.bones
	for k in ["upper_arm_l", "upper_arm_r", "head", "pelvis"]:
		if not b.has(k):
			return {"ok": false}
	var al: Vector3 = (b["upper_arm_l"] as Node3D).global_position
	var ar: Vector3 = (b["upper_arm_r"] as Node3D).global_position
	var left := (al - ar).normalized()
	var mid := (al + ar) * 0.5
	var up: Vector3 = (((b["head"] as Node3D).global_position) - ((b["pelvis"] as Node3D).global_position)).normalized()
	left = (left - up * left.dot(up)).normalized()
	var front := left.cross(up).normalized()
	return {"ok": true, "mid": mid, "left": left, "up": up, "front": front, "hs": maxf(n.rig.hs, 0.1)}

static func site_point(f: Dictionary, site: String, side: String) -> Vector3:
	var o: Vector3 = SITES[site]
	var s := 1.0 if side == "l" else -1.0
	var hs: float = f["hs"]
	return (f["mid"] as Vector3) + (f["left"] as Vector3) * (s * o.x * hs) - (f["up"] as Vector3) * (o.y * hs) + (f["front"] as Vector3) * (o.z * hs)

## {ok, side, site, dist, on_chest, fwd}. `site` is "2ics", "5ics" or "miss"; `dist` is how far the
## point is from the nearest valid site; `on_chest` is true when the point is on the chest at all; `fwd` is how far in front of the body
## axis it is, per unit of height (the chest surface is about 0.1).
static func assess(n: Npc, point: Vector3) -> Dictionary:
	var f := frame(n)
	if not bool(f["ok"]):
		return {"ok": false, "side": "", "site": "miss", "dist": 9.0, "on_chest": false}
	var hs: float = f["hs"]
	var rel: Vector3 = point - (f["mid"] as Vector3)
	var lat := rel.dot(f["left"] as Vector3)
	var down := -rel.dot(f["up"] as Vector3)
	var fwd := rel.dot(f["front"] as Vector3)
	var on_chest := absf(lat) < 0.24 * hs and down > -0.04 * hs and down < 0.4 * hs and absf(fwd) < 0.2 * hs
	var best := {"ok": true, "side": ("l" if lat >= 0.0 else "r"), "site": "miss", "dist": 9.0, "on_chest": on_chest, "fwd": fwd / hs}
	# distance is measured across the chest wall (side to side and up and down); depth is just
	# "how far in", which the caller checks with `fwd`
	for site in SITES:
		for side in ["l", "r"]:
			var o: Vector3 = SITES[site]
			var d := Vector2(lat - (1.0 if side == "l" else -1.0) * o.x * hs, down - o.y * hs).length()
			if d < float(best["dist"]):
				best["dist"] = d
				best["side"] = side
				best["site"] = site
	if float(best["dist"]) > TOL * hs:
		best["site"] = "miss"
	return best
