class_name GunAttachments
extends RefCounted
## Gun attachments: suppressor, extended magazine, laser sight and red dot. Each gun lists
## which ones it accepts; the player cycles loadouts with the Attachment key (T). The effects
## are game values, not ballistics: a suppressor muffles the shot and the noise NPCs hear
## and trims damage slightly, an extended magazine holds half as many rounds again and takes
## a little longer to reload, a laser tightens hip fire, a red dot tightens aimed fire.

const NAMES := {"suppressor": "Suppressor", "ext_mag": "Extended magazine", "laser": "Laser sight", "red_dot": "Red dot sight"}

## Cycle order. Entries a gun cannot take are dropped, and duplicates are skipped.
const LOADOUTS := [[], ["suppressor"], ["red_dot"], ["laser"], ["ext_mag"], ["suppressor", "red_dot", "laser", "ext_mag"]]

const ALLOWED := {
	"pistol": ["suppressor", "ext_mag", "laser", "red_dot"],
	"revolver": ["laser", "red_dot"],
	"smg": ["suppressor", "ext_mag", "laser", "red_dot"],
	"rifle": ["suppressor", "ext_mag", "laser", "red_dot"],
	"shotgun": ["ext_mag", "laser", "red_dot"],
	"sniper": ["suppressor", "ext_mag", "laser"],
	"lever_rifle": ["laser", "red_dot"],
}

const SUPPRESSED_DAMAGE := 0.92
const SUPPRESSED_NOISE := 0.27      # share of the unsuppressed gunshot radius
const EXT_MAG_BONUS := 0.5
const EXT_MAG_RELOAD := 1.12
const LASER_HIP_SPREAD := 0.78
const RED_DOT_ADS_SPREAD := 0.7

static func allowed(gun: String) -> Array:
	return ALLOWED.get(gun, [])

static func can_use(gun: String, att: String) -> bool:
	return att in allowed(gun)

## The loadout after `current` in the cycle for this gun (always a list the gun accepts).
static func next_loadout(gun: String, current: Array) -> Array:
	var ok := allowed(gun)
	if ok.is_empty():
		return []
	var seen: Array = []
	var cleaned: Array = []
	for l in LOADOUTS:
		var f: Array = []
		for a in l:
			if a in ok:
				f.append(a)
		if f not in seen:
			seen.append(f)
			cleaned.append(f)
	var cur: Array = []
	for a in current:
		if a in ok:
			cur.append(a)
	cur.sort()
	var idx := -1
	for i in cleaned.size():
		var c: Array = (cleaned[i] as Array).duplicate()
		c.sort()
		if c == cur:
			idx = i
			break
	return cleaned[(idx + 1) % cleaned.size()]

static func label(loadout: Array) -> String:
	if loadout.is_empty():
		return "no attachments"
	var out: Array = []
	for a in loadout:
		out.append(str(NAMES.get(a, a)).to_lower())
	return ", ".join(out)

static func extra_rounds(base_mag: int) -> int:
	return maxi(1, roundi(float(base_mag) * EXT_MAG_BONUS))

# ------------------------------------------------------------------ visuals

static func _mk(parent: Node3D, name: String) -> Node3D:
	var n := Node3D.new()
	n.name = name
	parent.add_child(n)
	return n

## Replaces the attachment models on a gun node. They are plain children named att_*, so the
## muzzle marker and every other child of the gun stay as they were.
static func apply_visuals(gun_node: Node3D, loadout: Array) -> void:
	if gun_node == null:
		return
	var mag0 := gun_node.get_node_or_null("mag") as Node3D
	for host in [gun_node, mag0]:
		if host == null:
			continue
		for c in (host as Node3D).get_children():
			if str(c.name).begins_with("att_"):
				host.remove_child(c)
				c.queue_free()
	var mz := gun_node.get_node_or_null("muzzle") as Node3D
	var mp: Vector3 = mz.position if mz else Vector3(0, 0.04, -0.2)
	var dark := Mats.m("gunmetal")
	for a in loadout:
		match a:
			"suppressor":
				var s := _mk(gun_node, "att_suppressor")
				var len := 0.17
				MeshKit.add(s, MeshKit.cyl(0.0175, 0.0175, len, 16), dark, Vector3(mp.x, mp.y, mp.z - len * 0.5 + 0.012), Vector3(90, 0, 0))
				MeshKit.add(s, MeshKit.cyl(0.0185, 0.0185, 0.012, 16), Mats.m("steel"), Vector3(mp.x, mp.y, mp.z + 0.004), Vector3(90, 0, 0))
				MeshKit.add(s, MeshKit.cyl(0.0185, 0.0185, 0.008, 16), Mats.m("steel"), Vector3(mp.x, mp.y, mp.z - len + 0.016), Vector3(90, 0, 0))
			"laser":
				var l := _mk(gun_node, "att_laser")
				var lp := Vector3(mp.x, mp.y - 0.03, mp.z + 0.05)
				MeshKit.add(l, MeshKit.box(Vector3(0.022, 0.026, 0.05)), dark, lp)
				MeshKit.add(l, MeshKit.box(Vector3(0.008, 0.008, 0.004)), Mats.emissive(Color(1.0, 0.1, 0.1), 3.0), lp + Vector3(0, 0.0, -0.027))
			"red_dot":
				var r := _mk(gun_node, "att_red_dot")
				var rp := Vector3(mp.x, mp.y + 0.022, mp.z * 0.5)
				MeshKit.add(r, MeshKit.box(Vector3(0.028, 0.008, 0.05)), dark, rp)
				MeshKit.add(r, MeshKit.box(Vector3(0.004, 0.03, 0.044)), dark, rp + Vector3(-0.012, 0.018, 0))
				MeshKit.add(r, MeshKit.box(Vector3(0.004, 0.03, 0.044)), dark, rp + Vector3(0.012, 0.018, 0))
				MeshKit.add(r, MeshKit.box(Vector3(0.028, 0.006, 0.05)), dark, rp + Vector3(0, 0.036, 0))
				MeshKit.add(r, MeshKit.box(Vector3(0.003, 0.003, 0.002)), Mats.emissive(Color(1.0, 0.1, 0.1), 4.0), rp + Vector3(0, 0.018, -0.02))
			"ext_mag":
				var m := _mk(gun_node, "att_ext_mag")
				var mag := gun_node.get_node_or_null("mag") as Node3D
				var host: Node3D = mag if mag else m
				var pos := Vector3(0, -0.075, 0) if mag else Vector3(0, -0.12, mp.z * 0.2)
				var ext := _mk(host, "att_ext_mag")
				MeshKit.add(ext, MeshKit.box(Vector3(0.026, 0.05, 0.034)), Mats.m("polymer"), pos)
				MeshKit.add(ext, MeshKit.box(Vector3(0.03, 0.008, 0.038)), dark, pos + Vector3(0, -0.028, 0))
				if mag:
					m.queue_free()
