extends PanelContainer

const MatchState = preload("res://simulation/match_state.gd")
const ArtifactSlot = preload("res://view/artifact_slot.gd")
const StoneSkin := preload("res://view/stone_skin.gd")
const WEAPON_CATEGORIES := {"damage": "Урон", "tempo": "Скорость атаки", "critical": "Шанс крита"}

signal notice(text: String)
signal artifact_drag_started

var simulation: MatchState
var sender: Callable
var selected_shop: String = ""
var selected_tier: int = 1
var selected_category := "damage"
var category_row: HBoxContainer
var category_buttons: Dictionary = {}
var tier_buttons: Array[Button] = []
@onready var shop_panel: PanelContainer = $"../ShopStock"
var stock_section: VBoxContainer
var shop_title: Label
var shop_hint: Label
var stock: GridContainer
var bag_title: Label
var bag_slots: Array[ArtifactSlot] = []
var stock_slots: Dictionary = {}
@onready var bindings: Node = get_node("/root/PlayerSettings")


func configure(state: MatchState) -> void:
	simulation = state
	_style_panel(self, 8.0)
	_style_panel(shop_panel, 12.0)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	add_child(layout)

	stock_section = VBoxContainer.new()
	stock_section.add_theme_constant_override("separation", 6)
	shop_panel.add_child(stock_section)
	shop_title = _label("", 20, Color.WHITE)
	StoneSkin.title(shop_title)
	stock_section.add_child(shop_title)
	var tabs := HBoxContainer.new()
	stock_section.add_child(tabs)
	for tier: int in range(1, simulation.hunter_outpost["tier_levels"].size() + 1):
		var tab := Button.new()
		tab.text = "Т%d" % tier
		tab.focus_mode = Control.FOCUS_NONE
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_select_tier.bind(tier))
		tabs.add_child(tab)
		tier_buttons.append(tab)
	category_row = HBoxContainer.new()
	stock_section.add_child(category_row)
	for category: String in WEAPON_CATEGORIES:
		var tab := Button.new()
		tab.text = WEAPON_CATEGORIES[category]
		tab.toggle_mode = true
		tab.focus_mode = Control.FOCUS_NONE
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_select_category.bind(category))
		category_row.add_child(tab)
		category_buttons[category] = tab
	category_row.hide()
	shop_hint = _label("", 13, Color("#b3c0c5"))
	stock_section.add_child(shop_hint)
	stock = GridContainer.new()
	stock.columns = 5
	stock.add_theme_constant_override("h_separation", 6)
	stock.add_theme_constant_override("v_separation", 6)
	stock_section.add_child(stock)
	stock_section.add_child(HSeparator.new())
	stock_section.hide()
	shop_panel.hide()

	bag_title = _label("Артефакты", 13, Color("#dce6e6"))
	StoneSkin.title(bag_title)
	layout.add_child(bag_title)
	var slots := GridContainer.new()
	slots.columns = 4
	slots.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slots.add_theme_constant_override("h_separation", 3)
	slots.add_theme_constant_override("v_separation", 3)
	layout.add_child(slots)
	for index: int in range(simulation.hunter_inventory.size()):
		var slot := ArtifactSlot.new()
		slot.drag_started.connect(artifact_drag_started.emit)
		slot.slot = index
		slot.can_drop = _can_drop
		slot.dropped.connect(_drop)
		slot.sell_requested.connect(_sell)
		slot.pressed.connect(_consume.bind(index))
		slots.add_child(slot)
		slot.custom_minimum_size = Vector2(36, 36)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
		bag_slots.append(slot)


func open_shop(shop: String) -> void:
	if not simulation.shop_in_range(shop) or shop == selected_shop:
		return
	selected_shop = shop
	var definition: Dictionary = simulation.hunter_outpost["shops"][shop]
	shop_title.text = definition["name"]
	shop_title.modulate = Color(definition["color"])
	stock_section.show()
	shop_panel.show()
	selected_category = "damage"
	_select_tier(1)


func _select_category(category: String) -> void:
	if selected_shop != "attack" or not WEAPON_CATEGORIES.has(category):
		return
	selected_category = category
	_select_tier(selected_tier)


