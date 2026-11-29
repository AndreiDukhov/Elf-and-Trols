extends Node

const LanDiscovery := preload("res://network/lan_discovery.gd")
const MatchState := preload("res://simulation/match_state.gd")

signal lobby_changed(message: String)
signal launch(settings: Dictionary)
signal closed(message: String)
signal command_rejected()
signal server_list_changed()

var discovery := LanDiscovery.new()

var hosting: bool = false
var online: bool = false
var playing: bool = false
var seats: Dictionary = {}
var preferences: Dictionary = {}
var local_preference: String = ""
var state: MatchState
var command_quota: Dictionary = {}
var accumulator: float = 0.0
var _frame_usec: int = 0


func _ready() -> void:
	multiplayer.peer_connected.connect(_peer_changed)
	multiplayer.peer_disconnected.connect(_peer_left)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)


func host(port: int, title: String = "Лобби") -> Error:
	if online or port < 1 or port > 65535 or port == LanDiscovery.DISCOVERY_PORT:
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, 6)
	if error != OK:
		return error
	hosting = true
	online = true
	multiplayer.multiplayer_peer = peer
	var advertised := discovery.advertise(port, title)
	if not local_preference.is_empty():
		preferences[1] = local_preference
	lobby_changed.emit("Лобби открыто   ·   UDP %d" % port if advertised else "Лобби открыто. Доступен вход по IP и порту %d." % port)
	return OK


func join(address: String, port: int) -> Error:
	if online or address.is_empty() or port < 1 or port > 65535:
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		return error
	online = true
	multiplayer.multiplayer_peer = peer
	lobby_changed.emit("Подключение к %s…" % address)
	return OK


func leave() -> void:
	_reset()
	lobby_changed.emit("Сетевое подключение закрыто")


func _reset() -> void:
	discovery.stop_advertising()
	discovery.stop_searching()
	state = null
	online = false
	hosting = false
	playing = false
	seats.clear()
	preferences.clear()
	accumulator = 0.0
	command_quota.clear()
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func set_preference(role: String) -> void:
	if playing or role not in ["elf", "troll"]:
		return
	local_preference = role
	if hosting:
		preferences[1] = role
		_announce_preferences()
	elif online and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_prefer_role.rpc_id(1, role)


func _peer_changed(_peer_id: int) -> void:
	if hosting and not playing:
		_announce_preferences()


func _peer_left(peer_id: int) -> void:
	preferences.erase(peer_id)
	if not hosting:
		return
	if playing and seats.has(peer_id):
		_seat_left.rpc(int(seats[peer_id]))
	elif not playing:
		_announce_preferences.call_deferred()


@rpc("authority", "call_local", "reliable")
func _seat_left(player: int) -> void:
	if state != null:
		state.disconnected[player] = true


func _connected() -> void:
	lobby_changed.emit("Подключено. Выбери роль и дождись старта.")
	if not local_preference.is_empty():
		_prefer_role.rpc_id(1, local_preference)


@rpc("any_peer", "call_remote", "reliable")
func _prefer_role(role: String) -> void:
	if not hosting or playing or role not in ["elf", "troll"]:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not multiplayer.get_peers().has(peer_id):
		return
	preferences[peer_id] = role
	_announce_preferences()


func _lobby_members() -> PackedInt32Array:
	var people := multiplayer.get_peers()
	people.append(1)
	people.sort()
	return people


func _announce_preferences() -> void:
	if not hosting or playing:
		return
	var people := _lobby_members()
	var ready := 0
	var volunteers := 0
	for id: int in people:
		if preferences.has(id):
			ready += 1
			if preferences[id] == "troll":
				volunteers += 1
	var message := "Выбрали роль: %d/%d   ·   Хотят тролля: %d" % [ready, people.size(), volunteers]
	lobby_changed.emit(message)
	if people.size() > 1:
		_share_preferences.rpc(message)


@rpc("authority", "call_remote", "reliable")
func _share_preferences(message: String) -> void:
	if online and not playing:
		lobby_changed.emit(message)


func _connection_failed() -> void:
	_reset()
	lobby_changed.emit("Не удалось подключиться")


func _server_disconnected() -> void:
	var was_playing := playing
	_reset()
	if was_playing:
		closed.emit("Хозяин отключился")
	else:
		lobby_changed.emit("Хозяин отключился")


