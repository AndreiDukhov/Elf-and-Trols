extends Control

const ATLAS := preload("res://view/artifact_atlas.png")
# Bounds follow the painted rows, including the taller legendary row.
const ROWS := [0.0, 0.199, 0.398, 0.594, 0.778, 1.0]
const TIER_COLORS := [Color("#e2e4e6"), Color("#65d587"), Color("#ffc44d"), Color("#b37bff"), Color("#ed9aff")]
const LIGHT_COLORS := [Color("#ffffff"), Color("#b8ffbd"), Color("#fff1a4"), Color("#e8cbff"), Color("#ffde87")]
const RARITY := preload("res://view/artifact_rarity.gdshader")
static var _finishes: Dictionary = {}
const CELLS := {
	"claws": 0,
	"jagged_spear": 1, "sunder_spear": 1, "mountain_bane": 1,
	"axe": 2, "black_axe": 2, "ruin_edge": 2, "bloodblade": 2, "forged_edge": 2,
	"fang": 3, "vampire_fang": 3, "duelist_fang": 3,
	"hammer": 4, "ironmaul": 4, "titan_maul": 4, "citadel_maul": 4,
	"drum": 5, "warmarch": 5, "war_drum": 5, "storm_drums": 5, "fury_engine": 5,
	"armor": 6, "runeguard": 6, "obsidian_plate": 6, "obsidian_carapace": 6, "wild_plate": 6,
	"charm": 7, "stone_skin": 7, "heart": 7, "everspring": 7, "ancient_heart": 7, "eternal_ember": 7,
	"shield": 8, "greyward": 8, "void_shield": 8, "night_bastion": 8,
	"crown": 9, "blood_crest": 9,
	"boots": 10, "windboots": 10, "thunder_boots": 10, "windwalker": 10, "stormstride": 10,
	"feather": 11, "sky_runner": 11,
	"spur": 12, "hunter_spurs": 12,
	"ring": 13, "dustring": 13, "storm_ring": 13,
	"compass": 14, "swiftcharm": 14, "tempest_compass": 14, "rift_compass": 14,
	"health_potion": 15, "tonic": 15,
	"mana_potion": 16, "clarity": 16,
	"home_scroll": 17, "blood_contract": 17,
	"runner_belt": 18, "storm_belt": 18,
	"shaman_mask": 19,
	"caldera_maul": 20,
	"thunder_grips": 21,
	"crimson_reaper": 22,
	"last_citadel": 23,
	"seven_winds": 24,
}

var item := ""
var tier := 1


func configure(key: String, _tint: Color, rank: int = 1) -> void:
	item = key
	tier = clampi(rank, 1, TIER_COLORS.size())
	if CELLS.has(item):
		var row := int(CELLS[item]) / 5
		var cache_key := Vector2i(tier, row)
		if not _finishes.has(cache_key):
			var finish := ShaderMaterial.new()
			finish.shader = RARITY
			finish.set_shader_parameter("shadow_tint", TIER_COLORS[tier - 1])
			finish.set_shader_parameter("light_tint", LIGHT_COLORS[tier - 1])
			finish.set_shader_parameter("row_bounds", Vector2(ROWS[row], ROWS[row + 1]))
			_finishes[cache_key] = finish
		material = _finishes[cache_key]
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()


func _draw() -> void:
	if not CELLS.has(item):
		return
	var cell := int(CELLS[item])
	var row := floori(cell / 5.0)
	var tex := ATLAS.get_size()
	var uv := Rect2((cell % 5) * tex.x / 5.0, tex.y * ROWS[row],
		tex.x / 5.0, tex.y * (ROWS[row + 1] - ROWS[row]))
	var side := minf(size.x, size.y)
	var frame := Rect2((size - Vector2.ONE * side) * 0.5, Vector2.ONE * side).grow(-2.0)
	draw_texture_rect_region(ATLAS, frame, uv.grow(-1.5))
	draw_rect(frame, TIER_COLORS[tier - 1].darkened(0.24), false, 1.7)
	for pip: int in range(tier):
		var pos := frame.position + Vector2(4 + pip * 4, frame.size.y - 4)
		draw_circle(pos, 2.2, Color("#221b1d"))
		draw_circle(pos, 1.4, TIER_COLORS[tier - 1])
