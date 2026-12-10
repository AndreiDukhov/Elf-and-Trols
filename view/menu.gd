extends Control

const MATCH_SCENE := preload("res://view/match.tscn")
const SettingsPanel := preload("res://view/settings_panel.gd")
const StoneSkin := preload("res://view/stone_skin.gd")
const SessionSetup := preload("res://view/session_setup.gd")
const ElfCustomizer := preload("res://view/elf_customizer.gd")

var customizer: ElfCustomizer
var game_version := str(ProjectSettings.get_setting("application/config/version", ""))
@onready var server_browser: CenterContainer = $ServerBrowser
@onready var browser_content: VBoxContainer = $ServerBrowser/Panel/Margin/Content
@onready var server_list: ItemList = $ServerBrowser/Panel/Margin/Content/List
@onready var browser_join: Button = $ServerBrowser/Panel/Margin/Content/Actions/Join

@onready var menu_content: VBoxContainer = $Center/Panel/Margin/Content
@onready var setup: SessionSetup = $SessionSetup
@onready var lan: Node = get_node("/root/LanSession")
@onready var front: PanelContainer = $Front
@onready var participants: SpinBox = $Center/Panel/Margin/Content/Participants/Count


func _ready() -> void:
	theme = StoneSkin.theme()
	StoneSkin.title(menu_content.get_node("Title"))
	StoneSkin.title(browser_content.get_node("Title"))
	_style_front()
	var settings := SettingsPanel.new()
	add_child(settings)
	var actions := $Front/Inset/Content
	actions.get_node("Solo").pressed.connect(_open_setup.bind(false))
	actions.get_node("Lan").pressed.connect(_open_lan)
	actions.get_node("Customize").pressed.connect(_open_elf_customizer)
	actions.get_node("Settings").pressed.connect(settings.open_panel)
	actions.get_node("Quit").pressed.connect(func() -> void: get_tree().quit())
	menu_content.get_node("Back").pressed.connect(_back_from_lan)
	setup.configure(lan.map_presets)
	setup.confirmed.connect(_confirm_setup)
	setup.cancelled.connect(_cancel_setup)
	menu_content.get_node("NetworkActions/Host").pressed.connect(_host)
	menu_content.get_node("NetworkActions/Join").pressed.connect(_join)
	menu_content.get_node("NetworkActions/Begin").pressed.connect(_begin_lan)
	menu_content.get_node("NetworkActions/Leave").pressed.connect(_leave)
	lan.lobby_changed.connect(_network_status)
	lan.voting_opened.connect(_open_setup.bind(true))
	lan.voting_updated.connect(setup.update_counts)
	lan.launch.connect(_start_lan_match)
	lan.server_list_changed.connect(_refresh_server_list)
	$Version.text = "Версия %s" % game_version
	menu_content.get_node("Browse").pressed.connect(_open_server_browser)
	browser_content.get_node("Actions/Back").pressed.connect(_close_server_browser)
	browser_join.pressed.connect(_join_selected)
	server_list.item_selected.connect(func(index: int) -> void:
		browser_join.disabled = not _compatible_room(index))
	server_list.item_activated.connect(_join_room)
	if not lan.match_error.is_empty():
		_open_lan()
		_network_status(lan.match_error)
		lan.match_error = ""


func _style_front() -> void:
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color(0.018, 0.014, 0.013, 0.86)
	backing.border_color = Color("#805934")
	backing.border_width_right = 1
	front.add_theme_stylebox_override("panel", backing)
	var actions := $Front/Inset/Content
	StoneSkin.title(actions.get_node("Title"))
	var button_states := {
		"normal": [Color("#271f1c"), Color("#695039")],
		"hover": [Color("#493323"), Color("#d0a063")],
		"pressed": [Color("#57402e"), Color("#efd18d")],
		"disabled": [Color("#1c1919"), Color("#393232")],
	}
	for button: Node in actions.get_children():
		if not button is Button:
			continue
		button.add_theme_font_size_override("font_size", 19)
		button.add_theme_color_override("font_disabled_color", Color("#7d7670"))
		for state: String in button_states:
			var style := StyleBoxFlat.new()
			style.bg_color = button_states[state][0]
			style.border_color = button_states[state][1]
			style.set_border_width_all(1)
			style.border_width_left = 3
			style.content_margin_left = 17
			style.set_corner_radius_all(3)
			button.add_theme_stylebox_override(state, style)
	var plaque := StyleBoxFlat.new()
	plaque.bg_color = Color(0.04, 0.03, 0.025, 0.84)
	plaque.set_corner_radius_all(4)
	$Version.add_theme_stylebox_override("normal", plaque)


func _open_elf_customizer() -> void:
	if customizer == null:
		customizer = ElfCustomizer.new()
		add_child(customizer)
		customizer.closed.connect(front.show)
	front.hide()
	customizer.open()


func _open_lan() -> void:
	front.hide()
	$Center.show()


func _back_from_lan() -> void:
	if lan.online:
		lan.leave()
	$Center.hide()
	front.show()


func _open_setup(networked: bool) -> void:
	front.hide()
	$Center.hide()
	setup.open(networked, lan.hosting)


func _close_setup() -> void:
	setup.hide()
	if setup.networked:
		$Center.show()
	else:
		front.show()


