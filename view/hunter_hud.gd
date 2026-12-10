extends PanelContainer

const MatchState = preload("res://simulation/match_state.gd")
const RtsIcon = preload("res://view/rts_icon.gd")
const Unit = preload("res://simulation/unit_state.gd")

signal cast_requested(key: String)
signal action_requested(key: String)

var state: MatchState
var abilities: Dictionary = {}
var elf_abilities: Dictionary = {}
var champion_abilities: Dictionary = {}
var champion_grid: GridContainer
@onready var bindings: Node = get_node("/root/PlayerSettings")
var actions: Dictionary = {}
var combat_grid: GridContainer
var combat_cells: Dictionary = {}
var hunter_grid: GridContainer
var elf_grid: GridContainer
var building_panel: VBoxContainer
var building_actions: Dictionary = {}
var heading: Label
var stats: Dictionary = {}
var stats_grid: HBoxContainer


func configure(simulation: MatchState, stat_row: HBoxContainer) -> void:
	state = simulation
	stats_grid = stat_row
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	heading = _label("Способности", 13, Color("#deccb2"))
	box.add_child(heading)
	preload("res://view/stone_skin.gd").title(heading)
	combat_grid = _action_grid(box)
	combat_grid.columns = 5
	for entry: Array in [
		["move_order", "Идти", "Укажи точку перемещения."],
		["stop_order", "Стоп", "Остановиться и сбросить очередь приказов."],
		["attack_move", "Атака по пути", "Укажи точку. Бойцы вступят в бой с видимыми врагами и продолжат маршрут."],
		["hero_skills", "Книга навыков", "Изучить или усилить способность."],
		["hero_stats", "Характеристики", "Распределить очки или купить улучшение за золото."],
	]:
		var key: String = entry[0]
		var mark: String = {"hero_skills": "rune", "hero_stats": "upgrade"}.get(key, key)
		var cell := _icon_cell(combat_grid, mark, "", 42)
		cell["button"].pressed.connect(action_requested.emit.bind(key))
		cell["title"] = entry[1]
		cell["hint"] = entry[2]
		combat_cells[key] = cell
	hunter_grid = _action_grid(box)
	hunter_grid.columns = 4
	elf_grid = _action_grid(box)
	champion_grid = _action_grid(box)
	building_panel = VBoxContainer.new()
	building_panel.add_theme_constant_override("separation", 3)
	box.add_child(building_panel)
	_building_action("upgrade", "Улучшить [4]")
	_building_action("gate", "Ворота [8]")
	_building_action("research_menu", "Исследования")
	_building_action("specialize_menu", "Специализация")
	_building_action("engineer_menu", "Заказать инженеров")
	_building_action("infantry_menu", "Нанять воинов")
	_building_action("champion_menu", "Призвать героя")
	_building_action("wolf_menu", "Нанять волков")
	_building_action("summon_goblins", "Призвать гоблинов")
	var summon: Button = building_actions["summon_goblins"]
	summon.icon = RtsIcon.roster_image("goblin_wave")
	summon.add_theme_constant_override("icon_max_width", 26)
	_building_action("clear_building_queue", "Очистить очередь")
	building_actions["clear_building_queue"].hide()
	_building_action("woodcutter_menu", "Нанять лесорубов")
	_building_action("shop_menu", "Открыть лавку")
	for key: String in state.content["hero"]["abilities"]:
		var definition := state.ability_definition(2, key)
		abilities[key] = _ability_cell(hunter_grid, key, definition["key"], 43)
	var controls: Array[Array] = [
		["build", "camp", "9", "Строительство\nОткрывает каталог сооружений."],
		["repair", "stat:regen", "", "Ремонт\nВыбери повреждённое союзное сооружение."],
	]
	for entry: Array in controls:
		_add_action(entry)
	for key: String in state.content["elf_abilities"]:
		elf_abilities[key] = _ability_cell(elf_grid, key, state.content["elf_abilities"][key]["key"], 33)
	_add_action(["remove", "remove", "3", "Снос\nВыбери своё сооружение для сноса."])
	_add_action(["ping", "signal", "", "Сигнал\nУкажи точку на карте для союзников."])
	for key: String in state.content["champion_abilities"]:
		champion_abilities[key] = _ability_cell(champion_grid, key, state.content["champion_abilities"][key]["key"], 43)

	_add_stat("power", "Урон за удар")
	_add_stat("tempo", "Скорость атаки")
	_add_stat("armor", "Броня")
	_add_stat("regen", "Регенерация здоровья")
	_add_stat("move", "Скорость передвижения")
	_add_stat("mana", "Регенерация маны")
	_add_stat("work", "Время строительства")


