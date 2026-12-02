extends SceneTree
## Runs every tests/test_*.gd (each exposes `func run()`, may be a coroutine).
## Usage: godot --headless --path built-vr -s tests/run_all.gd   (exit code 1 on failure)

func _initialize() -> void:
	_run_all.call_deferred()

func _run_all() -> void:
	var dir := DirAccess.open("res://tests")
	var files: Array[String] = []
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()
	for f in files:
		print("== ", f)
		var script = load("res://tests/" + f)
		if script == null or not script.can_instantiate():
			T.failures += 1
			printerr("  FAIL: %s did not load (parse error or missing class)" % f)
			continue
		var test = script.new()
		await test.run()
	print("checks: %d  failures: %d" % [T.checks, T.failures])
	quit(1 if T.failures > 0 else 0)
