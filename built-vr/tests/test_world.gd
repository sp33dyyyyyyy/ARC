extends RefCounted

func run() -> void:
	T.near(WorldClock.sun_elevation_deg(12.0), 90.0, 0.001, "noon sun overhead")
	T.near(WorldClock.sun_elevation_deg(6.0), 0.0, 0.001, "sunrise on horizon")
	T.near(WorldClock.sun_elevation_deg(18.0), 0.0, 0.001, "sunset on horizon")
	T.near(WorldClock.sun_elevation_deg(0.0), -90.0, 0.001, "midnight sun below")
	T.near(WorldClock.sun_elevation_deg(25.0), WorldClock.sun_elevation_deg(1.0), 0.001, "hour wraps past 24")
	T.near(WorldClock.sun_elevation_deg(-1.0), WorldClock.sun_elevation_deg(23.0), 0.001, "negative hour wraps")
	T.near(WorldClock.sun_rotation_deg(12.0).x, -90.0, 0.001, "light pitch matches elevation")
	T.near(WorldClock.sun_rotation_deg(12.0).y, -30.0, 0.001, "light yaw fixed")
	T.near(WorldClock.light_energy(12.0), 1.0, 0.001, "full light at noon")
	T.eq(WorldClock.light_energy(0.0), 0.0, "no direct light at night")
