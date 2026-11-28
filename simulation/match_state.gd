extends RefCounted

const Terrain = preload("res://simulation/terrain.gd")
const HeroProgress = preload("res://simulation/hero_progress.gd")
const Unit = preload("res://simulation/unit_state.gd")

var size: int
var ticks_per_second: int
var tick: int = 0
var preparation_ticks: int
var hero: HeroProgress
var elf_explored: Dictionary = {}
var _recon_rewarded: bool = false
var crystals: Dictionary = {}
var upgrades: Dictionary = {}
var research: Dictionary = {}
var repair_orders: Dictionary = {}
var alerts: Dictionary = {}
var ability_effects: Array[Dictionary] = []
var _teleports: Dictionary = {}
var _combat_random := RandomNumberGenerator.new()
var _effect_id: int = 0
var buildings: Dictionary = {}
var gold: Dictionary = {}
var hunter_inventory: Array[String] = []
var hunter_outpost: Dictionary
var _outpost_cell: Vector2i
var hunter_attack: Dictionary = {}
var hunter_hit: Dictionary = {}
var hunter_swing_target: Vector2
var _swing_order: Dictionary = {}
var _swing_start: int = 0
var _swing_impact: int = 0
var _swing_end: int = 0
var _swing_tick_carry: float = 0.5
var winner: String = ""
var _damage_gold: float = 0.0
var hunter_last_damage_gold: int = 0
var hunter_last_damage_gold_tick: int = -1
var _bots: Dictionary = {}
var firing_towers: Array[Vector2i] = []
var gold_income_events: Array[Dictionary] = []
var _building_income_remainders: Dictionary = {}
var terrain: Terrain
var construction: Dictionary = {}
var wood: Dictionary = {}
var gathering: Dictionary = {}
var gate_repairs: Dictionary = {}
var hunter_memory: Dictionary = {}
var hunter_explored: Dictionary = {}
var construction_ticks: int
var _camp_built_by: Dictionary = {}
var _occupied: Dictionary = {}
var units: Dictionary = {}
var content: Dictionary
var _grids: Dictionary = {}
var _hunter_scouting: bool = false
var _hunter_contact: Dictionary = {}


func _init(definitions: Dictionary, bot_count: int = 0, map_seed: int = 0, map_id: String = "small", extra_humans: int = 0) -> void:
	content = definitions
	var map: Dictionary = content["map"]
	var preset: Dictionary = map["presets"].get(map_id, map["presets"]["small"])
	size = int(preset["size"])
	ticks_per_second = int(content["simulation"]["ticks_per_second"])
	preparation_ticks = _ticks(float(content["simulation"]["preparation_seconds"]))
	hero = HeroProgress.new(content["hero"])
	_combat_random.seed = map_seed
	construction_ticks = maxi(1, roundi(float(content["simulation"]["construction_seconds"]) * ticks_per_second))
	terrain = Terrain.new(map, preset["hills"], int(content["buildings"]["gate"]["depth"]), map_seed)
	hunter_outpost = content["hunter_outpost"]
	_outpost_cell = Vector2i.ONE * (size >> 1) + _cell(hunter_outpost["center_offset"])
	hunter_inventory.resize(int(hunter_outpost["inventory_slots"]))
	hunter_inventory.fill("")
	for shop: String in hunter_outpost["shops"]:
		var cell := shop_cell(shop)
		_add_building(cell, "shop", 0)
		buildings[cell]["shop"] = shop
	for tree: Vector2i in terrain.tree_cells:
		_add_building(tree, "tree", 0)
	gold[1] = int(content["simulation"]["starting_builder_gold"])
	gold[2] = 0
	var base_spawn := _outpost_cell + _cell(content["units"]["builder"]["spawn_offset"])
	_add_unit(1, "builder", base_spawn)
	_add_unit(2, "hunter", _outpost_cell + _cell(content["units"]["hunter"]["spawn_offset"]))
	var active_bots := clampi(bot_count, 0, terrain.sites.size() - 1)
	var people := maxi(0, extra_humans)
	for index: int in range(active_bots + people):
		var player_id := index + 3
		if index >= people:
			var offset := floori(float((index - people) * terrain.sites.size()) / active_bots)
			_bots[player_id] = {"tower_ordered": false, "site": terrain.sites.size() - 1 - offset}
		gold[player_id] = gold[1]
		_add_unit(player_id, "builder", base_spawn + Vector2i(index * 2 + 1, 0))
	_rebuild_routes()
	_update_hunter_memory()
	_update_elf_exploration()


func _cell(pair: Array) -> Vector2i:
	return Vector2i(int(pair[0]), int(pair[1]))


func _add_unit(player_id: int, kind: String, spawn: Vector2i) -> void:
	var definition: Dictionary = content["units"][kind]
	var unit := Unit.new()
	unit.definition = definition
	unit.size = int(definition["size"])
	unit.speed = float(definition["speed"])
	unit.health = float(definition["health"])
	unit.anchor = spawn
	unit.position = unit.center(unit.anchor)
	unit.previous_position = unit.position
	units[player_id] = unit
	wood[player_id] = 0 if player_id == 2 else int(content["simulation"]["starting_builder_wood"])
	crystals[player_id] = 0
	research[player_id] = {}
	unit.mana = max_mana(player_id)
	if not _grids.has(unit.size):
		_grids[unit.size] = _make_grid(unit.size)


func _make_grid(footprint: int, visible_to_hunter_only: bool = false) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, size - footprint + 1, size - footprint + 1)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for cliff: Vector2i in terrain.cliffs:
		_block_cell(grid, footprint, cliff)
	for anchor: Vector2i in buildings:
		var building: Dictionary = buildings[anchor]
		var kind: String = building["kind"]
		if kind == "gate" and building["open"]:
			continue
		if visible_to_hunter_only and not hunter_can_see(hunter_building_point(anchor, kind)):
			continue
		var area := _building_area(anchor, kind)
		for z: int in range(anchor.y, area.end.y):
			for x: int in range(anchor.x, area.end.x):
				_block_cell(grid, footprint, Vector2i(x, z))
	return grid


func _block_cell(grid: AStarGrid2D, footprint: int, cell: Vector2i) -> void:
	for z: int in range(footprint):
		for x: int in range(footprint):
			var anchor := cell - Vector2i(x, z)
			if grid.is_in_boundsv(anchor):
				grid.set_point_solid(anchor)


func apply_command(player_id: int, command: Dictionary) -> bool:
	if not winner.is_empty() or not units.has(player_id):
		return false
	var unit: Unit = units[player_id]
	if unit.health <= 0.0:
		return false
	var action: String = str(command.get("type", ""))
	if player_id == 2 and not hunt_started() and action not in ["spend_stat", "learn", "cancel_move"]:
		return false
	match action:
		"move_to":
			var target: Variant = command.get("target")
			if not target is Vector2 or not target.is_finite():
				return false
			if not Rect2(Vector2.ZERO, Vector2(size, size)).has_point(target):
				return false
			if player_id == 2:
				if not _scout_to(unit, target):
					return false
				hunter_attack.clear()
				_swing_order.clear()
			elif not _move_to(unit, target):
				return false
			_cancel_construction(player_id)
			gathering.erase(player_id)
			repair_orders.erase(player_id)
			_teleports.erase(player_id)
			return true
		"gather_wood":
			var tree: Variant = command.get("cell")
			return player_id != 2 and tree is Vector2i and _order_gather(player_id, tree)
		"spend_stat":
			return player_id == 2 and _spend_stat(unit, str(command.get("stat", "")))
		"learn":
			return player_id == 2 and hero.learn(str(command.get("ability", "")))
		"cast":
			return _cast(player_id, str(command.get("ability", "")), command)
		"use_item":
			var slot: Variant = command.get("slot")
			return player_id == 2 and slot is int and _use_item(unit, slot)
		"craft":
			return player_id == 2 and _craft(unit, str(command.get("item", "")))
		"repair", "research", "elf_purchase":
			var cell: Variant = command.get("cell")
			return player_id != 2 and cell is Vector2i and _base_action(player_id, action, cell, str(command.get("key", "")))
		"ping":
			var point: Variant = command.get("target")
			return player_id != 2 and point is Vector2 and Rect2(0, 0, size, size).has_point(point) and _add_ping(player_id, point)
		"attack":
			return player_id == 2 and _order_hunter_attack(command)
		"visit_shop":
			var shop: Variant = command.get("shop")
			return player_id == 2 and shop is String and _visit_shop(unit, shop)
		"buy_item":
			var item: Variant = command.get("item")
			var slot: Variant = command.get("slot", -1)
			return player_id == 2 and item is String and slot is int and _buy_item(unit, item, slot)
		"move_item":
			var source: Variant = command.get("from")
			var target: Variant = command.get("to")
			return player_id == 2 and source is int and target is int and _move_item(source, target)
		"sell_item":
			var slot: Variant = command.get("slot")
			return player_id == 2 and slot is int and _sell_item(unit, slot)
		"place_wall", "toggle_plug", "remove_wall", "build_tower", "build_gate", "build_camp", "build_structure":
			var cell: Variant = command.get("cell")
			var kind := str(command.get("kind", ""))
			var build_action := "build:" + kind if action == "build_structure" else action
			return cell is Vector2i and _apply_build(player_id, build_action, cell)
		"toggle_gate":
			var cell: Variant = command.get("cell")
			return cell is Vector2i and _toggle_gate(player_id, cell)
		"upgrade_building", "upgrade_camp":
			var cell: Variant = command.get("cell")
			return cell is Vector2i and _upgrade_building(player_id, cell, command["type"])
		"cancel_move":
			_cancel_construction(player_id)
			gathering.erase(player_id)
			repair_orders.erase(player_id)
			_teleports.erase(player_id)
			if player_id == 2:
				_hunter_scouting = false
				hunter_attack.clear()
				_swing_order.clear()
			unit.destination = Vector2i(-1, -1)
			unit.path.resize(mini(1, unit.path.size()))
			if unit.position == unit.center(unit.anchor):
				unit.path.clear()
			return true
	return false


