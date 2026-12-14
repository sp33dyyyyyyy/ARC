extends Node
## First-run content warning in the headset: it is dismissed with a controller button (no laser
## needed), grabbing works afterwards, the menu panel is opaque, and the status line reports.
## Run: godot --headless --path . -- --test=vrwarn --vrsim

var fails := 0
var total := 0

func check(name: String, ok: bool, info: String = "") -> void:
	total += 1
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func _ready() -> void:
	_go.call_deferred()

func _go() -> void:
	for i in 30:
		await get_tree().physics_frame
	var rig: VrRig = Vr.rig
	var ui: VrUi = Vr.ui
	check("menu panel viewport is opaque", not ui.menu_vp.transparent_bg)
	check("menu panel material is not alpha blended", (ui.menu_quad.material_override as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED)
	var st := rig.status_text()
	check("status line shows version, frame rate and play state", st.contains("Impact Lab") and st.contains("fps") and st.contains("playing"), st.replace("\n", " | "))
	# the warning
	Game.main.show_content_warning()
	await get_tree().create_timer(2.0).timeout
	check("the warning blocks the game", Game.ui_blocking)
	check("while it is up the status line says how to continue", rig.status_text().contains("press A or X"))
	check("a controller press is armed to dismiss it", rig.press_any.is_valid())
	rig.button("right", "ax_button", true)
	await get_tree().process_frame
	check("pressing A closes the warning", not Game.ui_blocking and (Game.main._warning == null or not is_instance_valid(Game.main._warning)))
	check("and the first-run flag is cleared", not bool(Settings.g("first_run", true)))
	check("the press hook is cleared", not rig.press_any.is_valid())
	rig.button("right", "ax_button", false)
	# grabbing now works: squeeze the item hand's grip near a prop
	var grabbed := [false]
	rig.analog("right", "grip", 1.0)
	await get_tree().process_frame
	check("grip is a grab again once the warning is gone", rig._grip_mode.get("right", "") in ["grab", "belt"], str(rig._grip_mode))
	rig.analog("right", "grip", 0.0)
	print("TEST SUMMARY vrwarn %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
