extends RefCounted

const Terrain = preload("res://simulation/terrain.gd")
const HeroProgress = preload("res://simulation/hero_progress.gd")
const Unit = preload("res://simulation/unit_state.gd")
const Forestry = preload("res://simulation/forestry.gd")
const Development = preload("res://simulation/development.gd")
const EngineerCompany = preload("res://simulation/engineer_company.gd")
const Warband = preload("res://simulation/warband.gd")
const HunterSight = preload("res://simulation/hunter_sight.gd")
const UNIT_ORDERS := ["move_to", "attack_move", "attack", "gather_wood", "repair", "visit_shop", "cast",
	"build_structure", "place_wall", "remove_wall", "build_tower", "build_gate", "build_camp"]
const ELF_BAG_SLOTS := 6
const RALLY_BUILDINGS := ["barracks", "repair", "mill", "hunter_camp"]
const BUILDING_ORDERS := ["research", "upgrade_building", "upgrade_camp", "specialize", "hire_engineer", "hire_woodcutter", "elf_purchase", "hire_infantry", "hire_wolf", "hire_champion"]
const ORDER_LIMIT := 32
const BUILDING_QUEUE_LIMIT := 10
const HALF_MAX_PRICE := 0x3fff_ffff_ffff_ffff
const TEST_STARTING_RESOURCES := 999_999_999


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
var unit_orders: Dictionary = {}
var building_orders: Dictionary = {}
var _research_order_id := 0
var hunter_shop_arrival: Dictionary = {}
var _hunter_shop_order: String = ""
var alerts: Dictionary = {}
var ability_effects: Array[Dictionary] = []
var _combat_random := RandomNumberGenerator.new()
var _effect_id: int = 0
var combat_audio: Array[Dictionary] = []
var _combat_audio_id: int = 0
var damage_events: Array[Dictionary] = []
var _damage_event_id := 0
var _periodic_damage_event: Dictionary = {}
var buildings: Dictionary = {}
var gold: Dictionary = {}
var hunter_inventory: Array[String] = []
var elf_inventories: Dictionary = {}
var hunter_outpost: Dictionary
var _outpost_cell: Vector2i
var hunter_attack: Dictionary = {}
var hunter_hit: Dictionary = {}
var hunter_swing_target: Vector2
var _swing_order: Dictionary = {}
var _next_hunter_scan: int = 0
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
var tower_shots: Array[Dictionary] = []
var _tower_shot_id := 0
var gold_income_events: Array[Dictionary] = []
var _building_income_remainders: Dictionary = {}
var terrain: Terrain
var construction: Dictionary = {}
var wood: Dictionary = {}
var gathering: Dictionary = {}
var forestry := Forestry.new()
var engineers := EngineerCompany.new()
var warband := Warband.new()
var hunter_sight := HunterSight.new()
var _sight_position := Vector2.INF
var hunter_camp := Vector2i(-1, -1)
var next_goblin_wave_tick := 0
var disconnected: Dictionary = {}
var _forest_changed: bool = false
var biome: String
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


func _init(definitions: Dictionary, bot_count: int = 0, map_seed: int = 0, map_id: String = "small", extra_humans: int = 0, test_mode: bool = false) -> void:
	content = definitions
	var map: Dictionary = content["map"]
	var preset: Dictionary = map["presets"].get(map_id, map["presets"]["small"])
	size = int(preset["size"])
	ticks_per_second = int(content["simulation"]["ticks_per_second"])
	var base_preparation := float(content["simulation"]["preparation_seconds"])
	preparation_ticks = _ticks(float(preset.get("preparation_seconds", base_preparation)) if base_preparation > 0.0 else 0.0)
	biome = str(preset.get("biome", "woodland"))
	hero = HeroProgress.new(content["hero"])
	_combat_random.seed = map_seed
	construction_ticks = maxi(1, roundi(float(content["simulation"]["construction_seconds"]) * ticks_per_second))
	terrain = Terrain.new(map, preset["hills"], int(content["buildings"]["gate"]["depth"]), map_seed, size)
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
	hunter_camp = _place_hunter_camp()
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
	if test_mode:
		for player_id: int in units:
			gold[player_id] = TEST_STARTING_RESOURCES
			wood[player_id] = TEST_STARTING_RESOURCES
			crystals[player_id] = TEST_STARTING_RESOURCES
	_rebuild_routes()
	_update_hunter_memory()
	_update_elf_exploration()


func _cell(pair: Array) -> Vector2i:
	return Vector2i(int(pair[0]), int(pair[1]))


func _add_unit(player_id: int, kind: String, spawn: Vector2i) -> void:
	var definition: Dictionary = content["units"][kind]
	var unit := Unit.new()
	unit.definition = definition
	unit.is_builder = kind == "builder"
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
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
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
	if not winner.is_empty() or not units.has(player_id) or disconnected.has(player_id) or units[player_id].health <= 0.0:
		return false
	var action := str(command.get("type", ""))
	if action in BUILDING_ORDERS:
		var cell: Variant = command.get("cell")
		return cell is Vector2i and _queue_building_order(player_id, building_anchor(cell), command)
	if action == "attack_move":
		var point: Variant = command.get("target")
		if player_id != 2 or not point is Vector2 or not point.is_finite() or not Rect2(0, 0, size, size).has_point(point):
			return false
	if command.get("queued") == true and action in UNIT_ORDERS:
		if player_id == 2 and not hunt_started():
			return false
		return _append_order(unit_orders, player_id, command)
	if not _apply_order(player_id, command):
		return false
	if action in UNIT_ORDERS or action == "cancel_move":
		if action != "cast":
			unit_orders.erase(player_id)
		if player_id == 2 and action not in ["visit_shop", "cast"]:
			_hunter_shop_order = ""
	return true


func _append_order(queues: Dictionary, key: Variant, command: Dictionary) -> bool:
	var orders: Array = queues.get_or_add(key, [])
	if orders.size() >= ORDER_LIMIT:
		return false
	var planned := command.duplicate()
	planned.erase("queued")
	orders.append(planned)
	return true


func _step_queued_orders() -> void:
	if not _hunter_shop_order.is_empty() and units[2].path.is_empty():
		if shop_in_range(_hunter_shop_order):
			hunter_shop_arrival = {"shop": _hunter_shop_order, "tick": tick}
		_hunter_shop_order = ""
	for player_id: int in unit_orders.keys():
		var unit: Unit = units[player_id]
		if unit.health <= 0.0:
			unit_orders.erase(player_id)
			continue
		if unit.has_effect("stun", tick) or not unit.path.is_empty() or construction.has(player_id) or gathering.has(player_id) or repair_orders.has(player_id):
			continue
		if player_id == 2:
			var commanded_attack: bool = not hunter_attack.is_empty() and not hunter_attack.get("automatic", false)
			var commanded_swing: bool = tick < _swing_end and not _swing_order.is_empty() and not _swing_order.get("automatic", false)
			if unit.march_target.is_finite() or commanded_attack or commanded_swing:
				continue
		if not warband.champions.get(player_id, {}).get("order", {}).is_empty():
			continue
		var orders: Array = unit_orders[player_id]
		while not orders.is_empty():
			if _apply_order(player_id, orders.pop_front()):
				break
		if orders.is_empty():
			unit_orders.erase(player_id)
	for cell: Vector2i in building_orders.keys():
		_start_building_order(cell)


func _apply_order(player_id: int, command: Dictionary) -> bool:
	if not winner.is_empty() or not units.has(player_id):
		return false
	var unit: Unit = units[player_id]
	if unit.health <= 0.0:
		return false
	var action: String = str(command.get("type", ""))
	if player_id == 2 and not hunt_started() and action not in ["spend_stat", "learn", "cancel_move"]:
		return false
	match action:
		"move_to", "attack_move":
			var target: Variant = command.get("target")
			if not target is Vector2 or not target.is_finite():
				return false
			if not Rect2(Vector2.ZERO, Vector2(size, size)).has_point(target):
				return false
			if player_id == 2:
				if not _scout_to(unit, target, action == "attack_move"):
					return false
				unit.set_march(target if action == "attack_move" else Vector2.INF)
				hunter_attack.clear()
				_swing_order.clear()
			elif not _move_to(unit, target):
				return false
			warband.clear_champion_order(player_id)
			_cancel_construction(player_id)
			gathering.erase(player_id)
			repair_orders.erase(player_id)
			return true
		"gather_wood":
			var tree: Variant = command.get("cell")
			return player_id != 2 and tree is Vector2i and _order_gather(player_id, tree)
		"engineer_move", "engineer_repair", "dismiss_engineer":
			var id: Variant = command.get("engineer")
			if player_id == 2 or not id is int:
				return false
			if action == "dismiss_engineer":
				return engineers.dismiss(player_id, id)
			if action == "engineer_repair":
				var cell: Variant = command.get("cell")
				return cell is Vector2i and engineers.order_repair(self, player_id, id, cell)
			var target: Variant = command.get("target")
			return target is Vector2 and engineers.move(self, player_id, id, target)
		"set_rally":
			return _set_rally(player_id, command)
		"summon_goblins":
			var cell: Variant = command.get("cell")
			return player_id == 2 and cell == hunter_camp and _summon_goblins()
		"clear_building_queue":
			var cell: Variant = command.get("cell")
			return cell is Vector2i and _clear_building_queue(player_id, building_anchor(cell))
		"spend_stat", "buy_stat":
			return player_id == 2 and _spend_stat(unit, str(command.get("stat", "")), action == "buy_stat")
		"learn":
			return player_id == 2 and hero.learn(str(command.get("ability", "")))
		"cast":
			return _cast(player_id, str(command.get("ability", "")), command)
		"use_item":
			var slot: Variant = command.get("slot")
			if not slot is int:
				return false
			return _use_item(unit, slot) if player_id == 2 else _use_elf_supply(player_id, slot)
		"craft":
			var slot: Variant = command.get("slot", -1)
			return player_id == 2 and slot is int and _craft(unit, str(command.get("item", "")), slot)
		"repair":
			var cell: Variant = command.get("cell")
			return player_id != 2 and cell is Vector2i and _base_action(player_id, action, cell, str(command.get("key", "")))
		"ping":
			var point: Variant = command.get("target")
			return point is Vector2 and point.is_finite() and Rect2(0, 0, size, size).has_point(point) and _add_ping(player_id, point)
		"attack":
			if player_id != 2:
				return warband.order_champion(self, player_id, command)
			if not _order_hunter_attack(command):
				return false
			unit.set_march()
			return true
		"demolish_building":
			var cell: Variant = command.get("cell")
			if not cell is Vector2i or building_at(cell).get("owner") != player_id:
				return false
			_remove_building(building_anchor(cell))
			_rebuild_routes()
			return true
		"group_order":
			return warband.group_order(self, player_id, command)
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
		"place_wall", "remove_wall", "build_tower", "build_gate", "build_camp", "build_structure":
			var cell: Variant = command.get("cell")
			var kind := str(command.get("kind", ""))
			var build_action := "build:" + kind if action == "build_structure" else action
			var turns: Variant = command.get("turns", 0)
			return cell is Vector2i and turns is int and _apply_build(player_id, build_action, cell, turns)
		"toggle_gate":
			var cell: Variant = command.get("cell")
			return cell is Vector2i and _toggle_gate(player_id, cell)
		"cancel_move":
			unit.set_march()
			warband.clear_champion_order(player_id)
			_cancel_construction(player_id)
			gathering.erase(player_id)
			repair_orders.erase(player_id)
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