func _move_to(unit: Unit, target: Vector2) -> bool:
	var grid: AStarGrid2D = _grids[unit.size]
	return _route_move(unit, target, grid, false)


func _scout_to(hunter: Unit, target: Vector2) -> bool:
	var known_grid := _make_grid(hunter.size, true)
	var into_fog := not hunter_can_see(target)
	if not _route_move(hunter, target, known_grid, into_fog):
		return false
	_hunter_scouting = not hunter.path.is_empty()
	return true


func _route_move(unit: Unit, target: Vector2, grid: AStarGrid2D, allow_partial: bool) -> bool:
	var half := float(unit.size) * 0.5
	var limit := Vector2i(size - unit.size, size - unit.size)
	var destination := Vector2i((target - Vector2(half, half)).round()).clamp(Vector2i.ZERO, limit)
	if not allow_partial and grid.is_point_solid(destination):
		return false
	# Complete a segment already in progress before taking the new route.
	var start := unit.anchor
	var midway := unit.position != unit.center(start) and not unit.path.is_empty()
	if midway:
		start = unit.path[0]
	var route := grid.get_id_path(start, destination, allow_partial)
	if route.is_empty():
		if not allow_partial:
			return false
		route.append(start)
	if not midway:
		route.remove_at(0)
	unit.destination = route.back() if not route.is_empty() else Vector2i(-1, -1)
	unit.path = route
	return true


func step() -> void:
	if not winner.is_empty():
		return
	tick += 1
	for player_id: int in units:
		var unit: Unit = units[player_id]
		unit.previous_position = unit.position
		if unit.health <= 0.0:
			continue
		var distance := movement_speed(player_id) / float(ticks_per_second)
		while distance > 0.0 and not unit.path.is_empty():
			if player_id == 2 and _hunter_scouting and unit.position == unit.center(unit.anchor):
				var actual: AStarGrid2D = _grids[unit.size]
				if actual.is_point_solid(unit.path[0]):
					_record_hunter_collision(unit, unit.path[0])
					unit.destination = Vector2i(-1, -1)
					unit.path.clear()
					break
			var next := unit.center(unit.path[0])
			var remaining := unit.position.distance_to(next)
			unit.position = unit.position.move_toward(next, distance)
			if remaining > distance:
				break
			distance -= remaining
			unit.anchor = unit.path[0]
			unit.path.remove_at(0)
			if unit.anchor == unit.destination:
				unit.destination = Vector2i(-1, -1)


	_step_construction()
	_step_development()
	_step_mana_and_effects()
	_step_gathering()
	_regenerate_hunter()
	_step_buildings()
	_step_hunter()
	_step_repairs()
	_update_hunter_memory()
	if tick % 5 == 0:
		_update_elf_exploration()
	_check_victory()
	if winner.is_empty():
		_step_bots()


func building_at(cell: Vector2i) -> Dictionary:
	return buildings.get(_occupied.get(cell, cell), {})


func building_anchor(cell: Vector2i) -> Vector2i:
	return _occupied.get(cell, cell)


func _add_building(anchor: Vector2i, kind: String, owner: int) -> void:
	var definition: Dictionary = content["buildings"][kind]
	var area := _building_area(anchor, kind)
	buildings[anchor] = {"kind": kind, "owner": owner, "level": 1, "health": float(definition.get("health", 0)), "xp_damage_left": float(definition.get("health", 0))}
	if kind == "tree":
		buildings[anchor]["wood"] = int(definition["wood"])
	for z: int in range(area.size.y):
		for x: int in range(area.size.x):
			_occupied[anchor + Vector2i(x, z)] = anchor


func _remove_building(anchor: Vector2i) -> void:
	var area := _building_area(anchor, buildings[anchor]["kind"])
	for z: int in range(area.size.y):
		for x: int in range(area.size.x):
			_occupied.erase(anchor + Vector2i(x, z))
	upgrades.erase(anchor)
	_building_income_remainders.erase(anchor)
	buildings.erase(anchor)


func build_error(player_id: int, action: String, cell: Vector2i) -> String:
	if player_id == 2 or not units.has(player_id):
		return "Строительство доступно эльфу"
	var builder: Unit = units[player_id]
	if builder.health <= 0.0 or not winner.is_empty():
		return "Строительство недоступно"
	var building := building_at(cell)
	if action == "remove_wall":
		if not building.is_empty() and building.get("owner") == player_id:
			return ""
		return "Выбери своё сооружение"
	if action == "toggle_plug" and building.get("kind") == "plug" and building.get("owner") == player_id:
		return ""
	if construction.has(player_id):
		return "Эльф уже строит"
	var kind := build_kind(action)
	if kind.is_empty():
		return "Неизвестная постройка"
	if kind == "camp" and _camp_exists(player_id):
		return "У эльфа уже есть лагерь"
	var definition: Dictionary = content["buildings"][kind]
	if tech_level(player_id) < int(definition.get("tech", 0)):
		return "Требуется ратуша уровня %d" % int(definition["tech"])
	if not _can_pay(player_id, _price(definition)):
		return "Не хватает ресурсов"
	if kind == "gate":
		cell = terrain.gate_anchor_at(cell)
	var area := _building_area(cell, kind)
	for project: Dictionary in construction.values():
		var reserved: Rect2i = project["area"]
		if reserved.intersects(area):
			return "Здесь уже запланирована стройка"
	if not Rect2i(0, 0, size, size).encloses(area):
		return "Постройка выходит за пределы карты"
	for z: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			if terrain.cliffs.has(Vector2i(x, z)):
				return "Здесь обрыв"
			if _occupied.has(Vector2i(x, z)):
				return "Клетки заняты постройкой"
	var obstruction := _unit_obstruction(area)
	if not obstruction.is_empty():
		return obstruction
	return ""


func build_kind(action: String) -> String:
	if action.begins_with("build:"):
		var kind := action.trim_prefix("build:")
		if kind in ["shop", "tree"] or not content["buildings"].has(kind):
			return ""
		return kind
	match action:
		"place_wall", "remove_wall":
			return "wall"
		"build_tower":
			return "tower"
		"build_gate":
			return "gate"
		"build_camp":
			return "camp"
		"toggle_plug":
			return "plug"
	return ""


func _apply_build(player_id: int, action: String, cell: Vector2i) -> bool:
	if build_kind(action) == "gate":
		cell = terrain.gate_anchor_at(cell)
	if not build_error(player_id, action, cell).is_empty():
		return false
	if _occupied.has(cell):
		_remove_building(building_anchor(cell))
		_rebuild_routes()
		return true
	var kind := build_kind(action)
	var area := _building_area(cell, kind)
	var unit: Unit = units[player_id]
	if not _approach_construction(unit, area):
		return false
	gathering.erase(player_id)
	repair_orders.erase(player_id)
	_teleports.erase(player_id)
	unit.effects.erase("hide")
	var cost := _price(content["buildings"][kind])
	_pay(player_id, cost)
	construction[player_id] = {"area": area, "kind": kind, "elapsed": 0.0, "cost": cost}
	return true


func _building_area(cell: Vector2i, kind: String) -> Rect2i:
	var definition: Dictionary = content["buildings"][kind]
	var width := int(definition["size"])
	var footprint := Vector2i(width, int(definition.get("depth", width)))
	if kind == "gate" and terrain.gate_rotated(cell):
		footprint = Vector2i(footprint.y, footprint.x)
	return Rect2i(cell, footprint)


