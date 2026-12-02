class_name Safety
extends Node
## Workshop hazards and the gear that cuts them down. There is no injury or death: hazards are things you feel
## (a dusty haze, muffled hearing, a flash from grinder sparks, a splinter sting, a knock on the head, a saw kicking
## back) and each has a kit item that reduces it:
##   mask    - dust haze          ear     - muffled hearing        goggles - spark flash
##   gloves  - splinters, kickback jolt                            helmet  - knocks from falling timber
## One node (created by main); `Safety.instance` is the one the tools talk to. All maths takes plain numbers so
## tests can drive it without a camera.

signal changed

const KINDS := ["helmet", "goggles", "ear", "mask", "gloves"]
const NAMES := {"helmet": "Hard hat", "goggles": "Safety goggles", "ear": "Ear defenders", "mask": "Dust mask", "gloves": "Work gloves"}

const DUST_DECAY := 0.025          # per second
const HEARING_DECAY := 0.02
const HEARING_GAIN := 0.12         # per second per unit of noise above NOISE_FLOOR
const NOISE_FLOOR := 0.3
const FLASH_DECAY := 0.9
const KNOCK_DECAY := 1.4
const LOWPASS_MIN_HZ := 2200.0      # "a little" muffled: never worse than this
const SPLINTER_COOLDOWN_MS := 2500
const MASK_DUST := 0.08             # share of dust that gets through a mask
const EAR_NOISE := 0.25             # share of noise that gets through ear defenders
const GOGGLE_FLASH := 0.08
const HELMET_KNOCK := 0.15

static var instance: Safety

var worn := {}                    # kind -> true
var dust := 0.0                   # 0..1 breathed-in haze
var hearing := 0.0                # 0..1 muffling
var flash := 0.0                  # 0..1 white-out
var knock := 0.0                  # 0..1 dark flash
var splinters := 0                # how many you have picked up this session
var message := ""
var message_left := 0.0
var _overlay: MeshInstance3D
var _overlay_mat: StandardMaterial3D
var _lowpass: AudioEffectLowPassFilter
var _head_area: Area3D
var _bonk_ms := {}
var _splinter_ms := {}
var _last_removed := []           # kinds in the order they were put on

func _ready() -> void:
	instance = self
	add_to_group("safety")
	_make_lowpass()

func _exit_tree() -> void:
	if instance == self:
		instance = null
	_remove_lowpass()

# ---------------------------------------------------------------- wearing
static func has(kind: String) -> bool:
	return instance != null and instance.worn.get(kind, false)

func put_on(kind: String) -> bool:
	if not (kind in KINDS) or worn.get(kind, false):
		return false
	worn[kind] = true
	_last_removed.append(kind)
	say("%s on" % NAMES[kind])
	changed.emit()
	return true

## Takes a kit item off. Returns true if it was on.
func take_off(kind: String) -> bool:
	if not worn.get(kind, false):
		return false
	worn.erase(kind)
	_last_removed.erase(kind)
	say("%s off" % NAMES[kind])
	changed.emit()
	return true

## The kit worn most recently (to take off first), or "".
func last_worn() -> String:
	return "" if _last_removed.is_empty() else String(_last_removed[-1])

func worn_text() -> String:
	var parts: Array = []
	for k in KINDS:
		if worn.get(k, false):
			parts.append(NAMES[k])
	return "none" if parts.is_empty() else ", ".join(parts)

func say(text: String, seconds := 3.0) -> void:
	FlightLog.log("message: " + text)
	message = text
	message_left = seconds

# ---------------------------------------------------------------- hazards (plain maths)
## Breathing dust: `amount` 0..1 of haze, from a cut within reach of your head.
func add_dust(amount: float) -> void:
	dust = clampf(dust + amount * (MASK_DUST if worn.get("mask", false) else 1.0), 0.0, 1.0)

## Noise `level` 0..1 as it reaches your ears (already reduced by distance), for `dt` seconds.
func add_noise(level: float, dt: float) -> void:
	var l := level * (EAR_NOISE if worn.get("ear", false) else 1.0)
	if l > NOISE_FLOOR:
		hearing = clampf(hearing + (l - NOISE_FLOOR) * HEARING_GAIN * dt, 0.0, 1.0)

