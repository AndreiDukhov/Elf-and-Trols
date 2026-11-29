extends RefCounted

var sites: Array[Dictionary] = []
var cliffs: Dictionary = {}
var hill_cells: Dictionary = {}
var ramp_cells: Dictionary = {}
var _site_chunks: Dictionary = {}
var _contour_offset: float
const CHUNK: int = 8
var gate_mouths: Dictionary = {}
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]
var height: float
var gate_width: int
var tree_cells: Array[Vector2i] = []
var ramp_reveal: float
var hill_reveal: float


func _init(definition: Dictionary, layout: Array, entrance_width: int, seed_value: int, size: int = 0) -> void:
	height = float(definition["hill_height"])
	gate_width = entrance_width
	ramp_reveal = float(definition["ramp_reveal_fraction"])
	hill_reveal = float(definition["hill_reveal_fraction"])
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	_contour_offset = float(posmod(seed_value, 96503)) * 0.11
	var jitter := int(definition["jitter"])
	for dimensions: Array in layout:
		var origin := Vector2i(int(dimensions[0]), int(dimensions[1]))
		var footprint := Vector2i(int(dimensions[2]), int(dimensions[3]))
		origin += Vector2i(random.randi_range(0, jitter), random.randi_range(0, jitter))
		var hill := Rect2i(origin, footprint)
		var direction: Vector2i = DIRECTIONS[int(dimensions[4])]
		var bevel := int(dimensions[5])
		var horizontal := direction.x != 0
		var span := footprint.y if horizontal else footprint.x
		var margin := mini(bevel + 1, (span - gate_width) >> 1)
		var offset := random.randi_range(margin, span - gate_width - margin)
		var mouth := origin + (Vector2i(0, offset) if horizontal else Vector2i(offset, 0))
		if direction.x > 0:
			mouth.x = hill.end.x - 1
		elif direction.y > 0:
			mouth.y = hill.end.y - 1
		var gate := mouth + direction.min(Vector2i.ZERO)
		var ramp_origin := gate - (Vector2i(2, 0) if horizontal else Vector2i(0, 2))
		var ramp_dims := Vector2i(6, gate_width) if horizontal else Vector2i(gate_width, 6)
		var ramp := Rect2i(ramp_origin, ramp_dims)
		var gate_dims := Vector2i(2, gate_width) if horizontal else Vector2i(gate_width, 2)
		var gate_area := Rect2i(gate, gate_dims)
		var site_id := sites.size()
		var nearby := hill.merge(ramp).grow(1)
		for cy: int in range(nearby.position.y >> 3, (nearby.end.y >> 3) + 1):
			for cx: int in range(nearby.position.x >> 3, (nearby.end.x >> 3) + 1):
				var key := Vector2i(cx, cy)
				var entries: Array = _site_chunks.get_or_add(key, [])
				entries.append(site_id)
		for z: int in range(ramp.position.y, ramp.end.y):
			for x: int in range(ramp.position.x, ramp.end.x):
				ramp_cells[Vector2i(x, z)] = site_id
		sites.append({
			"area": hill, "gate": gate, "camp": origin + Vector2i(2, 2),
			"ramp": ramp, "direction": direction, "bevel": bevel, "edge_seed": random.randf_range(0.0, TAU)
		})
		for z: int in range(gate_area.position.y, gate_area.end.y):
			for x: int in range(gate_area.position.x, gate_area.end.x):
				gate_mouths[Vector2i(x, z)] = gate
		for z: int in range(origin.y, hill.end.y):
			for x: int in range(origin.x, hill.end.x):
				var cell := Vector2i(x, z)
				if _inside(hill, cell, bevel):
					hill_cells[cell] = site_id
		for z: int in range(origin.y, hill.end.y):
			for x: int in range(origin.x, hill.end.x):
				var cell := Vector2i(x, z)
				if hill_cells.get(cell, -1) != site_id:
					continue
				var entrance := (cell.x == mouth.x if horizontal else cell.y == mouth.y) and gate_area.has_point(cell)
				if entrance:
					continue
				for step: Vector2i in DIRECTIONS:
					if not _inside(hill, cell + step, bevel):
						cliffs[cell] = true
						break
	for site: Dictionary in sites:
		_plant_trees(site["area"], random)
	if size > 0:
		_plant_groves(Vector2i.ONE * (size >> 1), random)


func _plant_groves(center: Vector2i, random: RandomNumberGenerator) -> void:
	var groves: Array[Vector2i] = [Vector2i(-17, -13), Vector2i(17, -14),
		Vector2i(-18, 13), Vector2i(18, 11), Vector2i(-26, -3), Vector2i(27, 3)]
	for offset: Vector2i in groves:
		var origin := center + offset
		for y: int in range(-4, 5, 4):
			for x: int in range(-4, 5, 4):
				var cell := origin + Vector2i(x, y) + Vector2i(random.randi_range(0, 1), random.randi_range(0, 1))
				if random.randf() < 0.38:
					continue
				var clear := true
				for site: Dictionary in sites:
					var hill: Rect2i = site["area"]
					var ramp: Rect2i = site["ramp"]
					if hill.merge(ramp).grow(5).has_point(cell):
						clear = false
						break
				if clear:
					tree_cells.append(cell)


