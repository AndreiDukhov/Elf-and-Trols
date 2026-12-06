extends RefCounted

const Unit := preload("res://simulation/unit_state.gd")
const GROUP_LIMIT := 12
var fighters: Dictionary = {}
var champions: Dictionary = {}
var _next_id := 1000000


func spawn(state, cell: Vector2i, owner: int, kind: String, key: String = "") -> bool:
	var rules: Dictionary = state.content["military"]["wolves" if kind == "wolf" else "infantry"]
	if kind == "infantry":
		rules = rules["tiers"][key]
	var unit: Unit = state.spawn_crew_unit(cell, float(rules["speed"]), float(rules["health"]))
	if unit == null:
		return false
	unit.definition = rules
	_register_fighter(unit, owner, kind, int(key))
	state.send_to_rally(unit, cell)
	return true


func _register_fighter(unit: Unit, owner: int, kind: String, tier: int) -> Dictionary:
	var member := {"unit": unit, "owner": owner, "kind": kind, "tier": tier,
		"order": {}, "waypoints": [], "next_hit": 0, "scan_at": 0, "swing": -100, "facing": Vector2.ZERO}
	fighters[_next_id] = member
	_next_id += 1
	return member


func spawn_raid(state, cell: Vector2i, camp: Dictionary) -> bool:
	var level := int(camp["level"])
	var rules: Dictionary = state.content["military"]["goblins"]
	var definition: Dictionary = rules["tiers"][str(level)]
	var unit: Unit = state.spawn_crew_unit(cell, float(definition["speed"]), float(definition["health"]))
	if unit == null:
		return false
	unit.definition = definition
	var member := _register_fighter(unit, 2, "goblin_wave", level)
	_send_raid(state, member, camp["rally"])
	return true


func retarget_raids(state, point: Vector2) -> void:
	for member: Dictionary in fighters.values():
		if member["kind"] == "goblin_wave":
			_send_raid(state, member, point)


func _send_raid(state, member: Dictionary, point: Vector2) -> void:
	member["raid_point"] = point
	member["order"] = {}
	member["route_retry"] = state.tick + state._ticks(1.0)
	_route_raid(state, member)


func _route_raid(state, member: Dictionary) -> void:
	var unit: Unit = member["unit"]
	var point: Vector2 = member["raid_point"]
	var region: int = state.terrain.region_at(point)
	var site: Dictionary = state.terrain.sites[region >> 1]
	var gate: Vector2i = site["gate"]
	var defence: Dictionary = state.building_at(gate)
	if defence.get("kind") == "gate" and not defence["open"] and state.terrain.region_at(unit.position) != region:
		var area: Rect2 = Rect2(state._building_area(gate, "gate"))
		# Approach through the ramp so the squad can see the gate it is meant to siege.
		var entrance := area.get_center() + Vector2(site["direction"]) * 1.5
		if state._route_move(unit, entrance, state._grids[unit.size], false):
			return
		if state._approach_target(unit, area, float(unit.definition["reach"])):
			return
	state._route_move(unit, point, state._grids[unit.size], true)


func _step_raid(state, member: Dictionary) -> void:
	if not member["order"].is_empty() or state.tick < int(member["route_retry"]):
		return
	var unit: Unit = member["unit"]
	var point: Vector2 = member["raid_point"]
	if unit.path.is_empty() and unit.position.distance_squared_to(point) > 1.0:
		member["route_retry"] = state.tick + state._ticks(1.1)
		_route_raid(state, member)


func activate_champion(player: int, unit: Unit) -> void:
	champions[player] = {"unit": unit, "owner": player, "kind": "champion",
		"order": {}, "next_hit": 0, "scan_at": 0, "swing": -100, "facing": Vector2.ZERO}


func count(owner: int, kind: String = "") -> int:
	var result := 0
	for member: Dictionary in fighters.values():
		result += int(member["owner"] == owner and (kind.is_empty() or member["kind"] == kind))
	return result