func _camp_exists(player_id: int) -> bool:
	for building: Dictionary in buildings.values():
		if building["kind"] == "camp" and building["owner"] == player_id:
			return true
	return false


func _approach_construction(unit: Unit, area: Rect2i) -> bool:
	var grid: AStarGrid2D = _grids[unit.size]
	var start := unit.anchor
	if unit.position != unit.center(start) and not unit.path.is_empty():
		start = unit.path[0]
	var search := area.grow(1)
	var best: Array[Vector2i] = []
	for z: int in range(search.position.y, search.end.y):
		for x: int in range(search.position.x, search.end.x):
			var candidate := Vector2i(x, z)
			if not grid.is_in_boundsv(candidate) or grid.is_point_solid(candidate):
				continue
			if not _beside_construction(unit.center(candidate), area):
				continue
			var route := grid.get_id_path(start, candidate)
			if not route.is_empty() and (best.is_empty() or route.size() < best.size()):
				best = route
	if best.is_empty():
		return false
	return _move_to(unit, unit.center(best.back()))


func _beside_construction(point: Vector2, area: Rect2i) -> bool:
	var footprint := Rect2(area)
	return not footprint.has_point(point) and _distance_to_area(point, footprint) <= 0.26 and _can_strike_height(point, footprint)


func _cancel_construction(player_id: int) -> void:
	if construction.has(player_id):
		_pay(player_id, construction[player_id]["cost"], -1)
		construction.erase(player_id)


func _step_construction() -> void:
	for player_id: int in construction.keys():
		var project: Dictionary = construction[player_id]
		var unit: Unit = units[player_id]
		var area: Rect2i = project["area"]
		if unit.health <= 0.0:
			_cancel_construction(player_id)
			continue
		if not unit.path.is_empty():
			continue
		if not _beside_construction(unit.position, area):
			if not _approach_construction(unit, area):
				_cancel_construction(player_id)
			continue
		if unit.position != unit.previous_position or not _unit_obstruction(area).is_empty():
			continue
		project["elapsed"] += maxf(1.0, unit.effect("hasten", tick))
		if project["elapsed"] < construction_ticks:
			continue
		var kind: String = project["kind"]
		_add_building(area.position, kind, player_id)
		if kind == "gate":
			buildings[area.position]["open"] = false
		elif kind == "camp":
			_camp_built_by[player_id] = true
		construction.erase(player_id)
		_rebuild_routes()


func _unit_obstruction(area: Rect2i) -> String:
	for unit: Unit in units.values():
		if unit.health <= 0.0:
			continue
		var footprint := Vector2i(unit.size, unit.size)
		if area.intersects(Rect2i(unit.anchor, footprint)):
			return "Клетки заняты юнитом"
		if unit.position != unit.center(unit.anchor) and not unit.path.is_empty():
			if area.intersects(Rect2i(unit.path[0], footprint)):
				return "Юнит входит в эти клетки"
	return ""


func _toggle_gate(player_id: int, cell: Vector2i) -> bool:
	var building := building_at(cell)
	if building.get("kind") != "gate" or building.get("owner") != player_id:
		return false
	if building["open"] and not _unit_obstruction(_building_area(building_anchor(cell), "gate")).is_empty():
		return false
	building["open"] = not building["open"]
	_rebuild_routes()
	_update_hunter_memory()
	return true


func _rebuild_routes() -> void:
	for footprint: int in _grids:
		_grids[footprint] = _make_grid(footprint)
	for player_id: int in units:
		var unit: Unit = units[player_id]
		if player_id == 2 and _hunter_scouting:
			continue
		if unit.destination.x < 0:
			continue
		if not _move_to(unit, unit.center(unit.destination)):
			# Keep a blocked destination so reopening the route can restore the order.
			if unit.position == unit.center(unit.anchor):
				unit.path.clear()
			else:
				unit.path.resize(1)


func _ticks(seconds: float) -> int:
	return maxi(0, roundi(seconds * ticks_per_second))


func hunt_started() -> bool:
	return tick >= preparation_ticks


func match_phase() -> String:
	if not hunt_started():
		return "Подготовка"
	var seconds := float(tick - preparation_ticks) / ticks_per_second
	if seconds >= float(content["simulation"]["endgame_seconds"]):
		return "Поздняя игра"
	if seconds >= float(content["simulation"]["midgame_seconds"]):
		return "Средняя игра"
	return "Начало охоты"


func alive_elves() -> int:
	var count := 0
	for id: int in units:
		if id != 2 and float(units[id].health) > 0.0:
			count += 1
	return count


func max_mana(player_id: int) -> float:
	return float(content["hero"]["base_mana"]) + (hero.bonus("mana") if player_id == 2 else 0.0)


func movement_speed(player_id: int) -> float:
	var unit: Unit = units[player_id]
	if player_id != 2:
		return maxf(1.0, unit.speed + unit.effect("escape", tick) - unit.effect("shaken", tick))
	var slow := unit.effect("frost", tick) * (1.0 - _inventory_bonus("slow_resist"))
	if unit.has_effect("unbroken", tick):
		slow = 0.0
	return (unit.speed + unit.effect("charge", tick)) * (1.0 + unit.effect("berserk", tick) - clampf(slow, 0.0, 0.8))


func _price(definition: Dictionary) -> Dictionary:
	return {
		"gold": int(definition.get("cost", 0)), "wood": int(definition.get("wood_cost", definition.get("wood", 0))),
		"crystals": int(definition.get("crystal_cost", definition.get("crystals", 0)))
	}


func _can_pay(player_id: int, price: Dictionary) -> bool:
	return gold[player_id] >= price["gold"] and wood[player_id] >= price["wood"] and crystals[player_id] >= price["crystals"]


func _pay(player_id: int, price: Dictionary, multiplier: int = 1) -> void:
	gold[player_id] -= int(price["gold"]) * multiplier
	wood[player_id] -= int(price["wood"]) * multiplier
	crystals[player_id] -= int(price["crystals"]) * multiplier


func tech_level(player_id: int) -> int:
	for building: Dictionary in buildings.values():
		if building["owner"] == player_id and building["kind"] == "camp":
			return int(building["level"])
	return 0


func upgrade_cost(player_id: int, cell: Vector2i) -> int:
	var building := building_at(cell)
	if building.get("owner") != player_id or upgrades.has(building_anchor(cell)):
		return -1
	var definition: Dictionary = content["buildings"][building["kind"]]
	var level := int(building["level"])
	if level >= int(definition.get("max_level", 6)):
		return -1
	if building["kind"] == "wall" and level + 1 > 2 * maxi(1, tech_level(player_id)):
		return -1
	if definition.has("upgrade_cost_per_level"):
		return int(definition["upgrade_cost_per_level"]) * level
	return int(definition.get("upgrade_cost", -1))


func _upgrade_building(player_id: int, cell: Vector2i, action: String) -> bool:
	var building := building_at(cell)
	if action == "upgrade_camp" and building.get("kind") != "camp":
		return false
	var cost := upgrade_cost(player_id, cell)
	if cost < 0 or gold[player_id] < cost:
		return false
	gold[player_id] -= cost
	upgrades[building_anchor(cell)] = {"job": "upgrade", "remaining": float(upgrade_duration())}
	return true


func upgrade_duration() -> int:
	return _ticks(float(content["simulation"]["upgrade_seconds"]))


func _step_development() -> void:
	for cell: Vector2i in upgrades.keys():
		var job: Dictionary = upgrades[cell]
		var building: Dictionary = buildings[cell]
		var unit: Unit = units[building["owner"]]
		job["remaining"] -= maxf(1.0, unit.effect("hasten", tick))
		if float(job["remaining"]) > 0:
			continue
		if job["job"] == "research":
			research[building["owner"]][job["key"]] = true
		else:
			var definition: Dictionary = content["buildings"][building["kind"]]
			building["level"] += 1
			var bonus := float(definition.get("upgrade_health", 0.0))
			building["health"] += bonus
			building["xp_damage_left"] += bonus
		upgrades.erase(cell)


func research_bonus(player_id: int, key: String) -> float:
	return float(content["research"][key]["power"]) if research.get(player_id, {}).has(key) else 0.0


func building_armor(building: Dictionary) -> float:
	var definition: Dictionary = content["buildings"][building["kind"]]
	var armor := float(definition.get("armor", 0)) + float(definition.get("upgrade_armor", 0)) * (int(building["level"]) - 1)
	return maxf(0.0, armor + research_bonus(int(building["owner"]), "armor"))


func building_armor_reduction(building: Dictionary) -> float:
	var armor := maxf(0.0, building_armor(building) - _inventory_bonus("penetration"))
	if int(building.get("roar_until", 0)) > tick:
		armor = maxf(0.0, armor - float(building["roar_power"]))
	return armor / (armor + 100.0)


