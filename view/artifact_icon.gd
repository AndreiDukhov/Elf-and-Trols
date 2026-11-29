extends Control

var item: String = ""
var accent := Color("#b9c6ca")


func configure(key: String, tint: Color) -> void:
	item = key
	accent = tint
	queue_redraw()


func _draw() -> void:
	if item.is_empty():
		return
	var factor := minf(size.x, size.y) / 48.0
	draw_set_transform((size - Vector2.ONE * 48.0 * factor) * 0.5, 0.0, Vector2.ONE * factor)
	draw_circle(Vector2(24, 24), 19.0, Color(accent, 0.12), true, -1.0, true)
	draw_arc(Vector2(24, 24), 19.0, 0, TAU, 48, Color(accent, 0.31), 1.0, true)
	var pale := accent.lightened(0.53)
	var dark := accent.darkened(0.47)
	match item:
		"claws":
			for index: int in range(3):
				var shift := Vector2(index * 6.0, index * -2.5)
				_shape([Vector2(9, 33) + shift, Vector2(12, 20) + shift, Vector2(21, 12) + shift,
					Vector2(18, 23) + shift, Vector2(15, 34) + shift], pale, dark)
		"jagged_spear", "sunder_spear":
			_line(Vector2(11, 38), Vector2(34, 14), dark, 5)
			_line(Vector2(11, 38), Vector2(34, 14), accent, 2)
			_shape([Vector2(24, 18), Vector2(39, 8), Vector2(32, 23), Vector2(29, 19), Vector2(24, 23)], pale, dark)
		"runner_belt", "storm_belt":
			_shape([Vector2(10, 18), Vector2(39, 16), Vector2(39, 28), Vector2(10, 30)], accent, dark)
			_shape([Vector2(19, 16), Vector2(29, 15), Vector2(30, 29), Vector2(20, 30)], pale, dark)
			_line(Vector2(23, 23), Vector2(31, 22), dark, 2)
		"shaman_mask":
			_shape([Vector2(9, 12), Vector2(19, 16), Vector2(29, 16), Vector2(39, 12), Vector2(32, 32), Vector2(24, 39), Vector2(16, 32)], accent, dark)
			_line(Vector2(16, 22), Vector2(21, 24), pale, 2.5)
			_line(Vector2(32, 22), Vector2(27, 24), pale, 2.5)
		"axe", "bloodblade", "black_axe":
			_line(Vector2(13, 36), Vector2(31, 13), dark, 7)
			_line(Vector2(13, 36), Vector2(31, 13), Color("#c9956b"), 3)
			_shape([Vector2(23, 13), Vector2(34, 9), Vector2(40, 14), Vector2(36, 24),
				Vector2(30, 20), Vector2(25, 23)], pale, dark)
		"fang", "vampire_fang":
			_shape([Vector2(13, 14), Vector2(22, 9), Vector2(33, 13), Vector2(35, 24),
				Vector2(28, 34), Vector2(19, 39), Vector2(21, 28), Vector2(14, 24)], accent, dark)
			_line(Vector2(23, 13), Vector2(30, 16), pale, 2.5)
			_line(Vector2(30, 16), Vector2(31, 23), pale, 2.0)
		"armor", "runeguard", "obsidian_plate":
			_shape([Vector2(12, 13), Vector2(20, 10), Vector2(24, 15), Vector2(28, 10),
				Vector2(36, 13), Vector2(34, 31), Vector2(24, 38), Vector2(14, 31)], accent, dark)
			for y: int in [21, 26, 31]:
				_line(Vector2(17, y - 2), Vector2(24, y + 1), pale, 1.8)
				_line(Vector2(24, y + 1), Vector2(31, y - 2), pale, 1.8)
		"charm", "stone_skin":
			draw_arc(Vector2(24, 18), 8.0, PI, TAU, 24, pale, 3, true)
			_shape([Vector2(24, 13), Vector2(35, 23), Vector2(25, 38), Vector2(14, 24)], Color("#d6a050"), dark)
			_shape([Vector2(24, 18), Vector2(29, 23), Vector2(24, 31), Vector2(19, 24)], Color("#ffd473"), pale)
		"heart", "everspring", "ancient_heart":
			_shape([Vector2(12, 16), Vector2(18, 11), Vector2(24, 16), Vector2(31, 11),
				Vector2(38, 18), Vector2(35, 27), Vector2(24, 37), Vector2(13, 27)], accent, dark)
			_line(Vector2(23, 19), Vector2(23, 30), pale, 2.5)
			_line(Vector2(18, 24), Vector2(28, 24), pale, 2.5)
		"boots", "windboots", "thunder_boots":
			_shape([Vector2(16, 11), Vector2(28, 11), Vector2(27, 25), Vector2(35, 29),
				Vector2(38, 34), Vector2(34, 37), Vector2(14, 36), Vector2(13, 31)], accent, dark)
			_line(Vector2(17, 16), Vector2(26, 16), pale, 2.4)
			_line(Vector2(17, 21), Vector2(25, 21), pale, 2.0)
		"feather":
			_shape([Vector2(15, 34), Vector2(16, 21), Vector2(26, 11), Vector2(38, 9),
				Vector2(34, 21), Vector2(27, 29), Vector2(20, 31)], pale, dark)
			_line(Vector2(11, 38), Vector2(33, 14), dark, 1.8)
			_line(Vector2(19, 29), Vector2(19, 23), accent, 1.8)
		"spur", "hunter_spurs":
			_shape([Vector2(27, 8), Vector2(12, 26), Vector2(23, 25),
				Vector2(19, 40), Vector2(37, 20), Vector2(26, 21)], pale, dark)
			_line(Vector2(13, 13), Vector2(16, 10), accent, 2.0)
			_line(Vector2(34, 34), Vector2(37, 31), accent, 2.0)
		"drum", "warmarch", "war_drum":
			_shape([Vector2(12, 15), Vector2(36, 15), Vector2(32, 35), Vector2(16, 35)], accent, dark)
			for x: int in [16, 24, 32]:
				_line(Vector2(x, 20), Vector2(x - 3, 31), pale, 1.6)
			_line(Vector2(10, 15), Vector2(38, 15), pale, 3.0)
			_line(Vector2(15, 35), Vector2(33, 35), dark, 2.0)
		"hammer", "ironmaul", "titan_maul":
			_line(Vector2(13, 35), Vector2(29, 17), dark, 7)
			_line(Vector2(13, 35), Vector2(29, 17), accent, 3)
			_shape([Vector2(19, 12), Vector2(30, 9), Vector2(39, 18), Vector2(32, 26), Vector2(22, 23)], pale, dark)
		"shield", "greyward", "void_shield":
			_shape([Vector2(24, 8), Vector2(37, 14), Vector2(34, 30), Vector2(24, 39), Vector2(14, 30), Vector2(11, 14)], accent, dark)
			_shape([Vector2(24, 13), Vector2(31, 22), Vector2(24, 33), Vector2(17, 22)], pale, dark)
		"crown", "blood_crest":
			_shape([Vector2(12, 17), Vector2(18, 23), Vector2(24, 11), Vector2(30, 23),
				Vector2(37, 17), Vector2(33, 34), Vector2(15, 34)], Color("#dfa85a"), dark)
			draw_circle(Vector2(24, 27), 2.7, pale, true, -1.0, true)
		"ring", "dustring", "storm_ring":
			draw_arc(Vector2(24, 27), 10.0, 0.0, TAU, 40, pale, 4.0, true)
			_shape([Vector2(24, 8), Vector2(32, 15), Vector2(24, 21), Vector2(16, 15)], accent, dark)
		"compass", "swiftcharm", "tempest_compass":
			draw_arc(Vector2(24, 24), 14.0, 0.0, TAU, 40, pale, 3.0, true)
			_shape([Vector2(32, 15), Vector2(27, 27), Vector2(16, 33), Vector2(21, 21)], accent, dark)
			draw_circle(Vector2(24, 24), 2.2, pale, true, -1.0, true)
		"health_potion", "mana_potion", "tonic", "clarity":
			_shape([Vector2(20, 9), Vector2(28, 9), Vector2(28, 18), Vector2(34, 24), Vector2(34, 34),
				Vector2(29, 38), Vector2(19, 38), Vector2(14, 34), Vector2(14, 24), Vector2(20, 18)], accent, dark)
			draw_line(Vector2(19, 9), Vector2(29, 9), pale, 3.0, true)
			draw_circle(Vector2(21, 25), 2.5, pale)
		"home_scroll":
			_shape([Vector2(13, 10), Vector2(37, 13), Vector2(31, 36), Vector2(10, 33)], pale, dark)
			draw_line(Vector2(22, 17), Vector2(20, 28), dark, 2.0, true)
			draw_line(Vector2(16, 22), Vector2(27, 23), dark, 2.0, true)
		"forged_edge", "wild_plate", "stormstride":
			_shape([Vector2(24, 7), Vector2(38, 16), Vector2(35, 32), Vector2(24, 41),
				Vector2(13, 32), Vector2(10, 16)], accent, pale)
			_shape([Vector2(24, 12), Vector2(30, 24), Vector2(24, 35), Vector2(18, 24)], pale, dark)


func _shape(vertices: Array, fill: Color, outline: Color) -> void:
	var points := PackedVector2Array(vertices)
	draw_colored_polygon(points, fill)
	points.append(points[0])
	draw_polyline(points, outline, 1.6, true)


func _line(start: Vector2, finish: Vector2, color: Color, width: float) -> void:
	draw_line(start, finish, color, width, true)
