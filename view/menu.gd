extends Control

const MATCH_SCENE := preload("res://view/match.tscn")

@onready var map_options: OptionButton = $Center/Panel/Margin/Content/Map/Size
@onready var menu_content: VBoxContainer = $Center/Panel/Margin/Content
@onready var role_options: OptionButton = $Center/Panel/Margin/Content/Role/Preference
@onready var lan: Node = get_node("/root/LanSession")
@onready var participants: SpinBox = $Center/Panel/Margin/Content/Participants/Count


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype.json"))
	var maps: Dictionary = data["map"]["presets"]
	for key: String in maps:
		var preset: Dictionary = maps[key]
		var dimension := int(preset["size"])
		var sites: Array = preset["hills"]
		map_options.add_item("%s  ·  %d×%d  ·  %d холмов" % [preset["name"], dimension, dimension, sites.size()])
		map_options.set_item_metadata(map_options.item_count - 1, key)
	map_options.select(0)
	role_options.add_item("Выбери роль")
	role_options.set_item_disabled(0, true)
	role_options.add_item("Хочу играть за эльфа")
	role_options.add_item("Хочу играть за тролля")
	var previous: String = lan.local_preference
	role_options.select(2 if previous == "troll" else 1 if previous == "elf" else 0)
	role_options.item_selected.connect(_role_selected)
	menu_content.get_node("Start").pressed.connect(_start_match)
	menu_content.get_node("NetworkActions/Host").pressed.connect(_host)
	menu_content.get_node("NetworkActions/Join").pressed.connect(_join)
	menu_content.get_node("NetworkActions/Begin").pressed.connect(_begin_lan)
	menu_content.get_node("NetworkActions/Leave").pressed.connect(_leave)
	lan.lobby_changed.connect(_network_status)
	lan.launch.connect(_start_lan_match)


func _start_match() -> void:
	_mount_match(int(participants.value) - 2, int(Time.get_ticks_usec()), str(map_options.get_selected_metadata()))


func _start_lan_match(settings: Dictionary) -> void:
	_mount_match(int(settings["bots"]), int(settings["seed"]), str(settings["map"]), true, int(settings["extra_humans"]))


func _mount_match(bots: int, seed_value: int, map_id: String, networked: bool = false, others: int = 0) -> void:
	var tree := get_tree()
	var match_view := MATCH_SCENE.instantiate()
	match_view.bot_count = bots
	match_view.map_seed = seed_value
	match_view.map_id = map_id
	match_view.online_match = networked
	match_view.extra_humans = others
	tree.root.add_child(match_view)
	tree.current_scene = match_view
	hide()
	queue_free()


func _host() -> void:
	var port := int(menu_content.get_node("NetworkAddress/Port").value)
	if lan.host(port) != OK:
		_network_status("Не удалось открыть лобби на этом порту")


func _join() -> void:
	var address: LineEdit = menu_content.get_node("NetworkAddress/Address")
	var port := int(menu_content.get_node("NetworkAddress/Port").value)
	if lan.join(address.text.strip_edges(), port) != OK:
		_network_status("Проверь адрес и порт")


func _leave() -> void:
	lan.leave()


func _begin_lan() -> void:
	lan.begin(str(map_options.get_selected_metadata()), int(participants.value), int(Time.get_ticks_usec()))


func _network_status(message: String) -> void:
	menu_content.get_node("NetworkStatus").text = message
	menu_content.get_node("Start").disabled = lan.online
	menu_content.get_node("NetworkActions/Host").disabled = lan.online
	menu_content.get_node("NetworkActions/Join").disabled = lan.online
	menu_content.get_node("NetworkActions/Leave").disabled = not lan.online
	menu_content.get_node("NetworkActions/Begin").disabled = not lan.can_start()


func _role_selected(index: int) -> void:
	if index > 0:
		lan.set_preference("troll" if index == 2 else "elf")
