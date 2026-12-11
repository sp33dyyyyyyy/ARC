class_name MedProp
extends Prop
## A deployable medical device or piece of hospital furniture. Monitors draw the live vitals of
## the nearest patient, beds / stretchers / wheelchairs carry patients, and the other devices
## run their action on the nearest patient when the player uses them.

const SEATS := {
	# device: [local offset of the NPC origin (feet frame, y up from the item's base), posture]
	"bed": [Vector3(0, 0.62, 0.0), "lie"],
	"table": [Vector3(0, 0.98, 0.0), "lie"],
	"stretcher": [Vector3(0, 0.68, 0.0), "lie"],
	"couch": [Vector3(0, 0.62, -0.12), "sit_up"],
	"wheelchair": [Vector3(0, 0.1, 0.02), "sit_chair"],
	"chair": [Vector3(0, 0.0, 0.0), "sit_chair"],
}
const LINK_RANGE := 3.4

var device := ""
var occupant: Npc = null
var _trace := VitalsTrace.new()
var _screen: MeshInstance3D
var _tex: ImageTexture
var _labels: Dictionary = {}
var _linked: Npc = null
var _link_t := 0.0
var _disp_t := 0.0
var _beep_cd := 0.0
var _alarm_cd := 0.0
var _next_use_ms := 0
var _model: Node3D
var _drip: Node3D = null
var _noise_img: Image = null

func _build(id: String) -> void:
	var def := ItemDB.get_def(id)
	device = str(def.get("device", ""))
	if def.has("box"):
		_size = def["box"]
		_boxs(_size)
	elif def.has("cyl"):
		var cd: Array = def["cyl"]
		_size = Vector3(cd[0] * 2.0, cd[1], cd[0] * 2.0)
		var c := CylinderShape3D.new()
		c.radius = cd[0]
		c.height = cd[1]
		_shape(c)
	if device == "bed" or device == "stretcher" or device == "table" or device == "couch":
		# a flat surface shape on top lets small props rest on beds (the box above is the broad shape)
		pass
	if device == "anatomy":
		_model = AnatomyView.static_figure(str(def.get("view", "combined")), _size)
	else:
		_model = MedModels.build(device, _size, def)
	_model.name = "Visual"
	add_child(_model)
	set_meta("surface", surface)
	if SEATS.has(device) or def.has("seat"):
		add_to_group("med_seat")
	add_to_group("med_device")
	_screen = _model.find_child("screen", true, false) as MeshInstance3D
	if _screen:
		_setup_screen()
	# only the live displays need a per-frame update (the other ~130 devices never process)
	set_process(device == "monitor" or device == "ecg" or device == "defib" or device == "us_cart")

func _setup_screen() -> void:
	_tex = ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGB8))
	var m := _screen.material_override as StandardMaterial3D
	m.albedo_texture = _tex
	m.albedo_color = Color.WHITE
	var sz := (_screen.mesh as QuadMesh).size
	var defs := {"hr": [Vector2(0.28, 0.22), Color(0.3, 1.0, 0.4)], "spo2": [Vector2(0.28, 0.1), Color(0.4, 0.9, 1.0)],
		"bp": [Vector2(0.28, -0.03), Color.WHITE], "rr": [Vector2(0.28, -0.14), Color(1.0, 0.9, 0.3)]}
	if device == "monitor":
		for k in defs:
			var l := Label3D.new()
			l.font_size = 48
			l.pixel_size = 0.0011 * (sz.x / 0.44)
			l.modulate = defs[k][1]
			l.shaded = false
			l.double_sided = false
			l.no_depth_test = false
			l.visibility_range_end = 10.0
			l.text = "--"
			l.rotation_degrees = Vector3(0, 180, 0)
			l.position = _screen.position + Vector3(-float((defs[k][0] as Vector2).x) * sz.x * 0.0 + 0.0, 0, 0)
			_labels[k] = l
			_model.add_child(l)
			# placed over the right-hand side of the screen
			var o := defs[k][0] as Vector2
			l.position = _screen.position + Vector3(-o.x * (sz.x / 0.44) * 0.65, o.y * (sz.y / 0.3) * 0.5, -0.006)
	else:
		var l2 := Label3D.new()
		l2.font_size = 40
		l2.pixel_size = 0.0011
		l2.modulate = Color(0.3, 1.0, 0.4)
		l2.shaded = false
		l2.double_sided = false
		l2.text = ""
		l2.rotation_degrees = Vector3(0, 180, 0)
		l2.position = _screen.position + Vector3(0, sz.y * 0.36, -0.006)
		_labels["info"] = l2
		_model.add_child(l2)

# ------------------------------------------------------------------ patients