func _scout_to(hunter: Unit, target: Vector2, approach_blocked: bool = false) -> bool:
	var known_grid := _make_grid(hunter.size, true)
	var into_fog := not hunter_can_see(target)
	if not _route_move(hunter, target, known_grid, into_fog or approach_blocked):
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


func _route_length(route: Array[Vector2i]) -> float:
	if route.is_empty():
		return INF
	var length := 0.0
	for i: int in range(1, route.size()):
		length += route[i - 1].distance_to(route[i])
	return length


func step() -> void:
	if not winner.is_empty():
		return
	tick += 1
	for player_id: int in units:
		var unit: Unit = units[player_id]
		_travel(unit, movement_speed(player_id) / float(ticks_per_second), player_id == 2 and _hunter_scouting)
	_step_construction()
	_step_development()
	_step_mana_and_effects()
	_step_gathering()
	forestry.step(self)
	if _forest_changed:
		_rebuild_routes()
		_forest_changed = false
	_regenerate_hunter()
	_step_buildings()
	_step_hunter()
	_step_repairs()
	engineers.step(self)
	warband.step(self)
	_update_hunter_memory()
	if tick % 5 == 0:
		_update_elf_exploration()
	_check_victory()
	if winner.is_empty():
		_step_queued_orders()
		_step_bots()


func _travel(unit: Unit, distance: float, scouting: bool = false, avoid_changes: bool = false) -> void:
	unit.previous_position = unit.position
	if unit.path.is_empty() or unit.health <= 0.0 or unit.has_effect("stun", tick):
		return
	var grid: AStarGrid2D = _grids[unit.size]
	var others := _live_units()
	while distance > 0.0 and not unit.path.is_empty():
		if (scouting or avoid_changes) and unit.position == unit.center(unit.anchor):
			var blocked := _blocked_step(grid, unit.anchor, unit.path[0])
			if blocked.x >= 0:
				if scouting:
					_record_hunter_collision(unit, blocked)
				_stop_unit(unit)
				break
		if unit.position == unit.center(unit.anchor):
			var span := Vector2i.ONE * unit.size
			var sweep := Rect2i(unit.anchor, span).merge(Rect2i(unit.path[0], span))
			if _occupied_by_units(sweep, unit, others):
				unit.blocked_ticks += 1
				if unit.blocked_ticks >= 6:
					unit.blocked_ticks = 0
					_route_with_clearance(unit, unit.center(unit.path.back()), scouting)
				break
		unit.blocked_ticks = 0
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


func _live_units() -> Array[Unit]:
	var living: Array[Unit] = []
	for unit: Unit in units.values():
		if unit.health > 0.0:
			living.append(unit)
	for crew: Dictionary in [forestry.workers, engineers.crew, warband.fighters]:
		for member: Dictionary in crew.values():
			living.append(member["unit"])
	return living


func _occupied_by_units(area: Rect2i, unit: Unit, crowd: Array[Unit]) -> bool:
	for other: Unit in crowd:
		if not _units_pass_each_other(unit, other) and other.travel_footprint().intersects(area):
			return true
	return false


func _units_pass_each_other(unit: Unit, other: Unit) -> bool:
	return (other == unit or (unit.is_woodcutter and (other.is_woodcutter or other.is_builder))
		or (other.is_woodcutter and unit.is_builder))


func supports_rally(building: Dictionary) -> bool:
	return building.get("kind") in RALLY_BUILDINGS


func _set_rally(player: int, command: Dictionary) -> bool:
	var cell: Variant = command.get("cell")
	var point: Variant = command.get("target")
	if not cell is Vector2i or not point is Vector2 or not point.is_finite() or not Rect2(0, 0, size, size).has_point(point):
		return false
	var building := building_at(cell)
	if building.get("owner") != player or not supports_rally(building):
		return false
	building["rally"] = point
	if player == 2 and _rally_on_hill(point):
		warband.retarget_raids(self, point)
	return true


func _rally_on_hill(point: Variant) -> bool:
	if not point is Vector2:
		return false
	var region := terrain.region_at(point)
	return region >= 0 and region % 2 == 1


func goblin_wave_remaining() -> int:
	return maxi(0, next_goblin_wave_tick - tick)


func goblin_wave_error() -> String:
	var rules: Dictionary = content["military"]["goblins"]
	var camp: Dictionary = buildings.get(hunter_camp, {})
	if int(camp.get("level", 0)) < int(rules["unlock_level"]):
		return "Нужна крепость Т%d" % int(rules["unlock_level"])
	if not hunt_started():
		return "Доступно после начала охоты"
	if goblin_wave_remaining() > 0:
		return "Следующая волна через %d с" % ceili(float(goblin_wave_remaining()) / ticks_per_second)
	if not _rally_on_hill(camp.get("rally")):
		return "Поставь точку сбора крепости на вершине холма."
	return ""


func _summon_goblins() -> bool:
	if not goblin_wave_error().is_empty():
		return false
	if not warband.spawn_raid(self, hunter_camp, buildings[hunter_camp]):
		return false
	next_goblin_wave_tick = tick + _ticks(float(content["military"]["goblins"]["cooldown"]))
	_refresh_hunter_sight()
	return true


func send_to_rally(unit: Unit, cell: Vector2i) -> void:
	var building: Dictionary = buildings[cell]
	var point: Variant = building.get("rally")
	if point is Vector2:
		var scouting := int(building["owner"]) == 2
		if not _route_with_clearance(unit, point, scouting):
			var grid := _make_grid(unit.size, true) if scouting else _grids[unit.size] as AStarGrid2D
			_route_move(unit, point, grid, true)


func _route_with_clearance(unit: Unit, point: Vector2, scouting: bool) -> bool:
	var grid := _make_grid(unit.size, true) if scouting else _grids[unit.size] as AStarGrid2D
	var reserved: Array[Rect2i] = []
	var temporary_blocks: Array[Vector2i] = []
	for other: Unit in _live_units():
		if _units_pass_each_other(unit, other):
			continue
		var area := other.travel_footprint()
		for y: int in range(area.position.y, area.end.y):
			for x: int in range(area.position.x, area.end.x):
				for offset_y: int in range(unit.size):
					for offset_x: int in range(unit.size):
						var cell := Vector2i(x - offset_x, y - offset_y)
						if grid.is_in_boundsv(cell) and not grid.is_point_solid(cell):
							grid.set_point_solid(cell)
							temporary_blocks.append(cell)
		if other.destination.x >= 0:
			reserved.append(Rect2i(other.destination, Vector2i.ONE * other.size))
	var center := Vector2i((point - Vector2.ONE * float(unit.size) * 0.5).round())
	var candidates: Array[Vector2i] = []
	for y: int in range(-3, 4):
		for x: int in range(-3, 4):
			var cell := center + Vector2i(x, y)
			if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
				continue
			var area := Rect2i(cell, Vector2i.ONE * unit.size)
			if reserved.any(func(at: Rect2i) -> bool: return at.intersects(area)):
				continue
			candidates.append(cell)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := unit.center(a).distance_squared_to(point)
		var db := unit.center(b).distance_squared_to(point)
		return a.y < b.y or (a.y == b.y and a.x < b.x) if da == db else da < db)
	var routed := false
	for cell: Vector2i in candidates:
		if cell == unit.anchor and cell != center:
			continue
		if _route_move(unit, unit.center(cell), grid, false):
			routed = true
			break
	for cell: Vector2i in temporary_blocks:
		grid.set_point_solid(cell, false)
	return routed


func _blocked_step(grid: AStarGrid2D, from: Vector2i, to: Vector2i) -> Vector2i:
	if grid.is_point_solid(to):
		return to
	if from.x != to.x and from.y != to.y:
		var side_x := Vector2i(to.x, from.y)
		if grid.is_point_solid(side_x):
			return side_x
		var side_y := Vector2i(from.x, to.y)
		if grid.is_point_solid(side_y):
			return side_y
	return Vector2i(-1, -1)


func building_at(cell: Vector2i) -> Dictionary:
	return buildings.get(_occupied.get(cell, cell), {})


func building_anchor(cell: Vector2i) -> Vector2i:
	return _occupied.get(cell, cell)


