extends RefCounted

const SettingsScript := preload("res://scripts/core/settings.gd")
const TMP := "user://test_settings.cfg"

func run() -> void:
	var s = SettingsScript.new()
	T.eq(s.get_value("snapping"), false, "assists default off")
	T.eq(s.get_value("max_objects"), 300, "object cap default")
	T.near(s.get_value("weight_feel"), 1.0, 0.0001, "weight feel default")
	T.near(s.get_value("cut_speed"), 2.5, 0.0001, "cut speed default")
	s.set_value("move_speed", 3.5)
	T.eq(s.save_to(TMP), true, "save succeeds")
	var s2 = SettingsScript.new()
	s2.load_from(TMP)
	T.near(s2.get_value("move_speed"), 3.5, 0.0001, "settings round-trip")

	var f := FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string("<<< not a config file ]]] [[[ = = \n\"unterminated")
	f.close()
	var s3 = SettingsScript.new()
	s3.load_from(TMP)
	T.near(s3.get_value("move_speed"), 2.0, 0.0001, "corrupt file falls back to defaults")
	s3.load_from("user://does_not_exist.cfg")
	T.eq(s3.get_value("quality"), "balanced", "missing file falls back to defaults")

	var f2 := FileAccess.open(TMP, FileAccess.WRITE)
	f2.store_string("[settings]\nmove_speed=\"fast\"\nsnap_degrees=45.0\n")
	f2.close()
	var s4 = SettingsScript.new()
	s4.load_from(TMP)
	T.near(s4.get_value("move_speed"), 2.0, 0.0001, "wrong-typed value ignored")
	T.near(s4.get_value("snap_degrees"), 45.0, 0.0001, "valid value kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))

	ObjectBudget.reset()
	ObjectBudget.limit = 2
	T.eq(ObjectBudget.try_acquire(), true, "first acquire")
	T.eq(ObjectBudget.try_acquire(), true, "second acquire")
	T.eq(ObjectBudget.try_acquire(), false, "third refused at cap")
	ObjectBudget.release()
	T.eq(ObjectBudget.try_acquire(), true, "acquire after release")
	ObjectBudget.reset()
	ObjectBudget.release()
	T.eq(ObjectBudget.active(), 0, "release never goes negative")
	ObjectBudget.limit = 300
