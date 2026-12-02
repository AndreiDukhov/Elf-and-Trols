extends RefCounted

const Unit := preload("res://simulation/unit_state.gd")
const NONE := Vector2i(-1, -1)

var crew: Dictionary = {}
var _next_id: int = -1


func spawn(state, cell: Vector2i, tier: String) -> bool:
	var rules: Dictionary = state.content["engineers"]["tiers"][tier]
	var unit: Unit = state.spawn_crew_unit(cell, float(rules["speed"]), float(rules["health"]))
	if unit == null:
		return false
	crew[_next_id] = {"unit": unit, "owner": state.buildings[cell]["owner"],
		"tier": int(tier), "target": NONE, "retry": 0, "working": false}
	_next_id -= 1
	state.send_to_rally(unit, cell)
	return true


func move(state, owner: int, id: int, point: Vector2) -> bool:
	var engineer: Dictionary = crew.get(id, {})
	if engineer.get("owner") != owner or not point.is_finite() or not Rect2(0, 0, state.size, state.size).has_point(point):
		return false
	if not state._move_to(engineer["unit"], point):
		return false
	engineer["target"] = NONE
	engineer["working"] = false
	return true


func order_repair(state, owner: int, id: int, cell: Vector2i) -> bool:
	var engineer: Dictionary = crew.get(id, {})
	if engineer.get("owner") != owner or not _damaged(state, cell):
		return false
	var anchor: Vector2i = state.building_anchor(cell)
	var kind: String = state.buildings[anchor]["kind"]
	if not state._approach_construction(engineer["unit"], state._building_area(anchor, kind)):
		return false
	engineer["target"] = anchor
	return true


func dismiss(owner: int, id: int) -> bool:
	if crew.get(id, {}).get("owner") != owner:
		return false
	crew.erase(id)
	return true


func _damaged(state, cell: Vector2i) -> bool:
	var building: Dictionary = state.building_at(cell)
	var owner := int(building.get("owner", 0))
	return owner > 0 and owner != 2 and float(building["health"]) < state.building_max_health(building)


func step(state) -> void:
	var period: int = state._ticks(float(state.content["simulation"]["repair_interval"]))
	for id: int in crew:
		var engineer: Dictionary = crew[id]
		var unit: Unit = engineer["unit"]
		state._travel(unit, unit.speed / state.ticks_per_second, false, true)
		engineer["working"] = false
		if not unit.path.is_empty():
			continue
		var target: Vector2i = engineer["target"]
		if not _damaged(state, target):
			engineer["target"] = NONE
			if state.tick >= int(engineer["retry"]):
				_seek_target(state, id, engineer)
				engineer["retry"] = state.tick + period
			continue
		var kind: String = state.buildings[target]["kind"]
		var area: Rect2i = state._building_area(target, kind)
		if not state._beside_construction(unit.position, area):
			if not state._approach_construction(unit, area):
				engineer["target"] = NONE
			continue
		engineer["working"] = true
		if state.tick % period != 0:
			continue
		var rules: Dictionary = state.content["engineers"]["tiers"][str(engineer["tier"])]
		state._repair_once(target, int(engineer["owner"]), float(rules["repair"]), false)


func _seek_target(state, id: int, engineer: Dictionary) -> void:
	var unit: Unit = engineer["unit"]
	var nearby: Array[Dictionary] = []
	var origin := Rect2i(unit.anchor - Vector2i(9, 9), Vector2i(19, 19))
	for cell: Vector2i in state.buildings:
		if not origin.has_point(cell) or not _damaged(state, cell):
			continue
		var kind: String = state.buildings[cell]["kind"]
		var center: Vector2 = state.hunter_building_point(cell, kind)
		var distance := unit.position.distance_squared_to(center)
		if distance <= 81.0:
			nearby.append({"cell": cell, "distance": distance})
	nearby.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["distance"] == b["distance"]:
			var left: Vector2i = a["cell"]
			var right: Vector2i = b["cell"]
			return left.x < right.x or (left.x == right.x and left.y < right.y)
		return a["distance"] < b["distance"])
	for candidate: Dictionary in nearby:
		if order_repair(state, int(engineer["owner"]), id, candidate["cell"]):
			return
