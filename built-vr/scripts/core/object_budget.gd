class_name ObjectBudget
extends RefCounted
## Caps how many spawned physics bodies may exist, so spawning can never exhaust the headset.

static var limit: int = 300
static var _active: int = 0

static func try_acquire() -> bool:
	if _active >= limit:
		return false
	_active += 1
	return true

static func release() -> void:
	_active = maxi(_active - 1, 0)

static func active() -> int:
	return _active

static func reset() -> void:
	_active = 0