static func patients_near(pos: Vector3, radius: float) -> Array:
	var out: Array = []
	if Game.npcs_root == null:
		return out
	for n in Game.npcs_root.get_children():
		if not (n is Npc) or n.is_queued_for_deletion():
			continue
		var npc := n as Npc
		if npc.kind == "dummy":
			continue
		if npc.body_position().distance_to(pos + Vector3(0, 0.8, 0)) <= radius + 0.8:
			out.append(npc)
	out.sort_custom(func(a, b): return (a as Npc).body_position().distance_to(pos) < (b as Npc).body_position().distance_to(pos))
	return out

func nearest_patient() -> Npc:
	if is_instance_valid(occupant):
		return occupant
	var l := patients_near(global_position, LINK_RANGE)
	return l[0] if not l.is_empty() else null

# ------------------------------------------------------------------ seats

func mount_patient(npc: Npc) -> bool:
	var def := ItemDB.get_def(item_id)
	var key := device
	if not SEATS.has(key):
		return false
	if is_instance_valid(occupant) and occupant != npc:
		return false
	if npc.is_ragdoll():
		npc.settle_from_ragdoll()
	var info: Array = SEATS[key]
	var off: Vector3 = info[0]
	var posture: String = info[1]
	off = Vector3(off.x, off.y - _size.y * 0.5, off.z)
	npc.mount(self, off, posture)
	occupant = npc
	Sfx.play3d("cloth", global_position, -6.0, 1.0, "Medical")
	return true

func release_patient(place: bool = true) -> void:
	if is_instance_valid(occupant):
		var o := occupant
		occupant = null
		o.dismount(place)
	occupant = null

func _exit_tree() -> void:
	if is_instance_valid(occupant) and occupant.mounted_on == self:
		var o := occupant
		occupant = null
		if o.is_inside_tree():
			o.dismount(true)

# ------------------------------------------------------------------ interaction

func interact_label() -> String:
	if SEATS.has(device):
		if is_instance_valid(occupant):
			return "Help off"
		return "Lay patient" if SEATS[device][1] != "sit_chair" else "Seat patient"
	match device:
		"monitor", "ecg": return "Chart"
		"xray": return "X-ray"
		"us_cart": return "Scan"
		"defib": return "Defibrillate"
		"bag": return "Equipment"
		"iv": return "IV drip"
		"oxygen": return "Oxygen"
		"rehab": return "Exercise"
		"crutches", "walker": return "Give aid"
		"anatomy": return "Study"
	return ""

func interact() -> void:
	if Time.get_ticks_msec() < _next_use_ms:
		return
	_next_use_ms = Time.get_ticks_msec() + 500
	if SEATS.has(device):
		if is_instance_valid(occupant):
			var nm := occupant.npc_name
			release_patient(true)
			Game.say("Helped %s off" % nm)
			return
		var cands := patients_near(global_position, LINK_RANGE)
		for c in cands:
			var npc := c as Npc
			if npc.mounted_on == null:
				mount_patient(npc)
				Game.say("%s %s" % ["Laid" if SEATS[device][1] != "sit_chair" else "Seated", npc.npc_name])
				return
		Game.say("No patient close enough. Bring someone here first.")
		return
	if device == "bag":
		if Game.med_ui:
			Game.med_ui.call("open_equipment")
		return
	if device == "anatomy":
		if Game.med_ui:
			Game.med_ui.call("open_atlas", str(ItemDB.get_def(item_id).get("view", "combined")))
		return
	var npc2 := nearest_patient()
	if npc2 == null:
		Game.say("No patient nearby. Put one within %d m of the device." % int(LINK_RANGE))
		return
	Game.last_patient = npc2
	var p := npc2.health.patient
	match device:
		"monitor", "ecg":
			Game.open_patient(npc2)
		"xray":
			Sfx.play3d("xray_click", global_position, 0.0, 1.0, "Medical")
			if Game.med_ui:
				Game.med_ui.call("open_patient", npc2, "xray")
		"us_cart":
			var r := MedActions.perform("ultrasound", p, "thorax")
			var r2 := MedActions.perform("ultrasound", p, "abdomen")
			r["lines"] = (r["lines"] as Array) + (r2["lines"] as Array)
			r["title"] = "Ultrasound"
			Game.show_reading(r)
		"defib":
			Sfx.play3d("defib_charge", global_position, -2.0, 1.0, "Medical")
			var r3 := MedActions.perform("aed", p, "thorax")
			if r3.get("ok", false):
				Sfx.play3d("defib_shock", global_position, 0.0, 1.0, "Medical")
			npc2.after_med_action(r3)
			Game.show_reading(r3)
		"iv":
			var r4 := MedActions.perform("iv", p, "arm_l_u")
			npc2.after_med_action(r4)
			Game.show_reading(r4)
			Sfx.play3d("velcro", global_position, -8.0, 1.0, "Medical")
		"oxygen":
			var r5 := MedActions.perform("oxygen", p, "head")
			npc2.after_med_action(r5)
			Game.show_reading(r5)
			Sfx.play3d("spray_hiss", global_position, -6.0, 1.0, "Medical")
		"rehab":
			var r6 := MedActions.rehab_session(p)
			npc2.after_med_action(r6)
			Game.show_reading(r6)
		"crutches", "walker":
			p.aid = true
			p.log_event("Walking aid supplied")
			Game.show_reading({"ok": true, "title": "Walking aid", "lines": ["%s now walks with support." % npc2.npc_name]})
	var _unused := item_id

