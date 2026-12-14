extends Node
## Project settings the headset build cannot render without. Found the hard way: 0.5.0 to 0.12.0
## started an OpenXR session (sound played) but showed nothing, because `xr/shaders/enabled` was
## off and Godot refuses stereoscopic output without it. This only checks the settings are
## present; it cannot show that a headset displays anything.
## Run: godot --headless --path . -- --test=xrconfig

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
	await get_tree().physics_frame
	check("XR shaders are enabled (stereo output needs them)", bool(ProjectSettings.get_setting("xr/shaders/enabled", false)))
	var txt := FileAccess.get_file_as_string("res://project.godot")
	check("OpenXR is switched on for Android builds", txt.contains("openxr/enabled.android=true"))
	check("OpenXR is off on desktop so tests and the editor do not look for a headset", not bool(ProjectSettings.get_setting("xr/openxr/enabled", false)))
	var ex := FileAccess.get_file_as_string("res://export_presets.cfg")
	check("the Quest preset uses the OpenXR mode and the Gradle build", ex.contains("xr_features/xr_mode=1") and ex.contains("gradle_build/use_gradle_build=true"))
	check("the Quest preset is arm64 only", ex.contains("architectures/arm64-v8a=true"))
	check("the OpenXR action map is set", ProjectSettings.has_setting("xr/openxr/default_action_map") or txt.contains("default_action_map"))
	print("SUMMARY xrconfig %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
