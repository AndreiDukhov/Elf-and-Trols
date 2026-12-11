extends Control

const FactionArt := preload("res://view/faction_art.gd")

const ROSTER := preload("res://view/roster_resources.png")
const COMPANY := preload("res://view/hud_art/company_portraits.jpg")
const BUILDINGS := preload("res://view/hud_art/human_buildings.png")
const ORDERS := preload("res://view/hud_art/human_orders.png")
const ORDER_TILES := [
	"study:damage", "study:rate", "study:armor", "study:repair", "study:economy",
	"study:range", "study:resist", "study:arcane_unlock", "study:poison_unlock", "hero_skills",
	"cannon", "frost", "fire", "arcane", "poison",
	"supply:heal", "supply:mana", "supply:ward", "supply:tools", "supply:wind",
	"supply:mist", "supply:haste", "supply:renewal", "mend", "demolish"
]
const BUILDING_TILES := [
	"camp", "gate", "tower", "wall", "mine", "mill", "crystal", "barracks",
	"repair", "watch", "research", "elf_shop", "build", "upgrade", "study", "cancel_order"
]
const COMPANY_TILES := {
	"engineer_1": Vector2i(0, 0), "engineer_2": Vector2i(1, 0), "engineer_3": Vector2i(2, 0),
	"wolf": Vector2i(0, 1), "goblin_wave": Vector2i(1, 1), "champion": Vector2i(2, 1),
}
const RESOURCES := {
	"resource_gold": preload("res://view/art/gold.png"),
	"resource_wood": preload("res://view/art/wood.png"),
	"resource_crystals": preload("res://view/art/crystals.png"),
}
const TILES := {
	"woodcutter": Vector2i(0, 0), "master_woodcutter": Vector2i(1, 0),
	"infantry_1": Vector2i(2, 0), "infantry_2": Vector2i(0, 1),
	"infantry_3": Vector2i(1, 1), "infantry_4": Vector2i(2, 1),
}

static var _portraits: Dictionary = {}

var mark: String = ""
var framed: bool = false
var portrait_window := false
var artwork: Texture2D:
	set(value):
		if artwork != value:
			artwork = value
			queue_redraw()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


static func crew_portrait(kind: String, tier: int) -> String:
	match kind:
		"woodcutter":
			return "master_woodcutter" if tier >= 3 else "woodcutter"
		"infantry":
			return "infantry_%d" % clampi(tier, 1, 4)
		"engineer":
			return "engineer_%d" % clampi(tier, 1, 3)
		"wolf", "goblin_wave":
			return kind
	return "stat:regen"


func show_mark(key: String) -> void:
	if mark != key:
		mark = key
		queue_redraw()


