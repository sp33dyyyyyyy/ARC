extends RefCounted

func run() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := World.new()
	tree.root.add_child(world)
	var tab := SettingsTab.new()
	tab.setup(world, tree.root)
	tree.root.add_child(tab)

	tab.quality_buttons["low"].pressed.emit()
	T.eq(Settings.get_value("quality"), "low", "low preset stored")
	T.eq(ObjectBudget.limit, 150, "low preset lowers the object cap")
	tab.quality_buttons["high"].pressed.emit()
	T.eq(ObjectBudget.limit, 500, "high preset raises the object cap")
	tab.quality_buttons["balanced"].pressed.emit()
	T.eq(ObjectBudget.limit, 300, "balanced preset restores the cap")

	Settings.set_value("weight_feel", 1.0)
	tab.weight_plus.pressed.emit()
	T.near(Settings.get_value("weight_feel"), 1.25, 0.0001, "weight feel step up")
	for i in 10:
		tab.weight_plus.pressed.emit()
	T.near(Settings.get_value("weight_feel"), 2.0, 0.0001, "weight feel clamps at 2.0")
	for i in 20:
		tab.weight_minus.pressed.emit()
	T.near(Settings.get_value("weight_feel"), 0.5, 0.0001, "weight feel clamps at 0.5")

	var before: bool = Settings.get_value("seated")
	tab.toggles["seated"].pressed.emit()
	T.eq(Settings.get_value("seated"), not before, "seated toggles")
	tab.toggles["seated"].pressed.emit()
	T.eq(Settings.get_value("seated"), before, "seated toggles back")

	T.eq(Settings.get_value("battery_infinite"), false, "batteries drain by default")
	tab.toggles["battery_infinite"].pressed.emit()
	T.eq(Settings.get_value("battery_infinite"), true, "infinite batteries toggles on")
	tab.toggles["battery_infinite"].pressed.emit()
	T.eq(Settings.get_value("inspection"), false, "stress view starts off")
	tab.toggles["inspection"].pressed.emit()
	T.eq(Settings.get_value("inspection"), true, "stress view toggles on")
	tab.toggles["inspection"].pressed.emit()
	tab.time_plus.pressed.emit()
	T.near(Settings.get_value("time_of_day"), 13.0, 0.0001, "time of day +1 h")
	T.near(world.sun.rotation_degrees.x, -WorldClock.sun_elevation_deg(13.0), 0.01, "sun follows the time setting")
	for i in 30:
		tab.time_plus.pressed.emit()
	T.truthy(float(Settings.get_value("time_of_day")) >= 0.0 and float(Settings.get_value("time_of_day")) < 24.0, "time wraps within 0..24")

	# restore defaults so later tests and the user's file are untouched
	Settings.load_from("user://__none__.cfg")
	Settings.save_to()
	tab.queue_free()
	world.queue_free()
	ObjectBudget.limit = 300
	ObjectBudget.reset()