func _add_building(anchor: Vector2i, kind: String, owner: int, turns: int = 0) -> void:
	var definition: Dictionary = content["buildings"][kind]
	var orientation := placement_turns(anchor, kind, turns)
	var area := _building_area(anchor, kind, orientation)
	buildings[anchor] = {"kind": kind, "owner": owner, "level": int(definition.get("starting_level", 1)), "turns": orientation,
		"health": float(definition.get("health", 0))}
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
	_refund_waiting_orders(anchor)
	_building_income_remainders.erase(anchor)
	if buildings[anchor]["kind"] == "mill":
		forestry.remove_mill(anchor)
	buildings.erase(anchor)


func build_error(player_id: int, action: String, cell: Vector2i, turns: int = 0, planned: bool = false) -> String:
	if player_id == 2 or not units.has(player_id) or warband.champions.has(player_id):
		return "Строительство доступно строителю"
	var builder: Unit = units[player_id]
	if builder.health <= 0.0 or not winner.is_empty():
		return "Строительство недоступно"
	var building := building_at(cell)
	if action == "remove_wall":
		if not building.is_empty() and building.get("owner") == player_id:
			return ""
		return "Выбери своё сооружение"
	if not planned and construction.has(player_id):
		return "Строитель уже строит"
	var kind := build_kind(action)
	if kind.is_empty():
		return "Неизвестная постройка"
	if kind == "camp" and _camp_exists(player_id):
		return "У строителя уже есть лагерь"
	var definition: Dictionary = content["buildings"][kind]
	if tech_level(player_id) < int(definition.get("tech", 0)):
		return "Требуется ратуша уровня %d" % int(definition["tech"])
	if not planned:
		var shortage := resource_shortage(player_id, _price(definition))
		if not shortage.is_empty():
			return shortage
	if kind == "gate":
		cell = terrain.gate_anchor_at(cell)
	var area := _building_area(cell, kind, placement_turns(cell, kind, turns))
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
	return "" if planned else _unit_obstruction(area)


func build_kind(action: String) -> String:
	if action.begins_with("build:"):
		var kind := action.trim_prefix("build:")
		if not content["buildings"].has(kind) or not content["buildings"][kind].has("cost") or content["buildings"][kind].get("specialization", false):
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
	return ""


func _apply_build(player_id: int, action: String, cell: Vector2i, turns: int = 0) -> bool:
	if build_kind(action) == "gate":
		cell = terrain.gate_anchor_at(cell)
	if not build_error(player_id, action, cell, turns).is_empty():
		return false
	if _occupied.has(cell):
		_remove_building(building_anchor(cell))
		_rebuild_routes()
		return true
	var kind := build_kind(action)
	var orientation := placement_turns(cell, kind, turns)
	var area := _building_area(cell, kind, orientation)
	var unit: Unit = units[player_id]
	if not _approach_construction(unit, area):
		return false
	gathering.erase(player_id)
	repair_orders.erase(player_id)
	unit.effects.erase("hide")
	var cost := _price(content["buildings"][kind])
	_pay(player_id, cost)
	construction[player_id] = {"area": area, "kind": kind, "turns": turns, "elapsed": 0.0, "cost": cost}
	return true


func placement_turns(cell: Vector2i, kind: String, turns: int) -> int:
	if kind == "gate" and terrain.gate_mouths.has(cell):
		return posmod(turns, 2) * 2 + int(terrain.gate_rotated(cell))
	return posmod(turns, 4)


func _building_area(cell: Vector2i, kind: String, turns: int = -1) -> Rect2i:
	if turns < 0:
		var existing: Dictionary = buildings.get(cell, {})
		turns = int(existing.get("turns", 0)) if existing.get("kind") == kind else placement_turns(cell, kind, 0)
	var definition: Dictionary = content["buildings"][kind]
	var width := int(definition["size"])
	var footprint := Vector2i(width, int(definition.get("depth", width)))
	if turns % 2 != 0:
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
	var crowd := _live_units()
	var best: Array[Vector2i] = []
	var best_distance := INF
	for z: int in range(search.position.y, search.end.y):
		for x: int in range(search.position.x, search.end.x):
			var candidate := Vector2i(x, z)
			if not grid.is_in_boundsv(candidate) or grid.is_point_solid(candidate):
				continue
			if not _beside_construction(unit.center(candidate), area):
				continue
			if _occupied_by_units(Rect2i(candidate, Vector2i.ONE * unit.size), unit, crowd):
				continue
			var route := grid.get_id_path(start, candidate)
			var distance := _route_length(route)
			if distance < best_distance:
				best_distance = distance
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
		_add_building(area.position, kind, player_id, int(project["turns"]))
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
		if area.intersects(unit.travel_footprint()):
			return "Юнит входит в эти клетки"
	for crew: Dictionary in [forestry.workers, engineers.crew, warband.fighters]:
		for worker: Dictionary in crew.values():
			var unit: Unit = worker["unit"]
			if area.intersects(unit.travel_footprint()):
				return "Клетки заняты рабочим"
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
	return float(content["hero"]["base_mana"]) + hero.bonus("mana") if player_id == 2 else float(content["simulation"]["elf_mana"])


func movement_speed(player_id: int) -> float:
	var unit: Unit = units[player_id]
	if player_id != 2:
		return maxf(1.0, unit.speed + unit.effect("escape", tick) - unit.effect("shaken", tick))
	return (unit.speed + hero.bonus("move_speed") + unit.effect("charge", tick)) * (1.0 + unit.effect("berserk", tick) - hunter_slow())


func hunter_slow() -> float:
	var unit: Unit = units[2]
	if unit.has_effect("unbroken", tick):
		return 0.0
	var resistance := clampf(_inventory_bonus("slow_resist"), 0.0, 1.0)
	return clampf(unit.effect("frost", tick) * (1.0 - resistance), 0.0, 0.8)


func _price(definition: Dictionary) -> Dictionary:
	return {
		"gold": int(definition.get("cost", 0)), "wood": int(definition.get("wood_cost", definition.get("wood", 0))),
		"crystals": int(definition.get("crystal_cost", definition.get("crystals", 0)))
	}


func resource_shortage(player_id: int, price: Dictionary) -> String:
	var missing := PackedStringArray()
	var amounts := {"gold": gold[player_id], "wood": wood[player_id], "crystals": crystals[player_id]}
	const NAMES := {"gold": "золота", "wood": "древесины", "crystals": "кристаллов"}
	for resource: String in NAMES:
		var debt := int(price.get(resource, 0)) - floori(amounts[resource])
		if debt > 0:
			missing.append("%s — %d" % [NAMES[resource], debt])
	return "" if missing.is_empty() else "Не хватает " + ", ".join(missing)


func _pay(player_id: int, price: Dictionary, multiplier: int = 1) -> void:
	gold[player_id] -= int(price["gold"]) * multiplier
	wood[player_id] -= int(price["wood"]) * multiplier
	crystals[player_id] -= int(price["crystals"]) * multiplier


func tech_level(player_id: int) -> int:
	for building: Dictionary in buildings.values():
		if building["owner"] == player_id and building["kind"] == "camp":
			return int(building["level"])
	return 0


func best_building_level(player_id: int, kind: String) -> int:
	var level := 0
	for building: Dictionary in buildings.values():
		if building["kind"] == kind and building["owner"] == player_id:
			level = maxi(level, int(building["level"]))
	return level


func building_order_info(player: int, cell: Vector2i, action: String, key: String = "") -> Dictionary:
	var anchor := building_anchor(cell)
	var info := Development.plan(self, player, anchor, action, key, true)
	if not info.has("price"):
		return info
	var waiting: Array = building_orders.get(anchor, [])
	if info["error"].is_empty() and waiting.size() + int(upgrades.has(anchor)) >= BUILDING_QUEUE_LIMIT:
		info["error"] = "Очередь заполнена · %d заказов" % BUILDING_QUEUE_LIMIT
	var shortage := resource_shortage(player, info["price"])
	if not shortage.is_empty():
		info["shortage"] = shortage
		info["error"] = shortage if info["error"].is_empty() else info["error"] + "\n" + shortage
	return info


func _queue_building_order(player: int, cell: Vector2i, command: Dictionary) -> bool:
	var info := building_order_info(player, cell, command["type"], str(command.get("key", "")))
	if not info["error"].is_empty():
		return false
	var orders: Array = building_orders.get_or_add(cell, [])
	_pay(player, info["price"])
	if info["job"] == "research":
		_research_order_id += 1
		info["research_order_id"] = _research_order_id
	orders.append(info)
	_start_building_order(cell)
	return true


func _clear_building_queue(player: int, cell: Vector2i) -> bool:
	if buildings.get(cell, {}).get("owner") != player:
		return false
	var cleared := _refund_waiting_orders(cell)
	var job: Dictionary = upgrades.get(cell, {})
	if not job.is_empty():
		_pay(player, job["price"], -1)
		upgrades.erase(cell)
		cleared = true
	return cleared


func _refund_waiting_orders(cell: Vector2i) -> bool:
	for order: Dictionary in building_orders.get(cell, []):
		_pay(order["owner"], order["price"], -1)
	return building_orders.erase(cell)


func _start_building_order(cell: Vector2i) -> void:
	if upgrades.has(cell):
		return
	var orders: Array = building_orders[cell]
	var order: Dictionary = orders.front()
	var owner: int = order["owner"]
	var action: String = order["type"]
	var key: String = order["key"]
	if not _research_wait_reason(order).is_empty():
		return
	if action == "hire_champion" and not can_recruit_champion(int(key)):
		_pay(owner, order["price"], -1)
	else:
		var info := Development.plan(self, owner, cell, action, key)
		if not info["error"].is_empty():
			return
		if action == "elf_purchase":
			if not _base_action(owner, action, cell, key):
				return
		else:
			upgrades[cell] = order
	orders.pop_front()
	if orders.is_empty():
		building_orders.erase(cell)


