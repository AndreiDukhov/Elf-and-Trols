extends RefCounted

var sites: Array[Dictionary] = []
var cliffs: Dictionary = {}
var height: float
var gate_width: int
var tree_cells: Array[Vector2i] = []
var ramp_reveal: float
var hill_reveal: float


func _init(definition: Dictionary, layout: Array, entrance_width: int, seed_value: int) -> void:
	height = float(definition["hill_height"])
	gate_width = entrance_width
	ramp_reveal = float(definition["ramp_reveal_fraction"])
	hill_reveal = float(definition["hill_reveal_fraction"])
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var jitter := int(definition["jitter"])
	for dimensions: Array in layout:
		var origin := Vector2i(int(dimensions[0]), int(dimensions[1]))
		var footprint := Vector2i(int(dimensions[2]), int(dimensions[3]))
		origin += Vector2i(random.randi_range(0, jitter), random.randi_range(0, jitter))
		var hill := Rect2i(origin, footprint)
		var gate := Vector2i(hill.end.x - 1, origin.y + random.randi_range(2, footprint.y - gate_width - 2))
		var ramp_area := Rect2i(gate - Vector2i(2, 0), Vector2i(6, gate_width))
		sites.append({
			"area": hill, "gate": gate, "camp": origin + Vector2i(2, 2),
			"ramp": ramp_area, "edge_seed": random.randf_range(0.0, TAU)
		})
		_plant_trees(hill)
		for z: int in range(origin.y, hill.end.y):
			for x: int in range(origin.x, hill.end.x):
				var cell := Vector2i(x, z)
				var rim := x == origin.x or x == hill.end.x - 1 or z == origin.y or z == hill.end.y - 1
				var ramp := x == gate.x and z >= gate.y and z < gate.y + gate_width
				if rim and not ramp:
					cliffs[cell] = true


func _plant_trees(hill: Rect2i) -> void:
	var half_width := hill.size.x >> 1
	var south := hill.size.y - 2
	var offsets: Array[Vector2i] = [
		Vector2i(2, 1), Vector2i(half_width, 1), Vector2i(hill.size.x - 5, 1),
		Vector2i(1, 4), Vector2i(1, 8), Vector2i(1, hill.size.y - 5),
		Vector2i(3, south), Vector2i(half_width, south), Vector2i(hill.size.x - 5, south)
	]
	for offset: Vector2i in offsets:
		tree_cells.append(hill.position + offset)


func elevation(point: Vector2) -> float:
	for site: Dictionary in sites:
		var hill: Rect2i = site["area"]
		var ramp: Rect2i = site["ramp"]
		var hill_position := Vector2(hill.position)
		var hill_end := Vector2(hill.end)
		var in_hill := point.x >= hill_position.x and point.x < hill_end.x and point.y >= hill_position.y and point.y < hill_end.y
		var shoulder := maxf(float(ramp.position.y) - point.y, point.y - float(ramp.end.y))
		var on_ramp := shoulder < 0.65 and point.x >= ramp.position.x and point.x <= ramp.end.x
		if not in_hill and not on_ramp:
			continue
		var hill_height := 0.0
		if in_hill:
			var margins := (point - hill_position).min(hill_end - point)
			var edge := clampf(minf(margins.x, margins.y), 0.0, 1.0)
			var shale := sin(point.x * 3.17 + point.y * 1.7 + float(site["edge_seed"]))
			var corner := 1.0 - smoothstep(0.0, 1.2, maxf(margins.x, margins.y))
			var contour := edge + edge * (1.0 - edge) * (shale * 0.62 - corner * 1.4)
			hill_height = clampf(contour, 0.0, 1.0) * height
		if on_ramp:
			var ramp_height := height * clampf((float(ramp.end.x) - point.x) / float(ramp.size.x), 0.0, 1.0)
			return lerpf(hill_height, ramp_height, 1.0 - smoothstep(0.0, 0.65, maxf(0.0, shoulder)))
		return hill_height
	return 0.0


func region_at(point: Vector2) -> int:
	for index: int in range(sites.size()):
		var site: Dictionary = sites[index]
		if Rect2(site["ramp"]).has_point(point):
			return index * 2
		if Rect2(site["area"]).has_point(point):
			return index * 2 + 1
	return -1


func visible_regions(hunter: Vector2) -> Array[int]:
	var regions: Array[int] = []
	var current := region_at(hunter)
	if current < 0:
		return regions
	var ramp := current - current % 2
	var ratio := elevation(hunter) / height
	if current % 2 == 1 or ratio >= ramp_reveal:
		regions.append(ramp)
	if current % 2 == 1 or ratio >= hill_reveal:
		regions.append(ramp + 1)
	return regions


func visible_to_hunter(point: Vector2, hunter: Vector2) -> bool:
	var target := region_at(point)
	return target < 0 or visible_regions(hunter).has(target)
