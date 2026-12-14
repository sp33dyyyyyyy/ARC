class_name Vr
extends RefCounted
## Headset support: starts the OpenXR session (Meta Quest 3 and other OpenXR headsets) and
## holds the global "VR is active" state the rest of the game checks.
##
## The Quest build is exported with the "quest" and "vr" feature tags and the OpenXR mode
## switched on, so Godot has already created the OpenXR interface by the time the game
## starts. Desktop and phone builds never reach this code path.

## True while the game renders to a headset (or while a test simulates one).
static var active := false
## Tests build the whole rig without a headset.
static var simulated := false
static var rig: VrRig
static var ui: VrUi
static var belt: VrBelt
static var interface: XRInterface

## What hangs on the belt at the start (slot order = ANGLES order in VrBelt).
const LOADOUT: Array[String] = ["pistol", "knife", "revolver", "medkit", "smg", "shotgun", "rifle", "physgun"]

const REFRESH_CHOICES := [72.0, 90.0, 120.0]

## Should this run try to start VR?
static func wanted() -> bool:
	if OS.has_feature("vr") or OS.has_feature("quest"):
		return true
	return "--xr" in OS.get_cmdline_args() or "--xr" in OS.get_cmdline_user_args()

## Starts the headset session on `vp`. Returns false (and leaves the game flat) when no
## OpenXR runtime is available.
static func start(vp: Viewport) -> bool:
	var xr := XRServer.find_interface("OpenXR")
	if xr == null:
		push_warning("Vr: OpenXR interface not available, running flat")
		return false
	if not xr.is_initialized() and not xr.initialize():
		push_warning("Vr: OpenXR failed to initialise, running flat")
		return false
	interface = xr
	vp.use_xr = true
	# the headset compositor paces the frame loop
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	active = true
	configure()
	return true

## Applies the settings that live on the OpenXR interface (render size, refresh rate,
## foveation). Called at start and whenever the settings change.
static func configure() -> void:
	if interface == null or not interface.has_method("get_available_display_refresh_rates"):
		return
	var xr := interface as OpenXRInterface
	if xr == null:
		return
	xr.render_target_size_multiplier = clampf(float(Settings.g("render_scale", 0.8)), 0.4, 1.5)
	var want: float = REFRESH_CHOICES[clampi(int(Settings.g("vr_refresh", 0)), 0, REFRESH_CHOICES.size() - 1)]
	var rates: Array = xr.get_available_display_refresh_rates()
	if rates.size() > 0:
		var best := 0.0
		for r in rates:
			if float(r) <= want and float(r) > best:
				best = float(r)
		if best <= 0.0:
			best = float(rates[0])
		if not is_equal_approx(xr.display_refresh_rate, best):
			xr.display_refresh_rate = best
	var fov := int(Settings.g("vr_foveation", 2))
	if "foveation_level" in xr:
		xr.foveation_level = clampi(fov, 0, 3)
		xr.foveation_dynamic = fov > 0

## Used by tests: pretend a headset is present.
static func simulate(on: bool) -> void:
	simulated = on
	active = on
	if not on:
		rig = null
		ui = null
		belt = null

static func is_vr() -> bool:
	return active

## Short controller-reference text for menus and docs.
const CONTROLS := [
	["Reach to a hip holster + grip", "Draw that item into the hand (grip again near a holster to put it back)"],
	["Trigger (hand with the item)", "Fire / use"],
	["Other hand's grip on a long gun", "Steady it: aim along both hands"],
	["Grip (item hand, away from the belt)", "Hold an object (it comes to your hand); let go while swinging to throw it at your hand's speed"],
	["Grenade: hold the trigger, then let go", "Throw it the way your hand is moving"],
	["Hold the free hand's grip + click the left stick", "Cycle gun attachments"],
	["Left stick", "Walk (direction follows your head)"],
	["Left stick click", "Sprint"],
	["Right stick left / right", "Turn (snap or smooth)"],
	["Right stick up / down", "Next / previous holster (or hold distance)"],
	["Right stick click", "Crouch"],
	["A", "Jump"],
	["B", "Interact (door, pick up, patient)"],
	["X", "Reload"],
	["Y", "Spawn menu"],
	["Left menu button", "Pause"],
	["Hold the free hand's grip +  A / B / X / Y", "Reset object / Undo / Tool / Pause simulation"],
	["Swing a melee weapon", "Hit strength follows swing speed"],
	["Hands over a patient's chest, pump down and up", "CPR: each stroke is a compression, depth is how far your hand travels (5 to 6 cm, 100 to 120 a minute)"],
	["Hold an exam tool (stethoscope, oximeter, torch...) against a body part", "Reads it after about a second; an empty hand on the neck or wrist takes a pulse"],
	["Radio item, trigger", "Calls paramedics (they arrive in about a minute)"],
	["Aim at a lit archway, B", "Travel between Concrete Works and Harbour Street"],
]
