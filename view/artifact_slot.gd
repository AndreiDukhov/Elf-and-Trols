extends Button

const ArtifactIcon = preload("res://view/artifact_icon.gd")

signal drag_started
signal dropped(source: Dictionary, target: int)
signal sell_requested(slot: int)

var item: String = ""
var slot: int = -1
var tier := 1
var dock_slot := false
var accent: Color = Color.WHITE
var can_drop: Callable
var icon_view: ArtifactIcon
var caption: Label
@onready var bindings: Node = get_node("/root/PlayerSettings")


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(48, 50)
	icon_view = ArtifactIcon.new()
	icon_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(icon_view)
	caption = Label.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 13)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -19
	add_child(caption)
	_apply_style()


func render(key: String, tint: Color, label: String, hint: String, locked: bool, rank: int = 1) -> void:
	if key != item or tint != accent or label != caption.text or tier != rank:
		tier = rank
		item = key
		accent = tint
		icon_view.configure(item, accent, tier)
		icon_view.offset_bottom = -17 if not label.is_empty() else 0
		caption.text = label
		_apply_style()
	if disabled != locked:
		disabled = locked
	if tooltip_text != hint:
		tooltip_text = hint


func _apply_style() -> void:
	if dock_slot:
		preload("res://view/faction_art.gd").slot_button(self, 1)
		return
	var stroke: Color = Color("#79654f") if item.is_empty() else ArtifactIcon.TIER_COLORS[tier - 1].darkened(0.32)
	add_theme_stylebox_override("normal", _style(Color("#332b2d"), stroke))
	add_theme_stylebox_override("hover", _style(Color("#514335"), stroke.lightened(0.2)))
	add_theme_stylebox_override("pressed", _style(Color("#654d37"), stroke))
	add_theme_stylebox_override("disabled", _style(Color("#2a2528"), stroke.darkened(0.18)))


func _style(fill: Color, stroke: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = stroke
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	return style


func _gui_input(event: InputEvent) -> void:
	if slot >= 0 and not item.is_empty() and bindings.binding_pressed("sell_item", event):
		sell_requested.emit(slot)
		accept_event()


func _get_drag_data(_position: Vector2) -> Variant:
	if disabled or item.is_empty():
		return null
	var preview := ArtifactIcon.new()
	preview.custom_minimum_size = Vector2(50, 50)
	preview.size = Vector2(50, 50)
	preview.configure(item, accent, tier)
	set_drag_preview(preview)
	drag_started.emit()
	if slot < 0:
		return {"item": item}
	return {"from": slot}


func _can_drop_data(_position: Vector2, source: Variant) -> bool:
	return slot >= 0 and source is Dictionary and can_drop.is_valid() and can_drop.call(source, slot)


func _drop_data(_position: Vector2, source: Variant) -> void:
	dropped.emit(source, slot)
