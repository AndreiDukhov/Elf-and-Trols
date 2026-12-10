extends RefCounted

static func plan(state, owner: int, cell: Vector2i, action: String, key: String, projected: bool = false) -> Dictionary:
	var building: Dictionary = state.buildings.get(cell, {})
	if building.get("owner") != owner:
		return {"error": "Выбери своё сооружение"}
	var kind: String = building["kind"]
	if owner == 2:
		if kind != "hunter_camp" or action not in ["hire_wolf", "upgrade_building"]:
			return {"error": "Выбери крепость тролля"}
		if not state.hunt_started():
			return {"error": "Доступно после начала охоты"}
	var level := int(building["level"])
	var pending: Array = state.building_orders.get(cell, []) if projected else []
	var running: Dictionary = state.upgrades.get(cell, {}) if projected else {}
	if projected:
		level += int(running.get("job") == "upgrade")
		if action == "upgrade_building" and running.get("job") == "specialize":
			kind = running["key"]
		for order: Dictionary in pending:
			level += int(order["job"] == "upgrade")
			if action == "upgrade_building" and order["job"] == "specialize":
				kind = order["key"]
	var definition: Dictionary = state.content["buildings"][kind]
	var duration: int = state.upgrade_duration()
	var price: Dictionary
	var job := action
	match action:
		"upgrade_building", "upgrade_camp":
			if action == "upgrade_camp" and kind != "camp":
				return {"error": "Выбери ратушу"}
			if level >= int(definition.get("max_level", 6)):
				return {"error": "Максимальный уровень уже достигнут или заказан"}
			if not definition.has("upgrade_cost") and not definition.has("upgrade_cost_per_level"):
				return {"error": "Здание не улучшается"}
			var requirements: Dictionary = definition.get("upgrade_requirements", {}).get(str(level + 1), {})
			if kind == "wall":
				requirements = {"camp": ceili(float(level + 1) / 2.0)} if level >= 2 else {}
			var reason := _requirement_error(state, owner, requirements)
			if not reason.is_empty():
				return {"error": reason}
			var upgrade_number := level - int(definition.get("starting_level", 1)) + 1
			var amount := int(definition["upgrade_cost_per_level"]) * upgrade_number if definition.has("upgrade_cost_per_level") else int(definition["upgrade_cost"])
			var timber := int(definition.get("upgrade_wood_cost_per_level", 0)) * upgrade_number
			var crystals := int(definition.get("upgrade_crystals_per_level", 0)) * upgrade_number
			price = {"gold": amount, "wood": timber, "crystals": crystals}
			job = "upgrade"
		"research":
			var study: Dictionary = state.content["research"].get(key, {})
			if kind != "research" or study.is_empty():
				return {"error": "Выбери исследовательский центр"}
			var rank: int = state.projected_research_rank(owner, key) if projected else state.research_rank(owner, key)
			if study.get("once", false) and rank > 0:
				return {"error": "Исследование уже изучено или заказано"}
			var required: int = state.research_lab_level(key, rank)
			if level < required:
				return {"error": "Исследовательский центр · нужен уровень %d" % required}
			price = state.research_price(owner, key, rank)
			if price.is_empty():
				return {"error": "Нет доступного ранга"}
		"specialize":
			var variant: Dictionary = state.content["buildings"].get(key, {})
			if kind != "tower" or not variant.get("specialization", false):
				return {"error": "Выбери обычную стрелковую башню"}
			if running.get("job") == "specialize" or pending.any(func(order: Dictionary) -> bool: return order["type"] == "specialize"):
				return {"error": "Специализация уже заказана"}
			if level != 1:
				return {"error": "Специализация доступна только башне I уровня"}
			var tech := int(variant.get("tech", 0))
			if state.tech_level(owner) < tech:
				return {"error": "Ратуша · нужен уровень %d" % tech}
			var unlock: String = variant.get("research_key", "")
			if not unlock.is_empty() and state.research_rank(owner, unlock) == 0:
				return {"error": "Требуется исследование «%s»" % state.content["research"][unlock]["name"]}
			price = state._price(variant)
		"hire_infantry", "hire_wolf":
			var wolf := action == "hire_wolf"
			var rules: Dictionary = state.content["military"]["wolves" if wolf else "infantry"]
			duration = state._ticks(float(rules["seconds"]))
			if wolf:
				if kind != "hunter_camp" or not state.hunt_started():
					return {"error": "Наём волков доступен в крепости после начала охоты"}
				price = state._price(rules)
			else:
				var tier: Dictionary = rules["tiers"].get(key, {})
				if kind != "barracks" or tier.is_empty():
					return {"error": "Выбери казарму"}
				if level < int(key):
					return {"error": "Казарма · нужен уровень %d" % int(key)}
				price = state._price(tier)
				duration = state._ticks(float(tier.get("seconds", rules["seconds"])))
			if state.army_count(owner, action, projected) >= int(rules["limit"]):
				return {"error": "Лимит отряда: %d" % rules["limit"]}
		"hire_champion":
			if kind != "barracks" or level < 3:
				return {"error": "Казарма · нужен уровень 3"}
			if not key.is_valid_int() or not state.can_recruit_champion(int(key)):
				return {"error": "Нет погибшего союзника для возвращения"}
			if projected and state.champion_reserved(int(key)):
				return {"error": "Герой для этого игрока уже заказан"}
			var rules: Dictionary = state.content["military"]["champion"]
			price = state._price(rules)
			duration = state._ticks(float(rules["seconds"]))
		"hire_woodcutter":
			if kind != "mill":
				return {"error": "Выбери лесопилку"}
			key = "1" if key.is_empty() else key
			var rules: Dictionary = state.content["forestry"]
			var tier: Dictionary = rules["tiers"].get(key, {})
			if tier.is_empty():
				return {"error": "Неизвестный класс лесоруба"}
			var reason := _requirement_error(state, owner, tier.get("requires", {}))
			if not reason.is_empty():
				return {"error": reason}
			var count: int = state.forestry.staff(cell)
			if projected:
				count += _count_jobs(pending, action) + int(running.get("job") == action)
			if count >= state.forestry.capacity(state):
				return {"error": "Все места лесорубов заняты или заказаны"}
			duration = state._ticks(float(rules["hire_seconds"]))
			price = state._price(tier)
		"hire_engineer":
			var rules: Dictionary = state.content["engineers"]
			var tier_data: Dictionary = rules["tiers"].get(key, {})
			if kind != "repair" or tier_data.is_empty():
				return {"error": "Выбери казарму инженеров"}
			if level < int(key):
				return {"error": "Казарма инженеров · нужен уровень %d" % int(key)}
			if state.engineer_count(owner, projected) >= int(rules["limit"]):
				return {"error": "Лимит инженеров · 3 на игрока"}
			duration = state._ticks(float(rules["seconds"]))
			price = state._price(tier_data)
		"elf_purchase":
			var item: Dictionary = state.content["elf_supplies"].get(key, {})
			if kind != "elf_shop" or item.is_empty():
				return {"error": "Выбери лавку людей"}
			if not state.elf_bag_has_space(owner, projected):
				return {"error": "Инвентарь заполнен"}
			duration = 0
			price = state._price(item)
		_:
			return {"error": "Неизвестный заказ"}
	return {"error": "", "type": action, "job": job, "key": key, "remaining": duration, "duration": duration,
		"price": price, "owner": owner, "building": kind, "level": level + int(job == "upgrade")}


static func _requirement_error(state, owner: int, requirements: Dictionary) -> String:
	for kind: String in requirements:
		var level := int(requirements[kind])
		if state.best_building_level(owner, kind) < level:
			var name: String = state.content["buildings"][kind]["name"]
			return "Построй здание «%s»" % name if level == 1 else "%s · нужен уровень %d" % [name, level]
	return ""


static func _count_jobs(orders: Array, action: String) -> int:
	var count := 0
	for order: Dictionary in orders:
		count += int(order["type"] == action)
	return count