func _action_grid(parent: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	parent.add_child(grid)
	return grid


func _ability_cell(parent: GridContainer, key: String, shortcut: String, height: int) -> Dictionary:
	var cell := _icon_cell(parent, "ability:" + key, shortcut, height)
	cell["button"].pressed.connect(cast_requested.emit.bind(key))
	return cell


func _add_action(entry: Array) -> void:
	var cell := _icon_cell(elf_grid, entry[1], entry[2], 33)
	cell["button"].tooltip_text = entry[3]
	cell["button"].pressed.connect(action_requested.emit.bind(entry[0]))
	actions[entry[0]] = cell


func _icon_cell(parent: GridContainer, mark: String, shortcut: String, height: int) -> Dictionary:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(44, height)
	button.add_theme_stylebox_override("normal", _tile(Color("#3a3437"), Color("#82684d")))
	button.add_theme_stylebox_override("hover", _tile(Color("#554538"), Color("#c1996a")))
	button.add_theme_stylebox_override("pressed", _tile(Color("#705437"), Color("#e1b67c")))
	button.add_theme_stylebox_override("disabled", _tile(Color("#2e292c"), Color("#5b4e44")))
	parent.add_child(button)
	var icon := RtsIcon.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2((44.0 - height) * 0.5 + 3.0, 3.0)
	icon.size = Vector2.ONE * (height - 7.0)
	icon.show_mark(mark)
	button.add_child(icon)
	var hotkey := _label(shortcut, 11, Color("#e3e3d5"))
	hotkey.position = Vector2(3, 0)
	button.add_child(hotkey)
	var badge := _label("", 10, Color("#e8d6a5"))
	badge.position = Vector2(27, height - 17)
	button.add_child(badge)
	return {"button": button, "icon": icon, "badge": badge, "hotkey": hotkey}


func refresh(player_id: int, selected_id: int, enabled: bool, building_cell: Vector2i, squad_only: bool = false, combat_selection: bool = false, aimed: String = "") -> void:
	visible = enabled
	var building: Dictionary = state.buildings.get(building_cell, {})
	var troll := player_id == 2
	var show_building: bool = not building.is_empty() and (not troll or building.get("kind") == "hunter_camp")
	var hero_controls := state.warband.champions.has(player_id)
	heading.text = state.content["buildings"][building["kind"]]["name"] if show_building else "Приказы и способности"
	combat_grid.visible = combat_selection
	for key: String in combat_cells:
		var cell: Dictionary = combat_cells[key]
		var shortcut: String = bindings.binding_label({"hero_skills": "menu_top", "hero_stats": "menu_secondary"}.get(key, key))
		cell["button"].visible = selected_id == 2 or key not in ["hero_skills", "hero_stats"]
		if key == "hero_skills" or key == "hero_stats":
			var points := state.hero.ability_points if key == "hero_skills" else state.hero.stat_points
			cell["badge"].text = str(points) if points > 0 else ""
		cell["hotkey"].text = shortcut
		cell["button"].tooltip_text = "%s  [%s]\n%s" % [cell["title"], shortcut, cell["hint"]]
		cell["button"].modulate = Color("#ffc989") if key == aimed else Color.WHITE
	hunter_grid.visible = troll and selected_id == player_id and not show_building and not squad_only
	elf_grid.visible = not troll and not hero_controls and not show_building and not squad_only
	champion_grid.visible = hero_controls and not show_building and not squad_only
	if combat_selection:
		heading.text = "Приказы отряда" if squad_only else "Приказы и способности"
	elif squad_only:
		heading.text = "Отряд"
	for key: String in actions:
		var shortcut: String = {"build": "menu_top", "remove": "demolish"}.get(key, key)
		var hotkey: Label = actions[key]["hotkey"]
		hotkey.text = bindings.binding_label(shortcut)
	building_panel.visible = show_building
	if show_building:
		_refresh_building_actions(player_id, building, building_cell)
	var building_armor := state.building_armor(building) if not building.is_empty() else 0.0
	var visible_stats: Array[String] = []
	var show_building_armor: bool = not building.is_empty() and (
		building_armor > 0.0 or state.content["buildings"][building["kind"]].has("armor")
	)
	if show_building_armor:
		visible_stats = ["armor"]
		_set_armor(building_armor, state.building_armor_reduction(building, false))
	elif selected_id == 2:
		visible_stats = ["power", "tempo", "armor", "regen", "move"]
	elif selected_id != 0:
		visible_stats = ["move", "mana", "work"]
		if state.warband.champions.has(selected_id):
			visible_stats.erase("work")
	stats_grid.visible = not visible_stats.is_empty()
	for stat: String in stats:
		stats[stat]["tile"].visible = stat in visible_stats
	if selected_id != 0:
		_set_stat("move", "%.1f" % state.movement_speed(selected_id), "%.2f кл/с" % state.movement_speed(selected_id))
		if selected_id == 2:
			_set_stat("power", str(snappedf(state.hunter_attack_power(), 0.1)), "%.1f за удар" % state.hunter_attack_power())
			_set_stat("tempo", "%.2f" % state.hunter_attack_speed(), "%.2f удара/с" % state.hunter_attack_speed())
			if not show_building_armor:
				_set_armor(state.hunter_armor(), minf(0.85, state.hunter_armor_reduction()))
			_set_stat("regen", str(snappedf(state.hunter_regeneration(), 0.1)), "%.1f ХП/с" % state.hunter_regeneration())
		else:
			var mana := float(state.content["simulation"]["elf_mana_per_second"])
			var construction_time := float(state.construction_ticks) / state.ticks_per_second
			_set_stat("mana", "%.1f" % mana, "%.1f маны/с" % mana)
			_set_stat("work", "%.1f" % construction_time, "%.1f с после подхода" % construction_time)
	if not enabled or show_building or squad_only:
		return
	var cells := abilities if troll else (champion_abilities if hero_controls else elf_abilities)
	for key: String in cells:
		_refresh_ability(player_id, key, cells[key])


func _building_action(key: String, text: String) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 24
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_stylebox_override("normal", _tile(Color("#3a3437"), Color("#82684d")))
	button.add_theme_stylebox_override("hover", _tile(Color("#554538"), Color("#c1996a")))
	button.add_theme_stylebox_override("disabled", _tile(Color("#2e292c"), Color("#5b4e44")))
	button.pressed.connect(action_requested.emit.bind(key))
	building_panel.add_child(button)
	building_actions[key] = button


func _refresh_building_actions(player_id: int, building: Dictionary, cell: Vector2i) -> void:
	var owner := int(building["owner"])
	var kind: String = building["kind"]
	var own := owner == player_id
	var definition: Dictionary = state.content["buildings"][kind]
	building_actions["upgrade"].visible = own and (definition.has("upgrade_cost") or definition.has("upgrade_cost_per_level"))
	building_actions["gate"].visible = own and kind == "gate"
	building_actions["research_menu"].visible = own and kind == "research"
	building_actions["specialize_menu"].visible = own and kind == "tower" and int(building["level"]) == 1
	building_actions["engineer_menu"].visible = own and kind == "repair"
	building_actions["infantry_menu"].visible = own and kind == "barracks"
	building_actions["champion_menu"].visible = own and kind == "barracks" and int(building["level"]) >= 3
	building_actions["wolf_menu"].visible = own and kind == "hunter_camp"
	var summon: Button = building_actions["summon_goblins"]
	var rules: Dictionary = state.content["military"]["goblins"]
	summon.visible = own and kind == "hunter_camp" and int(building["level"]) >= int(rules["unlock_level"])
	if summon.visible:
		var remaining := state.goblin_wave_remaining()
		var reason := state.goblin_wave_error()
		summon.disabled = not reason.is_empty()
		summon.text = "Призвать гоблинов" if remaining == 0 else "Гоблины через %d с" % ceili(float(remaining) / state.ticks_per_second)
		var hint := "Гоблины одним отрядом идут к флажку на холме и атакуют сами. Перезарядка · %d с." % int(rules["cooldown"])
		summon.tooltip_text = hint if reason.is_empty() else hint + "\n" + reason
	var clear: Button = building_actions["clear_building_queue"]
	clear.visible = own and (state.upgrades.has(cell) or state.building_orders.has(cell))
	if clear.visible:
		clear.tooltip_text = "Отменить текущую работу и очередь · %s\nРесурсы за все отменённые заказы вернутся." % bindings.binding_label("clear_queue")
	building_actions["woodcutter_menu"].visible = own and kind == "mill"
	building_actions["shop_menu"].visible = own and kind == "elf_shop"


func _refresh_ability(player_id: int, key: String, cell: Dictionary) -> void:
	var unit: Unit = state.units[player_id]
	var definition := state.ability_definition(player_id, key)
	var rank := state.ability_rank(player_id, key)
	var shortcut: String = bindings.binding_label(state.ability_set(player_id) + ":" + key)
	cell["hotkey"].text = shortcut
	var remains := maxi(0, int(unit.cooldowns.get(key, 0)) - state.tick)
	var error := state.ability_error(player_id, key)
	var icon: RtsIcon = cell["icon"]
	icon.modulate = Color.WHITE if error.is_empty() else Color("#778581")
	var badge: Label = cell["badge"]
	var count := ceili(float(remains) / state.ticks_per_second)
	badge.text = str(count) if remains > 0 else (str(rank) if rank > 0 else "—")
	var tip := "%s   [%s]\n%s\nМана: %d   ·   Перезарядка: %.1f с" % [
		definition["name"], shortcut, definition["description"], int(definition["mana"]),
		state.ability_cooldown(player_id, key)
	]
	if definition.has("range"):
		tip += "\nДальность: %s клеток" % float(definition["range"])
	if definition.has("duration"):
		tip += "\nДлительность: %s с" % float(definition["duration"])
	if rank == 0:
		tip += "\nТребуется уровень %d. Изучение в меню «Навыки»." % int(definition["requires"])
	elif remains > 0:
		tip += "\nОсталось %.1f с" % (float(remains) / state.ticks_per_second)
	elif not error.is_empty():
		tip += "\n" + error
	var button: Button = cell["button"]
	if button.tooltip_text != tip:
		button.tooltip_text = tip


func _add_stat(key: String, title: String) -> void:
	var tile := PanelContainer.new()
	tile.add_theme_stylebox_override("panel", _tile(Color("#2e282b"), Color("#685344")))
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(row)
	var mark := RtsIcon.new()
	mark.custom_minimum_size = Vector2(20, 20)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.show_mark("ability:hasten" if key == "work" else "stat:" + key)
	row.add_child(mark)
	var value := _label("", 12, Color("#e1e8ce"))
	row.add_child(value)
	stats_grid.add_child(tile)
	stats[key] = {"tile": tile, "value": value, "title": title}


func _set_armor(armor: float, reduction: float) -> void:
	var percent := reduction * 100.0
	_set_stat("armor", "%.0f" % armor, "%.0f\nСнижает входящий физический урон на %.1f%%.\nИз 100 единиц физического урона проходит %.1f." % [
		armor, percent, 100.0 - percent
	])


func _set_stat(key: String, text: String, description: String) -> void:
	var tile: PanelContainer = stats[key]["tile"]
	var value: Label = stats[key]["value"]
	value.text = text
	tile.tooltip_text = "%s  ·  %s" % [stats[key]["title"], description]


func _label(text: String, size_value: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size_value)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _tile(color: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	return style