func waiting_order_reason(cell: Vector2i) -> String:
	if not building_orders.has(cell) or upgrades.has(cell) or not buildings.has(cell):
		return ""
	var order: Dictionary = building_orders[cell][0]
	var owner := int(buildings[cell]["owner"])
	var action: String = order["type"]
	var key: String = order["key"]
	var reason := _research_wait_reason(order)
	if not reason.is_empty():
		return reason
	var info := Development.plan(self, owner, cell, action, key)
	if not info["error"].is_empty():
		return info["error"]
	return "Подойди к лавке" if action == "elf_purchase" else ""


func projected_research_rank(player_id: int, key: String) -> int:
	var rank := research_rank(player_id, key)
	for job: Dictionary in upgrades.values():
		rank += int(job["job"] == "research" and job.get("owner") == player_id and job.get("key") == key)
	for cell: Vector2i in building_orders:
		if buildings[cell]["owner"] != player_id:
			continue
		for order: Dictionary in building_orders[cell]:
			rank += int(order["type"] == "research" and order.get("key") == key)
	return rank


func engineer_count(owner: int, include_orders: bool = false) -> int:
	var count := 0
	for member: Dictionary in engineers.crew.values():
		count += int(member["owner"] == owner)
	if not include_orders:
		return count
	for job: Dictionary in upgrades.values():
		count += int(job["job"] == "hire_engineer" and job.get("owner") == owner)
	for cell: Vector2i in building_orders:
		if buildings[cell]["owner"] != owner:
			continue
		for order: Dictionary in building_orders[cell]:
			count += int(order["type"] == "hire_engineer")
	return count


func crew_member(id: int) -> Dictionary:
	if warband.fighters.has(id):
		return warband.fighters[id]
	return engineers.crew.get(id, {}) if id < 0 else forestry.workers.get(id, {})


func spawn_crew_unit(cell: Vector2i, speed: float, health: float) -> Unit:
	var area := _building_area(cell, buildings[cell]["kind"])
	var search := area.grow(1)
	var grid: AStarGrid2D = _grids[1]
	for y: int in range(search.position.y, search.end.y):
		for x: int in range(search.position.x, search.end.x):
			var tile := Vector2i(x, y)
			var center := Vector2(tile) + Vector2(0.5, 0.5)
			if not grid.is_in_boundsv(tile) or grid.is_point_solid(tile) or not _beside_construction(center, area):
				continue
			if not _unit_obstruction(Rect2i(tile, Vector2i.ONE)).is_empty():
				continue
			var unit := Unit.new()
			unit.size = 1
			unit.anchor = tile
			unit.position = center
			unit.previous_position = center
			unit.speed = speed
			unit.health = health
			return unit
	return null


func upgrade_cost(player_id: int, cell: Vector2i) -> int:
	var info := Development.plan(self, player_id, building_anchor(cell), "upgrade_building", "", true)
	return int(info["price"]["gold"]) if info["error"].is_empty() else -1


func upgrade_duration() -> int:
	return _ticks(float(content["simulation"]["upgrade_seconds"]))


func _step_development() -> void:
	for cell: Vector2i in upgrades.keys():
		var job: Dictionary = upgrades[cell]
		var building: Dictionary = buildings[cell]
		var unit: Unit = units[building["owner"]]
		job["remaining"] = maxf(0.0, float(job["remaining"]) - maxf(1.0, unit.effect("hasten", tick)))
		if float(job["remaining"]) > 0:
			continue
		var key: String = job["key"]
		match job["job"]:
			"research":
				var owner := int(building["owner"])
				research[owner][key] = research_rank(owner, key) + 1
			"specialize":
				var old_max := building_max_health(building)
				building["kind"] = key
				var difference := building_max_health(building) - old_max
				building["health"] = maxf(1.0, float(building["health"]) + difference)
			"hire_woodcutter":
				if not forestry.spawn(self, cell, key):
					continue
			"hire_engineer":
				if not engineers.spawn(self, cell, key):
					continue
			"hire_infantry", "hire_wolf":
				var kind := "wolf" if job["job"] == "hire_wolf" else "infantry"
				if not warband.spawn(self, cell, int(job["owner"]), kind, key):
					continue
			"hire_champion":
				if not can_recruit_champion(int(key)):
					_pay(int(job["owner"]), job["price"], -1)
				elif not _spawn_champion(cell, int(key)):
					continue
			"upgrade":
				var definition: Dictionary = content["buildings"][building["kind"]]
				building["level"] += 1
				var bonus := float(definition.get("upgrade_health", 0.0))
				building["health"] += bonus
		upgrades.erase(cell)


func research_rank(player_id: int, key: String) -> int:
	return int(research.get(player_id, {}).get(key, 0))


func research_lab_level(key: String, rank: int) -> int:
	return mini(3, int(content["research"][key].get("lab", 1)) + (rank >> 1))


func research_price(player_id: int, key: String, rank: int = -1) -> Dictionary:
	var steps := research_rank(player_id, key) if rank < 0 else rank
	var study: Dictionary = content["research"][key]
	var price := _price(study)
	var advanced_crystals: bool = price["crystals"] == 0 and research_lab_level(key, steps) >= 3
	price["crystals"] += int(study.get("crystal_surcharge", 0))
	for level: int in range(steps):
		for resource: String in price:
			if int(price[resource]) > HALF_MAX_PRICE:
				return {}
			price[resource] *= 2
	if advanced_crystals:
		price["crystals"] += 8 + steps * 4
	return price


func research_bonus(player_id: int, key: String) -> float:
	return float(content["research"][key]["power"]) * research_rank(player_id, key)


func tower_range(building: Dictionary) -> float:
	var definition: Dictionary = content["buildings"][building["kind"]]
	return float(definition["range"]) + research_bonus(int(building["owner"]), "range") + (int(building["level"]) - 1) * 0.25


func tower_stats(building: Dictionary) -> Dictionary:
	var definition: Dictionary = content["buildings"][building["kind"]]
	var owner := int(building["owner"])
	var level_bonus := int(building["level"]) - 1
	var effect := str(definition.get("effect", ""))
	var power := float(definition.get("effect_power", 0.0)) * (1.0 + level_bonus * 0.2)
	return {"damage": float(definition["damage"]) * (1.0 + research_bonus(owner, "damage") + level_bonus * 0.16),
		"range": tower_range(building), "interval": float(definition["shot_interval"]) / (1.0 + research_bonus(owner, "rate")),
		"effect": effect, "power": minf(0.8, power) if effect == "frost" else power,
		"duration": float(definition.get("effect_seconds", 0.0)) * (1.0 + level_bonus * 0.15)}


func watch_sight(building: Dictionary) -> float:
	return float(content["buildings"]["watch"]["sight"]) + int(building["level"]) - 1


func building_armor(building: Dictionary) -> float:
	var definition: Dictionary = content["buildings"][building["kind"]]
	var upgrades_applied := int(building["level"]) - int(definition.get("starting_level", 1))
	var armor := float(definition.get("armor", 0)) + float(definition.get("upgrade_armor", 0)) * upgrades_applied
	return maxf(0.0, armor + research_bonus(int(building["owner"]), "armor"))


func building_armor_reduction(building: Dictionary, apply_penetration: bool = true) -> float:
	var armor := building_armor(building)
	if apply_penetration:
		armor = maxf(0.0, armor - _inventory_bonus("penetration"))
	if int(building.get("roar_until", 0)) > tick:
		armor = maxf(0.0, armor - float(building["roar_power"]))
	return armor / (armor + 100.0)


func building_max_health(building: Dictionary) -> float:
	var definition: Dictionary = content["buildings"][building["kind"]]
	var upgrades_applied := int(building["level"]) - int(definition.get("starting_level", 1))
	return float(definition.get("health", 0)) + upgrades_applied * float(definition.get("upgrade_health", 0))


func camp_income(building: Dictionary) -> int:
	return int(building_income(building))


func building_income(building: Dictionary) -> float:
	var definition: Dictionary = content["buildings"][building["kind"]]
	var upgrades_applied := int(building["level"]) - int(definition.get("starting_level", 1))
	var base := float(definition.get("income", 0)) + upgrades_applied * float(definition.get("upgrade_income", 0))
	if definition.has("income_by_level"):
		base = definition["income_by_level"][upgrades_applied]
	return base * (1.0 + research_bonus(int(building["owner"]), "economy"))


func passive_income(player_id: int, resource: String) -> float:
	var income := 0.0
	for building: Dictionary in buildings.values():
		if building["owner"] == player_id and content["buildings"][building["kind"]].get("resource", "gold") == resource:
			income += building_income(building)
	return income


func _step_buildings() -> void:
	firing_towers.clear()
	while not tower_shots.is_empty() and tick - int(tower_shots[0]["tick"]) >= _ticks(0.65):
		tower_shots.pop_front()
	while not gold_income_events.is_empty() and tick - int(gold_income_events[0]["tick"]) >= income_pop_ticks():
		gold_income_events.pop_front()
	var hunter: Unit = units[2]
	for anchor: Vector2i in buildings:
		var building: Dictionary = buildings[anchor]
		var definition: Dictionary = content["buildings"][building["kind"]]
		var owner := int(building["owner"])
		if tick % ticks_per_second == 0 and (definition.has("income") or definition.has("income_by_level")):
			var resource: String = definition.get("resource", "gold")
			_collect_building_income(anchor, building, owner, resource)
		if not hunt_started() or not definition.has("damage") or int(building.get("next_shot", 0)) > tick:
			continue
		var center := hunter_building_point(anchor, building["kind"])
		var attack_range := tower_range(building)
		var wolf := 0
		var target := hunter
		if hunter.health <= 0.0 or center.distance_squared_to(hunter.position) > attack_range * attack_range or _hunter_hidden_from_elves():
			var best := attack_range * attack_range
			for id: int in warband.fighters:
				var member: Dictionary = warband.fighters[id]
				var candidate: Unit = member["unit"]
				var distance := center.distance_squared_to(candidate.position)
				if member["owner"] == 2 and distance <= best:
					best = distance
					target = candidate
					wolf = id
			if wolf == 0:
				continue
		var stats := tower_stats(building)
		building["next_shot"] = tick + _ticks(stats["interval"])
		building["last_shot"] = tick
		building["shot_target"] = target.position
		_tower_shot_id += 1
		tower_shots.append({"id": _tower_shot_id, "tick": tick, "cell": anchor, "kind": building["kind"],
			"point": target.position, "wolf": wolf, "elves": elf_can_see(target.position)})
		firing_towers.append(anchor)
		if wolf != 0:
			_hit_crew_member(wolf, stats["damage"], owner)
			continue
		var effect: String = stats["effect"]
		var power: float = stats["power"]
		var duration: float = stats["duration"]
		_damage_hunter(stats["damage"], effect in ["mana_burn", "burn", "poison"], false, building["kind"])
		if effect == "mana_burn":
			hunter.mana = maxf(0.0, hunter.mana - power)
		elif not effect.is_empty() and not hunter.has_effect("unbroken", tick):
			hunter.apply_effect(effect, minf(0.8, power) if effect == "frost" else power, tick + _ticks(duration))


