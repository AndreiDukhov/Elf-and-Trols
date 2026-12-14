extends CenterContainer

signal back_requested
signal create_requested
signal direct_requested
signal join_requested(address: String, port: int, title: String)

const TitleTheme := preload("res://view/title_theme.gd")
@onready var lan = get_node("/root/LanSession")
@onready var servers: Tree = %Servers
@onready var occupancy: OptionButton = %Occupancy
var version := str(ProjectSettings.get_setting("application/config/version", ""))
var search_ok := false
var refresh_timer := Timer.new()


func _ready() -> void:
	theme = TitleTheme.theme()
	$Panel.add_theme_stylebox_override("panel",TitleTheme.panel(21))
	TitleTheme.StoneSkin.title($Panel/Body/Header/Title)
	for label in ["Все серверы","Есть места","Заполненные"]:
		occupancy.add_item(label)
	for i in 3:
		servers.set_column_title(i, ["Название", "Игроки", "Версия"][i])
		servers.set_column_expand(i, i == 0)
		servers.set_column_custom_minimum_width(i, [90, 68, 68][i])
	servers.item_selected.connect(_selection_changed)
	servers.item_activated.connect(_join_selected)
	%Join.pressed.connect(_join_selected)
	%Back.pressed.connect(func(): back_requested.emit())
	%Create.pressed.connect(func(): create_requested.emit())
	%Direct.pressed.connect(func(): direct_requested.emit())
	%Filter.toggled.connect(func(on: bool): %Filters.visible = on)
	%SearchName.text_changed.connect(func(_value: String): refresh_list())
	occupancy.item_selected.connect(func(_index: int): refresh_list())
	%Compatible.toggled.connect(func(_value: bool): refresh_list())
	%Refresh.pressed.connect(request_refresh)
	lan.server_list_changed.connect(refresh_list)
	refresh_timer.one_shot = true
	refresh_timer.wait_time = 1.3
	refresh_timer.timeout.connect(refresh_list)
	add_child(refresh_timer)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var room := get_viewport_rect().size
	var side := clampf(room.y - 62, 400, 610)
	$Panel.custom_minimum_size = Vector2(minf(room.x - 24, side), side)


func open() -> void:
	show()
	request_refresh()
	%Filter.grab_focus()


func close() -> void:
	hide()
	refresh_timer.stop()
	lan.discovery.stop_searching()
	servers.clear()


func request_refresh() -> void:
	search_ok = lan.discovery.search()
	if search_ok:
		refresh_timer.start()
	refresh_list()


func _matches(room: Dictionary) -> bool:
	var name_filter := str(%SearchName.text).strip_edges().to_lower()
	var players := int(room.players)
	return (name_filter.is_empty() or name_filter in str(room.name).to_lower()) \
		and (occupancy.selected != 1 or players < 7) and (occupancy.selected != 2 or players >= 7) \
		and (not %Compatible.button_pressed or room.version == version)


func refresh_list() -> void:
	if not visible:
		return
	var current := servers.get_selected()
	var previous := str(current.get_metadata(0)) if current != null else ""
	servers.clear()
	var base := servers.create_item()
	var rooms: Dictionary = lan.discovery.rooms
	var ids := rooms.keys()
	ids.sort_custom(func(a, b): return str(rooms[a].room.name).naturalnocasecmp_to(str(rooms[b].room.name)) < 0)
	var count := 0
	for id in ids:
		var room: Dictionary = rooms[id].room
		if not _matches(room):
			continue
		count += 1
		var row := servers.create_item(base)
		row.set_metadata(0,id)
		row.set_text(0,room.name)
		row.set_text(1,"%d / 7" % int(room.players))
		row.set_text(2,room.version)
		var reason := _unavailable(room)
		for col in 3:
			row.set_tooltip_text(col,"%s:%d" % [room.address, room.port] if reason.is_empty() else reason)
			if not reason.is_empty():
				row.set_custom_color(col, Color("#a49a8e"))
		if id == previous:
			row.select(0)
	var active: bool = not str(%SearchName.text).strip_edges().is_empty() or occupancy.selected != 0 or %Compatible.button_pressed
	%Filter.text = "Фильтр  •" if active else "Фильтр"
	%Empty.visible = count == 0
	%Empty.text = "Нет серверов по этому фильтру" if active else "Нет открытых серверов"
	if not search_ok:
		%Empty.text = "Поиск в локальной сети недоступен"
	%Status.text = "Обновление списка…" if search_ok and not refresh_timer.is_stopped() else "Серверов в списке: %d" % count
	_selection_changed()


func _unavailable(room: Dictionary) -> String:
	if room.version != version:
		return "Версии игры различаются"
	return "Все места заняты" if int(room.players) >= 7 else ""


func _selected_room() -> Dictionary:
	var selected := servers.get_selected()
	if selected == null:
		return {}
	return lan.discovery.rooms.get(selected.get_metadata(0), {}).get("room", {})


func _selection_changed() -> void:
	var room := _selected_room()
	%Join.visible = not room.is_empty()
	var reason := _unavailable(room) if not room.is_empty() else ""
	%Join.disabled = room.is_empty() or not reason.is_empty()
	%Join.tooltip_text = reason
	if not reason.is_empty():
		%Status.text = reason


func _join_selected() -> void:
	var room := _selected_room()
	if not room.is_empty() and _unavailable(room).is_empty():
		join_requested.emit(room.address, int(room.port), room.name)
