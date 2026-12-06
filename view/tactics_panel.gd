extends PanelContainer

const MatchState := preload("res://simulation/match_state.gd")
const Icon := preload("res://view/rts_icon.gd")
const StoneSkin := preload("res://view/stone_skin.gd")

signal action(command: String, option: String)

var state: MatchState
var player: int = 1
var mode: String = ""
var anchor := Vector2i(-1, -1)
var title: Label
var stat_switch: Button
var grid: GridContainer
var choices: Dictionary = {}
@onready var bindings: Node = get_node("/root/PlayerSettings")

const TITLES := {
	"build": "Строительство", "skills": "Способности", "stats": "Характеристики", "stat_shop": "Характеристики",
	"research": "Исследовательский центр", "elf_shop": "Лавка людей",
	"specialize": "Специализация башни", "engineers": "Казарма инженеров", "woodcutters": "Наём лесорубов", "infantry": "Наём пехоты", "wolves": "Наём волков", "champions": "Призыв героя"
}
const STAT_LABELS := {
	"power": "Сила атаки", "health": "Максимум ХП", "armor": "Броня", "mana": "Максимум маны",
	"attack_speed": "Темп атаки", "regeneration": "Регенерация ХП", "move_speed": "Скорость движения", "magic_power": "Магическая сила",
	"magic_resist": "Сопротивление магии", "mana_regeneration": "Регенерация маны"
}


func configure(simulation: MatchState) -> void:
	state = simulation
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	title = Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 19)
	StoneSkin.title(title)
	header.add_child(title)
	stat_switch = Button.new()
	stat_switch.focus_mode = Control.FOCUS_NONE
	stat_switch.pressed.connect(_switch_stat_mode)
	header.add_child(stat_switch)
	var close := Button.new()
	close.text = "×"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_panel)
	header.add_child(close)
	var scrolling := ScrollContainer.new()
	scrolling.custom_minimum_size = Vector2(0, 205)
	scrolling.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scrolling)
	grid = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	scrolling.add_child(grid)
	hide()


func close_panel() -> void:
	mode = ""
	hide()


func open_panel(next_mode: String, player_id: int, building_anchor: Vector2i = Vector2i(-1, -1)) -> void:
	if next_mode == mode and player_id == player and anchor == building_anchor:
		close_panel()
		return
	mode = next_mode
	player = player_id
	anchor = building_anchor
	for child: Node in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	choices.clear()
	var data: Dictionary
	match mode:
		"build":
			data = state.content["buildings"]
		"skills":
			data = state.abilities_for(player)
		"stats", "stat_shop":
			data = state.content["hero"]["stats"]
		"research":
			data = state.content["research"]
		"elf_shop":
			data = state.content["elf_supplies"]
		"engineers":
			data = state.content["engineers"]["tiers"]
		"woodcutters":
			data = state.content["forestry"]["tiers"]
		"infantry":
			data = state.content["military"]["infantry"]["tiers"]
		"wolves":
			data = {"wolf": state.content["military"]["wolves"]}
		"champions":
			for id: int in state.units:
				if id != player and id != 2 and not state._bots.has(id):
					data[str(id)] = true
		"specialize":
			data = state.content["buildings"]
	var ordered := data.keys()
	if mode == "build":
		for key: String in ["wall", "tower", "gate", "camp"]:
			ordered.erase(key)
			ordered.push_front(key)
	for key: String in ordered:
		if mode == "build" and state.build_kind("build:" + key).is_empty():
			continue
		if mode == "specialize" and not data[key].get("specialization", false):
			continue
		_add_choice(key, false)
		if mode == "skills" and player == 2:
			_add_choice(key, true)
	if mode == "skills" and player == 2:
		for key: String in state.content["hero"]["passives"]:
			_add_choice(key, true)
	show()
	refresh()


func _add_choice(key: String, learn: bool) -> void:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 54)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 13)
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.pressed.connect(_choose.bind("learn" if learn else mode, key))
	grid.add_child(button)
	var id := "+" + key if learn else key
	choices[id] = button
	if mode == "build":
		var definition: Dictionary = state.content["buildings"][key]
		var mark := Icon.new()
		mark.position = Vector2(6, 11)
		mark.size = Vector2(25, 29)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(mark)
		mark.show_mark("tower" if definition.has("damage") or key == "watch" else (key if key in ["wall", "gate"] else "camp"))
		button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if mode == "elf_shop":
		var mark := Icon.new()
		mark.position = Vector2(6, 9)
		mark.size = Vector2(28, 32)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.show_mark(state.content["elf_supplies"][key]["icon"])
		button.add_child(mark)
		button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if mode == "skills" and not learn:
		var mark := Icon.new()
		mark.position = Vector2(6, 7)
		mark.size = Vector2(26, 26)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(mark)
		mark.show_mark("ability:" + key)
		button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var cooldown := ProgressBar.new()
		cooldown.name = "Cooldown"
		cooldown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cooldown.show_percentage = false
		cooldown.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		cooldown.offset_top = -4
		button.add_child(cooldown)