func building_max_health(building: Dictionary) -> float:
	var definition: Dictionary = content["buildings"][building["kind"]]
	return float(definition.get("health", 0)) + (int(building["level"]) - 1) * float(definition.get("upgrade_health", 0))


func camp_income(building: Dictionary) -> int:
	return int(building_income(building))


func building_income(building: Dictionary) -> float:
	var definition: Dictionary = content["buildings"][building["kind"]]
	var base := float(definition.get("income", definition.get("income_per_second", 0)))
	return (base + (int(building["level"]) - 1) * float(definition.get("upgrade_income", 0))) * (1.0 + research_bonus(int(building["owner"]), "economy"))


func passive_income(player_id: int, resource: String) -> float:
	var income := 0.0
	for building: Dictionary in buildings.values():
		if building["owner"] == player_id and content["buildings"][building["kind"]].get("resource", "gold") == resource:
			income += building_income(building)
	return income


func _step_buildings() -> void:
	firing_towers.clear()
	while not gold_income_events.is_empty() and tick - int(gold_income_events[0]["tick"]) >= income_pop_ticks():
		gold_income_events.pop_front()
	var hunter: Unit = units[2]
	for anchor: Vector2i in buildings:
		var building: Dictionary = buildings[anchor]
		var definition: Dictionary = content["buildings"][building["kind"]]
		var owner := int(building["owner"])
		if definition.has("income") or definition.has("income_per_second"):
			var resource: String = definition.get("resource", "gold")
			_collect_building_income(anchor, building, owner, resource)
		if not hunt_started() or not definition.has("damage") or int(building.get("next_shot", 0)) > tick:
			continue
		var center := hunter_building_point(anchor, building["kind"])
		var attack_range := float(definition["range"]) + research_bonus(owner, "range")
		if hunter.health <= 0.0 or center.distance_squared_to(hunter.position) > attack_range * attack_range or _hunter_hidden_from_elves():
			continue
		building["next_shot"] = tick + _ticks(float(definition["shot_interval"]) / (1.0 + research_bonus(owner, "rate")))
		var damage := float(definition["damage"]) * (1.0 + research_bonus(owner, "damage") + (int(building["level"]) - 1) * 0.16)
		var effect := str(definition.get("effect", ""))
		_damage_hunter(damage, effect in ["mana_burn", "burn", "poison"])
		if effect == "mana_burn":
			hunter.mana = maxf(0.0, hunter.mana - float(definition["effect_power"]))
		elif not effect.is_empty() and not hunter.has_effect("unbroken", tick):
			hunter.apply_effect(effect, float(definition["effect_power"]), tick + _ticks(float(definition["effect_seconds"])))
		firing_towers.append(anchor)


func income_pop_ticks() -> int:
	return maxi(1, _ticks(0.6))


func _collect_building_income(anchor: Vector2i, building: Dictionary, owner: int, resource: String) -> void:
	var accrued := float(_building_income_remainders.get(anchor, 0.0)) + building_income(building) / ticks_per_second
	var whole := floori(accrued + 0.000001)
	_building_income_remainders[anchor] = maxf(0.0, accrued - whole)
	if whole <= 0:
		return
	match resource:
		"wood":
			wood[owner] += whole
		"crystals":
			crystals[owner] += whole
		_:
			gold[owner] += whole
			gold_income_events.append({"cell": anchor, "tick": tick, "amount": whole})


func outpost_center() -> Vector2:
	return Vector2(_outpost_cell)


func hunter_at_outpost() -> bool:
	var hunter: Unit = units[2]
	return hunter.position.distance_to(outpost_center()) <= float(hunter_outpost["healing_radius"])


func shop_unlock_level(shop: String) -> int:
	return int(hunter_outpost["shops"].get(shop, {}).get("requires", 1))


func shop_in_range(shop: String) -> bool:
	if not hunter_outpost["shops"].has(shop):
		return false
	var hunter: Unit = units[2]
	return hunter.position.distance_to(_shop_point(shop)) <= float(hunter_outpost["trade_radius"])


func shop_cell(shop: String) -> Vector2i:
	return _outpost_cell + _cell(hunter_outpost["shops"][shop]["offset"])


func _shop_point(shop: String) -> Vector2:
	return Vector2(shop_cell(shop)) + Vector2(0.5, 0.5)


func _visit_shop(hunter: Unit, shop: String) -> bool:
	if not hunter_outpost["shops"].has(shop):
		return false
	var center := _shop_point(shop)
	if not _approach_target(hunter, Rect2(center, Vector2.ZERO), float(hunter_outpost["trade_radius"])):
		return false
	_hunter_scouting = false
	hunter_attack.clear()
	_swing_order.clear()
	return true


func first_free_item_slot() -> int:
	return hunter_inventory.find("")


func inventory_slot_valid(slot: int) -> bool:
	return slot >= 0 and slot < hunter_inventory.size()


func item_buy_error(item: String, slot: int = -1) -> String:
	var definition: Dictionary = content["items"].get(item, {})
	if definition.is_empty():
		return "Неизвестный артефакт"
	if definition.has("recipe"):
		return "Собирается из компонентов"
	if not shop_in_range(definition["shop"]):
		return "Подойди к нужной лавке"
	var level := shop_unlock_level(definition["shop"])
	if hero.level < level:
		return "Требуется уровень %d" % level
	if hunter_inventory.has(item) and not definition.has("consume"):
		return "Этот артефакт уже в сумке"
	if slot == -1:
		slot = first_free_item_slot()
	if not inventory_slot_valid(slot) or not hunter_inventory[slot].is_empty():
		return "Нужен свободный слот"
	if gold[2] < int(definition["cost"]):
		return "Не хватает золота"
	return ""


func _buy_item(hunter: Unit, item: String, slot: int) -> bool:
	if not item_buy_error(item, slot).is_empty():
		return false
	if slot == -1:
		slot = first_free_item_slot()
	var definition: Dictionary = content["items"][item]
	gold[2] -= int(definition["cost"])
	hunter_inventory[slot] = item
	hunter.health += float(definition.get("health_bonus", 0))
	_refresh_equipment(hunter)
	return true


func _move_item(source: int, target: int) -> bool:
	if not inventory_slot_valid(source) or not inventory_slot_valid(target) or hunter_inventory[source].is_empty():
		return false
	var item := hunter_inventory[source]
	hunter_inventory[source] = hunter_inventory[target]
	hunter_inventory[target] = item
	return true


func item_can_sell(slot: int) -> bool:
	if not inventory_slot_valid(slot) or hunter_inventory[slot].is_empty():
		return false
	return shop_in_range(content["items"][hunter_inventory[slot]]["shop"])


func _sell_item(hunter: Unit, slot: int) -> bool:
	if not item_can_sell(slot):
		return false
	var definition: Dictionary = content["items"][hunter_inventory[slot]]
	hunter_inventory[slot] = ""
	gold[2] += floori(float(definition["cost"]) * float(hunter_outpost["sell_fraction"]))
	_refresh_equipment(hunter)
	return true


func hunter_max_health() -> float:
	var hunter: Unit = units[2]
	return float(hunter.definition["health"]) + hero.bonus("health") + _inventory_bonus("health_bonus")


func hunter_attack_speed() -> float:
	var hunter: Unit = units[2]
	var slow := hunter.effect("frost", tick) * (1.0 - _inventory_bonus("slow_resist"))
	var base := float(hunter.definition["attacks_per_second"]) + _inventory_bonus("attack_speed_bonus") + hero.bonus("attack_speed")
	return maxf(0.1, base * (1.0 + hunter.effect("berserk", tick) - clampf(slow, 0.0, 0.8)))


func hunter_attack_power() -> float:
	var hunter: Unit = units[2]
	var damage := float(hunter.definition["attack_damage"]) + _inventory_bonus("damage_bonus") + hero.bonus("power") + hunter.effect("tonic", tick)
	var injury := 1.0 - hunter.health / hunter_max_health()
	return damage * (1.0 + injury * hero.passive("rage"))


func hunter_regeneration() -> float:
	var hunter: Unit = units[2]
	var rate := float(hunter.definition["regeneration_per_second"]) + _inventory_bonus("regeneration_bonus") + hunter.effect("regrowth", tick) * hunter_max_health()
	return rate * (0.45 if hunter.has_effect("poison", tick) else 1.0)


func hunter_armor() -> float:
	var hunter: Unit = units[2]
	return maxf(0.0, float(hunter.definition["armor"]) + hero.bonus("armor") + hero.passive("skin") + _inventory_bonus("armor_bonus") - hunter.effect("berserk", tick) * 16.0)


