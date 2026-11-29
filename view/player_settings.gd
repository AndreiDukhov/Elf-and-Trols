extends Node

signal changed

const FILE := "user://settings.ini"
const DEFAULTS := {
	"master": 0.85, "interface": 0.75, "combat": 0.9,
	"camera_speed": 1.0, "edge_scroll": true, "invert_zoom": false,
	"arrow_keys": true, "fullscreen": false
}
var values := DEFAULTS.duplicate()


func _ready() -> void:
	var file := ConfigFile.new()
	if file.load(FILE) == OK:
		for key: String in DEFAULTS:
			var value: Variant = file.get_value("game", key, DEFAULTS[key])
			if typeof(value) == typeof(DEFAULTS[key]):
				values[key] = value
	for key: String in ["master", "interface", "combat"]:
		values[key] = clampf(float(values[key]), 0.0, 1.0)
	values["camera_speed"] = clampf(float(values["camera_speed"]), 0.4, 2.0)
	_apply()


func update(key: String, value: Variant) -> void:
	values[key] = value
	_apply()


func reset() -> void:
	values = DEFAULTS.duplicate()
	_apply()


func save() -> Error:
	var file := ConfigFile.new()
	for key: String in values:
		file.set_value("game", key, values[key])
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
		if values["fullscreen"] and window.mode != Window.MODE_FULLSCREEN:
			window.mode = Window.MODE_FULLSCREEN
		elif not values["fullscreen"] and window.mode == Window.MODE_FULLSCREEN:
			window.mode = Window.MODE_WINDOWED
	changed.emit()
