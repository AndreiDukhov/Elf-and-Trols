extends Node

signal changed

const FILE := "user://settings.ini"
const GameBindings := preload("res://view/game_bindings.gd")
const ElfAppearance := preload("res://data/elf_appearance.gd")
const BINDING_REVISION := 1
const LEGACY_PING_DEFAULTS := {"ping": -MOUSE_BUTTON_MIDDLE, "camera_drag": KEY_SPACE, "call_champion": KEY_N}
const DEFAULTS := {
	"master": 0.85, "interface": 0.75, "combat": 0.9,
	"camera_speed": 1.0, "edge_scroll": true, "invert_zoom": false,
	"arrow_keys": true, "fullscreen": false
}
var values := DEFAULTS.duplicate()
var binding_definitions: Dictionary = {}
var bindings: Dictionary = {}
var elf_appearance := ElfAppearance.normalize({})


func _ready() -> void:
	binding_definitions = GameBindings.definitions()
	_reset_bindings()
	var file := ConfigFile.new()
	if file.load(FILE) == OK:
		var appearance := {}
		for key: String in ElfAppearance.OPTIONS:
			appearance[key] = file.get_value("elf", key, 0)
		elf_appearance = ElfAppearance.normalize(appearance)
		_load_bindings(file)
		for key: String in DEFAULTS:
			var value: Variant = file.get_value("game", key, DEFAULTS[key])
			if typeof(value) == typeof(DEFAULTS[key]):
				values[key] = value
	for key: String in ["master", "interface", "combat"]:
		values[key] = clampf(float(values[key]), 0.0, 1.0)
	values["camera_speed"] = clampf(float(values["camera_speed"]), 0.4, 2.0)
	_apply()
	if DisplayServer.get_name() != "headless":
		get_window().size_changed.connect(_sync_window_mode, CONNECT_DEFERRED)


func _sync_window_mode() -> void:
	# Godot 4.8 can switch modes via ui_toggle_fullscreen outside this panel.
	var mode := get_window().mode
	if mode == Window.MODE_MINIMIZED:
		return
	var fullscreen := mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if values["fullscreen"] != fullscreen:
		values["fullscreen"] = fullscreen
		changed.emit()


func update(key: String, value: Variant) -> void:
	values[key] = value
	_apply()


func reset() -> void:
	values = DEFAULTS.duplicate()
	_reset_bindings()
	_apply()


func _reset_bindings() -> void:
	for id: String in binding_definitions:
		bindings[id] = binding_definitions[id][1]


func _load_bindings(file: ConfigFile) -> void:
	var legacy := int(file.get_value("controls", "revision", 0)) < BINDING_REVISION
	var migrated: Array[String] = []
	for id: String in bindings:
		var code: Variant = file.get_value("controls", id, LEGACY_PING_DEFAULTS.get(id, bindings[id]) if legacy else bindings[id])
		if legacy and LEGACY_PING_DEFAULTS.has(id) and LEGACY_PING_DEFAULTS[id] == code:
			migrated.append(id)
		elif code is int and (GameBindings.valid(code) or (code == 0 and can_clear_binding(id))):
			bindings[id] = code
	# Preserve existing shortcuts when adding commands to an older profile.
	for id: String in ["attack_move", "move_order", "stop_order"]:
		if not file.has_section_key("controls", id) and occupied_bindings(id).has(bindings[id]):
			bindings[id] = 0
	for id: String in migrated:
		var occupied := occupied_bindings(id)
		if occupied.has(bindings[id]):
			var previous: int = LEGACY_PING_DEFAULTS[id]
			bindings[id] = previous if not occupied.has(previous) else 0


func occupied_bindings(id: String) -> Dictionary:
	var occupied: Dictionary = {}
	for other: String in bindings:
		var code := int(bindings[other])
		if other == id or code == 0 or GameBindings.different_context(id, other):
			continue
		var actions: PackedStringArray = occupied.get(code, PackedStringArray())
		actions.append(binding_definitions[other][0])
		occupied[code] = actions
	return occupied


func bind_action(id: String, event: InputEvent) -> String:
	var code := GameBindings.code(event)
	if not bindings.has(id) or not GameBindings.valid(code):
		return "Выбери клавишу или кнопку мыши"
	if id in ["queue", "camera_drag", "select"] and code in [-MOUSE_BUTTON_WHEEL_UP, -MOUSE_BUTTON_WHEEL_DOWN, -MOUSE_BUTTON_WHEEL_LEFT, -MOUSE_BUTTON_WHEEL_RIGHT]:
		return "Для этого действия нужна удерживаемая клавиша или кнопка"
	var occupied := occupied_bindings(id)
	if occupied.has(code):
		return "%s уже используется — %s. Выбери другую кнопку." % [GameBindings.label(code), ", ".join(occupied[code])]
	bindings[id] = code
	changed.emit()
	return ""


func can_clear_binding(id: String) -> bool:
	return id not in ["select", "order", "cancel"]


func clear_binding(id: String) -> void:
	if bindings.has(id) and can_clear_binding(id):
		bindings[id] = 0
		changed.emit()


func binding_matches(id: String, event: InputEvent) -> bool:
	var code := GameBindings.code(event)
	return code != 0 and bindings.get(id) == code


func binding_pressed(id: String, event: InputEvent) -> bool:
	return binding_matches(id, event) and event.is_pressed() and not event.is_echo()


func binding_held(id: String, event: InputEvent = null) -> bool:
	return GameBindings.held(int(bindings[id]), event)


func binding_label(id: String) -> String:
	return GameBindings.label(int(bindings.get(id, 0)))


func save_elf_appearance(appearance: Dictionary) -> Error:
	var previous := elf_appearance
	elf_appearance = ElfAppearance.normalize(appearance)
	var error := save()
	if error != OK:
		elf_appearance = previous
	return error


func save() -> Error:
	var file := ConfigFile.new()
	for key: String in values:
		file.set_value("game", key, values[key])
	file.set_value("controls", "revision", BINDING_REVISION)
	for id: String in bindings:
		file.set_value("controls", id, bindings[id])
	for key: String in elf_appearance:
		file.set_value("elf", key, elf_appearance[key])
	return file.save(FILE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


func _apply() -> void:
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master, float(values["master"]) <= 0.0)
	AudioServer.set_bus_volume_db(master, linear_to_db(maxf(0.001, float(values["master"]))))
	if DisplayServer.get_name() != "headless":
		var window := get_window()
		var fullscreen := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
		if values["fullscreen"] and not fullscreen:
			window.mode = Window.MODE_FULLSCREEN
		elif not values["fullscreen"] and fullscreen:
			window.mode = Window.MODE_WINDOWED
	changed.emit()
