extends RefCounted

func run() -> void:
	T.eq(XRBootstrap.try_start(null), false, "null interface falls back to desktop")
