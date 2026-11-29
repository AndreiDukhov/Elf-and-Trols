extends RefCounted

static func plan(state, owner: int, cell: Vector2i, action: String, key: String, projected: bool = false) -> Dictionary:
	var building: Dictionary = state.buildings.get(cell, {})
	if building.get("owner") != owner or owner == 2:
		return {"error": "Выбери своё сооружение"}
	var kind: String = building["kind"]
	var level := int(building["level"])
	var pending: Array = state.building_orders.get(cell, []) if projected else []
	var running: Dictionary = state.upgrades.get(cell, {}) if projected else {}
	if projected:
		level += int(running.get("job") == "upgrade")
		for order: Dictionary in pending:
			level += int(order["type"] in ["upgrade_building", "upgrade_camp"])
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
			for required: String in requirements:
				if state.best_building_level(owner, required) < int(requirements[required]):
					var name: String = state.content["buildings"][required]["name"]
					return {"error": "%s · нужен уровень %d" % [name, requirements[required]]}
			var amount := int(definition["upgrade_cost_per_level"]) * level if definition.has("upgrade_cost_per_level") else int(definition["upgrade_cost"])
			price = {"gold": amount, "wood": 0, "crystals": 0}
			job = "upgrade"
		"research":
			var study: Dictionary = state.content["research"].get(key, {})
			if kind != "research" or study.is_empty():
				return {"error": "Выбери исследовательский центр"}
			var rank: int = state.projected_research_rank(owner, key) if projected else state.research_rank(owner, key)
			if study.get("once", false) and rank > 0:
				return {"error": "Исследование уже изучено или заказано"}
			var required := mini(3, int(study.get("lab", 1)) + (rank >> 1))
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
			if level < 2:
				return {"error": "Стрелковая башня · нужен уровень 2"}
			var tech := int(variant.get("tech", 0))
			if state.tech_level(owner) < tech:
				return {"error": "Ратуша · нужен уровень %d" % tech}
			var unlock: String = variant.get("research_key", "")
			if not unlock.is_empty() and state.research_rank(owner, unlock) == 0:
				return {"error": "Требуется исследование «%s»" % state.content["research"][unlock]["name"]}
			price = state._price(variant)
		"hire_woodcutter":
			if kind != "mill":
				return {"error": "Выбери лесопилку"}
			var count: int = state.forestry.staff(cell)
			if projected:
				count += _count_jobs(pending, action) + int(running.get("job") == action)
			var limits: Dictionary = state.content["forestry"]
			if count >= mini(int(limits["max_slots"]), int(limits["base_slots"]) + level - 1):
				return {"error": "Все места лесорубов заняты или заказаны"}
			duration = state._ticks(float(limits["hire_seconds"]))
			price = {"gold": int(limits["hire_gold"]), "wood": 0, "crystals": 0}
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
				return {"error": "Выбери лавку эльфов"}
			duration = 0
			price = state._price(item)
		_:
			return {"error": "Неизвестный заказ"}
	return {"error": "", "job": job, "key": key, "remaining": duration, "price": price, "owner": owner}


static func _count_jobs(orders: Array, action: String) -> int:
	var count := 0
	for order: Dictionary in orders:
		count += int(order["type"] == action)
	return count
