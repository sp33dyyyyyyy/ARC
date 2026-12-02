class_name NetCode
extends RefCounted
## Join codes and PINs. A world's code is six digits (easy to type on the tablet's keypad); an optional PIN of four to
## eight digits keeps people out who know the code. The PIN is never sent: the joiner proves they know it by answering a
## random challenge from the host.

const CODE_LEN := 6
const PIN_MIN := 4
const PIN_MAX := 8

static func generate(rng: RandomNumberGenerator = null) -> String:
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var s := ""
	for i in CODE_LEN:
		s += str(r.randi_range(0, 9))
	return s

## "482913" -> "482-913"
static func pretty(code: String) -> String:
	return code.substr(0, 3) + "-" + code.substr(3) if code.length() == CODE_LEN else code

## Keeps only the digits of whatever was typed.
static func digits(text: String) -> String:
	var out := ""
	for c in text:
		if c >= "0" and c <= "9":
			out += c
	return out

static func valid_code(code: String) -> bool:
	return code.length() == CODE_LEN and digits(code) == code

## An empty PIN means "no PIN".
static func valid_pin(pin: String) -> bool:
	return pin == "" or (pin.length() >= PIN_MIN and pin.length() <= PIN_MAX and digits(pin) == pin)

## What a host announces on the Wi-Fi instead of the code itself.
static func beacon_tag(code: String) -> String:
	return ("builtvr-beacon|" + code).sha256_text().substr(0, 16)

static func pin_hash(pin: String) -> String:
	return ("builtvr-pin|" + pin).sha256_text()

## The answer to the host's challenge: only someone who knows the PIN can produce it.
static func proof(nonce: String, pin: String) -> String:
	return (nonce + "|" + pin_hash(pin)).sha256_text()

static func new_nonce() -> String:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return "%08x%08x" % [r.randi(), r.randi()]

## True for something that looks like an IPv4 address (optionally with :port).
static func is_address(text: String) -> bool:
	return parse_address(text).has("ip")

static func parse_address(text: String, default_port := 24680) -> Dictionary:
	var t := text.strip_edges()
	var port := default_port
	if t.contains(":"):
		var parts := t.split(":")
		if parts.size() != 2 or not parts[1].is_valid_int():
			return {}
		port = int(parts[1])
		t = parts[0]
	var octets := t.split(".")
	if octets.size() != 4:
		return {}
	for o in octets:
		if not o.is_valid_int() or int(o) < 0 or int(o) > 255 or o.length() > 3:
			return {}
	if port < 1 or port > 65535:
		return {}
	return {"ip": t, "port": port}

## This device's private IPv4 addresses (what a friend on the same Wi-Fi would type).
static func lan_addresses() -> Array:
	var out: Array = []
	for a in IP.get_local_addresses():
		var p := parse_address(a)
		if p.is_empty():
			continue
		var o := a.split(".")
		var n0 := int(o[0])
		var n1 := int(o[1])
		if n0 == 10 or (n0 == 192 and n1 == 168) or (n0 == 172 and n1 >= 16 and n1 <= 31):
			out.append(a)
	return out
