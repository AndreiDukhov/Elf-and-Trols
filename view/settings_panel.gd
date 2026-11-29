extends ColorRect

signal dismissed

const StoneSkin := preload("res://view/stone_skin.gd")

var preferences: Node
var fields: Dictionary = {}


func _ready() -> void:
	preferences = get_node("/root/PlayerSettings")
	hide()
	theme = StoneSkin.theme()
	color = Color(0.07, 0.055, 0.055, 0.88)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 455
	center.add_child(card)
	var margin := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	card.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	margin.add_child(layout)
	StoneSkin.title(_label(layout, "Настройки", 24))
	_label(layout, "Звук", 17)
	_slider(layout, "Общая громкость", "master", 0.0, 1.0)
	_slider(layout, "Интерфейс", "interface", 0.0, 1.0)
	_slider(layout, "Бой и способности", "combat", 0.0, 1.0)
	_label(layout, "Управление и экран", 17)
	_slider(layout, "Скорость камеры", "camera_speed", 0.4, 2.0)
	_toggle(layout, "Прокрутка у краёв", "edge_scroll")
	_toggle(layout, "Камера на стрелках", "arrow_keys")
	_toggle(layout, "Инверсия колеса приближения", "invert_zoom")
	_toggle(layout, "Полный экран", "fullscreen")
	_label(layout, "ПКМ — приказ · Shift — добавить в очередь\nR при строительстве — повернуть · СКМ — двигать камеру", 13)
	var buttons := HBoxContainer.new()
	layout.add_child(buttons)
	var reset := Button.new()
	reset.text = "Сбросить"
	reset.pressed.connect(_reset)
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(reset)
	var done := Button.new()
	done.text = "Готово [Esc]"
	done.pressed.connect(close_panel)
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(done)


func open_panel() -> void:
	_refresh()
	show()


func close_panel() -> void:
	if preferences.save() != OK:
		push_warning("Не удалось сохранить настройки.")
	hide()
	dismissed.emit()


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		close_panel()


func _reset() -> void:
	preferences.reset()
	_refresh()


func _refresh() -> void:
	for key: String in fields:
		var field: Control = fields[key]
		if field is Range:
			field.set_value_no_signal(float(preferences.values[key]))
		elif field is BaseButton:
			field.set_pressed_no_signal(bool(preferences.values[key]))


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