func _confirm_setup(role: String, map_id: String, color_id: String) -> void:
	if setup.networked:
		var preferences := get_node("/root/PlayerSettings")
		if not lan.submit_ballot(role, map_id, color_id, preferences.elf_appearance):
			setup.set_submitted(false)
		return
	_mount_match(int(setup.solo_participants.value) - 2, int(Time.get_ticks_usec()), map_id, false, 0,
		2 if role == "troll" else 1, {1: color_id})


func _cancel_setup() -> void:
	if not setup.networked:
		_close_setup()
	elif lan.hosting and lan.voting:
		lan.cancel_voting()
	else:
		lan.leave()


func _start_lan_match(settings: Dictionary) -> void:
	_mount_match(int(settings["bots"]), int(settings["seed"]), str(settings["map"]), true, int(settings["extra_humans"]),
		1, settings["colors"], settings.get("elf_looks", {}))


func _mount_match(bots: int, seed_value: int, map_id: String, networked: bool, others: int, starting_player: int = 1, colors: Dictionary = {}, looks: Dictionary = {}) -> void:
	var tree := get_tree()
	var match_view := MATCH_SCENE.instantiate()
	match_view.bot_count = bots
	match_view.map_seed = seed_value
	match_view.map_id = map_id
	match_view.online_match = networked
	match_view.solo_test_mode = not networked and setup.test_mode.button_pressed
	match_view.extra_humans = others
	match_view.starting_player = starting_player
	match_view.elf_colors = colors
	match_view.elf_looks = looks
	var error := tree.change_scene_to_node(match_view)
	if error != OK:
		match_view.queue_free()
		if networked:
			lan.fail_map_load(error)
		else:
			_network_status("Godot не открыл сцену матча (%s)" % error_string(error))


func _host() -> void:
	var port := int(menu_content.get_node("NetworkAddress/Port").value)
	var name_field: LineEdit = menu_content.get_node("LobbyName")
	var title := name_field.text.strip_edges()
	if lan.host(port, title if not title.is_empty() else "Лобби") != OK:
		_network_status("Не удалось открыть лобби на этом порту")


func _join() -> void:
	var address: LineEdit = menu_content.get_node("NetworkAddress/Address")
	var port := int(menu_content.get_node("NetworkAddress/Port").value)
	if lan.join(address.text.strip_edges(), port) != OK:
		_network_status("Проверь адрес и порт")


func _open_server_browser() -> void:
	$Center.hide()
	server_browser.show()
	if lan.discovery.search():
		_refresh_server_list()
	else:
		browser_content.get_node("Status").text = "Не удалось начать поиск по локальной сети."


func _close_server_browser() -> void:
	lan.discovery.stop_searching()
	server_list.clear()
	browser_join.disabled = true
	server_browser.hide()
	$Center.show()


func _refresh_server_list() -> void:
	if not server_browser.visible:
		return
	var selected := server_list.get_selected_items()
	var selected_id: String = server_list.get_item_metadata(selected[0]) if not selected.is_empty() else ""
	server_list.clear()
	browser_join.disabled = true
	var rooms: Dictionary = lan.discovery.rooms
	var ids := rooms.keys()
	ids.sort()
	for id: String in ids:
		var room: Dictionary = rooms[id]["room"]
		var index := server_list.add_item("%s  ·  %d/7  ·  v%s" % [room["name"], room["players"], room["version"]])
		server_list.set_item_metadata(index, id)
		var details := "%s:%d" % [room["address"], room["port"]]
		if room["version"] != game_version:
			details += " · Требуется версия %s" % room["version"]
			server_list.set_item_custom_fg_color(index, Color(0.65, 0.65, 0.65))
		elif int(room["players"]) >= 7:
			details += " · Лобби заполнено"
		server_list.set_item_tooltip(index, details)
		if id == selected_id:
			server_list.select(index)
			browser_join.disabled = not _compatible_room(index)
	browser_content.get_node("Status").text = "Поиск в локальной сети… Открытых лобби пока нет." if ids.is_empty() else "Выбери лобби и нажми «Войти в лобби»."


func _compatible_room(index: int) -> bool:
	var id: String = server_list.get_item_metadata(index)
	var lobby: Dictionary = lan.discovery.rooms.get(id, {})
	if lobby.is_empty():
		return false
	var room: Dictionary = lobby["room"]
	return room["version"] == game_version and int(room["players"]) < 7


func _join_selected() -> void:
	var selected := server_list.get_selected_items()
	if not selected.is_empty():
		_join_room(selected[0])


func _join_room(index: int) -> void:
	if not _compatible_room(index):
		return
	var id: String = server_list.get_item_metadata(index)
	var room: Dictionary = lan.discovery.rooms[id]["room"]
	_close_server_browser()
	if lan.join(room["address"], int(room["port"])) != OK:
		_network_status("Не удалось подключиться к лобби")


func _leave() -> void:
	lan.leave()


func _begin_lan() -> void:
	lan.begin_voting(int(participants.value), int(Time.get_ticks_usec()))


func _network_status(message: String) -> void:
	if setup.visible and setup.networked:
		if lan.loading:
			setup.show_loading(message)
		elif not lan.voting:
			_close_setup()
	menu_content.get_node("NetworkStatus").text = message
	menu_content.get_node("Browse").disabled = lan.online
	menu_content.get_node("LobbyName").editable = not lan.online
	menu_content.get_node("NetworkActions/Host").disabled = lan.online
	menu_content.get_node("NetworkActions/Join").disabled = lan.online
	menu_content.get_node("NetworkActions/Leave").disabled = not lan.online
	menu_content.get_node("NetworkActions/Begin").disabled = not lan.can_start()