func income_pop_ticks() -> int:
	return maxi(1, _ticks(0.6))


func _collect_building_income(anchor: Vector2i, building: Dictionary, owner: int, resource: String) -> void:
	var accrued := float(_building_income_remainders.get(anchor, 0.0)) + building_income(building)
	var whole := floori(accrued + 0.000001)
	_building_income_remainders[anchor] = maxf(0.0, accrued - whole)
	if whole <= 0:
		return
	record_income(anchor, owner, resource, whole)


func record_income(anchor: Vector2i, owner: int, resource: String, amount: int) -> void:
	match resource:
		"wood":
			wood[owner] += amount
		"crystals":
			crystals[owner] += amount
		_:
			gold[owner] += amount
	for index: int in range(gold_income_events.size() - 1, -1, -1):
		var event: Dictionary = gold_income_events[index]
		if int(event["tick"]) != tick:
			break
		if event["cell"] == anchor and event["resource"] == resource:
			event["amount"] += amount
			return
	gold_income_events.append({"cell": anchor, "tick": tick, "amount": amount, "resource": resource})


func outpost_center() -> Vector2:
	return Vector2(_outpost_cell)


func hunter_at_outpost() -> bool:
	return inside_outpost(units[2].position)


func near_elf_hall(point: Vector2) -> bool:
	var radius := float(content["military"]["recovery"]["range"])
	for anchor: Vector2i in buildings:
		var building: Dictionary = buildings[anchor]
		if building["kind"] != "camp" or int(building["owner"]) <= 0 or int(building["owner"]) == 2:
			continue
		var area := Rect2(_building_area(anchor, "camp"))
		if _distance_to_area(point, area) <= radius * radius and _can_strike_height(point, area):
			return true
	return false


func inside_outpost(point: Vector2) -> bool:
	var radius := float(hunter_outpost["healing_radius"])
	return point.distance_squared_to(outpost_center()) <= radius * radius


func shop_unlock_level(tier: int) -> int:
	return int(hunter_outpost["tier_levels"][str(tier)])


func item_tier(definition: Dictionary) -> int:
	return int(definition.get("tier", 1))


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
	hunter.set_march()
	_hunter_shop_order = shop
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
	var level := shop_unlock_level(item_tier(definition))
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
	for shop: String in hunter_outpost["shops"]:
		if shop_in_range(shop):
			return true
	return false


func _sell_item(hunter: Unit, slot: int) -> bool:
	if not item_can_sell(slot):
		return false
	var refund := item_sell_value(hunter_inventory[slot])
	hunter_inventory[slot] = ""
	gold[2] += refund
	_refresh_equipment(hunter)
	return true


func item_sell_value(item: String) -> int:
	return floori(_item_total_cost(item) * float(hunter_outpost["sell_fraction"]))


func _item_total_cost(item: String) -> int:
	var definition: Dictionary = content["items"][item]
	var total := int(definition["cost"])
	for component: String in definition.get("recipe", []):
		total += _item_total_cost(component)
	return total


func hunter_max_health() -> float:
	var hunter: Unit = units[2]
	return float(hunter.definition["health"]) + hero.bonus("health") + _inventory_bonus("health_bonus")


func hunter_attack_speed() -> float:
	var hunter: Unit = units[2]
	var base := float(hunter.definition["attacks_per_second"]) + _inventory_bonus("attack_speed_bonus") + hero.bonus("attack_speed")
	return maxf(0.1, base * (1.0 + hunter.effect("berserk", tick) - hunter_slow()))


func hunter_attack_power() -> float:
	var hunter: Unit = units[2]
	var damage := float(hunter.definition["attack_damage"]) + _inventory_bonus("damage_bonus") + hero.bonus("power") + hunter.effect("tonic", tick)
	var injury := 1.0 - hunter.health / hunter_max_health()
	return damage * (1.0 + injury * hero.passive("rage"))


func hunter_regeneration() -> float:
	var hunter: Unit = units[2]
	var rate := float(hunter.definition["regeneration_per_second"]) + hero.bonus("regeneration") + _inventory_bonus("regeneration_bonus") + hunter.effect("regrowth", tick) * hunter_max_health()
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
	var worker: Variant = command.get("target_worker")
	if cell is Vector2i:
		order = {"cell": building_anchor(cell)}
	elif target_id is int and target_id != 2 and units.has(target_id):
		order = {"target_player": target_id}
	elif worker is int and not crew_member(worker).is_empty():
		order = {"target_worker": worker}
	else:
		return false
	var area := _attack_area(order)
	if not area.has_area() or not combat_target_visible(2, order):
		return false
	var hunter: Unit = units[2]
	if not _approach_target(hunter, area, float(hunter.definition["attack_range"])):
		return false
	_hunter_scouting = false
	hunter_attack = order
	return true


func _attack_area(order: Dictionary) -> Rect2:
	if order.has("cell"):
		var cell := building_anchor(order["cell"])
		if not buildings.has(cell) or buildings[cell]["kind"] in ["tree", "shop"]:
			return Rect2()
		return Rect2(_building_area(cell, buildings[cell]["kind"]))
	var unit: Unit
	if order.has("target_worker"):
		unit = crew_member(order["target_worker"]).get("unit")
	else:
		unit = units.get(order.get("target_player", -1))
	if unit == null or unit.health <= 0.0:
		return Rect2()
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
	var crowd := _live_units()
	var best: Array[Vector2i] = []
	var best_distance := INF
	for z: int in range(floori(bounds.position.y), ceili(bounds.end.y)):
		for x: int in range(floori(bounds.position.x), ceili(bounds.end.x)):
			var anchor := Vector2i(x, z)
			if not grid.is_in_boundsv(anchor) or grid.is_point_solid(anchor):
				continue
			if _distance_to_area(hunter.center(anchor), area) > reach * reach or not _can_strike_height(hunter.center(anchor), area):
				continue
			if _occupied_by_units(Rect2i(anchor, Vector2i.ONE * hunter.size), hunter, crowd):
				continue
			var route := grid.get_id_path(start, anchor)
			var distance := _route_length(route)
			if distance < best_distance:
				best_distance = distance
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
	if not hunt_started() or hunter.health <= 0.0 or hunter.has_effect("stun", tick):
		return
	var reach := float(hunter.definition["attack_range"])
	var marching := hunter.march_target.is_finite()
	if not marching and hunter.has_effect("shadow", tick) and hunter_attack.get("automatic", false):
		hunter_attack.clear()
		_swing_order.clear()
	if hunter_attack.is_empty():
		if marching and hunter.march_interrupted:
			_scout_to(hunter, hunter.march_target, true)
			hunter.march_interrupted = false
		if not marching and (not hunter.path.is_empty() or unit_orders.has(2) or not _hunter_shop_order.is_empty() or hunter.has_effect("shadow", tick)):
			return
		if tick < maxi(_swing_end, _next_hunter_scan):
			return
		_next_hunter_scan = tick + _ticks(0.15)
		var enemy := _find_hunter_auto_target(hunter, maxf(5.0, reach) if marching else reach)
		if enemy.is_empty() or (marching and not _order_hunter_attack(enemy)):
			if marching and hunter.path.is_empty():
				hunter.set_march()
			return
		hunter_attack = enemy
		hunter_attack["automatic"] = true
		hunter.march_interrupted = marching
	var area := _attack_area(hunter_attack)
	if not area.has_area() or not combat_target_visible(2, hunter_attack):
		hunter_attack.clear()
		return
	if _distance_to_area(hunter.position, area) > reach * reach or not _can_strike_height(hunter.position, area):
		if (hunter_attack.get("automatic", false) and (not marching or _distance_to_area(hunter.position, area) > 49.0)) or (hunter.path.is_empty() and not _approach_target(hunter, area, reach)):
			hunter_attack.clear()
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


func _find_hunter_auto_target(hunter: Unit, reach: float) -> Dictionary:
	var targets: Array[Dictionary] = []
	for id: int in units:
		if id != 2:
			targets.append({"target_player": id})
	for crew: Dictionary in [forestry.workers, engineers.crew, warband.fighters]:
		for id: int in crew:
			if crew[id]["owner"] != 2:
				targets.append({"target_worker": id})
	var target := _closest_hunter_target(hunter.position, reach, targets)
	return _closest_hunter_target(hunter.position, reach, nearby_elf_structures(hunter.position, reach)) if target.is_empty() else target


func nearby_elf_structures(point: Vector2, reach: float) -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	var seen: Dictionary = {}
	var bounds := Rect2(point, Vector2.ZERO).grow(reach)
	for y: int in range(floori(bounds.position.y), floori(bounds.end.y) + 1):
		for x: int in range(floori(bounds.position.x), floori(bounds.end.x) + 1):
			var anchor: Variant = _occupied.get(Vector2i(x, y))
			if anchor == null or seen.has(anchor):
				continue
			seen[anchor] = true
			var owner := int(buildings[anchor]["owner"])
			if owner > 0 and owner != 2:
				targets.append({"cell": anchor})
	return targets


