extends ColorRect

signal closed()

const Details := preload("res://view/scene_details.gd")
const ElfAppearance := preload("res://data/elf_appearance.gd")
const StoneSkin := preload("res://view/stone_skin.gd")
const TitleTheme := preload("res://view/title_theme.gd")

@onready var preferences: Node = get_node("/root/PlayerSettings")
var _choices := {}
var _draft: Dictionary
var _turntable: Node3D
var _rig: Node3D
var _viewport: SubViewport
var _notice: Label
var _dragging := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.035, 0.027, 0.022, 0.16)
	theme = TitleTheme.theme()
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", TitleTheme.panel(19))
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 13)
	panel.add_child(content)

	var title := Label.new()
	title.text = "Внешность строителя"
	title.add_theme_font_size_override("font_size", 28)
	StoneSkin.title(title)
	content.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 19)
	content.add_child(row)
	_build_preview(row)

	var fields := VBoxContainer.new()
	fields.custom_minimum_size.x = 280
	fields.add_theme_constant_override("separation", 7)
	row.add_child(fields)
	for key: String in ElfAppearance.OPTIONS:
		var line := HBoxContainer.new()
		fields.add_child(line)
		var heading := Label.new()
		heading.text = ElfAppearance.LABELS[key]
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(heading)
		var choices := OptionButton.new()
		choices.custom_minimum_size.x = 162
		for index: int in range(ElfAppearance.OPTIONS[key].size()):
			var name_text: String = ElfAppearance.OPTIONS[key][index]
			if ElfAppearance.COLORS.has(key):
				var tile := Image.create_empty(14, 14, false, Image.FORMAT_RGBA8)
				tile.fill(ElfAppearance.color(key, index))
				choices.add_icon_item(ImageTexture.create_from_image(tile), name_text)
			else:
				choices.add_item(name_text)
		choices.item_selected.connect(_choose.bind(key))
		line.add_child(choices)
		_choices[key] = choices
	var reset := Button.new()
	reset.text = "Сбросить внешность"
	reset.pressed.connect(func() -> void: _apply_draft({}))
	fields.add_child(reset)
	_notice = Label.new()
	_notice.add_theme_color_override("font_color", Color("#e0a37c"))
	fields.add_child(_notice)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 8)
	content.add_child(actions)
	var back := Button.new()
	back.text = "Назад"
	back.pressed.connect(_close)
	actions.add_child(back)
	var save_button := Button.new()
	save_button.text = "Сохранить"
	save_button.pressed.connect(_save)
	actions.add_child(save_button)
	hide()


func _build_preview(row: HBoxContainer) -> void:
	var column := VBoxContainer.new()
	row.add_child(column)
	var preview := SubViewportContainer.new()
	preview.custom_minimum_size = Vector2(365, 345)
	preview.stretch = true
	preview.gui_input.connect(_preview_input)
	preview.mouse_exited.connect(func() -> void: _dragging = false)
	column.add_child(preview)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	preview.add_child(_viewport)
	var world := Node3D.new()
	_viewport.add_child(world)
	var atmosphere := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#181c24")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#bdc8dc")
	environment.ambient_light_energy = 0.65
	atmosphere.environment = environment
	world.add_child(atmosphere)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-46, 147, 0)
	key.light_color = Color("#ffe4c5")
	key.light_energy = 1.24
	world.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-27, -29, 0)
	rim.light_color = Color("#9fc1ff")
	rim.light_energy = 0.82
	world.add_child(rim)
	var base := MeshInstance3D.new()
	var stand := CylinderMesh.new()
	stand.top_radius = 0.55
	stand.bottom_radius = 0.62
	stand.height = 0.14
	stand.radial_segments = 12
	base.mesh = stand
	base.position.y = -0.07
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("#5a626b")
	base.material_override = stone
	world.add_child(base)
	_turntable = Node3D.new()
	world.add_child(_turntable)
	var camera := Camera3D.new()
	camera.fov = 34.0
	world.add_child(camera)
	camera.position = Vector3(0, 0.95, -2.72)
	camera.look_at(Vector3(0, 0.59, 0))

	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(controls)
	var left := Button.new()
	left.text = "↶"
	left.tooltip_text = "Повернуть влево"
	left.pressed.connect(_rotate.bind(-0.45))
	controls.add_child(left)
	var hint := Label.new()
	hint.text = "Перетащи, чтобы повернуть"
	hint.add_theme_font_size_override("font_size", 13)
	controls.add_child(hint)
	var right := Button.new()
	right.text = "↷"
	right.tooltip_text = "Повернуть вправо"
	right.pressed.connect(_rotate.bind(0.45))
	controls.add_child(right)


func open() -> void:
	_dragging = false
	_notice.text = ""
	_turntable.rotation.y = -0.34
	_apply_draft(preferences.elf_appearance)
	show()


func _apply_draft(value: Dictionary) -> void:
	_draft = ElfAppearance.normalize(value)
	for key: String in _choices:
		_choices[key].select(_draft[key])
	_choices["cape_color"].disabled = _draft["cape"] == 3
	_show_model()


func _choose(index: int, key: String) -> void:
	_draft[key] = index
	_choices["cape_color"].disabled = _draft["cape"] == 3
	_show_model()


func _show_model() -> void:
	if _rig != null:
		_turntable.remove_child(_rig)
		_rig.queue_free()
	_rig = Details.make_unit(_turntable, 1.24, Color("#75dd9d"), false, _draft)
	_rig.rotation.y = 0.0


func _rotate(angle: float) -> void:
	_turntable.rotate_y(angle)


func _preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		_rotate(-event.relative.x * 0.0105)
		get_viewport().set_input_as_handled()


func _save() -> void:
	if preferences.save_elf_appearance(_draft) == OK:
		_close()
	else:
		_notice.text = "Не удалось сохранить внешность"


func _close() -> void:
	_dragging = false
	hide()
	closed.emit()
