extends RefCounted

const Unit := preload("res://simulation/unit_state.gd")
const NONE := Vector2i(-1, -1)

var workers: Dictionary = {}
var stumps: Dictionary = {}
var _claims: Dictionary = {}
var _next_id: int = 1


func capacity(state) -> int:
	return int(state.content["forestry"]["slots"])


func staff(mill: Vector2i) -> int:
	var count := 0
	for worker: Dictionary in workers.values():
		count += int(worker["mill"] == mill)
	return count


func remove_mill(mill: Vector2i) -> void:
	for id: int in workers.keys():
		if workers[id]["mill"] == mill:
			remove_worker(id)


func dismiss(owner: int, id: int) -> bool:
	if workers.get(id, {}).get("owner") != owner:
		return false
	remove_worker(id)
	return true


func remove_worker(id: int) -> void:
	_release_tree(workers[id])
	workers.erase(id)


func _release_tree(worker: Dictionary) -> void:
	_claims.erase(worker["tree"])
	worker["tree"] = NONE
	worker["progress"] = 0


func take_wood(state, cell: Vector2i, limit: int) -> int:
	var tree: Dictionary = state.buildings[cell]
	var amount := mini(int(tree["wood"]), limit)
	tree["wood"] -= amount
	if tree["wood"] == 0:
		state._remove_building(cell)
		var rules: Dictionary = state.content["buildings"]["tree"]
		stumps[cell] = state.tick + state._ticks(float(rules["regrow_seconds"]))
		state._forest_changed = true
	return amount


func step(state) -> void:
	for id: int in workers:
		_step_worker(state, id, workers[id])
	for cell: Vector2i in stumps.keys():
		if state.tick < int(stumps[cell]) or not state.building_at(cell).is_empty():
			continue
		var area := Rect2i(cell, Vector2i.ONE)
		if not state._unit_obstruction(area).is_empty():
			continue
		var reserved := false
		for project: Dictionary in state.construction.values():
			var footprint: Rect2i = project["area"]
			if footprint.has_point(cell):
				reserved = true
				break
		if not reserved:
			state._add_building(cell, "tree", 0)
			stumps.erase(cell)
			state._forest_changed = true


func spawn(state, cell: Vector2i, rank: String) -> bool:
	var rules: Dictionary = state.content["forestry"]
	var tier: Dictionary = rules["tiers"][rank]
	var unit: Unit = state.spawn_crew_unit(cell, float(rules["worker_speed"]), float(rules["worker_health"]))
	if unit == null:
		return false
	unit.is_woodcutter = true
	workers[_next_id] = {"unit": unit, "mill": cell, "owner": state.buildings[cell]["owner"],
		"tier": int(rank), "capacity": int(tier["load"]), "chop_rate": int(tier["chop_per_second"]),
		"tree": NONE, "load": 0, "progress": 0, "retry": 0, "scan": 0, "returning": false}
	_next_id += 1
	state.send_to_rally(unit, cell)
	return true


func _step_worker(state, id: int, worker: Dictionary) -> void:
	var unit: Unit = worker["unit"]
	state._travel(unit, unit.speed / state.ticks_per_second, false, true)
	if not unit.path.is_empty():
		return
	var mill: Vector2i = worker["mill"]
	var home: Rect2i = state._building_area(mill, "mill")
	var rules: Dictionary = state.content["forestry"]
	var tree: Vector2i = worker["tree"]
	if worker["returning"]:
		if state._beside_construction(unit.position, home):
			state.record_income(mill, int(worker["owner"]), "wood", int(worker["load"]))
			worker["unloaded_tick"] = state.tick
			worker["unloaded_from"] = unit.position
			worker["load"] = 0
			worker["returning"] = false
		elif state.tick >= int(worker["retry"]):
			state._approach_construction(unit, home)
			worker["retry"] = state.tick + state.ticks_per_second
		return
	if tree != NONE and state.buildings.get(tree, {}).get("kind") != "tree":
		_release_tree(worker)
		tree = NONE
	if tree == NONE:
		if state.tick >= int(worker["retry"]):
			if _find_tree(state, id, worker, Rect2(home).get_center(), float(rules["work_radius"])):
				worker["retry"] = state.tick + state.ticks_per_second
			elif int(worker["load"]) > 0:
				worker["returning"] = true
			else:
				worker["retry"] = state.tick + state.ticks_per_second
		return
	var target := Rect2i(tree, Vector2i.ONE)
	if not state._beside_construction(unit.position, target):
		if not state._approach_construction(unit, target):
			_release_tree(worker)
		return
	if unit.position != unit.previous_position:
		return
	worker["progress"] += int(worker["chop_rate"])
	var amount := mini(int(worker["progress"]) / int(state.ticks_per_second), int(worker["capacity"]) - int(worker["load"]))
	if amount <= 0:
		return
	worker["progress"] %= int(state.ticks_per_second)
	worker["load"] += take_wood(state, tree, amount)
	if worker["load"] >= worker["capacity"] or not state.buildings.has(tree):
		_release_tree(worker)
		worker["returning"] = worker["load"] >= worker["capacity"]
		worker["retry"] = state.tick


func _find_tree(state, id: int, worker: Dictionary, center: Vector2, radius: float) -> bool:
	var unit: Unit = worker["unit"]
	var candidates: Array[Vector2i] = []
	for cell: Vector2i in state.terrain.tree_cells:
		if _claims.has(cell) or state.buildings.get(cell, {}).get("kind") != "tree":
			continue
		if center.distance_squared_to(Vector2(cell) + Vector2(0.5, 0.5)) <= radius * radius:
			candidates.append(cell)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var left := unit.position.distance_squared_to(Vector2(a))
		var right := unit.position.distance_squared_to(Vector2(b))
		return a.x < b.x or (a.x == b.x and a.y < b.y) if left == right else left < right)
	if candidates.is_empty():
		return false
	var first := int(worker["scan"]) % candidates.size()
	var attempts := mini(6, candidates.size())
	for offset: int in range(attempts):
		var cell := candidates[(first + offset) % candidates.size()]
		if state._approach_construction(unit, Rect2i(cell, Vector2i.ONE)):
			_claims[cell] = id
			worker["tree"] = cell
			worker["scan"] = 0
			return true
	worker["scan"] = (first + attempts) % candidates.size()
	return false