func refresh() -> void:
	if mode in ["research", "engineers", "specialize", "elf_shop", "woodcutters", "infantry", "wolves", "champions"] and anchor.x >= 0 and not state.buildings.has(anchor):
		close_panel()
	if mode == "specialize" and anchor.x >= 0:
		var tower := state.building_at(anchor)
		if tower.get("kind") != "tower" or int(tower.get("level", 0)) != 1:
			close_panel()
	if mode.is_empty():
		return
	var heading: String = TITLES[mode]
	if mode == "champions" and choices.is_empty():
		heading = "Нужен погибший игрок-союзник"
	if mode == "skills" and player == 2:
		heading += "   ·   очки %d" % state.hero.ability_points
	stat_switch.visible = mode in ["stats", "stat_shop"]
	if mode == "stats":
		heading += " · %d очк." % state.hero.stat_points
		stat_switch.text = "За золото"
	elif mode == "stat_shop":
		stat_switch.text = "За очки"
	title.text = heading
	for id: String in choices:
		var button: Button = choices[id]
		var key := id.trim_prefix("+")
		button.disabled = false
		match mode:
			"build":
				var definition: Dictionary = state.content["buildings"][key]
				var tier := int(definition.get("tech", 0))
				var available := state.tech_level(player) >= tier
				var cost := "%d з.  ·  %d др.  ·  %d кр." % [
					int(definition["cost"]), int(definition.get("wood_cost", 0)), int(definition.get("crystal_cost", 0))
				]
				button.text = "%s\n%s" % [definition["name"], cost if available else "Ратуша %d" % tier]
				var description: String = definition.get("description", "")
				var width := int(definition["size"])
				var depth := int(definition.get("depth", width))
				var requirement := "\nТребуется ратуша уровня %d." % tier if tier > 0 else ""
				button.tooltip_text = "%s\n%s\nЦена: %s   ·   %d×%d клетки\nСтроительство: %.1f с после подхода%s" % [
					definition["name"], description, cost, width, depth,
					float(state.construction_ticks) / state.ticks_per_second, requirement
				]
				button.modulate = Color.WHITE if available else Color("#98a9a3")
			"skills":
				_update_ability_button(button, key, id.begins_with("+"))
			"stats", "stat_shop":
				var paid := mode == "stat_shop"
				var perk := "+%s" % state.content["hero"]["stats"][key]
				button.text = "%s\n%s" % [STAT_LABELS[key], perk]
				if paid:
					var cost := state.stat_upgrade_cost()
					button.text += " · %d зол." % cost
					var reason := state.stat_purchase_error(key)
					button.disabled = not reason.is_empty()
					button.tooltip_text = "Постоянное усиление · %d зол." % cost
					if not reason.is_empty():
						button.tooltip_text += "\n" + reason
				else:
					button.disabled = state.hero.stat_points <= 0
					button.tooltip_text = "Постоянное усиление · 1 очко уровня"
				if key == "armor":
					button.tooltip_text += "\nБроня снижает входящий физический урон."
			"research":
				var definition: Dictionary = state.content["research"][key]
				var rank := state.projected_research_rank(player, key)
				var name: String = definition["name"]
				if not definition.get("once", false):
					name += " %d" % (rank + 1)
				_job_button(button, name, definition["description"], "research", key)
			"elf_shop":
				var item: Dictionary = state.content["elf_supplies"][key]
				_job_button(button, item["name"], str(item.get("description", "")), "elf_purchase", key)
			"specialize":
				var variant: Dictionary = state.content["buildings"][key]
				var description := "%s\nБазовые параметры · %.1f урона, %.1f кл., %.2f с между выстрелами." % [
					variant["description"], variant["damage"], variant["range"], variant["shot_interval"]]
				_job_button(button, variant["name"], description, "specialize", key)
			"infantry", "wolves":
				var data: Dictionary = state.content["military"]["wolves"] if mode == "wolves" else state.content["military"]["infantry"]["tiers"][key]
				var name := str(data["name"]) if mode == "wolves" else "%s · Т%s" % [data["name"], key]
				var description := "%d ХП · %d урона за удар · %.1f кл./с" % [data["health"], data["damage"], data["speed"]]
				if data.has("armor"):
					description += "\n%d брони · %.2f с между ударами" % [data["armor"], data["interval"]]
				if mode == "wolves":
					description += "\nАтакует ближайших врагов. %s + %s по земле — добавить точку маршрута." % [bindings.binding_label("queue"), bindings.binding_label("order")]
				_job_button(button, name, description, "hire_wolf" if mode == "wolves" else "hire_infantry", key)
			"champions":
				var description := "Погибший строитель вернётся героем и сам будет им управлять."
				_job_button(button, "Игрок %s" % key, description, "hire_champion", key)
			"woodcutters":
				var tier: Dictionary = state.content["forestry"]["tiers"][key]
				var description := "Груз до %d древесины · рубит %d ед./с.\nДревесина поступает при доставке на лесопилку." % [
					tier["load"], tier["chop_per_second"]]
				var name := "%s · %d др. за рейс" % [tier["name"], tier["load"]]
				_job_button(button, name, description, "hire_woodcutter", key)
			"engineers":
				var tier: Dictionary = state.content["engineers"]["tiers"][key]
				var description := "%d ХП · Ремонт +%d ХП за такт.\nПКМ по повреждённому зданию — чинить. Delete — распустить выбранного." % [tier["health"], tier["repair"]]
				_job_button(button, tier["name"], description, "hire_engineer", key)


