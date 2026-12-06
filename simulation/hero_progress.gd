extends RefCounted

var level: int = 1
var xp: float = 0.0
var stat_points: int = 0
var ability_points: int = 1
var stats: Dictionary = {}
var skills: Dictionary = {}
var passives: Dictionary = {}
var rules: Dictionary


func _init(config: Dictionary) -> void:
	rules = config
	skills[config["starting_skill"]] = 1


func next_xp() -> float:
	return float(rules["xp_step"]) * level


func earn(amount: float) -> void:
	xp += maxf(0.0, amount)
	while level < int(rules["level_cap"]) and xp >= next_xp():
		xp -= next_xp()
		level += 1
		stat_points += int(rules["stat_points_per_level"])
		ability_points += 1
	if level >= int(rules["level_cap"]):
		xp = 0.0


func spend_stat(stat: String) -> bool:
	if stat_points <= 0 or not raise_stat(stat):
		return false
	stat_points -= 1
	return true


func raise_stat(stat: String) -> bool:
	if not rules["stats"].has(stat):
		return false
	stats[stat] = int(stats.get(stat, 0)) + 1
	return true


func bonus(stat: String) -> float:
	return float(stats.get(stat, 0)) * float(rules["stats"].get(stat, 0))


func learn(key: String) -> bool:
	if ability_points <= 0:
		return false
	if rules["abilities"].has(key):
		var learned := int(skills.get(key, 0))
		if level < int(rules["abilities"][key]["requires"]) or learned >= 3:
			return false
		skills[key] = learned + 1
	elif rules["passives"].has(key):
		var learned := int(passives.get(key, 0))
		if learned >= 3:
			return false
		passives[key] = learned + 1
	else:
		return false
	ability_points -= 1
	return true


func passive(key: String) -> float:
	return float(passives.get(key, 0)) * float(rules["passives"][key]["bonus"])