func _closest_hunter_target(point: Vector2, reach: float, targets: Array[Dictionary]) -> Dictionary:
	var nearest := reach * reach
	var best: Dictionary = {}
	for order: Dictionary in targets:
		var area := _attack_area(order)
		if not area.has_area():
			continue
		var distance := _distance_to_area(point, area)
		if distance <= nearest and _can_strike_height(point, area) and combat_target_visible(2, order):
			nearest = distance
			best = order
	return best


func _resolve_hunter_hit() -> void:
	var hunter: Unit = units[2]
	if not hunter_attack.has("cell"):
		_record_combat_audio("troll_hit", hunter.position)
	var damage := hunter_attack_power()
	if _combat_random.randf() < _inventory_bonus("critical"):
		damage *= 1.65
	hunter_hit = hunter_attack.duplicate()
	if hunter_attack.has("target_worker"):
		_hit_crew_member(int(hunter_attack["target_worker"]), damage)
		return
	if hunter_attack.has("target_player"):
		_hit_elf(int(hunter_attack["target_player"]), damage)
		if float(units[hunter_attack["target_player"]].health) <= 0.0:
			hunter_attack.clear()
			hunter_hit.clear()
		return
	var anchor: Vector2i = hunter_attack["cell"]
	var building: Dictionary = buildings[anchor]
	var is_fortification: bool = building["kind"] in ["wall", "gate"]
	var multiplier := float(hunter.definition["fortification_damage_multiplier"])
	multiplier *= 1.0 + hero.passive("siege") + _inventory_bonus("siege_bonus")
	var impact := damage * multiplier if is_fortification else float(building["health"])
	_hit_structure(anchor, impact, false, hunter.position)
	if not buildings.has(anchor):
		hunter_attack.clear()
		hunter_hit.clear()


func _hit_crew_member(id: int, damage: float, attacker: int = 2) -> void:
	var member := crew_member(id)
	var worker: Unit = member.get("unit")
	if worker == null:
		return
	var armor := float(worker.definition.get("armor", 0.0))
	var dealt := minf(worker.health, damage * 100.0 / (100.0 + armor))
	worker.health -= dealt
	_record_damage("crew:%d" % id, worker.position, int(member["owner"]), dealt)
	if attacker == 2:
		_reward_hunter_damage(dealt)
	if worker.health <= 0.0:
		if warband.fighters.has(id):
			warband.fighters.erase(id)
		elif id < 0:
			engineers.crew.erase(id)
		else:
			forestry.remove_worker(id)
		if hunter_attack.get("target_worker") == id:
			hunter_attack.clear()


func _reward_hunter_damage(dealt: float) -> void:
	if dealt <= 0.0:
		return
	hero.earn(dealt * float(content["hero"]["damage_xp_per_health"]))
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
	_record_damage("unit:%d" % player_id, target.position, player_id, dealt)
	_reward_hunter_damage(dealt)
	var hunter: Unit = units[2]
	if hunter.health > 0.0:
		hunter.health = minf(hunter_max_health(), hunter.health + dealt * (hero.passive("lifesteal") + _inventory_bonus("lifesteal")))
	if target.health <= 0.0:
		hero.earn(float(content["hero"]["kill_xp"]))
		gold[2] += int(content["hero"]["kill_gold"])


func _hit_structure(anchor: Vector2i, damage: float, magical: bool = false, impact_source: Vector2 = Vector2.INF, impact_sound: String = "troll_hit") -> void:
	var building: Dictionary = buildings.get(anchor, {})
	if building.is_empty() or building["kind"] in ["tree", "shop", "hunter_camp"]:
		return
	var mitigation := _building_magic_resist(building) if magical else building_armor_reduction(building)
	if int(building.get("shield_until", 0)) > tick:
		mitigation = 1.0 - (1.0 - mitigation) * (1.0 - float(building["shield_power"]))
	var dealt := minf(float(building["health"]), damage * (1.0 - mitigation))
	building["health"] -= dealt
	_reward_hunter_damage(dealt)
	var owner := int(building["owner"])
	var gate_owner := owner if building["kind"] == "gate" else 0
	var center := hunter_building_point(anchor, building["kind"])
	_record_damage(anchor, center, owner, dealt, building["kind"])
	if dealt > 0.0:
		if impact_source.is_finite():
			_record_combat_audio(impact_sound, impact_source, gate_owner)
		elif gate_owner != 0:
			_record_combat_audio("hit" if magical else impact_sound, center, gate_owner)
	if float(building["health"]) > 0.00001:
		return
	if gate_owner != 0:
		_record_combat_audio("gate_break", center, gate_owner)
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
		var mill := camp + Vector2i(2, 3)
		if not bot.get("mill", false):
			bot["mill"] = apply_command(player_id, {"type": "build_structure", "kind": "mill", "cell": mill})
			continue
		var gate: Vector2i = site["gate"]
		var entrance := building_at(gate)
		if entrance.is_empty() and apply_command(player_id, {"type": "build_gate", "cell": gate}):
			continue
		if forestry.staff(mill) == 0 and not upgrades.has(mill) and not building_orders.has(mill):
			apply_command(player_id, {"type": "hire_woodcutter", "cell": mill, "key": "1"})
		var hall: Dictionary = buildings[camp]
		var thresholds: Dictionary = content["buildings"]["camp"]["upgrade_requirements"]
		var requirement: Dictionary = thresholds.get(str(int(hall["level"]) + 1), {})
		if entrance.get("kind") == "gate" and entrance.get("owner") == player_id and int(entrance["level"]) < int(requirement.get("gate", 1)):
			_order_bot_upgrade(player_id, gate, "upgrade_building")
		if not bool(bot["tower_ordered"]):
			var tower := camp + Vector2i(4, 4)
			bot["tower_ordered"] = apply_command(player_id, {"type": "build_tower", "cell": tower})
		else:
			_order_bot_upgrade(player_id, camp, "upgrade_camp")


func _order_bot_upgrade(player_id: int, cell: Vector2i, action: String) -> void:
	if upgrades.has(cell) or building_orders.has(cell):
		return
	var job := building_order_info(player_id, cell, action)
	if job["error"].is_empty():
		apply_command(player_id, {"type": action, "cell": cell})


func _check_victory() -> void:
	var hunter: Unit = units[2]
	if hunter.health <= 0.0 or (hunter_camp.x >= 0 and not buildings.has(hunter_camp)):
		winner = "builders"
		return
	var living_builders := false
	for player_id: int in units:
		var unit: Unit = units[player_id]
		if player_id != 2 and unit.health > 0.0:
			living_builders = true
			if warband.champions.has(player_id) or not _camp_built_by.has(player_id):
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
	if hunter.position != _sight_position:
		_refresh_hunter_sight()
	return hunter_sight.sees(point)


func _refresh_hunter_sight() -> void:
	_sight_position = units[2].position
	var sources: Dictionary = {}
	if buildings.has(hunter_camp):
		sources[-1] = {"position": outpost_center(), "radius": float(hunter_outpost["sight_radius"])}
	for id: int in warband.fighters:
		var member: Dictionary = warband.fighters[id]
		if int(member["owner"]) == 2:
			sources[id] = {"position": member["unit"].position, "radius": float(member["unit"].definition["sight"])}
	hunter_sight.update(terrain, _sight_position, size, float(content["simulation"]["hunter_sight"]), sources)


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
		wood[player_id] += forestry.take_wood(self, cell, amount)
		if not buildings.has(cell):
			gathering.erase(player_id)


func _update_hunter_memory() -> void:
	if not hunt_started():
		return
	var hunter: Unit = units[2]
	if not _hunter_contact.is_empty() and hunter.position != _hunter_contact["position"]:
		_hunter_contact.clear()
	_refresh_hunter_sight()
	for region: int in terrain.visible_regions(hunter.position):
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
		if building["owner"] != 2 and kind != "shop" and hunter_can_see(point) and hunter_memory.get(anchor) != building:
			hunter_memory[anchor] = building.duplicate()


func hunter_building_point(anchor: Vector2i, kind: String) -> Vector2:
	return Rect2(_building_area(anchor, kind)).get_center()


func stat_upgrade_cost() -> int:
	return int(content["hero"]["stat_upgrade_gold"])


func stat_purchase_error(stat: String) -> String:
	if not hunt_started() or not winner.is_empty() or units[2].health <= 0.0 or not hero.rules["stats"].has(stat):
		return "Улучшение недоступно"
	if gold[2] < stat_upgrade_cost():
		return "Не хватает золота"
	return ""


func _spend_stat(hunter: Unit, stat: String, paid: bool) -> bool:
	if paid:
		if not stat_purchase_error(stat).is_empty() or not hero.raise_stat(stat):
			return false
		gold[2] -= stat_upgrade_cost()
	elif not hero.spend_stat(stat):
		return false
	if stat == "health":
		hunter.health += float(content["hero"]["stats"][stat])
	if stat == "mana":
		hunter.mana += float(content["hero"]["stats"][stat])
	return true


func _damage_hunter(amount: float, magical: bool, periodic: bool = false, impact: String = "melee") -> void:
	var hunter: Unit = units[2]
	var reduction := hunter_magic_resist() if magical else hunter_armor_reduction()
	var adaptation := "adapt_magic" if magical else "adapt_physical"
	reduction += hunter.effect(adaptation, tick) + hunter.effect("unbroken", tick)
	var old_health := hunter.health
	hunter.health = maxf(0.0, hunter.health - amount * (1.0 - clampf(reduction, 0.0, 0.85)))
	_record_damage("unit:2", hunter.position, 2, old_health - hunter.health, "", periodic, "" if periodic else impact)
	if hero.passive("adapt") > 0.0:
		hunter.apply_effect(adaptation, minf(hero.passive("adapt"), hunter.effect(adaptation, tick) + 0.012), tick + _ticks(8))


