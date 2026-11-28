extends SceneTree
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var t = load("res://tests/test_dbgj.gd").new()
	await t.run()
	print("checks ", T.checks, " fail ", T.failures)
	quit()
