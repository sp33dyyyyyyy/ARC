class_name LanBeacon
extends Node
## Finds a world on the same Wi-Fi without any server. The host shouts a small UDP packet once a second; it carries
## a tag made from the world code (not the code), the game port, whether a PIN is set and the host's name. A joiner
## who typed the code listens for the packet with the matching tag and learns the host's address from it.
## If the router or headset blocks broadcasts, joining by typing the host's address still works.

signal found(ip: String, port: int, has_pin: bool, host_name: String)

const PORT := 24681
const MAGIC := "BUILTVR1"
const INTERVAL := 1.0

var port := PORT
var targets: Array = ["255.255.255.255"]       # tests send to 127.0.0.1 instead
var _udp := PacketPeerUDP.new()
var _mode := 0                                 # 0 idle, 1 announcing, 2 searching
var _timer := 0.0
var _packet := PackedByteArray()
var _want_tag := ""

func announce(code: String, game_port: int, has_pin: bool, host_name: String, players: int) -> void:
	stop()
	_mode = 1
	_packet = JSON.stringify({"g": MAGIC, "t": NetCode.beacon_tag(code), "p": game_port, "w": has_pin, "n": host_name, "c": players}).to_utf8_buffer()
	_udp.set_broadcast_enabled(true)
	_timer = 0.0
	set_process(true)

func update_players(count: int) -> void:
	if _mode != 1:
		return
	var d: Dictionary = JSON.parse_string(_packet.get_string_from_utf8())
	d["c"] = count
	_packet = JSON.stringify(d).to_utf8_buffer()

func search(code: String) -> Error:
	stop()
	_want_tag = NetCode.beacon_tag(code)
	var err := _udp.bind(port, "*")
	if err != OK:
		return err
	_mode = 2
	set_process(true)
	return OK

func stop() -> void:
	if _udp.is_bound():
		_udp.close()
	_mode = 0
	set_process(false)

func is_active() -> bool:
	return _mode != 0

func _ready() -> void:
	set_process(false)

func _process(dt: float) -> void:
	if _mode == 1:
		_timer -= dt
		if _timer <= 0.0:
			_timer = INTERVAL
			for t in targets:
				_udp.set_dest_address(String(t), port)
				_udp.put_packet(_packet)
	elif _mode == 2:
		while _udp.get_available_packet_count() > 0:
			var data := _udp.get_packet()
			var ip := _udp.get_packet_ip()
			var parsed = JSON.parse_string(data.get_string_from_utf8())
			if parsed is Dictionary and parsed.get("g", "") == MAGIC and parsed.get("t", "") == _want_tag:
				found.emit(ip, int(parsed.get("p", 0)), bool(parsed.get("w", false)), String(parsed.get("n", "")))

func _exit_tree() -> void:
	stop()