## A bright flash (grinder sparks near your face).
func add_flash(amount: float) -> void:
	flash = clampf(flash + amount * (GOGGLE_FLASH if worn.get("goggles", false) else 1.0), 0.0, 1.0)

## Something heavy hit your head at `speed` m/s. Returns how hard it felt, 0..1.
func bonk(speed: float, mass: float) -> float:
	var force := clampf(speed * sqrt(maxf(mass, 0.0)) / 8.0, 0.0, 1.0)
	if force < 0.12:
		return 0.0
	var felt := force * (HELMET_KNOCK if worn.get("helmet", false) else 1.0)
	knock = clampf(knock + felt, 0.0, 1.0)
	if worn.get("helmet", false):
		say("Clonk - the hard hat took it")
	else:
		say("Ow! Wear a hard hat under falling timber")
	return felt

## Gripping rough timber with bare hands. Returns true if it stung.
func splinter(hand: Node, rough: float) -> bool:
	if worn.get("gloves", false) or rough <= 0.0:
		return false
	var id := hand.get_instance_id() if hand != null else 0
	var now := Time.get_ticks_msec()
	if now - int(_splinter_ms.get(id, -100000)) < SPLINTER_COOLDOWN_MS:
		return false
	_splinter_ms[id] = now
	splinters += 1
	say("Ouch - a splinter! Sand the wood or wear gloves")
	if hand != null and hand.has_method("pulse"):
		hand.pulse(0.9, 0.12)
	return true

## Saw kickback: how much of the jolt reaches you (gloves give a better grip).
func kickback_scale() -> float:
	return 0.5 if worn.get("gloves", false) else 1.0

static func kickback_factor() -> float:
	return instance.kickback_scale() if instance != null else 1.0

## Called by anything that throws dust into the air at `pos`; reaches you if you are close.
static func dust_burst(pos: Vector3, amount: float) -> void:
	if instance == null:
		return
	var head := instance.head_position()
	if head == Vector3.INF:
		return
	var d := head.distance_to(pos)
	if d < 1.5:
		instance.add_dust(amount * (1.5 - d) / 1.5)

static func spark_burst(pos: Vector3, amount: float) -> void:
	if instance == null:
		return
	var head := instance.head_position()
	if head == Vector3.INF:
		return
	var d := head.distance_to(pos)
	if d < 1.0:
		instance.add_flash(amount * (1.0 - d))

func head_position() -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_position if cam != null else Vector3.INF

## Splinter check used when a hand picks something up.
static func on_grab(piece: Grabbable, hand: Node) -> void:
	if instance == null or not piece.is_in_group("cuttable"):
		return
	var mat := String(piece.get_meta("material_id", ""))
	if not (mat in ["c16", "c24", "cls", "osb"]):
		return
	var rough := 1.0 - Sanding.smoothness(piece) + 0.5 * float(piece.get_meta("ragged", 0.0))     # a torn, fuzzy cut stings sooner
	if rough > 0.75:
		instance.splinter(hand, rough)

# ---------------------------------------------------------------- per frame
func _physics_process(dt: float) -> void:
	dust = maxf(dust - DUST_DECAY * dt, 0.0)
	hearing = maxf(hearing - HEARING_DECAY * dt, 0.0)
	flash = maxf(flash - FLASH_DECAY * dt, 0.0)
	knock = maxf(knock - KNOCK_DECAY * dt, 0.0)
	message_left = maxf(message_left - dt, 0.0)
	if message_left <= 0.0:
		message = ""
	var head := head_position()
	if head != Vector3.INF:
		for n in get_tree().get_nodes_in_group("noisy"):
			if not is_instance_valid(n) or not n.has_method("noise_now"):
				continue
			var noise: float = n.noise_now()
			if noise <= 0.0:
				continue
			var d := head.distance_to((n as Node3D).global_position)
			add_noise(noise / (1.0 + 1.5 * d), dt)
		_check_head_hits(head)
		_check_take_off(head)
	_apply_audio()
	_apply_overlay()