# ------------------------------------------------------------------ live displays

func _process(delta: float) -> void:
	if collision_layer == 0 or Game.player == null:
		return
	var pd := global_position.distance_to(Game.player.global_position)
	if pd > 14.0:
		return
	_link_t -= delta
	if _link_t <= 0.0:
		_link_t = 0.8
		var n := nearest_patient()
		_linked = n
	if device not in ["monitor", "ecg", "defib", "us_cart"]:
		return
	if _linked == null or not is_instance_valid(_linked):
		if _tex and _disp_t <= 0.0:
			_disp_t = 0.5
			_blank()
		_disp_t -= delta
		return
	var p := _linked.health.patient
	_trace.step(p, delta)
	_beep_cd -= delta
	_alarm_cd -= delta
	if _trace.beat and _beep_cd <= 0.0 and device in ["monitor", "ecg"] and pd < 9.0 and not p.arrest:
		_beep_cd = 0.25
		Sfx.play3d("monitor_beep", global_position + Vector3(0, 1.3, 0), -10.0, clampf(0.75 + (p.spo2 - 80.0) / 60.0, 0.7, 1.2), "Medical")
	if device == "monitor" and _alarm_cd <= 0.0 and pd < 9.0:
		if p.arrest:
			_alarm_cd = 3.0
			Sfx.play3d("flatline" if p.rhythm == "asystole" else "monitor_alarm", global_position + Vector3(0, 1.3, 0), -9.0, 1.0, "Medical")
		elif p.spo2 < 88.0 or p.hr > 140.0 or p.hr < 42.0 or p.sbp < 80.0:
			_alarm_cd = 4.0
			Sfx.play3d("monitor_alarm", global_position + Vector3(0, 1.3, 0), -11.0, 1.0, "Medical")
	_disp_t -= delta
	if _disp_t <= 0.0 and _tex != null:
		_disp_t = 0.1 if pd < 7.0 else 0.25
		_draw(p)

func _blank() -> void:
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	img.fill(Color(0.02, 0.03, 0.03))
	_tex.set_image(img)
	for k in _labels:
		(_labels[k] as Label3D).text = "--" if _labels.size() > 1 else "NO PATIENT"

func _draw(p: Patient) -> void:
	if device == "us_cart":
		if _noise_img == null:
			_noise_img = Image.create(96, 64, false, Image.FORMAT_RGB8)
			for y in 64:
				for x in 96:
					var d := Vector2(x - 48, y).length()
					var v := clampf(0.55 - d / 140.0 + randf() * 0.18, 0.0, 1.0) if d < 70.0 else 0.0
					_noise_img.set_pixel(x, y, Color(v * 0.7, v * 0.8, v))
		_tex.set_image(_noise_img)
		(_labels["info"] as Label3D).text = "ULTRASOUND"
		return
	var img := _trace.render(128, 72 if device == "monitor" else 80)
	if device == "monitor":
		# the numbers live on the right 30 percent: darken that band so labels read well
		for y in img.get_height():
			for x in range(int(img.get_width() * 0.7), img.get_width()):
				img.set_pixel(x, y, Color(0.01, 0.02, 0.02))
	_tex.set_image(img)
	if device == "monitor":
		var perf := p.arrest or p.sbp < 55.0
		(_labels["hr"] as Label3D).text = "%d" % int(p.hr) if not p.arrest else "0"
		(_labels["spo2"] as Label3D).text = "%d%%" % int(round(p.spo2)) if not perf else "--"
		(_labels["bp"] as Label3D).text = "%d/%d" % [int(p.sbp), int(p.dbp)] if not p.arrest else "---"
		(_labels["rr"] as Label3D).text = "%d" % int(p.rr) if not p.arrest else "0"
	elif _labels.has("info"):
		var txt := ""
		if device == "defib":
			txt = "SHOCK ADVISED" if p.rhythm == "vfib" else ("NO SHOCK" if p.arrest else "PULSE OK")
		else:
			txt = "%s  %d/min" % [str(p.rhythm).to_upper(), int(p.hr)]
		(_labels["info"] as Label3D).text = txt