func hunter_armor_reduction() -> float:
	var armor := hunter_armor()
	return armor / (armor + float(units[2].definition["armor_scale"]))


func _refresh_equipment(hunter: Unit) -> void:
	hunter.health = minf(hunter.health, hunter_max_health())
	hunter.speed = float(hunter.definition["speed"]) + _inventory_bonus("speed_bonus")


func _inventory_bonus(stat: String) -> float:
	var bonus := 0.0
	for item: String in hunter_inventory:
		if not item.is_empty():
			bonus += float(content["items"][item].get(stat, 0))
	return bonus


func _order_hunter_attack(command: Dictionary) -> bool:
	var order: Dictionary
	var cell: Variant = command.get("cell")
	var target_id: Variant = command.get("target_player")
	if cell is Vector2i:
		order = {"cell": building_anchor(cell)}
	elif target_id is int and target_id != 2 and units.has(target_id):
		order = {"target_player": target_id}
	else:
		return false
	var area := _attack_area(order)
	if not area.has_area() or not _attack_visible(order, area):
		return false
	var hunter: Unit = units[2]
	if not _approach_target(hunter, area, float(hunter.definition["attack_range"])):
		return false
	_hunter_scouting = false
	hunter_attack = order
	return true


func _attack_area(order: Dictionary) -> Rect2:
	if order.has("cell"):
		var cell: Vector2i = order["cell"]
		if not buildings.has(cell) or buildings[cell]["kind"] in ["tree", "shop"]:
			return Rect2()
		return Rect2(_building_area(cell, buildings[cell]["kind"]))
	var unit: Unit = units[order["target_player"]]
	var half := Vector2.ONE * (float(unit.size) * 0.5)
	return Rect2(unit.position - half, half * 2.0) if unit.health > 0.0 else Rect2()


func _distance_to_area(point: Vector2, area: Rect2) -> float:
	return point.distance_squared_to(point.clamp(area.position, area.end))


func _approach_target(hunter: Unit, area: Rect2, reach: float) -> bool:
	var grid: AStarGrid2D = _grids[hunter.size]
	var start := hunter.anchor
	var midway := hunter.position != hunter.center(start) and not hunter.path.is_empty()
	if midway:
		start = hunter.path[0]
	var bounds := area.grow(reach + float(hunter.size) * 0.5)
	var best: Array[Vector2i] = []
	for z: int in range(floori(bounds.position.y), ceili(bounds.end.y)):
		for x: int in range(floori(bounds.position.x), ceili(bounds.end.x)):
			var anchor := Vector2i(x, z)
			if not grid.is_in_boundsv(anchor) or grid.is_point_solid(anchor):
				continue
			if _distance_to_area(hunter.center(anchor), area) > reach * reach or not _can_strike_height(hunter.center(anchor), area):
				continue
			var route := grid.get_id_path(start, anchor)
			if not route.is_empty() and (best.is_empty() or route.size() < best.size()):
				best = route
	if best.is_empty():
		return false
	if not midway:
		best.remove_at(0)
	hunter.path = best
	hunter.destination = best.back() if not best.is_empty() else Vector2i(-1, -1)
	return true


func hunter_swing_phase(alpha: float) -> float:
	if _swing_order.is_empty() or tick >= _swing_end:
		return -1.0
	return clampf((float(tick - _swing_start) + alpha) / float(_swing_end - _swing_start), 0.0, 1.0)


func hunter_swing_impact_phase() -> float:
	return float(_swing_impact - _swing_start) / float(maxi(1, _swing_end - _swing_start))


func _step_hunter() -> void:
	hunter_hit.clear()
	var hunter: Unit = units[2]
	if not hunt_started() or hunter_attack.is_empty() or hunter.health <= 0.0:
		return
	var area := _attack_area(hunter_attack)
	if not area.has_area() or not _attack_visible(hunter_attack, area):
		hunter_attack.clear()
		return
	var reach := float(hunter.definition["attack_range"])
	if _distance_to_area(hunter.position, area) > reach * reach or not _can_strike_height(hunter.position, area):
		if hunter.path.is_empty():
			_approach_target(hunter, area, reach)
		return
	if not hunter.path.is_empty():
		hunter.path.resize(1 if hunter.position != hunter.center(hunter.anchor) else 0)
		hunter.destination = Vector2i(-1, -1)
		if not hunter.path.is_empty():
			return
	if tick < _swing_end:
		if tick == _swing_impact and _swing_order == hunter_attack:
			_resolve_hunter_hit()
		return
	var exact_ticks := maxf(2.0, ticks_per_second / hunter_attack_speed()) + _swing_tick_carry
	var duration := floori(exact_ticks)
	_swing_tick_carry = exact_ticks - duration
	var windup_fraction := float(hunter.definition["attack_windup_fraction"])
	hunter.effects.erase("shadow")
	_swing_start = tick
	_swing_impact = tick + clampi(roundi(duration * windup_fraction), 1, duration - 1)
	_swing_end = tick + duration
	_swing_order = hunter_attack.duplicate()
	hunter_swing_target = area.get_center()


func _resolve_hunter_hit() -> void:
	var damage := hunter_attack_power()
	if _combat_random.randf() < _inventory_bonus("critical"):
		damage *= 1.65
	hunter_hit = hunter_attack.duplicate()
	if hunter_attack.has("target_player"):
		_hit_elf(int(hunter_attack["target_player"]), damage)
		if float(units[hunter_attack["target_player"]].health) <= 0.0:
			hunter_attack.clear()
			hunter_hit.clear()
		return
	var anchor: Vector2i = hunter_attack["cell"]
	var building: Dictionary = buildings[anchor]
	var is_fortification: bool = building["kind"] in ["wall", "gate"]
	var hunter: Unit = units[2]
	var multiplier := float(hunter.definition["fortification_damage_multiplier"])
	multiplier *= 1.0 + hero.passive("siege") + _inventory_bonus("siege_bonus")
	_hit_structure(anchor, damage * multiplier if is_fortification else float(building["health"]))
	if not buildings.has(anchor):
		hunter_attack.clear()
		hunter_hit.clear()


func _reward_damage_gold(dealt: float) -> void:
	if dealt <= 0.0:
		return
	_damage_gold += dealt * float(content["hunter_damage_gold_multiplier"])
	var earned := floori(_damage_gold + 0.000001)
	if earned <= 0:
		return
	gold[2] += earned
	_damage_gold = maxf(0.0, _damage_gold - earned)
	hunter_last_damage_gold = earned + (hunter_last_damage_gold if hunter_last_damage_gold_tick == tick else 0)
	hunter_last_damage_gold_tick = tick


func _hit_elf(player_id: int, damage: float) -> void:
	var target: Unit = units[player_id]
	if target.health <= 0.0:
		return
	var dealt := minf(target.health, damage * (1.0 - target.effect("shield", tick)))
	target.health -= dealt
	_reward_damage_gold(dealt)
	var hunter: Unit = units[2]
	hunter.health = minf(hunter_max_health(), hunter.health + dealt * (hero.passive("lifesteal") + _inventory_bonus("lifesteal")))
	if target.health <= 0.0:
		hero.earn(float(content["hero"]["kill_xp"]))
		gold[2] += int(content["hero"]["kill_gold"])


func _hit_structure(anchor: Vector2i, damage: float, magical: bool = false) -> void:
	var building: Dictionary = buildings.get(anchor, {})
	if building.is_empty() or building["kind"] in ["tree", "shop"]:
		return
	var mitigation := _building_magic_resist(building) if magical else building_armor_reduction(building)
	if int(building.get("shield_until", 0)) > tick:
		mitigation = 1.0 - (1.0 - mitigation) * (1.0 - float(building["shield_power"]))
	var dealt := minf(float(building["health"]), damage * (1.0 - mitigation))
	building["health"] -= dealt
	var xp_damage := minf(dealt, float(building["xp_damage_left"]))
	building["xp_damage_left"] -= xp_damage
	hero.earn(xp_damage * float(content["hero"]["structure_xp_per_health"]))
	_reward_damage_gold(dealt)
	alerts[anchor] = {"point": hunter_building_point(anchor, building["kind"]), "until": tick + _ticks(3.5), "kind": "attack"}
	if float(building["health"]) > 0.00001:
		return
	var tower: bool = content["buildings"][building["kind"]].has("damage")
	hero.earn(float(content["hero"]["tower_destroy_xp"] if tower else content["hero"]["structure_destroy_xp"]))
	gold[2] += 8 if tower else 4
	firing_towers.erase(anchor)
	_remove_building(anchor)
	_rebuild_routes()


