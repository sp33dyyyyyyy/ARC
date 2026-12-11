extends Node
## Loads every .gd under res://scripts so compile errors surface. Run: --test=loadall

func _ready() -> void:
	_go.call_deferred()

func _scan(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_scan(dir.path_join(d), out)

func _go() -> void:
	var files: Array = []
	_scan("res://scripts", files)
	var bad := 0
	for f in files:
		var s := load(f) as GDScript
		if s == null or not s.can_instantiate() and not s.is_abstract():
			# can_instantiate is false for scripts with errors
			if s == null or s.get_script_method_list().is_empty() and s.get_script_property_list().is_empty():
				bad += 1
				print("TEST FAIL load ", f)
	print("TEST SUMMARY loadall %d scripts, %d failed" % [files.size(), bad])
	get_tree().quit(1 if bad > 0 else 0)
