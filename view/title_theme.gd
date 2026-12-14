extends RefCounted

const ART := preload("res://view/title_art/menu_atlas.png")
const StoneSkin := preload("res://view/stone_skin.gd")
const GOLD := Color("#ffe4aa")
static var _theme: Theme

static func panel(padding: int = 0) -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.078, 0.058, 0.050, 0.86)
	frame.border_color = Color("#a4804f")
	frame.set_border_width_all(1)
	frame.border_width_top = 2
	frame.shadow_color = Color(0, 0, 0, 0.58)
	frame.shadow_size = 8
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		frame.set_content_margin(side, padding)
	return frame

# Nine-slice the original engraved ends around an unlettered piece of metal.
static func _plate(source: Image, hot: bool, dim: bool = false) -> StyleBoxTexture:
	var left := 74 if hot else 78
	var right := 515 if hot else 513
	var top := 327 if hot else 503
	var height := 78 if hot else 73
	var w := 140
	var img := Image.create_empty(w, height, false, Image.FORMAT_RGBA8)
	for y in height:
		for x in w:
			var sx := (389 if hot else 410) + int(float(x-31) / (w-62) * 44)
			if x < 31:
				sx = left+x
			elif x >= w-31:
				sx = right-(w-1-x)
			var color := source.get_pixel(sx, top+y)
			var inset := absf(2.0*y/(height-1)-1.0)*24.0
			color.a = clampf(minf(x, w-1-x)-inset+0.5, 0.0, 1.0)
			if dim:
				color = color.darkened(0.49)
			img.set_pixel(x,y,color)
	img.resize(70, 38, Image.INTERPOLATE_LANCZOS)
	var plate := StyleBoxTexture.new()
	plate.texture = ImageTexture.create_from_image(img)
	for side in [SIDE_LEFT,SIDE_RIGHT]:
		plate.set_texture_margin(side, 16)
		plate.set_content_margin(side, 16)
	for side in [SIDE_TOP,SIDE_BOTTOM]:
		plate.set_texture_margin(side, 4)
		plate.set_content_margin(side, 5)
	return plate

static func theme() -> Theme:
	if _theme != null:
		return _theme
	_theme = StoneSkin.theme().duplicate()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Cambria", "Georgia", "Liberation Serif", "DejaVu Serif"])
	var source := ART.get_image()
	var dark := _plate(source,false)
	var gold := _plate(source,true)
	var muted := _plate(source,false,true)
	for type in ["Button","OptionButton","CheckButton","CheckBox"]:
		for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
			var style := dark
			if state in ["hover","pressed","hover_pressed"]:
				style = gold
			elif state == "disabled":
				style = muted
			if state == "focus":
				var focus := StyleBoxFlat.new()
				focus.draw_center = false
				focus.border_color = GOLD
				focus.border_width_bottom = 2
				_theme.set_stylebox(state,type,focus)
			else:
				_theme.set_stylebox(state,type,style)
		_theme.set_font("font",type,font)
		_theme.set_font_size("font_size",type,17)
		_theme.set_color("font_color",type,GOLD)
		_theme.set_color("font_hover_color",type,Color("#fff2c9"))
		_theme.set_color("font_disabled_color",type,Color("#92877a"))
	for type in ["TabBar","TabContainer"]:
		_theme.set_stylebox("tab_selected",type,gold)
		_theme.set_stylebox("tab_unselected",type,dark)
		_theme.set_stylebox("tab_hovered",type,gold)
		_theme.set_font("font",type,font)
	for type in ["PanelContainer","PopupMenu","TabContainer","Tree"]:
		_theme.set_stylebox("panel",type,panel(6 if type != "PanelContainer" else 0))
	var selected := StyleBoxFlat.new()
	selected.bg_color = Color("#614326")
	selected.border_color = Color("#e8b359")
	selected.border_width_left = 3
	for state in ["selected","selected_focus"]:
		_theme.set_stylebox(state,"Tree",selected)
	_theme.set_constant("v_separation","Tree",12)
	_theme.set_color("font_color","Tree",GOLD)
	return _theme