func _step_bots() -> void:
	var interval := maxi(1, roundi(float(content["simulation"]["bot_action_interval_seconds"]) * ticks_per_second))
	if tick % interval != 0:
		return
	for player_id: int in _bots:
		if construction.has(player_id):
			continue
		var bot: Dictionary = _bots[player_id]
		var site: Dictionary = terrain.sites[bot["site"]]
		var camp: Vector2i = site["camp"]
		if not _camp_built_by.has(player_id):
			if not apply_command(player_id, {"type": "build_camp", "cell": camp}):
				bot["site"] = posmod(int(bot["site"]) - 1, terrain.sites.size())
			continue
		if not _camp_exists(player_id):
			continue
		if not bot.get("mill", false):
			bot["mill"] = apply_command(player_id, {"type": "build_structure", "kind": "mill", "cell": camp + Vector2i(2, 3)})
		elif not bool(bot["tower_ordered"]):
			var tower := camp + Vector2i(4, 4)
			bot["tower_ordered"] = apply_command(player_id, {"type": "build_tower", "cell": tower})
		else:
			apply_command(player_id, {"type": "upgrade_camp", "cell": camp})


func _check_victory() -> void:
	var hunter: Unit = units[2]
	if hunter.health <= 0.0:
		winner = "builders"
		return
	var living_builders := false
	for player_id: int in units:
		var unit: Unit = units[player_id]
		if player_id != 2 and unit.health > 0.0:
			living_builders = true
			if not _camp_built_by.has(player_id):
				return
	if not living_builders:
		winner = "hunter"
		return
	for building: Dictionary in buildings.values():
		if building["kind"] == "camp":
			return
	winner = "hunter"


func hunter_can_see(point: Vector2) -> bool:
	if not hunt_started():
		return false
	var hunter: Unit = units[2]
	if not _hunter_contact.is_empty() and hunter.position == _hunter_contact["position"]:
		if point.is_equal_approx(_hunter_contact["center"]):
			return true
	return terrain.visible_to_hunter(point, hunter.position)


func _record_hunter_collision(hunter: Unit, next_anchor: Vector2i) -> void:
	for z: int in range(hunter.size):
		for x: int in range(hunter.size):
			var cell := next_anchor + Vector2i(x, z)
			if not _occupied.has(cell):
				continue
			var anchor := building_anchor(cell)
			var building: Dictionary = buildings[anchor]
			if building["kind"] == "gate" and building["open"]:
				continue
			# Reveal the object touched at a ramp edge without exposing the surrounding hill.
			_hunter_contact = {
				"position": hunter.position,
				"center": hunter_building_point(anchor, building["kind"])
			}
			return


func _can_strike_height(point: Vector2, area: Rect2) -> bool:
	var near := point.clamp(area.position, area.end)
	return absf(terrain.elevation(point) - terrain.elevation(near)) <= terrain.height * 0.5


func _regenerate_hunter() -> void:
	var hunter: Unit = units[2]
	if hunter.health <= 0.0:
		return
	var rate := hunter_regeneration()
	if hunter_at_outpost():
		rate += float(hunter_outpost["healing_per_second"])
	hunter.health = minf(hunter.health + rate / ticks_per_second, hunter_max_health())


func _order_gather(player_id: int, cell: Vector2i) -> bool:
	var tree := building_at(cell)
	if tree.get("kind") != "tree":
		return false
	var unit: Unit = units[player_id]
	var anchor := building_anchor(cell)
	if not _approach_construction(unit, _building_area(anchor, "tree")):
		return false
	_cancel_construction(player_id)
	repair_orders.erase(player_id)
	_teleports.erase(player_id)
	gathering[player_id] = {"tree": anchor, "remainder": 0}
	return true


func _step_gathering() -> void:
	var rate := int(content["simulation"]["wood_per_second"])
	for player_id: int in gathering.keys():
		var job: Dictionary = gathering[player_id]
		var unit: Unit = units[player_id]
		var cell: Vector2i = job["tree"]
		var tree := building_at(cell)
		if unit.health <= 0.0 or tree.get("kind") != "tree":
			gathering.erase(player_id)
			continue
		if not unit.path.is_empty():
			continue
		var area := _building_area(cell, "tree")
		if not _beside_construction(unit.position, area):
			if not _approach_construction(unit, area):
				gathering.erase(player_id)
			continue
		if unit.position != unit.previous_position:
			continue
		var accumulated := int(job["remainder"]) + rate
		var amount := mini(int(tree["wood"]), floori(float(accumulated) / ticks_per_second))
		job["remainder"] = accumulated % ticks_per_second
		wood[player_id] += amount
		tree["wood"] -= amount
		if tree["wood"] == 0:
			_remove_building(cell)
			gathering.erase(player_id)
			_rebuild_routes()


func _update_hunter_memory() -> void:
	if not hunt_started():
		return
	var hunter: Unit = units[2]
	if not _hunter_contact.is_empty() and hunter.position != _hunter_contact["position"]:
		_hunter_contact.clear()
	var regions := terrain.visible_regions(hunter.position)
	var contact: Variant = _hunter_contact.get("center")
	for region: int in regions:
		hunter_explored[region] = true
	if hunt_started() and not _recon_rewarded:
		var hills := 0
		for region: int in hunter_explored:
			if region % 2 == 1:
				hills += 1
		if hills >= int(content["hero"]["recon_target"]):
			_recon_rewarded = true
			gold[2] += int(content["hero"]["recon_gold"])
			hero.earn(float(content["hero"]["recon_xp"]))
	for anchor: Vector2i in hunter_memory.keys():
		if not hunter_can_see(hunter_building_point(anchor, hunter_memory[anchor]["kind"])):
			continue
		if not buildings.has(anchor) or not hunter_can_see(hunter_building_point(anchor, buildings[anchor]["kind"])):
			hunter_memory.erase(anchor)
	for anchor: Vector2i in buildings:
		var building: Dictionary = buildings[anchor]
		var kind: String = building["kind"]
		var point := hunter_building_point(anchor, kind)
		var region := terrain.region_at(point)
		var touched := contact is Vector2 and point.is_equal_approx(contact)
		if region >= 0 and (regions.has(region) or touched) and hunter_memory.get(anchor) != building:
			hunter_memory[anchor] = building.duplicate()


func hunter_building_point(anchor: Vector2i, kind: String) -> Vector2:
	return Rect2(_building_area(anchor, kind)).get_center()


func _spend_stat(hunter: Unit, stat: String) -> bool:
	if not hero.spend_stat(stat):
		return false
	if stat == "health":
		hunter.health += float(content["hero"]["stats"][stat])
	if stat == "mana":
		hunter.mana += float(content["hero"]["stats"][stat])
	return true


func _damage_hunter(amount: float, magical: bool) -> void:
	var hunter: Unit = units[2]
	var reduction := hunter_magic_resist() if magical else hunter_armor_reduction()
	var adaptation := "adapt_magic" if magical else "adapt_physical"
	reduction += hunter.effect(adaptation, tick) + hunter.effect("unbroken", tick)
	hunter.health = maxf(0.0, hunter.health - amount * (1.0 - clampf(reduction, 0.0, 0.85)))
	if hero.passive("adapt") > 0.0:
		hunter.apply_effect(adaptation, minf(hero.passive("adapt"), hunter.effect(adaptation, tick) + 0.012), tick + _ticks(8))


func _step_mana_and_effects() -> void:
	var hunter: Unit = units[2]
	for id: int in units:
		var unit: Unit = units[id]
		if unit.health <= 0.0:
			_teleports.erase(id)
			continue
		var rate := float(content["hero"]["mana_per_second"])
		if id == 2:
			rate += hero.bonus("mana_regeneration")
			if hunter_at_outpost():
				rate *= 3.0
		unit.mana = minf(max_mana(id), unit.mana + rate / ticks_per_second)
	if hunter.health > 0.0:
		var periodic := hunter.effect("burn", tick) + hunter.effect("poison", tick)
		if periodic > 0.0:
			_damage_hunter(periodic / ticks_per_second, true)
	for player_id: int in _teleports.keys():
		var channel: Dictionary = _teleports[player_id]
		if tick < int(channel["finish"]):
			continue
		_teleports.erase(player_id)
		var anchor: Vector2i = channel["cell"]
		var building: Dictionary = buildings.get(anchor, {})
		var unit: Unit = units[player_id]
		if not building.is_empty() and int(building["owner"]) > 0 and int(building["owner"]) != 2 and unit.health > 0.0:
			_teleport_beside(unit, _building_area(anchor, building["kind"]))
	for key: Variant in alerts.keys():
		if int(alerts[key]["until"]) <= tick:
			alerts.erase(key)
	while not ability_effects.is_empty() and int(ability_effects[0]["until"]) <= tick:
		ability_effects.pop_front()


