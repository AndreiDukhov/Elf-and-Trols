extends ColorRect

signal dismissed

const StoneSkin := preload("res://view/stone_skin.gd")
const GameBindings := preload("res://view/game_bindings.gd")

var preferences: Node
var fields: Dictionary = {}
var binding_buttons: Dictionary = {}
var binding_notice: Label
var occupied_keys: Label
var capturing: String = ""


func _ready() -> void:
	preferences = get_node("/root/PlayerSettings")
	hide()
	theme = preload("res://view/title_theme.gd").theme()
	color = Color(0.07, 0.055, 0.055, 0.88)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 520
	center.add_child(card)
	var margin := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	card.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	margin.add_child(layout)
	StoneSkin.title(_label(layout, "Настройки", 24))
	var tabs := TabContainer.new()
	layout.add_child(tabs)
	var general := VBoxContainer.new()
	tabs.add_child(general)
	tabs.set_tab_title(0, "Игра и звук")
	_label(general, "Звук", 17)
	_slider(general, "Общая громкость", "master", 0.0, 1.0)
	_slider(general, "Интерфейс", "interface", 0.0, 1.0)
	_slider(general, "Бой и способности", "combat", 0.0, 1.0)
	_label(general, "Камера и экран", 17)
	_slider(general, "Скорость камеры", "camera_speed", 0.4, 2.0)
	_toggle(general, "Прокрутка у краёв", "edge_scroll")
	_toggle(general, "Клавиши движения камеры", "arrow_keys")
	_toggle(general, "Инверсия приближения", "invert_zoom")
	_toggle(general, "Полный экран", "fullscreen")
	preferences.changed.connect(_sync_fullscreen_button)
	var controls := VBoxContainer.new()
	tabs.add_child(controls)
	tabs.set_tab_title(1, "Клавиши и мышь")
	binding_notice = _label(controls, "", 13)
	binding_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	occupied_keys = _label(controls, "", 13)
	occupied_keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	occupied_keys.mouse_filter = Control.MOUSE_FILTER_PASS
	occupied_keys.add_theme_color_override("font_color", Color("#eac297"))
	occupied_keys.hide()
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 322
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	controls.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var section := ""
	for id: String in preferences.binding_definitions:
		var definition: Array = preferences.binding_definitions[id]
		if section != definition[2]:
			section = definition[2]
			_label(list, section, 16)
		var row := HBoxContainer.new()
		list.add_child(row)
		var caption := _label(row, definition[0], 14)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.x = 110
		button.pressed.connect(_capture_binding.bind(id))
		if preferences.can_clear_binding(id):
			button.tooltip_text = "ПКМ — снять назначение"
			button.gui_input.connect(_clear_row_binding.bind(id, button))
		row.add_child(button)
		binding_buttons[id] = button
	var buttons := HBoxContainer.new()
	layout.add_child(buttons)
	var reset := Button.new()
	reset.text = "Сбросить"
	reset.pressed.connect(_reset)
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(reset)
	var done := Button.new()
	done.text = "Готово"
	done.pressed.connect(close_panel)
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(done)


func _sync_fullscreen_button() -> void:
	fields["fullscreen"].set_pressed_no_signal(preferences.values["fullscreen"])


func open_panel() -> void:
	capturing = ""
	binding_notice.text = "Выбери действие и нажми новую клавишу или кнопку мыши."
	_refresh()
	show()


func close_panel() -> void:
	if preferences.save() != OK:
		push_warning("Не удалось сохранить настройки.")
	hide()
	dismissed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if not capturing.is_empty() and (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo():
		var id := capturing
		var reason: String
		if GameBindings.code(event) == KEY_ESCAPE and id != "cancel":
			capturing = ""
			reason = "Назначение отменено."
		else:
			reason = preferences.bind_action(id, event)
			if reason.is_empty():
				capturing = ""
		binding_notice.text = "Назначено: %s" % preferences.binding_label(id) if reason.is_empty() else reason
		_refresh()
		get_viewport().set_input_as_handled()
	elif preferences.binding_pressed("cancel", event):
		get_viewport().set_input_as_handled()
		close_panel()


func _capture_binding(id: String) -> void:
	capturing = id
	binding_notice.text = "Новая клавиша для «%s»" % preferences.binding_definitions[id][0]
	_refresh()


func _clear_row_binding(event: InputEvent, id: String, button: Button) -> void:
	if capturing.is_empty() and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		preferences.clear_binding(id)
		_refresh()
		button.accept_event()


func _reset() -> void:
	capturing = ""
	binding_notice.text = "Восстановлено управление по умолчанию."
	preferences.reset()
	_refresh()


func _refresh() -> void:
	_refresh_occupied_keys()
	for id: String in binding_buttons:
		binding_buttons[id].text = "Нажми…" if capturing == id else preferences.binding_label(id)
	for key: String in fields:
		var field: Control = fields[key]
		if field is Range:
			field.set_value_no_signal(float(preferences.values[key]))
		elif field is BaseButton:
			field.set_pressed_no_signal(bool(preferences.values[key]))


func _refresh_occupied_keys() -> void:
	if capturing.is_empty():
		occupied_keys.hide()
		return
	var occupied: Dictionary = preferences.occupied_bindings(capturing)
	var labels := PackedStringArray()
	var actions := PackedStringArray()
	for code: int in occupied:
		var label := GameBindings.label(code)
		labels.append(label)
		actions.append("%s — %s" % [label, ", ".join(occupied[code])])
	occupied_keys.text = "Занятые кнопки\n" + " · ".join(labels)
	occupied_keys.tooltip_text = "\n".join(actions)
	occupied_keys.visible = not occupied.is_empty()


func _label(parent: Control, content: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = content
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _slider(parent: Control, title: String, key: String, low: float, high: float) -> void:
	var line := HBoxContainer.new()
	parent.add_child(line)
	var label := _label(line, title, 15)
	label.custom_minimum_size.x = 172
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(slider)
	slider.value_changed.connect(func(value: float) -> void: preferences.update(key, value))
	fields[key] = slider


func _toggle(parent: Control, title: String, key: String) -> void:
	var toggle := CheckButton.new()
	toggle.text = title
	parent.add_child(toggle)
	toggle.toggled.connect(func(enabled: bool) -> void: preferences.update(key, enabled))
	fields[key] = toggle
