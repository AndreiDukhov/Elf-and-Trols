extends RefCounted

const StoneSkin := preload("res://view/stone_skin.gd")
const Icon := preload("res://view/rts_icon.gd")
const ACTION_IMAGES := {
	"upgrade": "upgrade", "gate": "gate", "research_menu": "study", "specialize_menu": "tower",
	"engineer_menu": "engineer_1", "infantry_menu": "infantry_2", "champion_menu": "champion",
	"clear_building_queue": "cancel_order", "woodcutter_menu": "woodcutter", "shop_menu": "elf_shop",
}
static var _plates: Dictionary = {}


static func theme() -> Theme:
	var skin := StoneSkin.theme().duplicate() as Theme
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		skin.set_stylebox(state, "Button", plate(state))
	skin.set_stylebox("panel", "PanelContainer", plate("panel"))
	skin.set_stylebox("panel", "TooltipPanel", plate("panel"))
	skin.set_color("font_color", "Button", Color("#f9d999"))
	return skin


static func button(control: Button, command: String = "") -> void:
	if not control.has_theme_font_override("font"):
		StoneSkin.title(control)
	control.add_theme_color_override("font_color", Color("#f9d999"))
	control.add_theme_color_override("font_hover_color", Color("#fff1c1"))
	control.add_theme_color_override("font_pressed_color", Color("#f8c46c"))
	control.add_theme_color_override("font_disabled_color", Color("#bcaa91"))
	control.add_theme_color_override("font_outline_color", Color("#150b05"))
	control.add_theme_constant_override("outline_size", 2)
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		control.add_theme_stylebox_override(state, plate(state))
	control.add_theme_stylebox_override("hover_pressed", plate("pressed"))
	if ACTION_IMAGES.has(command):
		control.icon = Icon.roster_image(ACTION_IMAGES[command])
		control.add_theme_constant_override("icon_max_width", 36)
		control.add_theme_constant_override("h_separation", 10)
		control.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		control.alignment = HORIZONTAL_ALIGNMENT_LEFT


static func plate(state: String) -> StyleBoxTexture:
	if _plates.has(state):
		return _plates[state]
	# Nine-slice the bronze rim so the corners stay crisp at HUD and menu sizes.
	var panel := state == "panel"
	var highlight := state == "hover"
	var top := Color("#4c3220") if highlight else Color("#39251c")
	var bottom := Color("#2d170e") if highlight else Color("#150f0e")
	if panel:
		top = Color("#281b16")
		bottom = Color("#100e0e")
	elif state == "pressed":
		top = Color("#1a0e0a")
		bottom = Color("#542517")
	elif state == "disabled":
		top = Color("#241f1b")
		bottom = Color("#141313")
	var rim := [Color("#100b07"), Color("#bd8f48"), Color("#684320"), Color("#1c110b")]
	if panel:
		rim.append_array([Color("#906533"), Color("#3d2c19"), Color("#150f0a")])
	var image := Image.create_empty(112, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 112:
			var dx := mini(x, 111 - x)
			var dy := mini(y, 63 - y)
			var edge := mini(mini(dx, dy), dx + dy - 4)
			var color := top.lerp(bottom, float(y) / 63.0)
			var grain := float(posmod(x * 47 + y * 31 + x * y * 67, 29)) / 29.0
			color = color.lightened(grain * 0.023)
			if edge < 0:
				color = Color.TRANSPARENT
			elif edge < rim.size():
				color = rim[edge]
				if edge == 1 or edge == 4:
					color = color.lightened(0.13 * grain + (0.25 if highlight else 0.0))
			elif dx + dy < (20 if panel else 12):
				color = Color("#e6bc6c") if dx == dy else Color("#81582c")
			if state == "disabled":
				color = color.lerp(Color("#211d19"), 0.42) if edge >= 0 else color
			image.set_pixel(x, y, color)
	var box := StyleBoxTexture.new()
	box.texture = ImageTexture.create_from_image(image)
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(side, 13)
		box.set_content_margin(side, 13 if panel else 5)
	_plates[state] = box
	return box