func _inside(area: Rect2i, cell: Vector2i, bevel: int) -> bool:
	if not area.has_point(cell):
		return false
	var margin := (cell - area.position).min(area.end - Vector2i.ONE - cell)
	return margin.x + margin.y >= bevel


func gate_anchor_at(cell: Vector2i) -> Vector2i:
	return gate_mouths.get(cell, cell)


func gate_rotated(anchor: Vector2i) -> bool:
	for site: Dictionary in sites:
		if site["gate"] == anchor:
			var direction: Vector2i = site["direction"]
			return direction.y != 0
	return false


func _plant_trees(hill: Rect2i, random: RandomNumberGenerator) -> void:
	var reserve := Rect2i(hill.position + Vector2i(2, 2), Vector2i(6, 5))
	for y: int in range(1, hill.size.y - 1):
		for x: int in range(1, hill.size.x - 1):
			var cell := hill.position + Vector2i(x, y)
			var margin := mini(mini(x, hill.size.x - x - 1), mini(y, hill.size.y - y - 1))
			if margin > 2 or reserve.has_point(cell) or cliffs.has(cell) or not hill_cells.has(cell):
				continue
			if ramp_cells.has(cell) or _beside_ramp(cell):
				continue
			var odds := 0.32 if margin == 1 else 0.11
			if random.randf() < odds:
				tree_cells.append(cell)


func _beside_ramp(cell: Vector2i) -> bool:
	for direction: Vector2i in DIRECTIONS:
		if ramp_cells.has(cell + direction):
			return true
	return false


func elevation(point: Vector2) -> float:
	var chunk := Vector2i(floori(point.x / CHUNK), floori(point.y / CHUNK))
	var candidates: Array = _site_chunks.get(chunk, [])
	var ground := 0.13 + sin(point.x * 0.16 + _contour_offset) * 0.07 + cos(point.y * 0.19) * 0.052
	for index: int in candidates:
		var site := sites[index]
		var hill: Rect2i = site["area"]
		var ramp: Rect2i = site["ramp"]
		var hill_position := Vector2(hill.position)
		var hill_end := Vector2(hill.end)
		var in_hill := point.x >= hill_position.x and point.x < hill_end.x and point.y >= hill_position.y and point.y < hill_end.y
		var direction: Vector2i = site["direction"]
		var horizontal := direction.x != 0
		var along := point.x if horizontal else point.y
		var cross := point.y if horizontal else point.x
		var low := float(ramp.position.x if horizontal else ramp.position.y)
		var high := float(ramp.end.x if horizontal else ramp.end.y)
		var shoulder := maxf(float(ramp.position.y if horizontal else ramp.position.x) - cross, cross - float(ramp.end.y if horizontal else ramp.end.x))
		var on_ramp := shoulder < 0.65 and along >= low and along <= high
		if not in_hill and not on_ramp:
			continue
		var hill_height := 0.0
		if in_hill:
			var margins := (point - hill_position).min(hill_end - point)
			var diagonal := (margins.x + margins.y - float(site["bevel"])) * 0.7071
			var edge := clampf(minf(minf(margins.x, margins.y), diagonal), 0.0, 1.0)
			var shale := sin(point.x * 3.17 + point.y * 1.7 + float(site["edge_seed"]))
			var ridge := sin(point.x * 0.81 + point.y * 0.52 + float(site["edge_seed"])) * sin(point.y * 1.14)
			var contour := edge + edge * (1.0 - edge) * (shale * 0.67 + ridge * 0.25)
			var plateau := height + sin(point.x * 0.54 + point.y * 0.32) * 0.12
			hill_height = clampf(contour, 0.0, 1.0) * (plateau - ground)
		if on_ramp:
			var gradient := (along - low) / (high - low)
			var ascent := 1.0 - gradient if direction.x + direction.y > 0 else gradient
			var ramp_height := lerpf(ground, height, ascent)
			return lerpf(ground + hill_height, ramp_height, 1.0 - smoothstep(0.0, 0.65, maxf(0.0, shoulder)))
		return ground + hill_height
	return ground


func region_at(point: Vector2) -> int:
	var cell := Vector2i(floori(point.x), floori(point.y))
	var ramp: int = ramp_cells.get(cell, -1)
	if ramp >= 0:
		return ramp * 2
	var hill: int = hill_cells.get(cell, -1)
	return hill * 2 + 1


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