func group_order(state, owner: int, command: Dictionary) -> bool:
	var members: Variant = command.get("members")
	if not members is PackedInt32Array or members.is_empty() or members.size() > GROUP_LIMIT:
		return false
	var intent := str(command.get("intent", ""))
	var destination: Variant = command.get("target")
	var ground_order := intent in ["move", "attack_move"]
	if ground_order and (not destination is Vector2 or not destination.is_finite() or not Rect2(0, 0, state.size, state.size).has_point(destination)):
		return false
	var attack := target_from(command)
	var cell: Variant = command.get("cell")
	var visited := {}
	var did_order := false
	var moved := 0
	var grid: AStarGrid2D
	if ground_order and owner == 2:
		grid = state._make_grid(1, true)
	for id: int in members:
		if visited.has(id):
			continue
		visited[id] = true
		if intent == "dismiss" and owner != 2 and state.forestry.dismiss(owner, id):
			did_order = true
			continue
		var member: Dictionary = fighters.get(id, {})
		var is_fighter := not member.is_empty()
		if not is_fighter:
			member = state.engineers.crew.get(id, {})
		if member.get("owner") != owner or member.get("kind") == "goblin_wave":
			continue
		match intent:
			"dismiss":
				if is_fighter and owner != 2:
					fighters.erase(id)
					did_order = true
				elif not is_fighter:
					did_order = state.engineers.dismiss(owner, id) or did_order
			"stop":
				if is_fighter:
					var unit: Unit = member["unit"]
					unit.set_march()
					unit.destination = Vector2i(-1, -1)
					unit.path.resize(0 if unit.position == unit.center(unit.anchor) else mini(1, unit.path.size()))
					member["order"] = {}
					member["waypoints"].clear()
					did_order = true
			"move", "attack_move":
				if intent == "attack_move" and not is_fighter:
					continue
				var offset := Vector2.ZERO
				if moved > 0:
					var angle := TAU * float(moved - 1) / maxf(1.0, members.size() - 1)
					offset = Vector2(cos(angle), sin(angle)) * (1.05 if members.size() < 6 else 1.8)
				var point: Vector2 = (destination + offset).clamp(Vector2(0.5, 0.5), Vector2.ONE * (state.size - 0.5))
				if is_fighter:
					var queued: bool = command.get("queued") == true
					var path: Array = member["waypoints"]
					var unit: Unit = member["unit"]
					if queued and (unit.march_target.is_finite() or not unit.path.is_empty() or not member["order"].is_empty() or not path.is_empty()):
						if path.size() < state.ORDER_LIMIT:
							path.append({"target": point, "march": intent == "attack_move"})
							did_order = true
					elif _move_fighter(state, member, point, grid, intent == "attack_move") or (point != destination and _move_fighter(state, member, destination, grid, intent == "attack_move")):
						path.clear()
						did_order = true
				elif state.engineers.move(state, owner, id, point) or (point != destination and state.engineers.move(state, owner, id, destination)):
					did_order = true
				moved += 1
			"attack":
				if is_fighter and _order_attack(state, member, attack):
					member["unit"].set_march()
					member["waypoints"].clear()
					did_order = true
				elif not is_fighter and cell is Vector2i and state.engineers.order_repair(state, owner, id, cell):
					did_order = true
	return did_order


func _move_fighter(state, member: Dictionary, destination: Vector2, grid: AStarGrid2D, march: bool) -> bool:
	var unit: Unit = member["unit"]
	var accepted: bool = state._route_move(unit, destination, grid, true) if grid != null else state._move_to(unit, destination)
	if accepted:
		unit.set_march(destination if march else Vector2.INF)
		member["order"] = {}
	return accepted


func _step_waypoints(state, member: Dictionary) -> void:
	var unit: Unit = member["unit"]
	var waypoints: Array = member["waypoints"]
	var order: Dictionary = member["order"]
	if unit.march_target.is_finite() or waypoints.is_empty() or not unit.path.is_empty() or (not order.is_empty() and not order.get("automatic", false)):
		return
	var grid: AStarGrid2D = state._make_grid(unit.size, true) if member["owner"] == 2 else null
	while not waypoints.is_empty():
		var job: Dictionary = waypoints.pop_front()
		if _move_fighter(state, member, job["target"], grid, job["march"]):
			return


func order_champion(state, player: int, command: Dictionary) -> bool:
	if not champions.has(player):
		return false
	return _order_attack(state, champions[player], target_from(command))


func clear_champion_order(player: int) -> void:
	if champions.has(player):
		champions[player]["order"] = {}


func target_from(command: Dictionary) -> Dictionary:
	for key: String in ["cell", "target_player", "target_worker"]:
		var value: Variant = command.get(key)
		if key == "cell" and value is Vector2i:
			return {"cell": value}
		if key != "cell" and value is int:
			return {key: value}
	return {}


func _order_attack(state, member: Dictionary, order: Dictionary) -> bool:
	if not state.combat_target_visible(int(member["owner"]), order):
		return false
	var unit: Unit = member["unit"]
	var area: Rect2 = state._attack_area(order)
	if not state._approach_target(unit, area, float(unit.definition["reach"])):
		return false
	member["order"] = order
	return true


func step(state) -> void:
	var scouts_present := false
	for member: Dictionary in fighters.values():
		var unit: Unit = member["unit"]
		var wolf: bool = member["kind"] == "wolf"
		if member["kind"] != "goblin_wave":
			_step_waypoints(state, member)
		state._travel(unit, unit.speed / state.ticks_per_second, false, true)
		scouts_present = scouts_present or int(member["owner"]) == 2
		if wolf:
			if state.inside_outpost(unit.position):
				var heal := float(state.hunter_outpost["healing_per_second"]) / float(state.ticks_per_second)
				unit.health = minf(float(unit.definition["health"]), unit.health + heal)
		elif member["kind"] == "infantry":
			_heal_near_hall(state, unit, "infantry_hp_per_second")
	for member: Dictionary in champions.values():
		var unit: Unit = member["unit"]
		_heal_near_hall(state, unit, "champion_hp_per_second")
	if not state.hunt_started():
		return
	if scouts_present:
		state._refresh_hunter_sight()
	for id: int in fighters.keys():
		if not fighters.has(id):
			continue
		var member: Dictionary = fighters[id]
		_step_attack(state, member)
		if member["kind"] == "goblin_wave":
			_step_raid(state, member)
	for player: int in champions:
		var member: Dictionary = champions[player]
		if member["unit"].health > 0.0:
			_step_attack(state, member)


