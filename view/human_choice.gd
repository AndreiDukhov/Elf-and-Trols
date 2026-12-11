extends Button

const Menu := preload("res://view/human_menu.gd")
const Icon := preload("res://view/rts_icon.gd")
const RESOURCES := ["gold", "wood", "crystals"]
var picture := Icon.new()
var caption := Label.new()
var detail := Label.new()
var costs := HBoxContainer.new()
var amounts: Dictionary = {}


func setup(mark: String) -> void:
	Menu.button(self)
	custom_minimum_size.y = 58
	picture.position = Vector2(6, 6)
	picture.framed = true
	picture.show_mark(mark)
	add_child(picture)
	for label: Label in [caption, detail]:
		add_child(label)
		label.set_anchors_preset(Control.PRESET_TOP_WIDE)
		label.offset_left = 61
		label.offset_right = -7
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.add_theme_font_size_override("font_size", 14 if label == caption else 13)
	caption.add_theme_font_override("font", get_theme_font("font"))
	detail.add_theme_color_override("font_color", Color("#d9b497"))
	add_child(costs)
	costs.add_theme_constant_override("separation", 4)
	for resource: String in RESOURCES:
		var icon := TextureRect.new()
		icon.texture = Icon.RESOURCES["resource_" + resource]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(21, 21)
		costs.add_child(icon)
		var amount := Label.new()
		amount.add_theme_font_size_override("font_size", 14)
		costs.add_child(amount)
		amounts[resource] = amount
	for child: Control in find_children("*", "Control", true, false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE


func fit_height(height: int) -> void:
	custom_minimum_size.y = height
	picture.size = Vector2.ONE * (height - 12)
	var middle := floorf(height * 0.5)
	for label: Label in [caption, detail]:
		label.offset_left = height + 3
		label.offset_top = middle - 21 if label == caption else middle
		label.offset_bottom = label.offset_top + 20
	costs.position = Vector2(height + 2, middle)


func offer(title: String, price: Dictionary, balances: Dictionary, reason: String) -> void:
	caption.text = title
	var locked := not reason.is_empty()
	var text_color := Color("#c2ac8c") if locked else Color("#ffdfa1")
	if caption.get_theme_color("font_color") != text_color:
		caption.add_theme_color_override("font_color", text_color)
	picture.modulate = Color("#948779") if locked else Color.WHITE
	detail.visible = locked or price.is_empty()
	detail.text = reason.get_slice("\n", 0).replace("Исследовательский центр · нужен уровень ", "Нужен центр Т")
	costs.visible = not detail.visible
	if not costs.visible:
		return
	var total := 0
	for resource: String in RESOURCES:
		var count := int(price.get(resource, 0))
		var amount: Label = amounts[resource]
		amount.visible = count > 0
		costs.get_child(amount.get_index() - 1).visible = amount.visible
		if amount.visible:
			amount.text = str(count) + "  "
			var tint := Color("#ff8872") if count > balances[resource] else Color("#f6e5c4")
			if amount.get_theme_color("font_color") != tint:
				amount.add_theme_color_override("font_color", tint)
			total += count
	if total == 0:
		costs.hide()
		detail.text = "Бесплатно"
		detail.show()
