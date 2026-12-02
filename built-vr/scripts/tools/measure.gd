class_name Measure
extends RefCounted
## Length formatting for the tape measure, metric or imperial (nearest 1/16 inch).

static func format(length_m: float, units: String) -> String:
	var l := maxf(length_m, 0.0)
	if units != "imperial":
		return "%d mm" % roundi(l * 1000.0) if l < 1.0 else "%.3f m" % l
	var sixteenths_total := roundi(l / 0.0254 * 16.0)
	var feet := sixteenths_total / (16 * 12)
	var rem := sixteenths_total - feet * 16 * 12
	var inches := rem / 16
	var frac := rem % 16
	var parts: Array[String] = []
	if feet > 0:
		parts.append("%d'" % feet)
	var inch_text := ""
	if inches > 0:
		inch_text = str(inches)
	if frac > 0:
		var g := _gcd(frac, 16)
		var f := "%d/%d" % [frac / g, 16 / g]
		inch_text = (inch_text + " " + f).strip_edges()
	if inch_text != "":
		parts.append(inch_text + "\"")
	if parts.is_empty():
		return "0\""
	return " ".join(parts)

static func _gcd(a: int, b: int) -> int:
	while b != 0:
		var t := b
		b = a % b
		a = t
	return a
