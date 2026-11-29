extends RefCounted

const Terrain := preload("res://simulation/terrain.gd")
var current: Dictionary = {}
var explored: Dictionary = {}
var revision: int = 0
var _heights: Dictionary = {}
var _origin := Vector2i(-1, -1)
var _regions: Array[int] = []


func update(terrain: Terrain, position: Vector2, size: int, radius: float) -> bool:
	var origin := Vector2i(position.floor())
	var regions := terrain.visible_regions(position)
	if origin == _origin and regions == _regions:
		return false
	_origin = origin
	_regions = regions
	current.clear()
	var reach := ceili(radius)
	var origin_ground := terrain.elevation(position)
	var bounds := Rect2i(origin - Vector2i.ONE * reach, Vector2i.ONE * (reach * 2 + 1)).intersection(Rect2i(0, 0, size, size))
	for y: int in range(bounds.position.y, bounds.end.y):
		for x: int in range(bounds.position.x, bounds.end.x):
			var cell := Vector2i(x, y)
			if origin.distance_squared_to(cell) > radius * radius:
				continue
			var region := terrain.region_at(Vector2(cell) + Vector2(0.5, 0.5))
			if region >= 0 and not regions.has(region):
				continue
			if _clear_ray(terrain, cell, origin_ground):
				current[cell] = true
				explored[cell] = true
	revision += 1
	return true


func _cached_height(terrain: Terrain, cell: Vector2i) -> float:
	if not _heights.has(cell):
		_heights[cell] = terrain.elevation(Vector2(cell) + Vector2(0.5, 0.5))
	return _heights[cell]


func _clear_ray(terrain: Terrain, target: Vector2i, from_ground: float) -> bool:
	var delta := target - _origin
	var steps := maxi(absi(delta.x), absi(delta.y))
	if steps <= 1:
		return true
	var to_ground := _cached_height(terrain, target)
	var increment := Vector2(delta) / steps
	for i: int in range(1, steps):
		var cell := _origin + Vector2i((increment * i).round())
		if not terrain.hill_cells.has(cell) and not terrain.ramp_cells.has(cell):
			continue
		var height := lerpf(from_ground + 1.6, to_ground + 0.85, float(i) / steps)
		if _cached_height(terrain, cell) > height:
			return false
	return true
