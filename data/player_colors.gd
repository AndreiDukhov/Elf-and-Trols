extends RefCounted

const PALETTE := {
	"jade": {"name": "Нефритовый", "color": Color("#75dd9d")},
	"blue": {"name": "Синий", "color": Color("#619fff")},
	"gold": {"name": "Золотой", "color": Color("#f3c657")},
	"violet": {"name": "Лиловый", "color": Color("#b995fb")},
	"cyan": {"name": "Бирюзовый", "color": Color("#65dee5")},
	"rose": {"name": "Розовый", "color": Color("#f182b4")},
}


static func color(id: String) -> Color:
	return PALETTE.get(id, PALETTE["jade"])["color"]


static func assign(players: Array, requested: Dictionary) -> Dictionary:
	var elves := players.duplicate()
	elves.erase(2)
	elves.sort()
	var available := PALETTE.keys()
	var result := {}
	for player: int in elves:
		var id: String = requested.get(player, "")
		if available.has(id):
			result[player] = id
			available.erase(id)
	for player: int in elves:
		if not result.has(player) and not available.is_empty():
			result[player] = available.pop_front()
	return result
