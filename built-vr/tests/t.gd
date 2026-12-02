class_name T
extends RefCounted
## Minimal assertion helpers for headless tests. Failures accumulate in T.failures.

static var failures: int = 0
static var checks: int = 0

static func _fail(msg: String, detail: String) -> void:
	failures += 1
	printerr("  FAIL: %s  (%s)" % [msg, detail])

static func eq(a, b, msg: String) -> void:
	checks += 1
	if typeof(a) != typeof(b) or a != b:
		_fail(msg, "got %s, expected %s" % [str(a), str(b)])

static func near(a: float, b: float, eps: float, msg: String) -> void:
	checks += 1
	if absf(a - b) > eps:
		_fail(msg, "got %f, expected %f +/- %f" % [a, b, eps])

static func truthy(v, msg: String) -> void:
	checks += 1
	if not v:
		_fail(msg, "value was falsy")
