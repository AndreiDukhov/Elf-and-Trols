extends RefCounted

const DISCOVERY_PORT: int = 7360
const PROTOCOL := "EVT-LAN-1"
const TTL_MS: int = 4700

var rooms: Dictionary = {}
var game_port: int = 0
var lobby_name: String = ""
var _lobby_id: String
var _server: PacketPeerUDP
var _client: PacketPeerUDP
var _next_query: int


func advertise(port: int, title: String) -> bool:
	stop_advertising()
	var socket := PacketPeerUDP.new()
	if socket.bind(DISCOVERY_PORT, "0.0.0.0") != OK:
		return false
	_server = socket
	game_port = port
	lobby_name = title.left(38)
	_lobby_id = "%d-%d" % [Time.get_ticks_usec(), randi()]
	return true


func stop_advertising() -> void:
	if _server != null:
		_server.close()
		_server = null


func search() -> bool:
	if _client != null:
		return true
	var socket := PacketPeerUDP.new()
	if socket.bind(0, "0.0.0.0") != OK:
		return false
	socket.set_broadcast_enabled(true)
	_client = socket
	_next_query = 0
	return true


func stop_searching() -> void:
	if _client != null:
		_client.close()
		_client = null
	rooms.clear()


func poll(players: int) -> bool:
	if _server != null:
		_answer(players)
	if _client == null:
		return false
	var now := Time.get_ticks_msec()
	if now >= _next_query:
		for ip: String in ["255.255.255.255", "127.0.0.1"]:
			if _client.set_dest_address(ip, DISCOVERY_PORT) == OK:
				_client.put_packet(PROTOCOL.to_utf8_buffer())
		_next_query = now + 1250
	var changed := false
	for index: int in range(mini(64, _client.get_available_packet_count())):
		var bytes := _client.get_packet()
		if bytes.size() > 600:
			continue
		var raw: Variant = JSON.parse_string(bytes.get_string_from_utf8())
		if not raw is Dictionary or raw.get("app") != PROTOCOL:
			continue
		if not raw.get("port") is float or not raw.get("name") is String or not raw.get("version") is String or not raw.get("players") is float or not raw.get("id") is String:
			continue
		var port := int(raw["port"])
		if port < 1 or port > 65535:
			continue
		var address := _client.get_packet_ip()
		var key: String = raw["id"].left(48)
		if rooms.has(key) and rooms[key]["room"]["address"] == "127.0.0.1":
			address = "127.0.0.1"
		var room := {"address": address, "port": port, "players": clampi(int(raw["players"]), 1, 7), "name": raw["name"].left(38), "version": raw["version"].left(18)}
		if not rooms.has(key) or rooms[key]["room"] != room:
			changed = true
		rooms[key] = {"seen": now, "room": room}
	for key: String in rooms.keys():
		if now - int(rooms[key]["seen"]) > TTL_MS:
			rooms.erase(key)
			changed = true
	return changed


func _answer(players: int) -> void:
	for index: int in range(mini(24, _server.get_available_packet_count())):
		var packet := _server.get_packet()
		if packet != PROTOCOL.to_utf8_buffer():
			continue
		var address := _server.get_packet_ip()
		var port := _server.get_packet_port()
		if _server.set_dest_address(address, port) != OK:
			continue
		var data := {"app": PROTOCOL, "id": _lobby_id, "port": game_port, "name": lobby_name, "version": str(ProjectSettings.get_setting("application/config/version", "")), "players": players}
		_server.put_packet(JSON.stringify(data).to_utf8_buffer())
