extends RefCounted

const HillOutline := preload("res://simulation/hill_outline.gd")

var map_seed: int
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
	map_seed = seed_value
	var shapes: Array[HillOutline.Shape] = [HillOutline.Shape.BLUFF, HillOutline.Shape.TEE, HillOutline.Shape.ELBOW, HillOutline.Shape.BLUFF, HillOutline.Shape.STEPPED]
	_contour_offset = float(posmod(seed_value, 96503)) * 0.11
	var jitter := int(definition["jitter"])
	for dimensions: Array in layout:
		var origin := Vector2i(int(dimensions[0]), int(dimensions[1]))
		var footprint := Vector2i(int(dimensions[2]), int(dimensions[3]))
		origin += Vector2i(random.randi_range(0, jitter), random.randi_range(0, jitter))
		var direction: Vector2i = DIRECTIONS[int(dimensions[4])]
		var bevel := int(dimensions[5])
		var slot := sites.size() % shapes.size()
		if slot == 0:
			for i in range(shapes.size() - 1, 0, -1):
				var j := random.randi_range(0, i)
				var swap := shapes[i]
				shapes[i] = shapes[j]
				shapes[j] = swap
		var site := _layout_site(Rect2i(origin, footprint), direction, shapes[slot], bevel, random)
		var hill: Rect2i = site["area"]
		origin = hill.position
		direction = site["direction"]
		var horizontal := direction.x != 0
		var outline: HillOutline = site["outline"]
		var ramp: Rect2i = site["ramp"]
		var gate: Vector2i = site["gate"]
		var mouth := gate - direction.min(Vector2i.ZERO)
		var gate_dims := Vector2i(2, gate_width) if horizontal else Vector2i(gate_width, 2)
		var gate_area := Rect2i(gate, gate_dims)
		var site_id := sites.size()
		var nearby := hill.merge(ramp).grow(2)
		for cy: int in range(nearby.position.y >> 3, (nearby.end.y >> 3) + 1):
			for cx: int in range(nearby.position.x >> 3, (nearby.end.x >> 3) + 1):
				var key := Vector2i(cx, cy)
				var entries: Array = _site_chunks.get_or_add(key, [])
				entries.append(site_id)
		for z: int in range(ramp.position.y, ramp.end.y):
			for x: int in range(ramp.position.x, ramp.end.x):
				ramp_cells[Vector2i(x, z)] = site_id
		sites.append(site)
		for z: int in range(gate_area.position.y, gate_area.end.y):
			for x: int in range(gate_area.position.x, gate_area.end.x):
				gate_mouths[Vector2i(x, z)] = gate
		for z: int in range(origin.y, hill.end.y):
			for x: int in range(origin.x, hill.end.x):
				var cell := Vector2i(x, z)
				if gate_area.has_point(cell) or outline.distance_to_rim(Vector2(cell) + Vector2(0.5, 0.5)) >= 0.0:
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
					if hill_cells.get(cell + step, -1) != site_id:
						cliffs[cell] = true
						break
		sites[site_id]["camp"] = _camp_anchor(hill, ramp, direction)
	for site: Dictionary in sites:
		_plant_trees(site, random)
	if size > 0:
		_plant_groves(Vector2i.ONE * (size >> 1), random)


func _layout_site(bounds: Rect2i, preferred: Vector2i, shape: HillOutline.Shape, bevel: int, random: RandomNumberGenerator) -> Dictionary:
	var perpendicular := Vector2i(preferred.y, -preferred.x)
	var branched := shape in [HillOutline.Shape.TEE, HillOutline.Shape.ELBOW]
	# Facing ramps can meet in the narrower corridors. Try another exposed
	# face before giving up the wider shoulders on a branched plateau.
	for extra_shoulder in range(1 if branched else 0, -1, -1):
		for facing: Vector2i in [preferred, -preferred, perpendicular, -perpendicular]:
			var horizontal := facing.x != 0
			var across := Vector2i.DOWN if horizontal else Vector2i.RIGHT
			var margin := across * extra_shoulder
			var hill := Rect2i(bounds.position - margin, bounds.size + margin * 2)
			var outline := HillOutline.new(hill, facing, gate_width, shape, bevel, random)
			var mouth := hill.position + across * outline.gate_offset + (hill.size - Vector2i.ONE) * facing.max(Vector2i.ZERO)
			var gate := mouth + facing.min(Vector2i.ZERO)
			var ramp := Rect2i(gate - facing.abs() * 2, Vector2i(6, gate_width) if horizontal else Vector2i(gate_width, 6))
			if not _entrance_clear(hill, ramp):
				continue
			return {"area": hill, "direction": facing, "gate": gate, "ramp": ramp, "outline": outline,
				"bevel": bevel, "edge_seed": random.randf_range(0.0, TAU)}
	assert(false, "Hill layout has no space for an entrance at %s" % bounds)
	return {}


func _entrance_clear(hill: Rect2i, ramp: Rect2i) -> bool:
	for other: Dictionary in sites:
		var approach: Rect2i = other["ramp"]
		var area: Rect2i = other["area"]
		if ramp.grow(1).intersects(approach) or ramp.grow(1).intersects(area) or hill.grow(1).intersects(approach):
			return false
	return true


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