func _draw() -> void:
	if artwork != null:
		draw_texture_rect(artwork, Rect2(Vector2.ZERO,size), false)
		return
	var picture := roster_image(mark)
	if portrait_window:
		var window := Rect2(Vector2.ZERO, size)
		draw_rect(window, Color("#181410"))
		if mark in ["elf", "hunter"]:
			draw_texture_rect(FactionArt.PORTRAITS[int(mark == "hunter")], window, false)
			return
		if picture != null:
			var extent := picture.get_size()
			var crop := window.size * minf(extent.x / size.x, extent.y / size.y)
			draw_texture_rect_region(picture, window, Rect2((extent - crop) * 0.5, crop))
			return
	var scale_factor := minf(size.x, size.y) / 48.0
	draw_set_transform((size - Vector2.ONE * scale_factor * 48.0) * 0.5, 0.0, Vector2.ONE * scale_factor)
	if RESOURCES.has(mark):
		draw_texture_rect(RESOURCES[mark], Rect2(0, 0, 48, 48), false)
		return
	if framed:
		draw_rect(Rect2(0, 0, 48, 48), Color("#1a292d"))
		draw_circle(Vector2(24, 24), 19, Color("#263b3d"), true, -1, true)
		draw_rect(Rect2(0.5, 0.5, 47, 47), Color("#4e6867"), false, 1.0)
	if mark.is_empty():
		return
	if picture != null:
		draw_texture_rect(picture, Rect2(1, 1, 46, 46), false)
		if framed:
			draw_rect(Rect2(1, 1, 46, 46), Color("#99764d"), false, 1.0)
		return
	if mark.begins_with("stat:"):
		_draw_stat(mark.trim_prefix("stat:"))
		return
	if mark.begins_with("ability:"):
		_draw_ability(mark.trim_prefix("ability:"))
		return
	var stone := Color("#b3b9ab")
	var warm := Color("#dfaf75")
	var leaf := Color("#9accac")
	var ink := Color("#25383b")
	match mark:
		"elf", "hunter":
			draw_texture_rect_region(FactionArt.PORTRAITS[int(mark == "hunter")], Rect2(2, 2, 44, 44), Rect2(32,32,180,180))
			draw_rect(Rect2(1, 1, 46, 46), warm.darkened(0.35), false, 1.0)
		"move_order":
			var arrow := Color("#a5c684")
			_poly([Vector2(7, 37), Vector2(24, 20), Vector2(16, 15), Vector2(40, 8), Vector2(34, 33), Vector2(28, 26), Vector2(13, 42)], arrow)
			_line(Vector2(12, 35), Vector2(34, 14), arrow.lightened(0.36))
		"attack_move":
			_poly([Vector2(14, 33), Vector2(33, 10), Vector2(42, 6), Vector2(39, 18), Vector2(20, 36)], Color("#e38062"))
			_line(Vector2(17, 33), Vector2(38, 11), Color("#ffdfae"))
			_line(Vector2(10, 26), Vector2(25, 39), warm)
			_line(Vector2(9, 41), Vector2(17, 32), warm)
		"stop_order":
			_poly([Vector2(12, 29), Vector2(8, 20), Vector2(11, 18), Vector2(17, 23), Vector2(15, 11), Vector2(19, 10), Vector2(21, 20), Vector2(21, 7), Vector2(26, 7), Vector2(27, 20), Vector2(29, 9), Vector2(33, 10), Vector2(32, 22), Vector2(36, 15), Vector2(40, 17), Vector2(36, 31), Vector2(30, 39), Vector2(18, 38)], warm)
			_line(Vector2(17, 40), Vector2(31, 40), stone)
		"wall":
			draw_rect(Rect2(8, 14, 32, 23), stone)
			for y: int in [21, 30]:
				_line(Vector2(8, y), Vector2(40, y), ink)
			_line(Vector2(24, 14), Vector2(24, 21), ink)
			_line(Vector2(17, 21), Vector2(17, 30), ink)
			_line(Vector2(31, 21), Vector2(31, 30), ink)
			_line(Vector2(24, 30), Vector2(24, 37), ink)
		"tower":
			_poly([Vector2(11, 10), Vector2(17, 10), Vector2(17, 15), Vector2(22, 15), Vector2(22, 10),
				Vector2(27, 10), Vector2(27, 15), Vector2(32, 15), Vector2(32, 10), Vector2(38, 10),
				Vector2(38, 22), Vector2(33, 24), Vector2(36, 40), Vector2(12, 40), Vector2(15, 24), Vector2(11, 22)], stone)
			draw_rect(Rect2(22, 24, 4, 8), ink)
		"camp", "shop", "elf_shop":
			draw_rect(Rect2(12, 22, 24, 16), warm.darkened(0.22))
			_poly([Vector2(6, 24), Vector2(24, 9), Vector2(42, 24)], leaf)
			draw_rect(Rect2(20, 27, 8, 11), ink)
			if mark != "camp":
				draw_rect(Rect2(32, 26, 4, 6), warm.lightened(0.28))
			if mark == "elf_shop":
				draw_rect(Rect2(11, 20, 26, 4), Color("#cb795b"))
		"gate", "lift":
			draw_rect(Rect2(10, 13, 28, 25), warm.darkened(0.14))
			for x: int in [16, 24, 32]:
				_line(Vector2(x, 13), Vector2(x, 38), ink)
			_line(Vector2(10, 30), Vector2(38, 30), stone)
			if mark == "lift":
				_chevron(13, leaf)
		"upgrade":
			_chevron(16, leaf)
			_chevron(28, leaf.darkened(0.12))
		"signal":
			draw_arc(Vector2(24, 24), 14, 0, TAU, 28, leaf, 2.7, true)
			draw_circle(Vector2(24, 24), 4.5, warm, true, -1, true)
		"remove":
			_line(Vector2(14, 14), Vector2(34, 34), warm)
			_line(Vector2(34, 14), Vector2(14, 34), warm)
		"tree":
			draw_rect(Rect2(21, 28, 6, 12), warm.darkened(0.32))
			_poly([Vector2(24, 7), Vector2(39, 34), Vector2(9, 34)], leaf.darkened(0.13))
			_poly([Vector2(24, 7), Vector2(32, 23), Vector2(16, 23)], leaf)
		"mine":
			_line(Vector2(10, 39), Vector2(34, 11), warm)
			draw_arc(Vector2(26, 23), 14, -2.2, 0.3, 16, stone, 5.0, true)
			draw_circle(Vector2(32, 34), 6, warm, true, -1.0, true)
		"crystal":
			_poly([Vector2(12, 35), Vector2(10, 23), Vector2(24, 5), Vector2(37, 23), Vector2(32, 37), Vector2(23, 42)], Color("#ab90ec"))
			_poly([Vector2(24, 5), Vector2(26, 24), Vector2(23, 42), Vector2(12, 35), Vector2(10, 23)], Color("#735fab"))
			_line(Vector2(26, 24), Vector2(37, 23), Color("#d6beff"))
		"research":
			_poly([Vector2(5, 12), Vector2(16, 10), Vector2(24, 15), Vector2(32, 10), Vector2(43, 12), Vector2(43, 35), Vector2(32, 33), Vector2(24, 38), Vector2(16, 33), Vector2(5, 35)], Color("#e2c999"))
			_line(Vector2(24, 16), Vector2(24, 35), warm.darkened(0.45))
			for x: int in [8, 30]:
				_line(Vector2(x, 20), Vector2(x + 9, 21), warm.darkened(0.45))
				_line(Vector2(x, 26), Vector2(x + 9, 27), warm.darkened(0.45))
		"repair":
			_poly([Vector2(6, 14), Vector2(42, 14), Vector2(38, 22), Vector2(29, 24), Vector2(28, 31), Vector2(35, 33), Vector2(35, 38), Vector2(13, 38), Vector2(13, 33), Vector2(19, 31), Vector2(18, 24), Vector2(10, 22)], stone)
			_line(Vector2(10, 15), Vector2(38, 15), stone.lightened(0.25))
		"watch":
			_poly([Vector2(8, 18), Vector2(37, 9), Vector2(40, 19), Vector2(13, 27)], warm)
			_line(Vector2(24, 22), Vector2(16, 39), stone)
			_line(Vector2(24, 22), Vector2(33, 39), stone)
		"barracks", "hunter_camp":
			var banner := Color("#b9654a") if mark == "hunter_camp" else Color("#5396bb")
			draw_rect(Rect2(9, 27, 31, 12), stone.darkened(0.23))
			for x: int in [9, 22, 35]:
				draw_rect(Rect2(x, 22, 5, 7), stone)
			_line(Vector2(19, 8), Vector2(19, 28), warm)
			_poly([Vector2(20, 9), Vector2(40, 9), Vector2(34, 15), Vector2(40, 20), Vector2(20, 20)], banner)
		"helmet":
			_poly([Vector2(8, 24), Vector2(14, 12), Vector2(24, 7), Vector2(34, 12), Vector2(40, 24), Vector2(36, 38), Vector2(28, 38), Vector2(28, 27), Vector2(20, 27), Vector2(20, 38), Vector2(12, 38)], stone)
			_line(Vector2(24, 9), Vector2(24, 24), warm)
		"hammer":
			_line(Vector2(13, 39), Vector2(34, 16), warm)
			_poly([Vector2(14, 16), Vector2(24, 7), Vector2(40, 22), Vector2(31, 31)], stone)
		"coins":
			draw_circle(Vector2(18, 26), 11, warm.darkened(0.28), true, -1.0, true)
			draw_circle(Vector2(29, 20), 11, warm, true, -1.0, true)
			draw_arc(Vector2(29, 20), 7, 0, TAU, 20, warm.darkened(0.33), 2.0, true)
		"rune":
			_poly([Vector2(24, 6), Vector2(41, 24), Vector2(24, 42), Vector2(7, 24)], Color("#514471"))
			var glow := Color("#d0a9f1")
			_line(Vector2(24, 12), Vector2(24, 36), glow)
			_line(Vector2(24, 24), Vector2(33, 16), glow)
			_line(Vector2(24, 24), Vector2(15, 16), glow)
		"orb":
			draw_circle(Vector2(24, 24), 15, Color("#6f69b7"), true, -1.0, true)
			draw_arc(Vector2(24, 24), 18, -2.7, 0.4, 20, Color("#d6beff"), 2.0, true)
			draw_circle(Vector2(20, 19), 6, Color("#d6beff"), true, -1.0, true)
		"poison_flask":
			_poly([Vector2(18, 9), Vector2(30, 9), Vector2(28, 19), Vector2(38, 33), Vector2(34, 40), Vector2(14, 40), Vector2(10, 33), Vector2(20, 19)], Color("#81b696"))
			draw_rect(Rect2(18, 8, 12, 5), warm)
			draw_circle(Vector2(25, 31), 4, ink, true, -1.0, true)
		"cannon":
			draw_rect(Rect2(7, 16, 32, 11), stone)
			draw_rect(Rect2(34, 13, 7, 17), stone.lightened(0.24))
			draw_circle(Vector2(17, 32), 8, warm, true, -1.0, true)
			draw_circle(Vector2(17, 32), 3, ink, true, -1.0, true)
		"fire":
			_poly([Vector2(27, 6), Vector2(38, 24), Vector2(37, 35), Vector2(28, 42), Vector2(17, 41), Vector2(10, 32), Vector2(12, 23), Vector2(19, 27)], Color("#e6814d"))
			_poly([Vector2(26, 23), Vector2(32, 33), Vector2(26, 39), Vector2(19, 36)], Color("#ffd17e"))
		"frost":
			for arm: int in range(6):
				var direction := Vector2.UP.rotated(arm * TAU / 6.0)
				_line(Vector2(24, 24), Vector2(24, 24) + direction * 16, Color("#9edbf1"))
		"arcane":
			var spark := Color("#caa1ff")
			_poly([Vector2(24, 5), Vector2(29, 19), Vector2(43, 24), Vector2(29, 29), Vector2(24, 43), Vector2(19, 29), Vector2(5, 24), Vector2(19, 19)], spark)
			draw_circle(Vector2(24, 24), 5, Color("#f4dbff"), true, -1.0, true)
		"poison":
			_line(Vector2(10, 37), Vector2(35, 12), stone)
			_poly([Vector2(17, 21), Vector2(40, 7), Vector2(27, 30)], Color("#a5cb54"))
			draw_circle(Vector2(32, 33), 4, Color("#a5cb54"), true, -1.0, true)
		"paw":
			for toe: Vector2 in [Vector2(11, 21), Vector2(19, 13), Vector2(29, 13), Vector2(37, 21)]:
				draw_circle(toe, 4.5, warm, true, -1.0, true)
			_poly([Vector2(24, 23), Vector2(34, 31), Vector2(35, 37), Vector2(29, 40), Vector2(24, 37), Vector2(19, 40), Vector2(13, 37), Vector2(14, 31)], warm)
		"crown":
			_poly([Vector2(8, 12), Vector2(18, 22), Vector2(24, 8), Vector2(30, 22), Vector2(40, 12), Vector2(35, 36), Vector2(13, 36)], warm)
			draw_circle(Vector2(24, 28), 3.5, Color("#a75153"), true, -1.0, true)


