extends CenterContainer

const RtsIcon := preload("res://view/rts_icon.gd")
const StoneSkin := preload("res://view/stone_skin.gd")
const PlayerColors := preload("res://data/player_colors.gd")

signal confirmed(role: String, map_id: String, color_id: String)
signal cancelled()

var networked := false
var solo_participants: SpinBox
var test_mode := CheckBox.new()
var _solo_row: HBoxContainer
var _color_options: OptionButton
var _submitted := false
var _roles := ButtonGroup.new()
var _maps := ButtonGroup.new()
var _choices: Array[Button] = []
var _votes: Dictionary = {}
var _title: Label
var _vote_heading: Label
var _status: Label
var _confirm: Button
var _back: Button


func configure(presets: Dictionary) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 510.0
	panel.add_theme_stylebox_override("panel", preload("res://view/title_theme.gd").panel(24))
	add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)

	_title = _label(content, "", 26)
	StoneSkin.title(_title)
	_label(content, "За кого играть", 16)
	var role_row := HBoxContainer.new()
	role_row.add_theme_constant_override("separation", 8)
	content.add_child(role_row)
	for role: String in ["elf", "troll"]:
		var button := _choice(role_row, _roles, role, "Человек" if role == "elf" else "Тролль")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 48
		var portrait := RtsIcon.new()
		portrait.position = Vector2(12, 6)
		portrait.size = Vector2(36, 36)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.show_mark("elf" if role == "elf" else "hunter")
		button.add_child(portrait)

	var color_row := HBoxContainer.new()
	content.add_child(color_row)
	_label(color_row, "Цвет строителя", 16).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_color_options = OptionButton.new()
	_color_options.custom_minimum_size.x = 205
	_color_options.add_item("Автоматически")
	_color_options.set_item_metadata(0, "")
	_color_options.select(0)
	for id: String in PlayerColors.PALETTE:
		var swatch := Image.create_empty(18, 18, false, Image.FORMAT_RGBA8)
		swatch.fill(PlayerColors.color(id))
		_color_options.add_icon_item(ImageTexture.create_from_image(swatch), PlayerColors.PALETTE[id]["name"])
		_color_options.set_item_metadata(_color_options.item_count - 1, id)
	_color_options.tooltip_text = "При совпадении один игрок получит свободный цвет."
	color_row.add_child(_color_options)

	_solo_row = HBoxContainer.new()
	content.add_child(_solo_row)
	_label(_solo_row, "Участники", 16).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	solo_participants = SpinBox.new()
	solo_participants.min_value = 3
	solo_participants.max_value = 7
	solo_participants.value = 3
	_solo_row.add_child(solo_participants)
	test_mode.text = "Тестовый режим"
	test_mode.tooltip_text = "Все участники, включая ботов, начнут матч с полным запасом золота, древесины и кристаллов."
	content.add_child(test_mode)

	var map_header := HBoxContainer.new()
	content.add_child(map_header)
	_label(map_header, "Карта", 16).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vote_heading = _label(map_header, "Голоса", 14)
	_vote_heading.add_theme_color_override("font_color", StoneSkin.GOLD)
	for id: String in presets:
		var preset: Dictionary = presets[id]
		var side := int(preset["size"])
		var button := _choice(content, _maps, id, "%s  ·  %d×%d  ·  Холмов %d" % [
			preset["name"], side, side, preset["hills"].size()
		])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var count := Label.new()
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count.add_theme_color_override("font_color", StoneSkin.GOLD)
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(count)
		count.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		count.offset_left = -44
		count.offset_right = -12
		_votes[id] = count

	_status = _label(content, "", 14)
	_status.add_theme_color_override("font_color", StoneSkin.GOLD)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	content.add_child(actions)
	_back = Button.new()
	_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back.pressed.connect(func() -> void: cancelled.emit())
	actions.add_child(_back)
	_confirm = Button.new()
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm.custom_minimum_size.y = 38
	_confirm.pressed.connect(_submit)
	actions.add_child(_confirm)


func open(is_networked: bool, is_host: bool = false) -> void:
	networked = is_networked
	_solo_row.visible = not networked
	test_mode.visible = not networked
	test_mode.set_pressed_no_signal(false)
	_title.text = "Голосование перед матчем" if networked else "Соло-режим"
	_confirm.text = "Подтвердить голос" if networked else "Начать матч"
	_back.text = "Назад" if not networked else ("Отменить запуск" if is_host else "Покинуть лобби")
	for button: Button in _choices:
		button.set_pressed_no_signal(false)
	_vote_heading.visible = networked
	for count: Label in _votes.values():
		count.visible = networked
		count.text = "0"
	_status.visible = networked
	_status.add_theme_font_size_override("font_size", 14)
	_status.text = "Выбери роль и проголосуй за карту"
	set_submitted(false)
	show()


func show_loading(message: String) -> void:
	set_submitted(true)
	_status.add_theme_font_size_override("font_size", 19)
	_status.text = message
	_back.text = "Покинуть лобби"


func update_counts(counts: Dictionary, submitted: int, total: int) -> void:
	for id: String in _votes:
		_votes[id].text = str(counts.get(id, 0))
	_status.text = "Подтвердили выбор %d/%d" % [submitted, total]
	if _submitted and submitted < total:
		_status.text += " · ждём остальных"


func set_submitted(submitted: bool) -> void:
	_submitted = submitted
	_color_options.disabled = submitted
	for button: Button in _choices:
		button.disabled = submitted
	_refresh_confirm()


func _choice(parent: Control, group: ButtonGroup, id: String, label: String) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 35
	button.toggle_mode = true
	button.button_group = group
	button.set_meta("choice_id", id)
	button.pressed.connect(_refresh_confirm)
	parent.add_child(button)
	_choices.append(button)
	return button


func _label(parent: Control, label: String, font_size: int) -> Label:
	var text := Label.new()
	text.text = label
	text.add_theme_font_size_override("font_size", font_size)
	parent.add_child(text)
	return text


func _refresh_confirm() -> void:
	_confirm.disabled = _submitted or _roles.get_pressed_button() == null or _maps.get_pressed_button() == null


func _submit() -> void:
	if _confirm.disabled:
		return
	var role: String = _roles.get_pressed_button().get_meta("choice_id")
	var map_id: String = _maps.get_pressed_button().get_meta("choice_id")
	set_submitted(true)
	confirmed.emit(role, map_id, _color_options.get_selected_metadata())
