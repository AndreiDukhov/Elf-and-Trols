extends Node

const LanDiscovery := preload("res://network/lan_discovery.gd")
const MatchState := preload("res://simulation/match_state.gd")
const PlayerColors := preload("res://data/player_colors.gd")
const ElfAppearance := preload("res://data/elf_appearance.gd")
const MAP_LOAD_TIMEOUT_MS := 60_000
const START_DELAY_SECONDS := 5

signal lobby_changed(message: String)
signal voting_opened()
signal voting_updated(counts: Dictionary, submitted: int, total: int)
signal launch(settings: Dictionary)
signal match_started()
signal closed(message: String)
signal command_rejected()
signal server_list_changed()

var discovery := LanDiscovery.new()

var hosting: bool = false
var online: bool = false
var playing: bool = false
var seats: Dictionary = {}
var map_presets: Dictionary
var voting := false
var loading := false
var match_error := ""
var _loaded_peers: Dictionary = {}
var _load_deadline: int = 0
var _start_deadline: int
var _start_seconds: int = 0
var _start_config: Dictionary = {}
var _ballots: Dictionary = {}
var _vote_round := 0
var _vote_seed: int
var _participants: int
var state: MatchState
var command_quota: Dictionary = {}
var accumulator: float = 0.0
var _frame_usec: int = 0


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype.json"))
	map_presets = data["map"]["presets"]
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
	match_error = ""
	multiplayer.multiplayer_peer = peer
	var advertised := discovery.advertise(port, title)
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
	match_error = ""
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
	voting = false
	loading = false
	_start_seconds = 0
	_start_config.clear()
	_loaded_peers.clear()
	_ballots.clear()
	accumulator = 0.0
	command_quota.clear()
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _peer_changed(peer_id: int) -> void:
	if not hosting or playing or loading:
		return
	if voting:
		_open_vote.rpc_id(peer_id, _vote_round)
		_refresh_vote.call_deferred()
	else:
		_announce_lobby()


func _peer_left(peer_id: int) -> void:
	if not hosting:
		return
	if playing and seats.has(peer_id):
		_seat_left.rpc(int(seats[peer_id]))
	elif loading and seats.has(peer_id):
		_end_with_error("Игрок отключился перед стартом матча")
	elif voting:
		_ballots.erase(peer_id)
		_refresh_vote.call_deferred()
	elif not playing:
		_announce_lobby.call_deferred()


@rpc("authority", "call_local", "reliable")
func _seat_left(player: int) -> void:
	if state != null:
		state.disconnected[player] = true


func _connected() -> void:
	lobby_changed.emit("Подключено. Дождись начала голосования.")


func _lobby_members() -> PackedInt32Array:
	var people := multiplayer.get_peers()
	people.append(1)
	people.sort()
	return people


func _announce_lobby() -> void:
	if hosting and not playing and not voting and not loading:
		_show_lobby_size.rpc(_lobby_members().size())


@rpc("authority", "call_local", "reliable")
func _show_lobby_size(count: int) -> void:
	if online and not playing and not voting and not loading:
		var message := "ожидание игроков"
		if count > 1:
			message = "можно начать сессию" if hosting else "ожидание начала голосования"
		lobby_changed.emit("В лобби %d/7 · %s" % [count, message])


func _connection_failed() -> void:
	_reset()
	lobby_changed.emit("Не удалось подключиться")


func _server_disconnected() -> void:
	_end_with_error("Хозяин отключился")


func _end_with_error(message: String) -> void:
	_reset()
	match_error = message
	lobby_changed.emit(message)
	closed.emit(message)


func can_start() -> bool:
	return hosting and not playing and not voting and not loading and not multiplayer.get_peers().is_empty()


func begin_voting(participants: int, seed_value: int) -> bool:
	if not can_start():
		return false
	_participants = clampi(participants, 3, 7)
	_vote_seed = seed_value
	_ballots.clear()
	multiplayer.multiplayer_peer.refuse_new_connections = true
	discovery.stop_advertising()
	_open_vote.rpc(_vote_round + 1)
	_refresh_vote()
	return true