func _job_button(button: Button, name: String, description: String, action: String, key: String) -> void:
	var job := state.building_order_info(player, anchor, action, key)
	var reason: String = job["error"]
	var cost := ""
	if job.has("price"):
		var price: Dictionary = job["price"]
		var resources := PackedStringArray()
		for resource: String in ["gold", "wood", "crystals"]:
			if int(price[resource]) > 0:
				var suffix: String = {"gold": "з.", "wood": "др.", "crystals": "кр."}[resource]
				resources.append("%d %s" % [price[resource], suffix])
		cost = " · ".join(resources)
	var details := cost if reason.is_empty() else reason
	button.text = "%s\n%s" % [name, details]
	button.tooltip_text = "%s\n%s\n%s" % [name, description, details]
	if not reason.is_empty() and not cost.is_empty():
		button.tooltip_text += "\n" + cost
	button.disabled = not reason.is_empty()


func _update_ability_button(button: Button, key: String, learn: bool) -> void:
	var definition := state.ability_definition(player, key)
	if definition.is_empty():
		definition = state.content["hero"]["passives"][key]
	var rank := int(state.hero.skills.get(key, state.hero.passives.get(key, 0)))
	if learn:
		button.text = "+ %s\nРанг %d / 3" % [definition["name"], rank]
		button.disabled = state.hero.ability_points <= 0 or rank >= 3 or state.hero.level < int(definition.get("requires", 1))
		button.tooltip_text = str(definition["name"])
		return
	var cooldown := maxi(0, int(state.units[player].cooldowns.get(key, 0)) - state.tick)
	var full_cooldown := state.ability_cooldown(player, key)
	var cost := "%d маны   ·   %.1f с" % [int(definition["mana"]), full_cooldown]
	if player != 2:
		cost += "   ·   Ур. %d" % maxi(1, state.tech_level(player))
	button.text = "%s  %s\n%s" % [
		bindings.binding_label(state.ability_set(player) + ":" + key), definition["name"], "Готово через %.1f с" % (float(cooldown) / state.ticks_per_second) if cooldown > 0 else cost
	]
	var notes := "%s\n%s" % [definition.get("description", ""), cost]
	if definition.has("range"):
		notes += "\nДальность %s клеток" % definition["range"]
	if definition.has("duration"):
		notes += "\nДлительность %s с" % definition["duration"]
	button.tooltip_text = notes
	var meter: ProgressBar = button.get_node("Cooldown")
	meter.visible = cooldown > 0
	meter.max_value = full_cooldown * state.ticks_per_second
	meter.value = cooldown
	button.disabled = not state.ability_error(player, key).is_empty()


func _switch_stat_mode() -> void:
	open_panel("stat_shop" if mode == "stats" else "stats", player, anchor)


func _choose(kind: String, key: String) -> void:
	if kind == "build" and state.tech_level(player) < int(state.content["buildings"][key].get("tech", 0)):
		return
	action.emit(kind, key)
