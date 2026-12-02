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
	fighters[_next_id] = {"unit": unit, "owner": owner, "kind": kind, "tier": int(key),
		"order": {}, "next_hit": 0, "scan_at": 0, "swing": -100, "facing": Vector2.ZERO}
	_next_id += 1
	state.send_to_rally(unit, cell)
	return true


func activate_champion(player: int, unit: Unit) -> void:
	champions[player] = {"unit": unit, "owner": player, "kind": "champion",
		"order": {}, "next_hit": 0, "scan_at": 0, "swing": -100, "facing": Vector2.ZERO}


func count(owner: int) -> int:
	var result := 0
	for member: Dictionary in fighters.values():
		result += int(member["owner"] == owner)
	return result


func group_order(state, owner: int, command: Dictionary) -> bool:
	var members: Variant = command.get("members")
	if not members is PackedInt32Array or members.is_empty() or members.size() > GROUP_LIMIT:
		return false
	var intent := str(command.get("intent", ""))
	var destination: Variant = command.get("target")
	if intent == "move" and (not destination is Vector2 or not destination.is_finite() or not Rect2(0, 0, state.size, state.size).has_point(destination)):
		return false
	var attack := target_from(command)
	var cell: Variant = command.get("cell")
	var visited := {}
	var did_order := false
	var moved := 0
	var grid: AStarGrid2D
	if intent == "move" and owner == 2:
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
		if member.get("owner") != owner:
			continue
		match intent:
			"dismiss":
				if is_fighter and owner != 2:
					fighters.erase(id)
					did_order = true
				elif not is_fighter:
					did_order = state.engineers.dismiss(owner, id) or did_order
			"move":
				var offset := Vector2.ZERO
				if moved > 0:
					var angle := TAU * float(moved - 1) / maxf(1.0, members.size() - 1)
					offset = Vector2(cos(angle), sin(angle)) * (1.05 if members.size() < 6 else 1.8)
				var point: Vector2 = (destination + offset).clamp(Vector2(0.5, 0.5), Vector2.ONE * (state.size - 0.5))
				if is_fighter:
					var unit: Unit = member["unit"]
					var accepted: bool = state._route_move(unit, point, grid, true) if grid != null else state._move_to(unit, point)
					if not accepted and point != destination:
						accepted = state._move_to(unit, destination)
					if accepted:
						member["order"] = {}
						did_order = true
				elif state.engineers.move(state, owner, id, point) or (point != destination and state.engineers.move(state, owner, id, destination)):
					did_order = true
				moved += 1
			"attack":
				if is_fighter and _order_attack(state, member, attack):
					did_order = true
				elif not is_fighter and cell is Vector2i and state.engineers.order_repair(state, owner, id, cell):
					did_order = true
	return did_order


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
	var wolves_present := false
	for member: Dictionary in fighters.values():
		var unit: Unit = member["unit"]
		state._travel(unit, unit.speed / state.ticks_per_second, false, true)
		if member["kind"] == "wolf":
			wolves_present = true
			if state.inside_outpost(unit.position):
				var heal := float(state.hunter_outpost["healing_per_second"]) / float(state.ticks_per_second)
				unit.health = minf(float(unit.definition["health"]), unit.health + heal)
		else:
			_heal_near_hall(state, unit, "infantry_hp_per_second")
	for member: Dictionary in champions.values():
		var unit: Unit = member["unit"]
		_heal_near_hall(state, unit, "champion_hp_per_second")
	if not state.hunt_started():
		return
	if wolves_present:
		state._refresh_hunter_sight()
	for id: int in fighters.keys():
		if fighters.has(id):
			_step_attack(state, fighters[id])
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
	if order.is_empty():
		if not unit.path.is_empty() or state.tick < int(member["scan_at"]):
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
			return
		order["automatic"] = true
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
		member["next_hit"] = state.tick + state._ticks(float(unit.definition["interval"]))
		member["swing"] = state.tick
		member["facing"] = area.get_center() - unit.position
		state.resolve_unit_attack(owner, order, float(unit.definition["damage"]))


func _left_auto_range(state, unit: Unit, area: Rect2, order: Dictionary) -> bool:
	return order.get("automatic", false) and (state._distance_to_area(unit.position, area) > 36.0 or not state._can_strike_height(unit.position, area))


func _nearby_enemy(state, owner: int, point: Vector2) -> Dictionary:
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
	return _closest_enemy(state, owner, point, orders)


func _closest_enemy(state, owner: int, point: Vector2, orders: Array[Dictionary]) -> Dictionary:
	var nearest := 25.0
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