@rpc("authority", "call_local", "reliable")
func _open_vote(round_id: int) -> void:
	if online and not playing and not loading:
		_vote_round = round_id
		voting = true
		voting_opened.emit()


func submit_ballot(role: String, map_id: String, color_id: String = "", appearance: Dictionary = {}) -> bool:
	if not voting or not _valid_ballot(role, map_id, color_id):
		return false
	if hosting:
		return _record_ballot(1, role, map_id, color_id, appearance)
	if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return false
	_request_ballot.rpc_id(1, _vote_round, role, map_id, color_id, appearance)
	return true


@rpc("any_peer", "call_remote", "reliable")
func _request_ballot(round_id: int, role: String, map_id: String, color_id: String = "", appearance: Dictionary = {}) -> void:
	if hosting and round_id == _vote_round:
		_record_ballot(multiplayer.get_remote_sender_id(), role, map_id, color_id, appearance)


func _valid_ballot(role: String, map_id: String, color_id: String) -> bool:
	return role in ["elf", "troll"] and map_presets.has(map_id) and (color_id.is_empty() or PlayerColors.PALETTE.has(color_id))


func _record_ballot(peer_id: int, role: String, map_id: String, color_id: String, appearance: Dictionary) -> bool:
	if not hosting or not voting or not _valid_ballot(role, map_id, color_id) or _ballots.has(peer_id):
		return false
	if peer_id != 1 and not multiplayer.get_peers().has(peer_id):
		return false
	_ballots[peer_id] = {"role": role, "map": map_id, "color": color_id, "appearance": ElfAppearance.normalize(appearance)}
	_refresh_vote()
	return true


func _refresh_vote() -> void:
	if not hosting or not voting:
		return
	var people := _lobby_members()
	if people.size() < 2:
		cancel_voting()
		return
	var counts := {}
	var roles := {}
	for id: int in people:
		if not _ballots.has(id):
			continue
		var ballot: Dictionary = _ballots[id]
		var map_id: String = ballot["map"]
		counts[map_id] = int(counts.get(map_id, 0)) + 1
		roles[id] = ballot["role"]
	_update_vote.rpc(counts, roles.size(), people.size())
	if roles.size() == people.size():
		_start_voted_match(people, roles, counts)


@rpc("authority", "call_local", "reliable")
func _update_vote(counts: Dictionary, submitted: int, total: int) -> void:
	if voting:
		voting_updated.emit(counts, submitted, total)


func cancel_voting() -> void:
	if not hosting or not voting:
		return
	_ballots.clear()
	multiplayer.multiplayer_peer.refuse_new_connections = false
	discovery.advertise(discovery.game_port, discovery.lobby_name)
	_close_vote.rpc()
	_announce_lobby()


@rpc("authority", "call_local", "reliable")
func _close_vote() -> void:
	voting = false
	lobby_changed.emit("Запуск сессии отменён. Лобби открыто.")


func choose_map(counts: Dictionary, seed_value: int) -> String:
	var maps := map_presets.keys()
	maps.sort()
	var best := -1
	var leaders: Array[String] = []
	for map_id: String in maps:
		var count := int(counts.get(map_id, 0))
		if count > best:
			best = count
			leaders.clear()
		if count == best:
			leaders.append(map_id)
	var random := RandomNumberGenerator.new()
	random.seed = hash([seed_value, "map"])
	return leaders[random.randi_range(0, leaders.size() - 1)]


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


func _start_voted_match(people: PackedInt32Array, roles: Dictionary, counts: Dictionary) -> void:
	var assigned := assign_roles(people, roles, _vote_seed)
	var preferred_colors := {}
	var elf_looks := {}
	for id: int in people:
		var player: int = assigned[id]
		if player != 2:
			preferred_colors[player] = _ballots[id]["color"]
			elf_looks[player] = _ballots[id]["appearance"]
	var config := {
		"map": choose_map(counts, _vote_seed), "seed": _vote_seed, "roles": assigned,
		"colors": PlayerColors.assign(assigned.values(), preferred_colors), "elf_looks": elf_looks,
		"bots": maxi(0, _participants - people.size()),
		"extra_humans": people.size() - 2
	}
	_ballots.clear()
	_prepare_match.rpc(_vote_round, config)


