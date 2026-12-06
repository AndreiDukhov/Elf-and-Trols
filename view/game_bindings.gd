extends RefCounted

const CONTROLS := {
	"select": ["Выделение и подтверждение", -MOUSE_BUTTON_LEFT],
	"order": ["Приказ мышью", -MOUSE_BUTTON_RIGHT],
	"attack_move": ["Атака по пути", KEY_A],
	"move_order": ["Идти в точку", KEY_M],
	"stop_order": ["Остановиться", KEY_S],
	"ping": ["Режим метки на карте", KEY_N],
	"queue": ["Очередь и добавление к выделению", KEY_SHIFT],
	"cancel": ["Меню матча / назад", KEY_ESCAPE],
	"clear_queue": ["Очистить очередь", KEY_BACKSPACE],
	"focus": ["Выбрать своего персонажа и навести камеру", KEY_F1],
	"dismiss": ["Снести своё здание / распустить отряд", KEY_DELETE],
	"settings": ["Настройки", KEY_F10],
	"grid": ["Включить сетку", KEY_G],
	"test_role": ["Сменить роль в одиночной игре", KEY_TAB],
	"menu_top": ["Строительство строителя / навыки тролля", KEY_9],
	"menu_secondary": ["Навыки строителя / характеристики тролля", KEY_0],
	"wall": ["Строить стену", KEY_1],
	"demolish": ["Снос своего здания", KEY_3],
	"upgrade": ["Улучшить здание", KEY_4],
	"tower": ["Строить башню", KEY_5],
	"hall": ["Строить ратушу", KEY_6],
	"gate": ["Строить ворота", KEY_7],
	"toggle_gate": ["Открыть или закрыть ворота", KEY_8],
	"rotate": ["Повернуть постройку", KEY_R],
	"repair": ["Ремонт здания", KEY_D],
	"building_menu": ["Открыть команды выбранного здания", KEY_B],
	"call_champion": ["Открыть призыв героя", KEY_H],
	"sell_item": ["Продать предмет под указателем", -MOUSE_BUTTON_RIGHT],
}
const CAMERA := {
	"camera_up": ["Камера вверх", KEY_UP], "camera_down": ["Камера вниз", KEY_DOWN],
	"camera_left": ["Камера влево", KEY_LEFT], "camera_right": ["Камера вправо", KEY_RIGHT],
	"camera_drag": ["Перетащить камеру", -MOUSE_BUTTON_MIDDLE],
	"zoom_in": ["Приблизить", -MOUSE_BUTTON_WHEEL_UP], "zoom_out": ["Отдалить", -MOUSE_BUTTON_WHEEL_DOWN],
}
const BAG_KEYS := [KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_7, KEY_KP_8]
const MOUSE_LABELS := {
	MOUSE_BUTTON_LEFT: "ЛКМ", MOUSE_BUTTON_RIGHT: "ПКМ", MOUSE_BUTTON_MIDDLE: "СКМ",
	MOUSE_BUTTON_WHEEL_UP: "Колесо ↑", MOUSE_BUTTON_WHEEL_DOWN: "Колесо ↓",
	MOUSE_BUTTON_WHEEL_LEFT: "Колесо ←", MOUSE_BUTTON_WHEEL_RIGHT: "Колесо →",
	MOUSE_BUTTON_XBUTTON1: "Мышь 4", MOUSE_BUTTON_XBUTTON2: "Мышь 5",
}


static func definitions() -> Dictionary:
	var items: Dictionary = {}
	for id: String in CONTROLS:
		items[id] = [CONTROLS[id][0], CONTROLS[id][1], "Приказы"]
	for id: String in CAMERA:
		items[id] = [CAMERA[id][0], CAMERA[id][1], "Камера"]
	for slot: int in range(BAG_KEYS.size()):
		items["item_%d" % slot] = ["Использовать предмет %d" % (slot + 1), BAG_KEYS[slot], "Инвентарь"]
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype.json"))
	for kind: String in config["buildings"]:
		var definition: Dictionary = config["buildings"][kind]
		if definition.has("cost") and not definition.get("specialization", false) and kind not in ["wall", "tower", "camp", "gate"]:
			items["construct_" + kind] = ["Строить: " + str(definition["name"]), KEY_NONE, "Строительство"]
	var sets := {"elf": config["elf_abilities"], "troll": config["hero"]["abilities"], "champion": config["champion_abilities"]}
	var captions := {"elf": "Навыки строителя", "troll": "Навыки тролля", "champion": "Навыки героя"}
	for role: String in sets:
		for key: String in sets[role]:
			var skill: Dictionary = sets[role][key]
			items[role + ":" + key] = [skill["name"], str(skill["key"]).unicode_at(0), captions[role]]
	return items


static func code(event: InputEvent) -> int:
	if event is InputEventKey:
		return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if event is InputEventMouseButton:
		return -int(event.button_index)
	return 0


static func valid(code_value: int) -> bool:
	if code_value < 0:
		return MOUSE_LABELS.has(-code_value)
	return code_value > 0 and not OS.get_keycode_string(code_value).is_empty()


static func label(code_value: int) -> String:
	if code_value == 0:
		return "—"
	return MOUSE_LABELS.get(-code_value, "—") if code_value < 0 else OS.get_keycode_string(code_value)


static func different_context(first: String, second: String) -> bool:
	if [first, second].has("order") and [first, second].has("sell_item"):
		return true
	var first_skill := first.contains(":")
	var second_skill := second.contains(":")
	if first_skill and second_skill:
		return first.get_slice(":", 0) != second.get_slice(":", 0)
	return (first == "rotate" and second_skill) or (second == "rotate" and first_skill)


static func held(code_value: int, event: InputEvent = null) -> bool:
	if code_value == 0:
		return false
	if event is InputEventWithModifiers:
		match code_value:
			KEY_SHIFT: return event.shift_pressed
			KEY_CTRL: return event.ctrl_pressed
			KEY_ALT: return event.alt_pressed
			KEY_META: return event.meta_pressed
	return Input.is_mouse_button_pressed(-code_value) if code_value < 0 else Input.is_physical_key_pressed(code_value)