func _step_mana_and_effects() -> void:
	var hunter: Unit = units[2]
	for id: int in units:
		var unit: Unit = units[id]
		if unit.health <= 0.0:
			continue
		var rate := float(content["hero"]["mana_per_second"]) if id == 2 else float(content["simulation"]["elf_mana_per_second"])
		if id == 2:
			rate += hero.bonus("mana_regeneration")
			if hunter_at_outpost():
				rate *= 3.0
		else:
			var restoration := unit.effect("restoration", tick) / ticks_per_second
			unit.health = minf(float(unit.definition["health"]), unit.health + restoration)
		unit.mana = minf(max_mana(id), unit.mana + rate / ticks_per_second)
	if hunter.health > 0.0:
		var periodic := hunter.effect("burn", tick) + hunter.effect("poison", tick)
		if periodic > 0.0:
			_damage_hunter(periodic / ticks_per_second, true, true)
	for key: Variant in alerts.keys():
		if int(alerts[key]["until"]) <= tick:
			alerts.erase(key)
	while not ability_effects.is_empty() and int(ability_effects[0]["until"]) <= tick:
		ability_effects.pop_front()
	while not combat_audio.is_empty() and int(combat_audio[0]["until"]) <= tick:
		combat_audio.pop_front()
	while not damage_events.is_empty() and tick - int(damage_events[0]["tick"]) >= _ticks(1.25):
		damage_events.pop_front()


func _record_damage(target: Variant, point: Vector2, owner: int, amount: float, kind: String = "", periodic: bool = false, impact: String = "") -> void:
	if amount <= 0.0:
		return
	_attack_alert(target, point, owner)
	var main_unit: bool = target is String and target.begins_with("unit:")
	var troll_sees := owner == 2 or (hunter_sees_elf(owner) if main_unit else hunter_can_see(point))
	var elves_see := owner != 2 or elf_can_see(point)
	if periodic and not _periodic_damage_event.is_empty():
		var previous := _periodic_damage_event
		if tick - int(previous["tick"]) < _ticks(0.4) and elves_see == previous["elves"]:
			previous["amount"] += amount
			previous["point"] = point
			return
	_damage_event_id += 1
	var event := {"id": _damage_event_id, "tick": tick, "point": point, "target": target, "kind": kind,
		"amount": amount, "troll": troll_sees, "elves": elves_see, "periodic": periodic, "impact": impact}
	damage_events.append(event)
	if periodic:
		_periodic_damage_event = event


func _blink(unit: Unit, target: Vector2, reach: float) -> bool:
	var grid: AStarGrid2D = _grids[unit.size]
	var origin := unit.position
	var end := origin + (target - origin).limit_length(reach)
	var samples := maxi(1, ceili(end.distance_to(origin) * 4.0))
	for i: int in range(samples):
		var point := end.lerp(origin, float(i) / samples)
		var cell := Vector2i(floori(point.x), floori(point.y))
		if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
			continue
		var landing := unit.center(cell)
		if cell == unit.anchor or origin.distance_squared_to(landing) > reach * reach:
			continue
		if not _unit_obstruction(Rect2i(cell, Vector2i.ONE)).is_empty():
			continue
		_stop_unit(unit)
		unit.anchor = cell
		unit.position = landing
		unit.previous_position = landing
		return true
	return false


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
			hunter.set_march()
			_refresh_hunter_sight()
			hunter_attack.clear()
			_swing_order.clear()
			_hunter_scouting = false
		_:
			hunter.apply_effect(action, power, tick + _ticks(float(item["duration"])))
	hunter_inventory[slot] = ""
	_effect("item", hunter.position, 1.5, 2)
	return true


func craft_error(item: String, slot: int = -1) -> String:
	var definition: Dictionary = content["items"].get(item, {})
	if not definition.has("recipe"):
		return "Нет рецепта"
	if slot != -1 and (not inventory_slot_valid(slot) or (not hunter_inventory[slot].is_empty() and hunter_inventory[slot] not in definition["recipe"])):
		return "Выбери пустую ячейку или один из компонентов"
	if not shop_in_range(definition["shop"]):
		return "Подойди к лавке"
	var level := shop_unlock_level(item_tier(definition))
	if hero.level < level:
		return "Требуется уровень %d" % level
	if hunter_inventory.has(item):
		return "Артефакт уже в сумке"
	if gold[2] < int(definition["cost"]):
		return "Не хватает золота"
	for key: String in definition["recipe"]:
		if not hunter_inventory.has(key):
			return "Нужны компоненты"
	return ""


func _craft(hunter: Unit, item: String, slot: int = -1) -> bool:
	if not craft_error(item, slot).is_empty():
		return false
	var definition: Dictionary = content["items"][item]
	var recipe: Array = definition["recipe"]
	var first := hunter_inventory.find(recipe[0]) if slot == -1 else slot
	var old_cap := hunter_max_health()
	for key: String in recipe:
		hunter_inventory[hunter_inventory.find(key)] = ""
	hunter_inventory[first] = item
	gold[2] -= int(definition["cost"])
	hunter.health += maxf(0.0, hunter_max_health() - old_cap)
	_refresh_equipment(hunter)
	return true


func _research_wait_reason(order: Dictionary) -> String:
	if order["job"] != "research":
		return ""
	var owner: int = order["owner"]
	var key: String = order["key"]
	for job: Dictionary in upgrades.values():
		if job["job"] == "research" and job["owner"] == owner and job["key"] == key:
			return "Такое исследование уже идёт"
	# Repeat research prices follow the order in which the player booked them.
	for waiting: Array in building_orders.values():
		for earlier: Dictionary in waiting:
			if earlier["job"] != "research" or earlier["owner"] != owner or earlier["key"] != key:
				continue
			if earlier["research_order_id"] < order["research_order_id"]:
				return "Ожидает предыдущего ранга"
	return ""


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
			warband.clear_champion_order(player_id)
			_cancel_construction(player_id)
			gathering.erase(player_id)
			unit.effects.erase("hide")
			repair_orders[player_id] = anchor
			return true
		"elf_purchase":
			if building["kind"] != "elf_shop" or building["owner"] != player_id:
				return false
			var item: Dictionary = content["elf_supplies"].get(key, {})
			if item.is_empty() or unit.position.distance_to(hunter_building_point(anchor, "elf_shop")) > 3.25:
				return false
			var bag := elf_bag(player_id)
			var slot := bag.find("")
			if slot < 0:
				return false
			bag[slot] = key
			return true
	return false


func elf_bag(player: int) -> Array:
	if not elf_inventories.has(player):
		var bag: Array = []
		bag.resize(ELF_BAG_SLOTS)
		bag.fill("")
		elf_inventories[player] = bag
	return elf_inventories[player]


func elf_bag_has_space(player: int, projected: bool) -> bool:
	var free := elf_bag(player).count("")
	if projected:
		for queue: Array in building_orders.values():
			for order: Dictionary in queue:
				if order["owner"] == player and order["type"] == "elf_purchase":
					free -= 1
	return free > 0


func _use_elf_supply(player: int, slot: int) -> bool:
	var bag := elf_bag(player)
	if slot < 0 or slot >= bag.size() or bag[slot].is_empty():
		return false
	var unit: Unit = units[player]
	var item: Dictionary = content["elf_supplies"][bag[slot]]
	var power := float(item["power"])
	match str(item.get("effect", "")):
		"heal":
			unit.health = minf(float(unit.definition["health"]), unit.health + power)
		"mana":
			unit.mana = minf(max_mana(player), unit.mana + power)
		var effect:
			unit.apply_effect(effect, power, tick + _ticks(float(item["duration"])))
	bag[slot] = ""
	_effect("item", unit.position, 1.5, player)
	return true


func _repair_once(anchor: Vector2i, player_id: int, base_amount: float = 0.0, by_elf: bool = true) -> bool:
	var building: Dictionary = buildings.get(anchor, {})
	var cost := int(content["simulation"]["repair_gold"])
	if building.is_empty() or gold[player_id] < cost:
		return false
	var cap := building_max_health(building)
	if float(building["health"]) >= cap:
		return false
	var unit: Unit = units[player_id]
	var bonus := research_bonus(player_id, "repair")
	if by_elf:
		bonus += unit.effect("tools", tick)
	var amount := (base_amount if base_amount > 0.0 else float(content["simulation"]["repair_amount"])) * (1.0 + bonus)
	building["health"] = minf(cap, float(building["health"]) + amount)
	gold[player_id] -= cost
	if by_elf:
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
		if not unit.path.is_empty():
			continue
		var area := _building_area(anchor, building["kind"])
		if not _beside_construction(unit.position, area):
			if not _approach_construction(unit, area):
				repair_orders.erase(player_id)
		elif not _repair_once(anchor, player_id) and unit_orders.has(player_id):
			repair_orders.erase(player_id)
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



func elf_can_see(point: Vector2) -> bool:
	if not hunt_started() or (point.is_equal_approx(units[2].position) and _hunter_hidden_from_elves()):
		return false
	for id: int in units:
		var unit: Unit = units[id]
		if id != 2 and unit.health > 0.0 and unit.position.distance_to(point) <= float(content["simulation"]["elf_sight"]):
			return true
	for member: Dictionary in warband.fighters.values():
		var fighter: Unit = member["unit"]
		if member["owner"] != 2 and fighter.position.distance_squared_to(point) <= 81.0:
			return true
	for anchor: Vector2i in buildings:
		var building: Dictionary = buildings[anchor]
		var owner := int(building["owner"])
		if owner <= 0 or owner == 2:
			continue
		var definition: Dictionary = content["buildings"][building["kind"]]
		var reach := float(definition.get("sight", content["simulation"]["building_sight"]))
		if definition.has("damage"):
			reach = maxf(reach, tower_range(building))
		elif building["kind"] == "watch":
			reach = watch_sight(building)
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
			if distance <= watch_sight(buildings[anchor]):
				return false
	return true


func hunter_sees_elf(id: int) -> bool:
	var unit: Unit = units[id]
	var hunter: Unit = units[2]
	var sensing := hunter.effect("instinct", tick) >= unit.position.distance_to(hunter.position) and hunter.has_effect("instinct", tick)
	return hunter_can_see(unit.position) and (sensing or not unit.has_effect("hide", tick))