# Reserve a flat yard for the hall and the two buildings placed by the bot.
func _camp_anchor(hill: Rect2i, ramp: Rect2i, facing: Vector2i) -> Vector2i:
	var yard := Vector2i(6, 5)
	var preferred := Vector2(hill.get_center() - yard / 2) - Vector2(facing) * 2.0
	var best := hill.get_center() - yard / 2
	var best_score := INF
	for y in range(hill.position.y + 1, hill.end.y - yard.y):
		for x in range(hill.position.x + 1, hill.end.x - yard.x):
			var anchor := Vector2i(x, y)
			var score := preferred.distance_squared_to(Vector2(anchor))
			if score >= best_score or ramp.intersects(Rect2i(anchor, yard)):
				continue
			var clear := true
			for dy in range(yard.y):
				for dx in range(yard.x):
					var cell := anchor + Vector2i(dx, dy)
					if not hill_cells.has(cell) or cliffs.has(cell):
						clear = false
						break
				if not clear:
					break
			if clear:
				best = anchor
				best_score = score
	return best


func gate_anchor_at(cell: Vector2i) -> Vector2i:
	return gate_mouths.get(cell, cell)


func gate_rotated(anchor: Vector2i) -> bool:
	for site: Dictionary in sites:
		if site["gate"] == anchor:
			var direction: Vector2i = site["direction"]
			return direction.y != 0
	return false


func _plant_trees(site: Dictionary, random: RandomNumberGenerator) -> void:
	var hill: Rect2i = site["area"]
	var ramp: Rect2i = site["ramp"]
	var reserve := Rect2i(site["camp"], Vector2i(6, 5))
	var outline: HillOutline = site["outline"]
	var unused: Array[Vector2i] = []
	var first := tree_cells.size()
	for y in range(hill.position.y + 1, hill.end.y - 1):
		for x in range(hill.position.x + 1, hill.end.x - 1):
			var cell := Vector2i(x, y)
			if reserve.has_point(cell) or ramp.grow(2).has_point(cell) or cliffs.has(cell) or not hill_cells.has(cell):
				continue
			for direction in DIRECTIONS:
				if cliffs.has(cell + direction):
					if outline.distance_to_rim(Vector2(cell) + Vector2(0.5, 0.5)) > 1.45:
						if random.randf() < 0.36:
							tree_cells.append(cell)
						else:
							unused.append(cell)
					break
	while tree_cells.size() - first < 3 and not unused.is_empty():
		tree_cells.append(unused.pop_at(random.randi_range(0, unused.size() - 1)))


func elevation(point: Vector2) -> float:
	var chunk := Vector2i(floori(point.x / CHUNK), floori(point.y / CHUNK))
	var candidates: Array = _site_chunks.get(chunk, [])
	var ground := 0.13 + sin(point.x * 0.16 + _contour_offset) * 0.07 + cos(point.y * 0.19) * 0.052
	for index: int in candidates:
		var site := sites[index]
		var hill: Rect2i = site["area"]
		var ramp: Rect2i = site["ramp"]
		var in_hill := Rect2(hill).grow(0.75).has_point(point)
		var direction: Vector2i = site["direction"]
		var horizontal := direction.x != 0
		var along := point.x if horizontal else point.y
		var cross := point.y if horizontal else point.x
		var low := float(ramp.position.x if horizontal else ramp.position.y)
		var high := float(ramp.end.x if horizontal else ramp.end.y)
		var shoulder := maxf(float(ramp.position.y if horizontal else ramp.position.x) - cross, cross - float(ramp.end.y if horizontal else ramp.end.x))
		var uphill := high - along if direction.x + direction.y > 0 else along - low
		var length := high - low
		const APRON := 1.5
		var on_ramp := shoulder < APRON and uphill >= 0.0 and uphill < length + APRON
		if not in_hill and not on_ramp:
			continue
		var hill_height := 0.0
		if in_hill:
			var outline: HillOutline = site["outline"]
			var rim := outline.distance_to_rim(point)
			# A talus apron, steep exposed bedding and a rounded turf lip.
			var phase: float = site["edge_seed"]
			var seam := sin(point.x * 1.16 + point.y * 0.73 + phase)
			var toe := smoothstep(-0.74, 0.09, rim) * 0.14
			var seam_drift := sin(point.x * 0.51 - point.y * 0.86 + phase) * 0.12
			var face := smoothstep(-0.08, 0.49 + seam * 0.14, rim) * 0.36
			face += smoothstep(0.47 + seam_drift, 0.97 + seam * 0.15, rim) * 0.36
			var lip := smoothstep(0.73, 1.48, rim) * 0.14
			var plateau := height + sin(point.x * 0.54 + point.y * 0.32) * 0.09
			hill_height = (toe + face + lip) * (plateau - ground)
		if on_ramp:
			var ascent := smoothstep(0.0, length, uphill)
			var plateau := height + sin(point.x * 0.54 + point.y * 0.32) * 0.09
			var ramp_height := lerpf(ground, plateau, ascent)
			var bank := 1.0 - smoothstep(0.0, APRON, shoulder)
			var landing := 1.0 - smoothstep(length, length + APRON, uphill)
			return lerpf(ground + hill_height, ramp_height, bank * landing)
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
