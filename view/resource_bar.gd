extends PanelContainer

const RtsIcon := preload("res://view/rts_icon.gd")
const MatchState := preload("res://simulation/match_state.gd")
const NAMES := {"gold": "Золото", "wood": "Древесина", "crystals": "Кристаллы"}
const COLORS := {"gold": Color("#ffd079"), "wood": Color("#e1c096"), "crystals": Color("#ddbbff")}

var counters: Dictionary = {}
var income: Label
var hit: Label
var healing: RtsIcon


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	minimum_size_changed.connect(reset_size)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	for key: String in NAMES:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 4)
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.tooltip_text = NAMES[key]
		row.add_child(cell)
		var icon := _icon(cell, "resource_" + key)
		icon.custom_minimum_size = Vector2(30, 30)
		var value := _label(cell, COLORS[key], 17)
		counters[key] = value
		if key == "gold":
			income = _label(cell, Color("#bad79f"), 13)
			hit = _label(cell, Color("#ffd079"), 13)
	healing = _icon(row, "stat:regen")
	healing.mouse_filter = Control.MOUSE_FILTER_STOP
	healing.tooltip_text = "Лечение в лагере"


func refresh(state: MatchState, player: int) -> void:
	var troll := player == 2
	counters.gold.text = str(state.gold[player])
	for key: String in ["wood", "crystals"]:
		counters[key].get_parent().visible = not troll
	if not troll:
		counters.wood.text = str(state.wood[player])
		counters.crystals.text = str(state.crystals[player])
	var rate := state.passive_income(player, "gold")
	income.visible = rate > 0.0
	if income.visible:
		income.text = "+%s/с" % String.num(rate, 1).trim_suffix(".0")
	var last := state.hunter_last_damage_gold_tick
	hit.visible = troll and last >= 0 and state.tick - last <= state.ticks_per_second * 1.4
	if hit.visible:
		hit.text = "+%d" % state.hunter_last_damage_gold
	healing.visible = troll and state.hunter_at_outpost()


func _icon(parent: Control, mark: String) -> RtsIcon:
	var icon := RtsIcon.new()
	icon.custom_minimum_size = Vector2(22, 22)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.show_mark(mark)
	parent.add_child(icon)
	return icon


func _label(parent: Control, tint: Color, font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color("#211b15"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