func _poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func _line(from: Vector2, to: Vector2, color: Color) -> void:
	draw_line(from, to, color, 2.8, true)


func _chevron(y: float, color: Color) -> void:
	_line(Vector2(13, y + 6), Vector2(24, y - 3), color)
	_line(Vector2(24, y - 3), Vector2(35, y + 6), color)


static func roster_image(key: String) -> AtlasTexture:
	if _portraits.has(key):
		return _portraits[key]
	var sheet: Texture2D
	var cell: Vector2i
	var columns := 3
	if TILES.has(key):
		sheet = ROSTER
		cell = TILES[key]
	elif COMPANY_TILES.has(key):
		sheet = COMPANY
		cell = COMPANY_TILES[key]
	elif key in BUILDING_TILES or key in ORDER_TILES:
		var building := key in BUILDING_TILES
		sheet = BUILDINGS if building else ORDERS
		columns = 4 if building else 5
		var index := BUILDING_TILES.find(key) if building else ORDER_TILES.find(key)
		cell = Vector2i(index % columns, floori(float(index) / columns))
	else:
		return null
	var side := sheet.get_size().x / columns
	var image := AtlasTexture.new()
	image.atlas = sheet
	var region := Rect2(Vector2(cell) * side, Vector2.ONE * side)
	if sheet == ORDERS:
		# The painted rows in the source atlas have slightly uneven boundaries.
		const EDGES := [0, 250, 500, 751, 991, 1254]
		region.position.y = EDGES[cell.y]
		region.size.y = EDGES[cell.y + 1] - region.position.y
	image.region = region.grow(-2.0)
	image.filter_clip = true
	_portraits[key] = image
	return image


