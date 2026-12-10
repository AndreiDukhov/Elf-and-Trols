extends VBoxContainer

const MatchState = preload("res://simulation/match_state.gd")
const RtsIcon = preload("res://view/rts_icon.gd")
const RESEARCH_ICONS := {
	"damage": "stat:power", "rate": "stat:tempo", "armor": "stat:armor",
	"repair": "hammer", "economy": "coins", "range": "signal", "resist": "rune",
	"arcane_unlock": "orb", "poison_unlock": "poison_flask",
}

var slots: HFlowContainer
var caption: Label
var progress: ProgressBar


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 2)
	caption = Label.new()
	caption.add_theme_font_size_override("font_size", 21)
	caption.add_theme_color_override("font_color", Color("#ebcc97"))
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(caption)
	slots = HFlowContainer.new()
	slots.add_theme_constant_override("h_separation", 2)
	slots.add_theme_constant_override("v_separation", 2)
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(slots)
	var empty_frame := _frame(Color("#242127"), Color("#65594e"))
	var active_frame := _frame(Color("#3d3024"), Color("#ceaa6e"))
	for index: int in range(MatchState.BUILDING_QUEUE_LIMIT):
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(43, 48)
		slot.mouse_filter = Control.MOUSE_FILTER_PASS
		slot.add_theme_stylebox_override("panel", active_frame if index == 0 else empty_frame)
		slots.add_child(slot)
		var number := Label.new()
		number.text = str(index + 1)
		number.position = Vector2(3, 1)
		number.add_theme_font_size_override("font_size", 14)
		number.add_theme_color_override("font_color", Color("#c2ad94"))
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(number)
		var icon := RtsIcon.new()
		icon.name = "Icon"
		icon.position = Vector2(4, 10)
		icon.size = Vector2(35, 32)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(icon)
		var tier := Label.new()
		tier.name = "Tier"
		tier.position = Vector2(26, 0)
		tier.add_theme_font_size_override("font_size", 14)
		tier.add_theme_color_override("font_color", Color("#f3d094"))
		tier.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(tier)
		if index == 0:
			progress = ProgressBar.new()
			progress.position = Vector2(3, 42)
			progress.size = Vector2(37, 4)
			progress.max_value = 1.0
			progress.step = 0.0
			progress.show_percentage = false
			progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
			progress.add_theme_stylebox_override("background", _frame(Color("#211b1c"), Color("#211b1c")))
			progress.add_theme_stylebox_override("fill", _frame(Color("#ddb569"), Color("#ddb569")))
			slot.add_child(progress)
	hide()


func refresh(state: MatchState, owner: int, cell: Vector2i) -> void:
	if state.buildings.get(cell, {}).get("owner") != owner:
		hide()
		return
	var active: Dictionary = state.upgrades.get(cell, {})
	var waiting: Array = state.building_orders.get(cell, [])
	visible = not active.is_empty() or not waiting.is_empty()
	if not visible:
		return
	var running := not active.is_empty()
	var jobs := waiting.duplicate()
	if running:
		jobs.push_front(active)
	var head := ""
	for index: int in range(slots.get_child_count()):
		var slot := slots.get_child(index) as Panel
		var icon := slot.get_node("Icon") as RtsIcon
		var tier := slot.get_node("Tier") as Label
		if index >= jobs.size():
			icon.show_mark("")
			slot.tooltip_text = ""
			tier.text = ""
			continue
		var job: Dictionary = jobs[index]
		var display := _presentation(state.content, job)
		slot.tooltip_text = display[0]
		icon.show_mark(display[1])
		tier.text = display[2]
		if index == 0:
			head = display[0]
	var status: String
	if running:
		var remaining := float(active["remaining"])
		progress.value = 1.0 - remaining / maxf(1.0, float(active["duration"]))
		if remaining > 0.0:
			var haste: Dictionary = state.units[owner].effects.get("hasten", {})
			var faster_ticks := maxi(0, int(haste.get("until", 0)) - state.tick - 1)
			var speed := maxf(1.0, float(haste.get("power", 1.0)))
			var ticks := minf(remaining / speed, faster_ticks) + maxf(0.0, remaining - faster_ticks * speed)
			status = "Осталось %.1f с" % (ceilf(ticks) / state.ticks_per_second)
		else:
			status = "Выход занят"
	else:
		progress.value = 0.0
		status = state.waiting_order_reason(cell)
		if status.is_empty():
			status = "Ожидает начала"
	var text := "Очередь · %s" % status
	if caption.text != text:
		caption.text = text
	caption.tooltip_text = "%s\n%s" % [head, status]
	slots.get_child(0).tooltip_text = caption.tooltip_text


func _presentation(content: Dictionary, job: Dictionary) -> Array:
	var key: String = job["key"]
	match job["job"]:
		"upgrade":
			var kind: String = job["building"]
			return ["%s · уровень %d" % [content["buildings"][kind]["name"], job["level"]], kind, str(job["level"])]
		"research":
			return [content["research"][key]["name"], RESEARCH_ICONS[key], ""]
		"specialize":
			return ["Специализация · %s" % content["buildings"][key]["name"], key, ""]
		"hire_engineer":
			return [content["engineers"]["tiers"][key]["name"], RtsIcon.crew_portrait("engineer", int(key)), key]
		"hire_woodcutter":
			return [content["forestry"]["tiers"][key]["name"], RtsIcon.crew_portrait("woodcutter", int(key)), key]
		"hire_infantry":
			return [content["military"]["infantry"]["tiers"][key]["name"], RtsIcon.crew_portrait("infantry", int(key)), key]
		"hire_wolf":
			return [content["military"]["wolves"]["name"], "wolf", ""]
		"hire_champion":
			return [content["units"]["champion"]["name"], "champion", ""]
		"elf_purchase":
			var item: Dictionary = content["elf_supplies"][key]
			return [item["name"], item["icon"], ""]
	return ["", "", ""]


func _frame(fill: Color, border: Color) -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color = fill
	frame.border_color = border
	frame.set_border_width_all(1)
	return frame
