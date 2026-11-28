extends Control

var mark: String = ""
var framed: bool = false


func show_mark(key: String) -> void:
	if mark != key:
		mark = key
		queue_redraw()


func _draw() -> void:
	var scale_factor := minf(size.x, size.y) / 48.0
	draw_set_transform((size - Vector2.ONE * scale_factor * 48.0) * 0.5, 0.0, Vector2.ONE * scale_factor)
	if framed:
		draw_rect(Rect2(0, 0, 48, 48), Color("#1a292d"))
		draw_circle(Vector2(24, 24), 19, Color("#263b3d"), true, -1, true)
		draw_rect(Rect2(0.5, 0.5, 47, 47), Color("#4e6867"), false, 1.0)
	if mark.is_empty():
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
			var face := Color("#e5c398") if mark == "elf" else Color("#c68861")
			var cloth := leaf if mark == "elf" else Color("#bc7759")
			_poly([Vector2(7, 42), Vector2(9, 34), Vector2(18, 28), Vector2(30, 28), Vector2(40, 34), Vector2(42, 42)], cloth.darkened(0.27))
			_poly([Vector2(14, 15), Vector2(21, 10), Vector2(31, 12), Vector2(34, 19), Vector2(32, 29), Vector2(24, 36), Vector2(16, 30)], face)
			if mark == "elf":
				_poly([Vector2(16, 20), Vector2(6, 14), Vector2(12, 27), Vector2(17, 27)], face.darkened(0.12))
				_poly([Vector2(32, 20), Vector2(42, 14), Vector2(36, 27), Vector2(31, 27)], face.darkened(0.12))
			else:
				_poly([Vector2(15, 29), Vector2(14, 23), Vector2(21, 30)], stone)
				_poly([Vector2(34, 29), Vector2(35, 23), Vector2(28, 30)], stone)
			_poly([Vector2(12, 17), Vector2(13, 10), Vector2(23, 6), Vector2(33, 9), Vector2(36, 17), Vector2(24, 15)], cloth)
			_line(Vector2(17, 23), Vector2(21, 23), ink)
			_line(Vector2(27, 23), Vector2(31, 23), ink)
		"wall":
			draw_rect(Rect2(8, 14, 32, 23), stone)
			for y: int in [21, 30]:
				_line(Vector2(8, y), Vector2(40, y), ink)
			_line(Vector2(24, 14), Vector2(24, 21), ink)
			_line(Vector2(17, 21), Vector2(17, 30), ink)
			_line(Vector2(31, 21), Vector2(31, 30), ink)
			_line(Vector2(24, 30), Vector2(24, 37), ink)
		"plug":
			_poly([Vector2(9, 31), Vector2(15, 15), Vector2(27, 10), Vector2(40, 22), Vector2(36, 36), Vector2(16, 38)], stone)
			_poly([Vector2(15, 15), Vector2(27, 10), Vector2(30, 24), Vector2(19, 27)], stone.lightened(0.28))
			_poly([Vector2(30, 24), Vector2(40, 22), Vector2(36, 36), Vector2(16, 38)], stone.darkened(0.34))
		"tower":
			_poly([Vector2(11, 10), Vector2(17, 10), Vector2(17, 15), Vector2(22, 15), Vector2(22, 10),
				Vector2(27, 10), Vector2(27, 15), Vector2(32, 15), Vector2(32, 10), Vector2(38, 10),
				Vector2(38, 22), Vector2(33, 24), Vector2(36, 40), Vector2(12, 40), Vector2(15, 24), Vector2(11, 22)], stone)
			draw_rect(Rect2(22, 24, 4, 8), ink)
		"camp", "shop":
			draw_rect(Rect2(12, 22, 24, 16), warm.darkened(0.22))
			_poly([Vector2(6, 24), Vector2(24, 9), Vector2(42, 24)], leaf)
			draw_rect(Rect2(20, 27, 8, 11), ink)
			if mark == "shop":
				draw_rect(Rect2(32, 26, 4, 6), warm.lightened(0.28))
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


func _poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func _line(from: Vector2, to: Vector2, color: Color) -> void:
	draw_line(from, to, color, 2.8, true)


func _chevron(y: float, color: Color) -> void:
	_line(Vector2(13, y + 6), Vector2(24, y - 3), color)
	_line(Vector2(24, y - 3), Vector2(35, y + 6), color)


func _draw_ability(key: String) -> void:
	var red := Color("#e5a674")
	var blue := Color("#a4e0da")
	var violent := key in ["strike", "berserk", "roar", "quake", "charge"]
	var tint := red if violent else blue
	draw_arc(Vector2(24, 24), 15.0, 0.0, TAU, 24, tint.darkened(0.37), 2, true)
	if key == "strike":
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
	elif key in ["shield", "unbroken"]:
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