func _heal_near_hall(state, unit: Unit, rate: String) -> void:
	var maximum := float(unit.definition["health"])
	if unit.health > 0.0 and unit.health < maximum and state.near_elf_hall(unit.position):
		var heal := float(state.content["military"]["recovery"][rate]) / float(state.ticks_per_second)
		unit.health = minf(maximum, unit.health + heal)


func _step_attack(state, member: Dictionary) -> void:
	var unit: Unit = member["unit"]
	var order: Dictionary = member["order"]
	var owner := int(member["owner"])
	var marching := unit.march_target.is_finite()
	if order.is_empty():
		if marching and unit.march_interrupted:
			var grid: AStarGrid2D = state._make_grid(unit.size, true) if owner == 2 else null
			if not _move_fighter(state, member, unit.march_target, grid, true):
				unit.set_march()
		if not marching and not unit.path.is_empty():
			if member["kind"] == "wolf" and state.tick >= int(member["next_hit"]) and state.tick >= int(member["scan_at"]):
				member["scan_at"] = state.tick + state._ticks(0.18)
				var reach := float(unit.definition["reach"])
				var passing := _nearby_enemy(state, owner, unit.position, reach)
				if passing.is_empty():
					passing = _closest_enemy(state, owner, unit.position, state.nearby_elf_structures(unit.position, reach), reach)
				if not passing.is_empty():
					_strike(state, member, passing, state._attack_area(passing))
			return
		if state.tick < int(member["scan_at"]):
			return
		member["scan_at"] = state.tick + state._ticks(0.45)
		order = _nearby_enemy(state, owner, unit.position)
		if (order.is_empty() or not _order_attack(state, member, order)) and owner == 2:
			var structures: Array[Dictionary] = state.nearby_elf_structures(unit.position, 5.0)
			order = _closest_enemy(state, owner, unit.position, structures)
			if not order.is_empty():
				_order_attack(state, member, order)
		order = member["order"]
		if order.is_empty():
			if marching and unit.path.is_empty():
				unit.set_march()
			return
		order["automatic"] = true
		unit.march_interrupted = marching
	var area: Rect2 = state._attack_area(order)
	if not state.combat_target_visible(owner, order) or _left_auto_range(state, unit, area, order):
		member["order"] = {}
		unit.destination = Vector2i(-1, -1)
		unit.path.resize(0 if unit.position == unit.center(unit.anchor) else mini(1, unit.path.size()))
		return
	var reach := float(unit.definition["reach"])
	if state._distance_to_area(unit.position, area) > reach * reach or not state._can_strike_height(unit.position, area):
		if unit.path.is_empty() and not state._approach_target(unit, area, reach):
			member["order"] = {}
		return
	if unit.position != unit.center(unit.anchor):
		unit.path.resize(mini(1, unit.path.size()))
		return
	state._stop_unit(unit)
	if state.tick >= int(member["next_hit"]):
		_strike(state, member, order, area)


func _strike(state, member: Dictionary, order: Dictionary, area: Rect2) -> void:
	var unit: Unit = member["unit"]
	member["next_hit"] = state.tick + state._ticks(float(unit.definition["interval"]))
	member["swing"] = state.tick
	member["facing"] = area.get_center() - unit.position
	state.resolve_unit_attack(int(member["owner"]), order, float(unit.definition["damage"]))


func _left_auto_range(state, unit: Unit, area: Rect2, order: Dictionary) -> bool:
	return order.get("automatic", false) and (state._distance_to_area(unit.position, area) > 36.0 or not state._can_strike_height(unit.position, area))


func _nearby_enemy(state, owner: int, point: Vector2, reach: float = 5.0) -> Dictionary:
	var orders: Array[Dictionary] = []
	if owner == 2:
		for player: int in state.units:
			if player != 2:
				orders.append({"target_player": player})
		for crew: Dictionary in [state.forestry.workers, state.engineers.crew]:
			for id: int in crew:
				orders.append({"target_worker": id})
	else:
		orders.append({"target_player": 2})
		orders.append({"cell": state.hunter_camp})
	for id: int in fighters:
		if (int(fighters[id]["owner"]) == 2) != (owner == 2):
			orders.append({"target_worker": id})
	return _closest_enemy(state, owner, point, orders, reach)


func _closest_enemy(state, owner: int, point: Vector2, orders: Array[Dictionary], reach: float = 5.0) -> Dictionary:
	var nearest := reach * reach
	var best := {}
	for order: Dictionary in orders:
		var area: Rect2 = state._attack_area(order)
		if not area.has_area():
			continue
		var distance: float = state._distance_to_area(point, area)
		if distance < nearest and state._can_strike_height(point, area) and state.combat_target_visible(owner, order):
			nearest = distance
			best = order
	return best