func _attack_visible(order: Dictionary, area: Rect2) -> bool:
	return hunter_sees_elf(int(order["target_player"])) if order.has("target_player") else hunter_can_see(area.get_center())


func _add_ping(player_id: int, point: Vector2) -> bool:
	alerts["ping:%d" % player_id] = {"point": point, "from": tick, "until": tick + _ticks(5), "kind": "ping", "owner": player_id}
	return true


func _attack_alert(key: Variant, point: Vector2, owner: int) -> void:
	alerts[key] = {"point": point, "until": tick + _ticks(4), "kind": "attack", "owner": owner}


func alert_visible(alert: Dictionary, viewer: int) -> bool:
	return (int(alert["owner"]) == 2) == (viewer == 2)


func _record_combat_audio(key: String, point: Vector2, gate_owner: int = 0) -> void:
	_combat_audio_id += 1
	combat_audio.append({"id": _combat_audio_id, "key": key, "point": point, "gate_owner": gate_owner, "until": tick + ticks_per_second})


func _effect(key: String, point: Vector2, radius: float, owner: int) -> void:
	_effect_id += 1
	ability_effects.append({
		"id": _effect_id, "owner": owner,
		"key": key, "point": point, "radius": radius, "from": tick,
		"until": tick + _ticks(0.65)
	})


func ability_set(player_id: int) -> String:
	if player_id == 2:
		return "troll"
	return "champion" if warband.champions.has(player_id) else "elf"


func abilities_for(player_id: int) -> Dictionary:
	if player_id == 2:
		return content["hero"]["abilities"]
	return content["champion_abilities"] if warband.champions.has(player_id) else content["elf_abilities"]


func ability_definition(player_id: int, key: String) -> Dictionary:
	return abilities_for(player_id).get(key, {})


func ability_rank(player_id: int, key: String) -> int:
	if player_id == 2:
		return int(hero.skills.get(key, 0))
	return 1 if warband.champions.has(player_id) else maxi(1, tech_level(player_id))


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
	if unit.has_effect("stun", tick):
		return "Тролль оглушён"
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
	var rank := ability_rank(player_id, key)
	var power := float(definition.get("power", 0)) * (1.0 + (rank - 1) * 0.25)
	var effect_seconds := float(definition.get("duration", 0))
	var duration := _ticks(effect_seconds * (1.0 + (rank - 1) * 0.10))
	var reach := float(definition.get("range", 0))
	var point := unit.position
	match key:
		"stun":
			var target: Variant = command.get("target_player")
			var hunter: Unit = units[2]
			var area := _attack_area({"target_player": 2})
			if target != 2 or not combat_target_visible(player_id, {"target_player": 2}):
				return false
			if _distance_to_area(unit.position, area) > reach * reach or not _can_strike_height(unit.position, area) or hunter.has_effect("unbroken", tick):
				return false
			hunter.apply_effect("stun", 1.0, tick + duration)
			_swing_order.clear()
			_swing_end = tick
			point = hunter.position
		"strike":
			var enemy: Dictionary = {}
			var target: Variant = command.get("target_player")
			var woodcutter: Variant = command.get("target_worker")
			var cell: Variant = command.get("cell")
			if target is int and target != 2 and units.has(target):
				enemy["target_player"] = target
			elif woodcutter is int and not crew_member(woodcutter).is_empty():
				enemy["target_worker"] = woodcutter
			elif cell is Vector2i and not building_at(cell).is_empty():
				enemy["cell"] = building_anchor(cell)
			else:
				return false
			var area := _attack_area(enemy)
			if not area.has_area() or not combat_target_visible(2, enemy) or _distance_to_area(unit.position, area) > reach * reach or not _can_strike_height(unit.position, area):
				return false
			point = area.get_center()
			unit.effects.erase("shadow")
			if not enemy.has("cell"):
				_record_combat_audio("troll_hit", unit.position)
			if enemy.has("target_player"):
				_hit_elf(target, power)
			elif enemy.has("target_worker"):
				_hit_crew_member(woodcutter, power)
			else:
				_hit_structure(enemy["cell"], power, false, unit.position)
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
		"teleport":
			var target: Variant = command.get("target")
			if not target is Vector2 or not target.is_finite():
				return false
			if not _blink(unit, target, reach + (rank - 1) * 2.0):
				return false
			warband.clear_champion_order(player_id)
			_cancel_construction(player_id)
			gathering.erase(player_id)
			repair_orders.erase(player_id)
			point = unit.position
		"shield", "gate_shield", "emergency":
			var target: Variant = command.get("target_player")
			var raw: Variant = command.get("cell")
			if key == "shield" and target is int and target != 2 and units.has(target):
				var ally: Unit = units[target]
				if ally.health <= 0.0:
					return false
				ally.apply_effect("shield", minf(0.85, power), tick + duration)
				point = ally.position
			else:
				if not raw is Vector2i:
					return false
				var anchor := building_anchor(raw)
				var building := building_at(anchor)
				if building.is_empty() or int(building["owner"]) <= 0 or int(building["owner"]) == 2:
					return false
				var area := Rect2(_building_area(anchor, building["kind"]))
				if key == "gate_shield" and (building["kind"] != "gate" or _distance_to_area(unit.position, area) > reach * reach or not _can_strike_height(unit.position, area)):
					return false
				point = area.get_center()
				if key in ["shield", "gate_shield"]:
					building["shield_until"] = tick + duration
					building["shield_power"] = minf(0.85, power)
				elif _distance_to_area(unit.position, area) <= reach * reach:
					building["health"] = minf(building_max_health(building), float(building["health"]) + power)
				else:
					return false
		"shadow":
			unit.set_march()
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
	for member: Dictionary in warband.fighters.values():
		if member["owner"] != 2:
			_explore_around(member["unit"].position, 9.0)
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

func _place_hunter_camp() -> Vector2i:
	for distance: int in range(7, 20):
		for shift: int in range(15):
			var x_offset := (shift + 1) / 2 * (1 if shift % 2 == 1 else -1)
			var cell := _outpost_cell + Vector2i(x_offset - 2, -distance - 3)
			var area := _building_area(cell, "hunter_camp")
			if not Rect2i(0, 0, size, size).encloses(area):
				continue
			var free := true
			for y: int in range(area.position.y, area.end.y):
				for x: int in range(area.position.x, area.end.x):
					var tile := Vector2i(x, y)
					if _occupied.has(tile) or terrain.region_at(Vector2(tile) + Vector2(0.5, 0.5)) >= 0:
						free = false
			if free:
				_add_building(cell, "hunter_camp", 2)
				return cell
	return Vector2i(-1, -1)


func army_count(owner: int, action: String, include_orders: bool = false) -> int:
	var count := warband.count(owner, "wolf" if action == "hire_wolf" else "infantry")
	if not include_orders:
		return count
	for job: Dictionary in upgrades.values():
		count += int(job["owner"] == owner and job["job"] == action)
	for cell: Vector2i in building_orders:
		if buildings[cell]["owner"] == owner:
			for order: Dictionary in building_orders[cell]:
				count += int(order["type"] == action)
	return count


func can_recruit_champion(player: int) -> bool:
	return player != 2 and units.has(player) and not _bots.has(player) and not disconnected.has(player) and not warband.champions.has(player) and units[player].health <= 0.0


func champion_reserved(player: int) -> bool:
	var key := str(player)
	for job: Dictionary in upgrades.values():
		if job["job"] == "hire_champion" and job["key"] == key:
			return true
	for orders: Array in building_orders.values():
		for order: Dictionary in orders:
			if order["type"] == "hire_champion" and order.get("key") == key:
				return true
	return false


func _spawn_champion(cell: Vector2i, player: int) -> bool:
	var definition: Dictionary = content["units"]["champion"]
	var unit := spawn_crew_unit(cell, float(definition["speed"]), float(definition["health"]))
	if unit == null:
		return false
	unit.definition = definition
	units[player] = unit
	unit.mana = max_mana(player)
	unit_orders.erase(player)
	gathering.erase(player)
	repair_orders.erase(player)
	warband.activate_champion(player, unit)
	send_to_rally(unit, cell)
	return true


func combat_target_visible(owner: int, order: Dictionary) -> bool:
	var area := _attack_area(order)
	if not area.has_area():
		return false
	var enemy: int
	if order.has("target_player"):
		enemy = int(order["target_player"])
	elif order.has("target_worker"):
		enemy = int(crew_member(order["target_worker"])["owner"])
	else:
		enemy = int(buildings[building_anchor(order["cell"])]["owner"])
	if enemy <= 0 or (enemy == 2) == (owner == 2):
		return false
	return _attack_visible(order, area) if owner == 2 else elf_can_see(area.get_center())


func resolve_unit_attack(owner: int, order: Dictionary, damage: float) -> void:
	if owner == 2 and not order.has("cell"):
		_record_combat_audio("hit", _attack_area(order).get_center())
	if order.has("target_player"):
		if owner == 2:
			_hit_elf(int(order["target_player"]), damage)
		else:
			_damage_hunter(damage, false)
	elif order.has("target_worker"):
		_hit_crew_member(int(order["target_worker"]), damage, owner)
	else:
		var cell := building_anchor(order["cell"])
		var building: Dictionary = buildings[cell]
		if owner == 2:
			var impact := damage * (0.50 if building["kind"] in ["gate", "wall"] else 1.0)
			_hit_structure(cell, impact, false, hunter_building_point(cell, building["kind"]), "hit")
		else:
			var armor := building_armor(building)
			var dealt := minf(float(building["health"]), damage * 100.0 / (100.0 + armor))
			building["health"] -= dealt
			_record_damage(cell, hunter_building_point(cell, building["kind"]), int(building["owner"]), dealt, building["kind"])
			if building["health"] <= 0.0:
				_remove_building(cell)
				_rebuild_routes()
