extends RefCounted

const OPTIONS := {
	"skin": ["Тёплый", "Фарфоровый", "Бронзовый", "Оливковый", "Тёмный"],
	"eyes": ["Янтарные", "Изумрудные", "Голубые", "Лиловые", "Серые"],
	"outfit": ["Туника путника", "Лесной жилет", "Парадный камзол"],
	"cloth": ["Оливковый", "Бордовый", "Индиго", "Охра", "Угольный", "Льняной"],
	"cape": ["Короткий", "Длинный", "Накидка", "Без плаща"],
	"cape_color": ["Цвет игрока", "Бирюзовый", "Вишнёвый", "Серебристый", "Чёрный"],
	"hair": ["Распущенные", "Хвост", "Короткие"],
	"hair_color": ["Каштановые", "Светлые", "Медные", "Седые", "Чёрные"],
}

const LABELS := {
	"skin": "Кожа", "eyes": "Глаза", "outfit": "Одежда", "cloth": "Цвет ткани",
	"cape": "Плащ", "cape_color": "Цвет плаща", "hair": "Причёска", "hair_color": "Цвет волос",
}

const COLORS := {
	"skin": [Color("#d8b293"), Color("#f0cbb2"), Color("#ab7552"), Color("#b59976"), Color("#704b42")],
	"eyes": [Color("#d9a64a"), Color("#44b480"), Color("#68c3fa"), Color("#c38be8"), Color("#8a9ca9")],
	"cloth": [Color("#657954"), Color("#873b4c"), Color("#3d527c"), Color("#9b7342"), Color("#45464a"), Color("#b0a18a")],
	"cape_color": [Color("#75dd9d"), Color("#427f88"), Color("#98435b"), Color("#a5adb0"), Color("#36373c")],
	"hair_color": [Color("#664331"), Color("#d2b88a"), Color("#a65738"), Color("#c6c7cb"), Color("#302f39")],
}


static func normalize(value: Dictionary) -> Dictionary:
	var result := {}
	for key: String in OPTIONS:
		var pick: Variant = value.get(key, 0)
		result[key] = clampi(pick, 0, OPTIONS[key].size() - 1) if pick is int else 0
	return result


static func color(key: String, index: int) -> Color:
	return COLORS[key][index]
