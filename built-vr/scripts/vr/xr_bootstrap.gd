class_name XRBootstrap
extends RefCounted
## Starts an XR interface and switches the main viewport to XR rendering.
## Returns false (so the caller can fall back to the desktop rig) when no runtime is available.

const TARGET_REFRESH_HZ := 72.0

static func try_start(iface: XRInterface) -> bool:
	if iface == null:
		return false
	if not iface.is_initialized() and not iface.initialize():
		return false
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.root.use_xr = true
		tree.root.transparent_bg = false
	if iface is OpenXRInterface:
		var rates: Array = iface.get_available_display_refresh_rates()
		if TARGET_REFRESH_HZ in rates:
			iface.display_refresh_rate = TARGET_REFRESH_HZ
	return true
