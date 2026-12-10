extends RefCounted

const FRAMES := [preload("res://view/hud_art/human_frame.png"), preload("res://view/hud_art/troll_frame.png")]
const TILES := [preload("res://view/hud_art/human_tiles.png"), preload("res://view/hud_art/troll_tiles.png")]
const PORTRAITS := [preload("res://view/hud_art/human_portrait.png"), preload("res://view/hud_art/troll_portrait.png")]
const HEALTH := [preload("res://view/hud_art/human_health.png"), preload("res://view/hud_art/troll_health.png")]
const MANA := preload("res://view/hud_art/mana.png")
const STAT_ICONS := {
	"health": preload("res://view/hud_art/stats/health.png"),
	"mana": preload("res://view/hud_art/stats/mana.png"),
	"power": preload("res://view/hud_art/stats/power.png"),
	"armor": preload("res://view/hud_art/stats/armor.png"),
	"move": preload("res://view/hud_art/stats/move.png"),
	"tempo": preload("res://view/hud_art/stats/tempo.png"),
	"work": preload("res://view/hud_art/stats/work.png"),
	"regen": preload("res://view/hud_art/stats/health.png"),
}
static var _tiles: Dictionary = {}


static func tile(role: int, index: int) -> AtlasTexture:
	var key := Vector2i(role,index)
	if not _tiles.has(key):
		var icon := AtlasTexture.new()
		icon.atlas = TILES[role]
		icon.region = Rect2((index % 5) * 96, floori(index / 5.0) * 96, 96, 96)
		icon.filter_clip = true
		_tiles[key] = icon
	return _tiles[key]


static func frame(texture: Texture2D, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.modulate_color = tint
	return style


static func slot_button(button: Button, role: int) -> void:
	var socket := tile(role,8)
	button.add_theme_stylebox_override("normal",frame(socket))
	button.add_theme_stylebox_override("disabled",frame(socket))
	button.add_theme_stylebox_override("hover",frame(socket,Color(1.40,1.30,1.12)))
	button.add_theme_stylebox_override("pressed",frame(socket,Color(0.82,0.72,0.59)))