func _select_tier(tier: int) -> void:
	if selected_shop.is_empty():
		return
	selected_tier = tier
	for i: int in range(tier_buttons.size()):
		var tab := tier_buttons[i]
		tab.set_pressed_no_signal(i + 1 == tier)
		tab.tooltip_text = "Т%d · с уровня %d" % [i + 1, simulation.shop_unlock_level(i + 1)]
	category_row.visible = selected_shop == "attack"
	for category: String in category_buttons:
		category_buttons[category].set_pressed_no_signal(category == selected_category)
	for child: Node in stock.get_children():
		stock.remove_child(child)
		child.queue_free()
	stock_slots.clear()
	for item: String in simulation.content["items"]:
		var definition: Dictionary = simulation.content["items"][item]
		if definition["shop"] != selected_shop or simulation.item_tier(definition) != selected_tier:
			continue
		if selected_shop == "attack" and definition.get("category") != selected_category:
			continue
		var slot := ArtifactSlot.new()
		slot.drag_started.connect(artifact_drag_started.emit)
		slot.pressed.connect(_buy.bind(item))
		stock.add_child(slot)
		slot.custom_minimum_size = Vector2(70, 65)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stock_slots[item] = slot
	refresh(true)


func close_shop() -> void:
	selected_shop = ""
	stock_section.hide()
	shop_panel.hide()


func refresh(enabled: bool) -> void:
	visible = enabled
	if not enabled:
		stock_section.hide()
		shop_panel.hide()
		return
	if not selected_shop.is_empty() and not simulation.shop_in_range(selected_shop):
		close_shop()
	var occupied := 0
	for index: int in range(bag_slots.size()):
		var item := simulation.hunter_inventory[index]
		var definition: Dictionary = simulation.content["items"].get(item, {})
		var hint := "Свободный слот"
		if not item.is_empty():
			occupied += 1
			hint = _description(definition) + "\n%s — продать за %d зол. у любой лавки" % [bindings.binding_label("sell_item"), simulation.item_sell_value(item)]
			if definition.has("consume"):
				hint += "\n%s — использовать" % bindings.binding_label("item_%d" % index)
		bag_slots[index].render(item, _tint(definition), "", hint, false, simulation.item_tier(definition))
	var title := "Артефакты   %d / %d" % [occupied, bag_slots.size()]
	if bag_title.text != title:
		bag_title.text = title
	if selected_shop.is_empty():
		return
	var help := "Нажми на предмет или перенеси его в сумку"
	if selected_tier == 5:
		help = "Реликвии · два компонента и золото за ковку"
	var required_level := simulation.shop_unlock_level(selected_tier)
	if simulation.hero.level < required_level:
		help = "Откроется на уровне %d" % required_level
	elif occupied == bag_slots.size() and selected_tier != 5:
		help = "Сумка заполнена"
	if shop_hint.text != help:
		shop_hint.text = help
	for item: String in stock_slots:
		var slot: ArtifactSlot = stock_slots[item]
		var definition: Dictionary = simulation.content["items"][item]
		var recipe := definition.has("recipe")
		var reason := simulation.craft_error(item) if recipe else simulation.item_buy_error(item)
		var hint := _description(definition)
		if not reason.is_empty():
			hint += "
" + reason
		var price := "В сумке" if simulation.hunter_inventory.has(item) and not definition.has("consume") else "%d зол." % int(definition["cost"])
		slot.render(item, _tint(definition), price, hint, not reason.is_empty(), simulation.item_tier(definition))


func _buy(item: String) -> void:
	var action := "craft" if simulation.content["items"][item].has("recipe") else "buy_item"
	if sender.call({"type": action, "item": item}):
		notice.emit("Артефакт добавлен в сумку")
		refresh(true)


func _can_drop(source: Dictionary, target: int) -> bool:
	if source.has("item"):
		var key: Variant = source["item"]
		if not key is String or not stock_slots.has(key):
			return false
		return simulation.craft_error(key, target).is_empty() if simulation.content["items"][key].has("recipe") else simulation.item_buy_error(key, target).is_empty()
	var from_slot: Variant = source.get("from")
	return from_slot is int and simulation.inventory_slot_valid(from_slot) and not simulation.hunter_inventory[from_slot].is_empty()