func _check_head_hits(head: Vector3) -> void:
	var now := Time.get_ticks_msec()
	for n in get_tree().get_nodes_in_group("cuttable") + get_tree().get_nodes_in_group("heavy"):
		var g := n as Grabbable
		if g == null or not is_instance_valid(g) or g.is_held() or g.freeze:
			continue
		if g.mass < 1.2 or g.linear_velocity.length() < 2.0:
			continue
		var p := g.global_position
		if p.distance_to(head + Vector3(0, 0.05, 0)) > 0.30 + minf(g.mass, 8.0) * 0.01:
			continue
		var id := g.get_instance_id()
		if now - int(_bonk_ms.get(id, -100000)) < 1500:
			continue
		_bonk_ms[id] = now
		if bonk(g.linear_velocity.length(), g.mass) > 0.0:
			Sfx.play_at(&"thud", head, 0.8, 1.4)
			for h in get_tree().get_nodes_in_group("hands"):
				if h.has_method("pulse"):
					h.pulse(0.6, 0.1)

## Reaching up to the head with an empty hand and gripping takes the last item off into that hand.
func _check_take_off(head: Vector3) -> void:
	for h in get_tree().get_nodes_in_group("hands"):
		if not h.has_method("gripped_this_frame") or not h.gripped_this_frame():
			continue
		if h.has_method("held") and h.held() != null:
			continue
		var near_head: bool = (h as Node3D).global_position.distance_to(head) < 0.22
		if near_head and not _last_non_gloves().is_empty():
			give_back(_last_non_gloves(), h)
			return
		if worn.get("gloves", false):
			for o in get_tree().get_nodes_in_group("hands"):
				if o != h and (o as Node3D).global_position.distance_to((h as Node3D).global_position) < 0.14:
					give_back("gloves", h)
					return

func _last_non_gloves() -> String:
	for i in range(_last_removed.size() - 1, -1, -1):
		if _last_removed[i] != "gloves":
			return String(_last_removed[i])
	return ""

## Takes `kind` off and puts the item into `hand` (or drops it in front of you).
func give_back(kind: String, hand: Node) -> SafetyItem:
	if not take_off(kind):
		return null
	var item := SafetyItem.build(kind)
	if item == null:
		return null
	var parent: Node = get_parent() if get_parent() != null else get_tree().root
	parent.add_child(item)
	if hand != null and hand.has_method("grab_object"):
		item.global_position = (hand as Node3D).global_position
		hand.grab_object(item)
	else:
		item.global_position = head_position() + Vector3(0, -0.4, -0.4)
	return item

# ---------------------------------------------------------------- effects
func _make_lowpass() -> void:
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(0, _lowpass)

func _remove_lowpass() -> void:
	if _lowpass == null:
		return
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _lowpass:
			AudioServer.remove_bus_effect(0, i)
			break
	_lowpass = null

## Cutoff in Hz for the current muffling (public so tests can check it).
func cutoff_hz() -> float:
	return lerpf(20000.0, LOWPASS_MIN_HZ, clampf(hearing, 0.0, 1.0))

func _apply_audio() -> void:
	if _lowpass != null:
		_lowpass.cutoff_hz = cutoff_hz()

## One translucent quad just in front of the eyes: tan haze for dust, white for a flash, dark red for a knock.
func overlay_colour() -> Color:
	var c := Color(0.62, 0.52, 0.38, dust * 0.55)
	if flash > c.a:
		c = Color(1, 1, 1, flash)
	if knock > c.a:
		c = Color(0.35, 0.02, 0.02, knock * 0.8)
	return c

func _apply_overlay() -> void:
	var col := overlay_colour()
	if col.a <= 0.01:
		if _overlay != null:
			_overlay.visible = false
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _overlay == null or not is_instance_valid(_overlay) or _overlay.get_parent() != cam:
		_overlay = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.2, 1.2)
		_overlay.mesh = q
		_overlay_mat = StandardMaterial3D.new()
		_overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_overlay_mat.no_depth_test = true
		_overlay_mat.render_priority = 100
		_overlay_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_overlay.material_override = _overlay_mat
		_overlay.position = Vector3(0, 0, -0.15)
		_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cam.add_child(_overlay)
	_overlay.visible = true
	_overlay_mat.albedo_color = col
