extends RefCounted

const Terrain := preload("res://simulation/terrain.gd")
const HUNTER := 0

var current: Dictionary = {}
var explored: Dictionary = {}
var revision: int = 0
var _heights: Dictionary = {}
var _sources: Dictionary = {}


func update(terrain: Terrain, position: Vector2, size: int, radius: float, allies: Dictionary = {}) -> bool:
	var changed := _update_source(HUNTER, terrain, position, size, radius)
	for id: int in allies:
		var source: Dictionary = allies[id]
		changed = _update_source(id, terrain, source["position"], size, source["radius"]) or changed
	for id: int in _sources.keys():
		if id != HUNTER and not allies.has(id):
			_sources.erase(id)
			changed = true
	if not changed:
		return false
	current.clear()
	for source: Dictionary in _sources.values():
		current.merge(source["cells"])
	explored.merge(current)
	revision += 1
	return true


func sees(point: Vector2) -> bool:
	var cell := Vector2i(point.floor())
	if not current.has(cell):
		return false
	for source: Dictionary in _sources.values():
		var position: Vector2 = source["position"]
		var radius: float = source["radius"]
		if position.distance_squared_to(point) <= radius * radius and source["cells"].has(cell):
			return true
	return false


func _update_source(id: int, terrain: Terrain, position: Vector2, size: int, radius: float) -> bool:
	var source: Dictionary = _sources.get(id, {})
	if position == source.get("position") and radius == source.get("radius"):
		return false
	var origin := Vector2i(position.floor())
	var regions := terrain.visible_regions(position)
	if origin == source.get("origin") and regions == source.get("regions") and radius == source.get("radius"):
		source["position"] = position
		return false
	var visible: Dictionary = {}
	var reach := ceili(radius)
	var origin_ground := _cached_height(terrain, origin)
	var bounds := Rect2i(origin - Vector2i.ONE * reach, Vector2i.ONE * (reach * 2 + 1)).intersection(Rect2i(0, 0, size, size))
	for y: int in range(bounds.position.y, bounds.end.y):
		for x: int in range(bounds.position.x, bounds.end.x):
			var cell := Vector2i(x, y)
			if origin.distance_squared_to(cell) > radius * radius:
				continue
			var region := int(terrain.ramp_cells.get(cell, -1)) * 2
			if region < 0:
				var hill := int(terrain.hill_cells.get(cell, -1))
				region = hill * 2 + 1
			if region >= 0 and not regions.has(region):
				continue
			if _clear_ray(terrain, origin, cell, origin_ground):
				visible[cell] = true
	_sources[id] = {"position": position, "origin": origin, "regions": regions, "radius": radius, "cells": visible}
	return true


func _cached_height(terrain: Terrain, cell: Vector2i) -> float:
	if not _heights.has(cell):
		_heights[cell] = terrain.elevation(Vector2(cell) + Vector2(0.5, 0.5))
	return _heights[cell]


func _clear_ray(terrain: Terrain, origin: Vector2i, target: Vector2i, from_ground: float) -> bool:
	var delta := target - origin
	var steps := maxi(absi(delta.x), absi(delta.y))
	if steps <= 1:
		return true
	var to_ground := _cached_height(terrain, target)
	var increment := Vector2(delta) / steps
	for i: int in range(1, steps):
		var cell := origin + Vector2i((increment * i).round())
		if not terrain.hill_cells.has(cell) and not terrain.ramp_cells.has(cell):
			continue
		var height := lerpf(from_ground + 1.6, to_ground + 0.85, float(i) / steps)
		if _cached_height(terrain, cell) > height:
			return false
	return true
