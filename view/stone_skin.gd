extends RefCounted

const PAPER := Color("#eee0c8")
const GOLD := Color("#e8bf83")
static var _theme: Theme
static var _textures: Dictionary = {}


static func theme() -> Theme:
	if _theme != null:
		return _theme
	_theme = Theme.new()
	_theme.default_font_size = 16
	var plate := panel(10)
	_theme.set_stylebox("panel", "Panel", plate)
	_theme.set_stylebox("panel", "PanelContainer", plate)
	var normal := _trim(Color("#39353a"), Color("#79664e"))
	var hover := _trim(Color("#514638"), Color("#c6a479"))
	var down := _trim(Color("#6a5137"), Color("#e4b778"))
	var disabled := _trim(Color("#292729"), Color("#494041"))
	var focus := _trim(Color.TRANSPARENT, Color("#bfa27b"))
	var states := {"normal": normal, "hover": hover, "pressed": down, "disabled": disabled, "focus": focus}
	for type: String in ["Button", "OptionButton", "CheckButton", "CheckBox", "MenuButton"]:
		for state: String in states:
			_theme.set_stylebox(state, type, states[state])
		for property: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			_theme.set_color(property, type, PAPER)
		_theme.set_color("font_disabled_color", type, Color("#a59888"))
	_theme.set_stylebox("normal", "LineEdit", _trim(Color("#242226"), Color("#665644")))
	_theme.set_stylebox("focus", "LineEdit", focus)
	_theme.set_color("font_color", "LineEdit", PAPER)
	_theme.set_color("font_placeholder_color", "LineEdit", Color("#a59888"))
	_theme.set_color("font_color", "Label", PAPER)
	_theme.set_color("font_color", "ItemList", PAPER)
	_theme.set_stylebox("panel", "ItemList", _trim(Color("#242126"), Color("#756048")))
	_theme.set_stylebox("selected", "ItemList", hover)
	_theme.set_stylebox("selected_focus", "ItemList", down)
	_theme.set_stylebox("panel", "PopupMenu", panel(4))
	_theme.set_stylebox("hover", "PopupMenu", hover)
	_theme.set_color("font_color", "PopupMenu", PAPER)
	_theme.set_color("font_color", "TooltipLabel", PAPER)
	_theme.set_stylebox("panel", "TooltipPanel", panel(8))
	_theme.set_stylebox("slider", "HSlider", _trim(Color("#41393b"), Color("#746352")))
	_theme.set_stylebox("grabber_area", "HSlider", _trim(Color("#9e794e"), Color("#bf9565")))
	return _theme


static func title(control: Control) -> void:
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Georgia", "Liberation Serif", "DejaVu Serif"])
	face.font_weight = 700
	control.add_theme_font_override("font", face)
	control.add_theme_color_override("font_color", GOLD)


static func panel(inset: float, foundation: bool = false) -> StyleBoxTexture:
	if not _textures.has(foundation):
		_textures[foundation] = _plate_texture(foundation)
	var style := StyleBoxTexture.new()
	style.texture = _textures[foundation]
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, 12.0)
		style.set_content_margin(side, inset)
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT if foundation else StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT if foundation else StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return style


static func _trim(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.border_width_bottom = 2
	style.set_corner_radius_all(3)
	for side: Side in [SIDE_LEFT, SIDE_RIGHT]:
		style.set_content_margin(side, 8.0)
	style.set_content_margin(SIDE_TOP, 3.0)
	style.set_content_margin(SIDE_BOTTOM, 3.0)
	return style


static func _plate_texture(foundation: bool) -> ImageTexture:
	var canvas := Image.create_empty(144, 92, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 7521
	noise.frequency = 0.109
	noise.fractal_octaves = 3
	var metal := Color("#807368")
	var bronze := Color("#b69062")
	var seam := Color("#1b191c")
	var slate := Color("#363238") if foundation else Color("#353035")
	for y: int in range(canvas.get_height()):
		for x: int in range(canvas.get_width()):
			var edge := mini(mini(x, 143 - x), mini(y, 91 - y))
			var variation := noise.get_noise_2d(x, y)
			var grit := float(posmod(x * 239 + y * 691 + x * y * 17, 97)) / 96.0 - 0.5
			var base := slate.lightened(maxf(0.0, variation) * 0.09).darkened(maxf(0.0, -variation) * 0.27)
			if foundation and edge > 8:
				var block_x := posmod(x - 12 + 33 * int(y > 45), 60)
				var block_y := posmod(y - 12, 33)
				if block_x <= 1 or block_y <= 1:
					base = base.darkened(0.40)
				elif block_x == 2 or block_y == 2:
					base = base.lightened(0.14)
			if edge <= 8:
				if edge == 0 or edge == 8:
					base = seam
				elif edge == 2 or edge == 6:
					base = bronze.darkened(0.30 + variation * 0.21)
				else:
					var lip := mini(x, y) < mini(143 - x, 91 - y)
					base = metal.lightened(0.06 + variation * 0.15) if lip else metal.darkened(0.23 + variation * 0.21)
			var rivet := Vector2(mini(x, 143 - x), mini(y, 91 - y)).distance_to(Vector2(8, 8))
			if rivet < 2.7:
				base = bronze.darkened(0.45 if rivet > 1.6 else variation * 0.24)
			base = base.lightened(maxf(0.0, grit) * 0.075).darkened(maxf(0.0, -grit) * 0.18)
			canvas.set_pixel(x, y, base)
	return ImageTexture.create_from_image(canvas)