func _draw_ability(key: String) -> void:
	var red := Color("#e5a674")
	var blue := Color("#a4e0da")
	var violent := key in ["strike", "stun", "berserk", "roar", "quake", "charge"]
	var tint := red if violent else blue
	draw_arc(Vector2(24, 24), 15.0, 0.0, TAU, 24, tint.darkened(0.37), 2, true)
	if key in ["strike", "stun"]:
		_draw_stat("power")
	elif key == "berserk":
		_poly([Vector2(24, 8), Vector2(21, 23), Vector2(29, 17), Vector2(35, 27), Vector2(31, 36), Vector2(18, 38), Vector2(13, 29)], tint)
		_poly([Vector2(24, 24), Vector2(29, 34), Vector2(20, 34)], Color("#ffdb94"))
	elif key == "roar":
		_poly([Vector2(12, 20), Vector2(20, 19), Vector2(25, 14), Vector2(25, 34), Vector2(20, 29), Vector2(12, 28)], tint)
		draw_arc(Vector2(22, 24), 11, -0.85, 0.85, 16, tint, 2.4, true)
		draw_arc(Vector2(23, 24), 16, -0.72, 0.72, 16, tint, 2.4, true)
	elif key == "quake":
		draw_polyline(PackedVector2Array([Vector2(9, 29), Vector2(16, 24), Vector2(20, 32), Vector2(26, 18), Vector2(31, 27), Vector2(40, 22)]), tint, 3.2, true)
		draw_line(Vector2(18, 36), Vector2(30, 36), tint.darkened(0.18), 2, true)
	elif key in ["charge", "escape", "hasten"]:
		_poly([Vector2(15, 26), Vector2(32, 10), Vector2(28, 22), Vector2(35, 22), Vector2(17, 39), Vector2(22, 26)], tint)
	elif key in ["shield", "gate_shield", "unbroken"]:
		_poly([Vector2(13, 16), Vector2(24, 11), Vector2(35, 16), Vector2(32, 31), Vector2(24, 37), Vector2(16, 31)], tint)
	elif key in ["regrowth", "emergency"]:
		draw_rect(Rect2(21, 13, 6, 22), tint)
		draw_rect(Rect2(13, 21, 22, 6), tint)
	elif key in ["instinct", "hide", "shadow"]:
		_poly([Vector2(10, 24), Vector2(24, 16), Vector2(38, 24), Vector2(24, 32)], tint)
		draw_circle(Vector2(24, 24), 4.0, Color("#344d50"))
	else:
		draw_circle(Vector2(24, 24), 7.0, tint, true, -1.0, true)
		draw_arc(Vector2(24, 24), 12.0, PI, TAU, 16, tint, 2.0, true)