func _drop(source: Dictionary, target: int) -> void:
	if source.has("item"):
		var action := "craft" if simulation.content["items"][source["item"]].has("recipe") else "buy_item"
		if sender.call({"type": action, "item": source["item"], "slot": target}):
			notice.emit("Артефакт добавлен в сумку")
	else:
		sender.call({"type": "move_item", "from": source["from"], "to": target})
	refresh(true)


func _consume(slot: int) -> void:
	if sender.call({"type": "use_item", "slot": slot}):
		notice.emit("Предмет использован")
		refresh(true)


func _sell(slot: int) -> void:
	var accepted: bool = sender.call({"type": "sell_item", "slot": slot})
	notice.emit("Артефакт продан" if accepted else "Для продажи подойди к любой лавке тролля")
	refresh(true)


func _tint(definition: Dictionary) -> Color:
	if definition.is_empty():
		return Color("#b9c6ca")
	var color := Color(simulation.hunter_outpost["shops"][definition["shop"]]["color"])
	if definition.get("category") == "tempo":
		color = Color("#d0a661")
	elif definition.get("category") == "critical":
		color = Color("#e66c78")
	return color.lerp(Color("#f2c978"), (simulation.item_tier(definition) - 1) * 0.18)


func _description(definition: Dictionary) -> String:
	var text: String = definition["name"]
	if definition.has("consume"):
		text += "\nРасходник   ·   ЛКМ в сумке — использовать"
	if definition.has("recipe"):
		for component: String in definition["recipe"]:
			var part: Dictionary = simulation.content["items"][component]
			var status := "в сумке" if simulation.hunter_inventory.has(component) else "нужен"
			text += "\n%s · Т%d · %s" % [part["name"], simulation.item_tier(part), status]
		text += "\nКовка · %d зол. Нажми на рецепт для сборки." % int(definition["cost"])
	if definition.has("quality"):
		text += "\nКачество %d" % int(definition["quality"])
	if definition.has("damage_bonus"):
		text += "
+%s к силе атаки" % definition["damage_bonus"]
	if definition.has("attack_speed_bonus"):
		text += "\n+%s удара/с" % definition["attack_speed_bonus"]
	if definition.has("armor_bonus"):
		text += "\n+%s к броне" % definition["armor_bonus"]
	if definition.has("health_bonus"):
		text += "
+%s к максимуму ХП" % definition["health_bonus"]
	if definition.has("regeneration_bonus"):
		text += "
+%s ХП/с" % definition["regeneration_bonus"]
	if definition.has("cooldown_reduction"):
		text += "\n−%d%% времени перезарядки" % roundi(float(definition["cooldown_reduction"]) * 100.0)
	if definition.has("speed_bonus"):
		text += "
+%s к скорости" % definition["speed_bonus"]
	if definition.has("siege_bonus"):
		text += "\n+%d%% урона по укреплениям" % roundi(float(definition["siege_bonus"]) * 100.0)
	if definition.has("penetration"):
		text += "\nИгнорирует %s брони" % definition["penetration"]
	if definition.has("critical"):
		text += "\n%d%% шанс критического удара" % roundi(float(definition["critical"]) * 100.0)
	if definition.has("lifesteal"):
		text += "\n%d%% вампиризма против людей" % roundi(float(definition["lifesteal"]) * 100.0)
	if definition.has("magic_resist"):
		text += "\n%d%% сопротивления магии" % roundi(float(definition["magic_resist"]) * 100.0)
	if definition.has("slow_resist"):
		text += "\n%d%% сопротивления замедлению" % roundi(float(definition["slow_resist"]) * 100.0)
	return text


func _label(text: String, font_size: int, color: Color) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node


func _style_panel(panel: PanelContainer, margin: float) -> void:
	panel.add_theme_stylebox_override("panel", StoneSkin.panel(margin))
