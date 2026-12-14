extends Node
## Headset measuring aids: the performance readout that floats in view in VR and the CSV log
## written to user://perf_log.csv. Neither measures the headset itself (nothing here can); this
## checks that the numbers are produced, shown in view, and logged in a form that can be read
## back from the device.
## Run: godot --headless --path . -- --test=perflog --vrsim

var fails := 0
var total := 0

func check(name: String, ok: bool, info: String = "") -> void:
	total += 1
	if not ok:
		fails += 1
	print("TEST %s %s %s" % ["OK  " if ok else "FAIL", name, info])

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	_go.call_deferred()

func _go() -> void:
	await frames(60)
	var ov: PerfOverlay = Game.main.overlay
	check("the VR interface has a readout label", Vr.ui != null and Vr.ui.perf_label != null)
	check("the readout is hidden while the overlay is off", not Vr.ui.perf_label.visible)
	Settings.set_value("perf_overlay", true)
	await frames(60)
	check("the readout shows when the overlay is switched on", Vr.ui.perf_label.visible)
	var txt: String = Vr.ui.perf_label.text
	check("it shows fps, frame time and CPU on two lines", txt.contains("fps") and txt.contains("CPU") and txt.contains("\n"), txt.replace("\n", " | "))
	var inview: float = (Vr.ui.perf_label.global_position - Vr.rig.head_pos()).dot(Vr.rig.head_forward())
	check("it floats in front of the head (%.2f m)" % inview, inview > 0.8 and inview < 1.8)
	Game.push_ui(self)
	await frames(5)
	check("it is hidden while a menu is open", not Vr.ui.perf_label.visible)
	Game.pop_ui(self)
	Settings.set_value("perf_overlay", false)
	await frames(10)
	check("it hides again when the overlay is switched off", not Vr.ui.perf_label.visible)

	# the CSV log
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://perf_log.csv"))
	Settings.set_value("perf_log", true)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 7000:
		await frames(30)
	Settings.set_value("perf_log", false)
	await frames(5)
	var f := FileAccess.open("user://perf_log.csv", FileAccess.READ)
	check("the log file exists", f != null)
	if f != null:
		var lines: Array = []
		while not f.eof_reached():
			var l := f.get_line()
			if l != "":
				lines.append(l)
		check("it has a header and at least two rows (%d lines)" % lines.size(), lines.size() >= 3)
		var cols: int = str(lines[0]).split(",").size()
		var same := true
		for l in lines:
			same = same and str(l).split(",").size() == cols
		check("every row has the %d columns of the header" % cols, same and cols == 14)
		var row: PackedStringArray = str(lines[lines.size() - 1]).split(",")
		var fps := float(row[1])
		var nodes := int(row[7])
		check("the last row holds real numbers (fps avg %.0f, nodes %d)" % [fps, nodes], fps > 0.0 and nodes > 100)
		var t1 := float(str(lines[lines.size() - 1]).split(",")[0])
		check("its clock advances by the log interval (%.1f s)" % t1, t1 >= 3.5)
	var size_before := 0
	var g := FileAccess.open("user://perf_log.csv", FileAccess.READ)
	if g != null:
		size_before = g.get_length()
	await frames(300)
	var g2 := FileAccess.open("user://perf_log.csv", FileAccess.READ)
	check("switching the log off stops writing", g2 != null and g2.get_length() == size_before)
	check("a row is short enough for a long session (max file < 1 MB)", ov.log_row().length() * PerfOverlay.LOG_MAX_ROWS < 1000000, str(ov.log_row().length() * PerfOverlay.LOG_MAX_ROWS))
	print("SUMMARY perflog %d checks, %d failed" % [total, fails])
	get_tree().quit(1 if fails > 0 else 0)