func can_start() -> bool:
	if not hosting or playing or multiplayer.get_peers().is_empty():
		return false
	for id: int in _lobby_members():
		if not preferences.has(id):
			return false
	return true


func assign_roles(people: PackedInt32Array, selected_roles: Dictionary, seed_value: int) -> Dictionary:
	var volunteers := PackedInt32Array()
	for id: int in people:
		if selected_roles.get(id) == "troll":
			volunteers.append(id)
	var candidates := volunteers if not volunteers.is_empty() else people
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var troll := candidates[random.randi_range(0, candidates.size() - 1)]
	var roles := {troll: 2}
	var elf := 1
	for id: int in people:
		if id == troll:
			continue
		roles[id] = elf
		elf = 3 if elf == 1 else elf + 1
	return roles


func begin(map_id: String, participants: int, seed_value: int) -> bool:
	if not can_start():
		return false
	var people := _lobby_members()
	var config := {
		"map": map_id, "seed": seed_value, "roles": assign_roles(people, preferences, seed_value),
		"bots": maxi(0, clampi(participants, 3, 7) - people.size()),
		"extra_humans": people.size() - 2
	}
	multiplayer.multiplayer_peer.refuse_new_connections = true
	discovery.stop_advertising()
	_begin_match.rpc(config)
	return true


@rpc("authority", "call_local", "reliable")
func _begin_match(config: Dictionary) -> void:
	seats = config["roles"]
	if not seats.has(multiplayer.get_unique_id()):
		return
	playing = true
	launch.emit(config)


func attach(simulation: MatchState) -> void:
	state = simulation
	accumulator = 0.0
	_frame_usec = Time.get_ticks_usec()


func local_player() -> int:
	return int(seats.get(multiplayer.get_unique_id(), 1))


func issue(command: Dictionary) -> bool:
	if not playing or state == null:
		return false
	if hosting:
		return _accept(1, command)
	_request.rpc_id(1, command)
	return true


func _process(delta: float) -> void:
	var players := multiplayer.get_peers().size() + 1 if hosting else 0
	if discovery.poll(players):
		server_list_changed.emit()
	if not playing or not hosting or state == null or not state.winner.is_empty():
		return
	var interval := 1.0 / state.ticks_per_second
	accumulator += delta
	while accumulator >= interval and state.winner.is_empty():
		state.step()
		_frame_usec = Time.get_ticks_usec()
		_advance.rpc(state.tick)
		accumulator -= interval


@rpc("any_peer", "call_remote", "reliable")
func _request(command: Dictionary) -> void:
	if not hosting or not playing or state == null:
		return
	var sender := multiplayer.get_remote_sender_id()
	if not seats.has(sender) or command.size() > 6:
		return
	var frame := state.tick / float(state.ticks_per_second)
	var quota: Dictionary = command_quota.get(sender, {})
	var second := floori(frame)
	if int(quota.get("second", -1)) != second:
		quota = {"second": second, "count": 0}
	if int(quota["count"]) >= 24:
		return
	quota["count"] += 1
	command_quota[sender] = quota
	if not _accept(sender, command):
		_rejected.rpc_id(sender)


func _accept(sender: int, command: Dictionary) -> bool:
	if not seats.has(sender):
		return false
	var player := int(seats[sender])
	if not state.apply_command(player, command):
		return false
	_command.rpc(player, command)
	return true


@rpc("authority", "call_remote", "reliable")
func _command(player: int, command: Dictionary) -> void:
	if playing and state != null:
		if not state.apply_command(player, command):
			_sync_failed()


@rpc("authority", "call_remote", "reliable")
func _advance(expected_tick: int) -> void:
	if not playing or state == null:
		return
	state.step()
	_frame_usec = Time.get_ticks_usec()
	if state.tick != expected_tick:
		_sync_failed()


@rpc("authority", "call_remote", "reliable")
func _rejected() -> void:
	command_rejected.emit()


func _sync_failed() -> void:
	_reset()
	closed.emit("Матч потерял синхронизацию")


func visual_alpha() -> float:
	if state == null:
		return 1.0
	return clampf(float(Time.get_ticks_usec() - _frame_usec) * state.ticks_per_second / 1000000.0, 0.0, 1.0)