func _teleport_beside(unit: Unit, area: Rect2i) -> bool:
	var grid: AStarGrid2D = _grids[unit.size]
	var bounds := area.grow(2)
	for z: int in range(bounds.position.y, bounds.end.y):
		for x: int in range(bounds.position.x, bounds.end.x):
			var anchor := Vector2i(x, z)
			if not grid.is_in_boundsv(anchor) or grid.is_point_solid(anchor):
				continue
			if not _unit_obstruction(Rect2i(anchor, Vector2i.ONE * unit.size)).is_empty():
				continue
			_stop_unit(unit)
			unit.anchor = anchor
			unit.position = unit.center(anchor)
			unit.previous_position = unit.position
			return true
	return false


func _stop_unit(unit: Unit) -> void:
	unit.path.clear()
	unit.destination = Vector2i(-1, -1)


func _use_item(hunter: Unit, slot: int) -> bool:
	if not inventory_slot_valid(slot) or hunter_inventory[slot].is_empty():
		return false
	var item: Dictionary = content["items"][hunter_inventory[slot]]
	var action := str(item.get("consume", ""))
	if action.is_empty():
		return false
	var power := float(item["power"])
	match action:
		"heal":
			hunter.health = minf(hunter_max_health(), hunter.health + power)
		"mana":
			hunter.mana = minf(max_mana(2), hunter.mana + power)
		"home":
			var center := Vector2i(outpost_center())
			if not _teleport_beside(hunter, Rect2i(center - Vector2i.ONE, Vector2i(2, 2))):
				return false
			hunter_attack.clear()
			_swing_order.clear()
			_hunter_scouting = false
		_:
			hunter.apply_effect(action, power, tick + _ticks(float(item["duration"])))
	hunter_inventory[slot] = ""
	_effect("item", hunter.position, 1.5, 2)
	return true


func craft_error(item: String) -> String:
	var definition: Dictionary = content["items"].get(item, {})
	if not definition.has("recipe"):
		return "Нет рецепта"
	if not shop_in_range(definition["shop"]):
		return "Подойди к лавке"
	if hunter_inventory.has(item):
		return "Артефакт уже в сумке"
	if gold[2] < int(definition["cost"]):
		return "Не хватает золота"
	for key: String in definition["recipe"]:
		if not hunter_inventory.has(key):
			return "Нужны компоненты"
	return ""


func _craft(hunter: Unit, item: String) -> bool:
	if not craft_error(item).is_empty():
		return false
	var definition: Dictionary = content["items"][item]
	var recipe: Array = definition["recipe"]
	var first := hunter_inventory.find(recipe[0])
	var old_cap := hunter_max_health()
	for key: String in recipe:
		hunter_inventory[hunter_inventory.find(key)] = ""
	hunter_inventory[first] = item
	gold[2] -= int(definition["cost"])
	hunter.health += maxf(0.0, hunter_max_health() - old_cap)
	_refresh_equipment(hunter)
	return true


func _base_action(player_id: int, action: String, cell: Vector2i, key: String) -> bool:
	var building := building_at(cell)
	var anchor := building_anchor(cell)
	if building.is_empty() or int(building["owner"]) <= 0 or int(building["owner"]) == 2:
		return false
	var unit: Unit = units[player_id]
	match action:
		"repair":
			if not _approach_construction(unit, _building_area(anchor, building["kind"])):
				return false
			_cancel_construction(player_id)
			gathering.erase(player_id)
			unit.effects.erase("hide")
			repair_orders[player_id] = anchor
			return true
		"research":
			if building["kind"] != "research" or building["owner"] != player_id or upgrades.has(anchor) or research[player_id].has(key):
				return false
			var definition: Dictionary = content["research"].get(key, {})
			if definition.is_empty():
				return false
			for job: Dictionary in upgrades.values():
				if job.get("key") == key and job.get("owner") == player_id:
					return false
			var cost := _price(definition)
			if not _can_pay(player_id, cost):
				return false
			_pay(player_id, cost)
			upgrades[anchor] = {"job": "research", "key": key, "owner": player_id, "remaining": float(upgrade_duration())}
			return true
		"elf_purchase":
			if building["kind"] != "elf_shop" or building["owner"] != player_id:
				return false
			var item: Dictionary = content["elf_supplies"].get(key, {})
			if item.is_empty() or unit.position.distance_to(hunter_building_point(anchor, "elf_shop")) > 3.25:
				return false
			var price := _price(item)
			if not _can_pay(player_id, price):
				return false
			var power := float(item["power"])
			match key:
				"heal":
					unit.health = minf(float(unit.definition["health"]), unit.health + power)
				"mana":
					unit.mana = minf(max_mana(player_id), unit.mana + power)
				"ward", "tools":
					var effect := "shield" if key == "ward" else "tools"
					unit.apply_effect(effect, power, tick + _ticks(float(item["duration"])))
			_pay(player_id, price)
			_effect("item", unit.position, 1.5, player_id)
			return true
	return false


func _repair_once(anchor: Vector2i, player_id: int) -> bool:
	var building: Dictionary = buildings.get(anchor, {})
	var cost := int(content["simulation"]["repair_gold"])
	if building.is_empty() or gold[player_id] < cost:
		return false
	var cap := building_max_health(building)
	if float(building["health"]) >= cap:
		return false
	var unit: Unit = units[player_id]
	var bonus := research_bonus(player_id, "repair") + unit.effect("tools", tick)
	var amount := float(content["simulation"]["repair_amount"]) * (1.0 + bonus)
	building["health"] = minf(cap, float(building["health"]) + amount)
	gold[player_id] -= cost
	gate_repairs[anchor] = player_id
	return true


func _step_repairs() -> void:
	var period := maxi(1, _ticks(float(content["simulation"]["repair_interval"])))
	if tick % period != 0:
		return
	gate_repairs.clear()
	for player_id: int in repair_orders.keys():
		var unit: Unit = units[player_id]
		var anchor: Vector2i = repair_orders[player_id]
		var building: Dictionary = buildings.get(anchor, {})
		if building.is_empty() or unit.health <= 0.0 or float(building["health"]) >= building_max_health(building):
			repair_orders.erase(player_id)
			continue
		if unit.path.is_empty() and _beside_construction(unit.position, _building_area(anchor, building["kind"])):
			_repair_once(anchor, player_id)
	for anchor: Vector2i in buildings:
		var building: Dictionary = buildings[anchor]
		match building["kind"]:
			"gate":
				if gate_repairs.has(anchor) or float(building["health"]) >= building_max_health(building):
					continue
				var area := Rect2(_building_area(anchor, "gate"))
				var reach := float(content["simulation"]["gate_repair_range"])
				for player_id: int in units:
					var unit: Unit = units[player_id]
					if player_id != 2 and unit.health > 0.0 and unit.path.is_empty() and not area.has_point(unit.position):
						if _distance_to_area(unit.position, area) <= reach * reach and _can_strike_height(unit.position, area):
							if _repair_once(anchor, player_id):
								break
			"repair":
				var owner := int(building["owner"])
				var center := hunter_building_point(anchor, "repair")
				var reach := float(content["buildings"]["repair"]["repair_radius"])
				for damaged: Vector2i in buildings:
					if damaged == anchor or gate_repairs.has(damaged):
						continue
					var target: Dictionary = buildings[damaged]
					if int(target["owner"]) > 0 and int(target["owner"]) != 2:
						if center.distance_to(hunter_building_point(damaged, target["kind"])) <= reach and _repair_once(damaged, owner):
							break


func elf_can_see(point: Vector2) -> bool:
	if not hunt_started() or (point.is_equal_approx(units[2].position) and _hunter_hidden_from_elves()):
		return false
	for id: int in units:
		var unit: Unit = units[id]
		if id != 2 and unit.health > 0.0 and unit.position.distance_to(point) <= float(content["simulation"]["elf_sight"]):
			return true
	for anchor: Vector2i in buildings:
		var building: Dictionary = buildings[anchor]
		var owner := int(building["owner"])
		if owner <= 0 or owner == 2:
			continue
		var definition: Dictionary = content["buildings"][building["kind"]]
		var reach := float(definition.get("sight", content["simulation"]["building_sight"]))
		if definition.has("damage"):
			reach = maxf(reach, float(definition["range"]) + research_bonus(owner, "range"))
		if point.distance_to(hunter_building_point(anchor, building["kind"])) <= reach:
			return true
	return false


func _hunter_hidden_from_elves() -> bool:
	var hunter: Unit = units[2]
	if not hunter.has_effect("shadow", tick):
		return false
	for anchor: Vector2i in buildings:
		if buildings[anchor]["kind"] == "watch":
			var distance := hunter_building_point(anchor, "watch").distance_to(hunter.position)
			if distance <= float(content["buildings"]["watch"]["sight"]):
				return false
	return true