@rpc("authority", "call_local", "reliable")
func _prepare_match(round_id: int, config: Dictionary) -> void:
	if not voting or round_id != _vote_round:
		return
	seats = config["roles"]
	if not seats.has(multiplayer.get_unique_id()):
		_end_with_error("Хозяин не назначил место в матче")
		return
	voting = false
	loading = true
	_loaded_peers.clear()
	_start_config = config
	_start_deadline = Time.get_ticks_msec() + START_DELAY_SECONDS * 1000
	_show_start_countdown(round_id, START_DELAY_SECONDS)


@rpc("authority", "call_local", "reliable")
func _show_start_countdown(round_id: int, seconds: int) -> void:
	if not loading or round_id != _vote_round or _start_config.is_empty():
		return
	_start_seconds = seconds
	lobby_changed.emit("Матч начнётся через %d с" % seconds)


@rpc("authority", "call_local", "reliable")
func _begin_map_load(round_id: int) -> void:
	if not loading or round_id != _vote_round or _start_config.is_empty():
		return
	var config := _start_config
	_start_config = {}
	_start_seconds = 0
	_load_deadline = Time.get_ticks_msec() + MAP_LOAD_TIMEOUT_MS
	lobby_changed.emit("Загрузка карты…")
	_load_scene.call_deferred(round_id, config)


func _load_scene(round_id: int, config: Dictionary) -> void:
	if loading and round_id == _vote_round:
		launch.emit(config)


func attach(simulation: MatchState) -> void:
	state = simulation
	accumulator = 0.0
	_frame_usec = Time.get_ticks_usec()
	if loading:
		_report_map_loaded.call_deferred(_vote_round)


func _report_map_loaded(round_id: int) -> void:
	if not loading or _start_seconds > 0 or state == null or round_id != _vote_round:
		return
	if hosting:
		_accept_map_loaded(1)
	else:
		_map_loaded.rpc_id(1, round_id)


@rpc("any_peer", "call_remote", "reliable")
func _map_loaded(round_id: int) -> void:
	if hosting and loading and _start_seconds == 0 and round_id == _vote_round:
		_accept_map_loaded(multiplayer.get_remote_sender_id())


func _accept_map_loaded(peer_id: int) -> void:
	if not seats.has(peer_id) or (peer_id != 1 and not multiplayer.get_peers().has(peer_id)):
		return
	_loaded_peers[peer_id] = true
	if _loaded_peers.size() == seats.size():
		_activate_match.rpc(_vote_round)


@rpc("authority", "call_local", "reliable")
func _activate_match(round_id: int) -> void:
	if not loading or state == null or round_id != _vote_round:
		return
	loading = false
	playing = true
	accumulator = 0.0
	_frame_usec = Time.get_ticks_usec()
	match_started.emit()


func fail_map_load(error: Error) -> void:
	_end_with_error("Godot не открыл сцену матча (%s)" % error_string(error))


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
	if loading:
		_step_launch()
		return
	if not playing or not hosting or state == null or not state.winner.is_empty():
		return
	var interval := 1.0 / state.ticks_per_second
	accumulator += delta
	while accumulator >= interval and state.winner.is_empty():
		state.step()
		_frame_usec = Time.get_ticks_usec()
		_advance.rpc(state.tick)
		accumulator -= interval


func _step_launch() -> void:
	var now := Time.get_ticks_msec()
	if _start_seconds > 0:
		if hosting:
			var seconds := ceili((_start_deadline - now) / 1000.0)
			if seconds <= 0:
				_begin_map_load.rpc(_vote_round)
			elif seconds != _start_seconds:
				_show_start_countdown.rpc(_vote_round, seconds)
	elif now >= _load_deadline:
		_end_with_error("Истекло время ожидания загрузки карты у игроков")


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
	_end_with_error("Матч потерял синхронизацию")


func visual_alpha() -> float:
	if state == null:
		return 1.0
	return clampf(float(Time.get_ticks_usec() - _frame_usec) * state.ticks_per_second / 1000000.0, 0.0, 1.0)