func _draw_stat(key: String) -> void:
	var silver := Color("#c6dacf")
	var gold := Color("#e6b784")
	match key:
		"power":
			_poly([Vector2(14, 29), Vector2(31, 10), Vector2(39, 9), Vector2(37, 17), Vector2(20, 35)], silver)
			_line(Vector2(12, 25), Vector2(25, 38), gold)
			_line(Vector2(18, 32), Vector2(11, 40), gold)
		"tempo":
			_poly([Vector2(26, 7), Vector2(14, 25), Vector2(25, 25), Vector2(19, 41), Vector2(36, 20), Vector2(25, 20)], gold)
			_line(Vector2(8, 30), Vector2(14, 30), silver)
			_line(Vector2(7, 35), Vector2(12, 35), silver)
		"armor":
			_poly([Vector2(10, 13), Vector2(24, 8), Vector2(38, 13), Vector2(34, 31), Vector2(24, 40), Vector2(14, 31)], silver)
			_line(Vector2(24, 15), Vector2(24, 32), Color("#557c78"))
		"regen":
			draw_circle(Vector2(24, 24), 17.0, Color("#395e4e"), true, -1, true)
			draw_rect(Rect2(20, 12, 8, 24), Color("#9cdaa5"))
			draw_rect(Rect2(12, 20, 24, 8), Color("#9cdaa5"))
		"move":
			_poly([Vector2(14, 9), Vector2(28, 9), Vector2(26, 25), Vector2(37, 30), Vector2(40, 36), Vector2(13, 37)], gold)
			_line(Vector2(16, 15), Vector2(24, 15), silver)
			_line(Vector2(16, 21), Vector2(23, 21), silver)
		"mana":
			_poly([Vector2(24, 7), Vector2(36, 27), Vector2(33, 36), Vector2(24, 41), Vector2(15, 36), Vector2(12, 27)], Color("#98c5df"))
		"health":
			_poly([Vector2(24, 39), Vector2(9, 24), Vector2(9, 16), Vector2(15, 10), Vector2(24, 15),
				Vector2(33, 10), Vector2(39, 16), Vector2(39, 24)], Color("#b8d5a7"))