func hunter_sees_elf(id: int) -> bool:
	var unit: Unit = units[id]
	var hunter: Unit = units[2]
	var sensing := hunter.effect("instinct", tick) >= unit.position.distance_to(hunter.position) and hunter.has_effect("instinct", tick)
	return sensing or (not unit.has_effect("hide", tick) and hunter_can_see(unit.position))


func _attack_visible(order: Dictionary, area: Rect2) -> bool:
	return hunter_sees_elf(int(order["target_player"])) if order.has("target_player") else hunter_can_see(area.get_center())


func _add_ping(player_id: int, point: Vector2) -> bool:
	alerts["ping:%d" % player_id] = {"point": point, "until": tick + _ticks(4), "kind": "ping"}
	return true


func _effect(key: String, point: Vector2, radius: float, owner: int) -> void:
	_effect_id += 1
	ability_effects.append({
		"id": _effect_id, "owner": owner,
		"key": key, "point": point, "radius": radius, "from": tick,
		"until": tick + _ticks(0.65)
	})


func ability_definition(player_id: int, key: String) -> Dictionary:
	var list: Dictionary = content["hero"]["abilities"] if player_id == 2 else content["elf_abilities"]
	return list.get(key, {})


func ability_cooldown(player_id: int, key: String) -> float:
	var definition := ability_definition(player_id, key)
	var reduction := clampf(_inventory_bonus("cooldown_reduction"), 0.0, 0.5) if player_id == 2 else 0.0
	return float(definition.get("cooldown", 0)) * (1.0 - reduction)


func ability_error(player_id: int, key: String) -> String:
	if not units.has(player_id):
		return "Недоступно"
	var unit: Unit = units[player_id]
	var definition := ability_definition(player_id, key)
	if not winner.is_empty() or unit.health <= 0.0 or definition.is_empty():
		return "Недоступно"
	if player_id == 2 and not hunt_started():
		return "Тролль ещё в лагере"
	if player_id == 2 and not hero.skills.has(key):
		return "Изучи способность"
	if unit.mana < float(definition["mana"]):
		return "Недостаточно маны"
	if int(unit.cooldowns.get(key, 0)) > tick:
		return "Перезарядка"
	return ""


func _cast(player_id: int, key: String, command: Dictionary) -> bool:
	if not ability_error(player_id, key).is_empty():
		return false
	var unit: Unit = units[player_id]
	var definition := ability_definition(player_id, key)
	var rank := int(hero.skills.get(key, 1)) if player_id == 2 else maxi(1, tech_level(player_id))
	var power := float(definition.get("power", 0)) * (1.0 + (rank - 1) * 0.25)
	var effect_seconds := float(definition.get("duration", 0))
	var duration := _ticks(effect_seconds * (1.0 + (rank - 1) * 0.10))
	if key == "teleport":
		duration = _ticks(effect_seconds / (1.0 + (rank - 1) * 0.18))
	var reach := float(definition.get("range", 0))
	var point := unit.position
	match key:
		"strike":
			var enemy: Dictionary = {}
			var target: Variant = command.get("target_player")
			var cell: Variant = command.get("cell")
			if target is int and target != 2 and units.has(target):
				enemy["target_player"] = target
			elif cell is Vector2i and not building_at(cell).is_empty():
				enemy["cell"] = building_anchor(cell)
			else:
				return false
			var area := _attack_area(enemy)
			if not area.has_area() or not _attack_visible(enemy, area) or _distance_to_area(unit.position, area) > reach * reach or not _can_strike_height(unit.position, area):
				return false
			point = area.get_center()
			unit.effects.erase("shadow")
			if enemy.has("target_player"):
				_hit_elf(target, power)
			else:
				_hit_structure(enemy["cell"], power)
		"roar", "quake":
			unit.effects.erase("shadow")
			for anchor: Vector2i in buildings.keys():
				var building: Dictionary = buildings[anchor]
				var center := hunter_building_point(anchor, building["kind"])
				if int(building["owner"]) <= 0 or not hunter_can_see(center) or unit.position.distance_to(center) > reach:
					continue
				if not _can_strike_height(unit.position, Rect2(_building_area(anchor, building["kind"]))):
					continue
				if key == "quake":
					_hit_structure(anchor, power + hero.bonus("magic_power"), true)
				else:
					building["roar_until"] = tick + duration
					building["roar_power"] = power
			if key == "roar":
				for id: int in units:
					var opponent: Unit = units[id]
					if id != 2 and opponent.health > 0.0 and hunter_sees_elf(id) and unit.position.distance_to(opponent.position) <= reach:
						opponent.apply_effect("shaken", 0.65 + rank * 0.15, tick + duration)
		"charge":
			var target: Variant = command.get("target")
			if not target is Vector2 or not Rect2(0, 0, size, size).has_point(target):
				return false
			var capped: Vector2 = unit.position + (target - unit.position).limit_length(reach)
			if not _scout_to(unit, capped):
				return false
			hunter_attack.clear()
			_swing_order.clear()
			unit.apply_effect(key, power, tick + duration)
		"teleport", "shield", "emergency":
			var target: Variant = command.get("target_player")
			var raw: Variant = command.get("cell")
			if key == "shield" and target is int and target != 2 and units.has(target):
				var ally: Unit = units[target]
				if ally.health <= 0.0:
					return false
				ally.apply_effect("shield", power, tick + duration)
				point = ally.position
			else:
				if not raw is Vector2i:
					return false
				var anchor := building_anchor(raw)
				var building := building_at(anchor)
				if building.is_empty() or int(building["owner"]) <= 0 or int(building["owner"]) == 2:
					return false
				point = hunter_building_point(anchor, building["kind"])
				if key == "teleport":
					_cancel_construction(player_id)
					gathering.erase(player_id)
					repair_orders.erase(player_id)
					_stop_unit(unit)
					unit.position = unit.center(unit.anchor)
					unit.previous_position = unit.position
					_teleports[player_id] = {"cell": anchor, "finish": tick + duration}
					point = unit.position
				elif key == "shield":
					building["shield_until"] = tick + duration
					building["shield_power"] = power
				elif _distance_to_area(unit.position, Rect2(_building_area(anchor, building["kind"]))) <= reach * reach:
					building["health"] = minf(building_max_health(building), float(building["health"]) + power)
				else:
					return false
		"shadow":
			hunter_attack.clear()
			_swing_order.clear()
			unit.apply_effect(key, 1.0, tick + duration)
		_:
			if key == "instinct":
				power = reach
			unit.apply_effect(key, power, tick + duration)
	unit.mana -= float(definition["mana"])
	unit.cooldowns[key] = tick + _ticks(ability_cooldown(player_id, key))
	if player_id != 2 and key != "hide":
		unit.effects.erase("hide")
	_effect(key, point, reach if key in ["quake", "roar"] else 1.6, player_id)
	return true


func hunter_magic_resist() -> float:
	return clampf(hero.bonus("magic_resist") + _inventory_bonus("magic_resist"), 0.0, 0.85)


func _building_magic_resist(building: Dictionary) -> float:
	var definition: Dictionary = content["buildings"][building["kind"]]
	var tiers: Array = definition.get("magic_resistance", [])
	var resist := float(tiers[int(building["level"]) - 1]) if not tiers.is_empty() else 0.0
	return clampf(resist + research_bonus(int(building["owner"]), "resist"), 0.0, 0.8)


func elf_fog_cell_size() -> int:
	return int(content["simulation"]["elf_fog_cell_size"])


func _update_elf_exploration() -> void:
	for id: int in units:
		var unit: Unit = units[id]
		if id != 2 and unit.health > 0.0:
			_explore_around(unit.position, float(content["simulation"]["elf_sight"]))
	for anchor: Vector2i in buildings:
		var building: Dictionary = buildings[anchor]
		if int(building["owner"]) > 0 and int(building["owner"]) != 2:
			var definition: Dictionary = content["buildings"][building["kind"]]
			_explore_around(hunter_building_point(anchor, building["kind"]), float(definition.get("sight", content["simulation"]["building_sight"])))


func _explore_around(point: Vector2, radius: float) -> void:
	var step := float(elf_fog_cell_size())
	var start := (point - Vector2.ONE * radius).clamp(Vector2.ZERO, Vector2.ONE * (size - 1.0)) / step
	var finish := (point + Vector2.ONE * radius).clamp(Vector2.ZERO, Vector2.ONE * (size - 1.0)) / step
	var padding := radius + step * 0.35
	for z: int in range(floori(start.y), floori(finish.y) + 1):
		for x: int in range(floori(start.x), floori(finish.x) + 1):
			var cell := Vector2i(x, z)
			if not elf_explored.has(cell) and ((Vector2(cell) + Vector2(0.5, 0.5)) * step).distance_to(point) <= padding:
				elf_explored[cell] = true
