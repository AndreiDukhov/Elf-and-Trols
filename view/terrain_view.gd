extends MeshInstance3D

const Terrain = preload("res://simulation/terrain.gd")
const HunterSight := preload("res://simulation/hunter_sight.gd")
const GroundCover := preload("res://view/ground_cover.gd")
const ForestModels = preload("res://view/forest_models.gd")
const TERRAIN_SHADER := preload("res://view/terrain_surface.gdshader")

var terrain: Terrain
var hunter_fog_texture: ImageTexture
var _fog_image: Image
var _fog_revision: int = -1
var _visible_last: Array = []
const UNKNOWN := Color(0.035, 0.052, 0.075, 0.86)
const MEMORY := Color(0.035, 0.052, 0.075, 0.49)
var _vertices: Dictionary = {}
var _fine_cells: Dictionary = {}
var _cover_material: ShaderMaterial
var _biome: String
var _map_material: ShaderMaterial
const BIOMES := ["woodland", "moor", "alpine"]


func configure(map_terrain: Terrain, size: int, outpost: Vector2, biome: String = "woodland") -> void:
	terrain = map_terrain
	_biome = biome
	_map_material = ShaderMaterial.new()
	_map_material.shader = TERRAIN_SHADER
	_map_material.set_shader_parameter("meadow",preload("res://view/art/meadow.jpg"))
	_map_material.set_shader_parameter("woodland_floor", preload("res://view/art/woodland_floor.jpg"))
	_map_material.set_shader_parameter("gravel",preload("res://view/art/soil.jpg"))
	_map_material.set_shader_parameter("cliff",preload("res://view/art/cliff.jpg"))
	_map_material.set_shader_parameter("board_size", float(size))
	var trails := _trail_image(size, Vector2i(outpost))
	_map_material.set_shader_parameter("trail_mask", ImageTexture.create_from_image(trails))
	_map_material.set_shader_parameter("biome", maxi(0, BIOMES.find(biome)))
	# Fine samples extend beyond both sides of the cliffs and ramp shoulders.
	for rim: Vector2i in terrain.cliffs:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				_fine_cells[rim + Vector2i(dx, dy)] = true
	for site: Dictionary in terrain.sites:
		var shoulders: Rect2i = site["ramp"].grow(2)
		for y in range(shoulders.position.y, shoulders.end.y):
			for x in range(shoulders.position.x, shoulders.end.x):
				_fine_cells[Vector2i(x, y)] = true
	const MESH_CHUNK := 32
	for top: int in range(0, size, MESH_CHUNK):
		for left: int in range(0, size, MESH_CHUNK):
			var area := Rect2i(left, top, mini(MESH_CHUNK, size - left), mini(MESH_CHUNK, size - top))
			_add_ground_chunk(area)
	_fog_image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	_fog_image.fill(UNKNOWN)
	hunter_fog_texture = ImageTexture.create_from_image(_fog_image)
	_map_material.set_shader_parameter("hunter_fog", hunter_fog_texture)
	_vertices.clear()
	_fine_cells.clear()
	_cover_material = GroundCover.populate(self, terrain, size, outpost, biome, trails, _map_material, hunter_fog_texture)
	_add_map_surroundings(size)


const SUBDIVISIONS := 4


func _add_ground_chunk(area: Rect2i) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_map_material)
	var indices := {}
	for z in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x, z)
			var corner := cell * SUBDIVISIONS
			if _fine_cells.has(cell):
				for j in range(SUBDIVISIONS):
					for i in range(SUBDIVISIONS):
						_ground_quad(surface, indices, corner + Vector2i(i, j), 1)
			elif _fine_cells.has(cell + Vector2i.UP) or _fine_cells.has(cell + Vector2i.RIGHT) or _fine_cells.has(cell + Vector2i.LEFT) or _fine_cells.has(cell + Vector2i.DOWN):
				# Stitch lowland triangles to every sample on a high-detail edge.
				var center := _ground_index(surface, indices, corner + Vector2i(2, 2))
				var start := corner
				for edge: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
					var split := _fine_cells.has(cell + Vector2i(edge.y, -edge.x))
					var step := 1 if split else SUBDIVISIONS
					for i in range(0, SUBDIVISIONS, step):
						surface.add_index(center)
						surface.add_index(_ground_index(surface, indices, start + edge * i))
						surface.add_index(_ground_index(surface, indices, start + edge * (i + step)))
					start += edge * SUBDIVISIONS
			else:
				_ground_quad(surface, indices, corner, SUBDIVISIONS)
	var chunk := MeshInstance3D.new()
	chunk.mesh = surface.commit()
	add_child(chunk)
	_vertices.clear()


func point(position_2d: Vector2) -> Vector3:
	return Vector3(position_2d.x, terrain.elevation(position_2d), position_2d.y)


func _sample(key: Vector2i) -> float:
	if not _vertices.has(key):
		_vertices[key] = terrain.elevation(Vector2(key) / SUBDIVISIONS)
	return _vertices[key]


func _ground_index(surface: SurfaceTool, indices: Dictionary, key: Vector2i) -> int:
	if indices.has(key):
		return indices[key]
	var id := indices.size()
	indices[key] = id
	var dx := _sample(key + Vector2i.LEFT) - _sample(key + Vector2i.RIGHT)
	var dz := _sample(key + Vector2i.UP) - _sample(key + Vector2i.DOWN)
	surface.set_normal(Vector3(dx, 2.0 / SUBDIVISIONS, dz).normalized())
	surface.set_color(Color(0.84, 0.74, 0.63))
	surface.add_vertex(Vector3(float(key.x) / SUBDIVISIONS, _sample(key), float(key.y) / SUBDIVISIONS))
	return id


func _ground_quad(surface: SurfaceTool, indices: Dictionary, corner: Vector2i, step: int) -> void:
	var a := _ground_index(surface, indices, corner)
	var b := _ground_index(surface, indices, corner + Vector2i.RIGHT * step)
	var c := _ground_index(surface, indices, corner + Vector2i.DOWN * step)
	var d := _ground_index(surface, indices, corner + Vector2i.ONE * step)
	for i: int in [a, b, c, b, d, c]:
		surface.add_index(i)


func _triangle(surface: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	surface.surface_set_color(color)
	surface.surface_set_normal(normal)
	surface.surface_add_vertex(a)
	surface.surface_add_vertex(b)
	surface.surface_add_vertex(c)


func ray_point(camera: Camera3D, screen: Vector2) -> Variant:
	var origin := camera.project_ray_origin(screen)
	var direction := camera.project_ray_normal(screen)
	var floor_hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)
	if not floor_hit is Vector3:
		return null
	var ceiling_hit: Variant = Plane(Vector3.UP, terrain.height + 0.3).intersects_ray(origin, direction)
	if not ceiling_hit is Vector3:
		return floor_hit
	var ceiling: Vector3 = ceiling_hit
	var floor_point: Vector3 = floor_hit
	var steps := maxi(1, ceili(ceiling.distance_to(floor_point) * 8.0))
	var last := ceiling
	for index: int in range(steps + 1):
		var sample := ceiling.lerp(floor_point, float(index) / steps)
		if sample.y <= terrain.elevation(Vector2(sample.x, sample.z)):
			var first := last
			var end := sample
			for refinement: int in range(5):
				var mid := first.lerp(end, 0.5)
				if mid.y > terrain.elevation(Vector2(mid.x, mid.z)):
					first = mid
				else:
					end = mid
			return end
		last = sample
	return floor_hit


func _add_map_surroundings(size: int) -> void:
	var landscape := ImmediateMesh.new()
	landscape.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _map_material)
	var bounds := Rect2i(-64, -64, size + 128, size + 128)
	for z: int in range(bounds.position.y, bounds.end.y, 4):
		for x: int in range(bounds.position.x, bounds.end.x, 4):
			var cell := Vector2(x, z)
			if x >= 0 and z >= 0 and x < size and z < size:
				continue
			var a := _outside_point(cell, size)
			var b := _outside_point(cell + Vector2(4, 0), size)
			var c := _outside_point(cell + Vector2(0, 4), size)
			var d := _outside_point(cell + Vector2(4, 4), size)
			_triangle(landscape, a, b, c, Color(0.72, 0.71, 0.65))
			_triangle(landscape, b, d, c, Color(0.72, 0.71, 0.65))
	landscape.surface_end()
	var surround := MeshInstance3D.new()
	surround.mesh = landscape
	surround.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surround)

	var groves: Dictionary = {}
	var random := RandomNumberGenerator.new()
	random.seed = size * 1331
	for z: int in range(-36, size + 36, 4):
		for x: int in range(-36, size + 36, 4):
			var site := Vector2(x, z) + Vector2(random.randf_range(-1.4, 1.4), random.randf_range(-1.4, 1.4))
			var outside := site.distance_to(site.clamp(Vector2.ZERO, Vector2.ONE * size))
			if outside < 2.4 or outside > 32 or random.randf() > 0.40 + sin(site.x * 0.12 + site.y * 0.09) * 0.31:
				continue
			var base := _outside_point(site, size)
			var scale := random.randf_range(0.68, 1.47)
			var yaw := Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * scale)
			var section := Vector2i(floori(site.x / 32.0), floori(site.y / 32.0))
			var grove: Array = groves.get_or_add(section, [])
			grove.append(Transform3D(yaw, base))
	for section: Vector2i in groves:
		ForestModels.add_grove(self, groves[section], _biome, posmod(section.x * 13 + section.y * 7, 8))


func _outside_point(plane: Vector2, size: int) -> Vector3:
	var distance := plane.distance_to(plane.clamp(Vector2.ZERO, Vector2.ONE * size))
	var relief := sin(plane.x * 0.073 + plane.y * 0.034) * cos(plane.y * 0.081 - plane.x * 0.023)
	var rise := smoothstep(1.0, 32.0, distance) * (3.5 + relief * 3.0)
	if _biome == "alpine":
		rise *= 2.8
	return Vector3(plane.x, terrain.elevation(plane) - 0.08 + rise, plane.y)


func update_fog(enabled: bool, sight: HunterSight) -> void:
	_map_material.set_shader_parameter("hunter_fog_enabled", enabled)
	_cover_material.set_shader_parameter("hunter_fog_enabled", enabled)
	if not enabled or sight.revision == _fog_revision:
		return
	if sight.revision == _fog_revision + 1:
		for cell: Vector2i in _visible_last:
			_fog_image.set_pixelv(cell, MEMORY)
	else:
		for cell: Vector2i in sight.explored:
			_fog_image.set_pixelv(cell, MEMORY)
	for cell: Vector2i in sight.current:
		_fog_image.set_pixelv(cell, Color.TRANSPARENT)
	_visible_last = sight.current.keys()
	_fog_revision = sight.revision
	hunter_fog_texture.update(_fog_image)


func _trail_image(size: int, outpost: Vector2i) -> Image:
	var routes := AStarGrid2D.new()
	routes.region = Rect2i(0, 0, size, size)
	routes.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	routes.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	routes.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	routes.update()
	for site: Dictionary in terrain.sites:
		var margin: Rect2i = site["area"].grow(2).intersection(routes.region)
		routes.fill_weight_scale_region(margin, 1.65)
	for cell: Vector2i in terrain.hill_cells:
		routes.set_point_solid(cell)
	var mask := Image.create_empty(size, size, false, Image.FORMAT_L8)
	for site: Dictionary in terrain.sites:
		var ramp: Rect2i = site["ramp"]
		var direction: Vector2i = site["direction"]
		for y in range(ramp.position.y, ramp.end.y):
			for x in range(ramp.position.x, ramp.end.x):
				var side := x - ramp.position.x if direction.y != 0 else y - ramp.position.y
				var breadth := ramp.size.x if direction.y != 0 else ramp.size.y
				var track := 0.88 * smoothstep(0.0, 1.7, minf(side + 0.5, breadth - side - 0.5))
				var inward := x - ramp.position.x if direction.x != 0 else y - ramp.position.y
				if direction.x + direction.y < 0:
					inward = 5 - inward
				track *= smoothstep(-0.35, 2.3, inward)
				mask.set_pixel(x, y, Color(track, track, track))
		var start := ramp.get_center() + direction * 2
		for cell: Vector2i in routes.get_id_path(start, outpost):
			for z: int in range(-2, 3):
				for x: int in range(-2, 3):
					var pixel := cell + Vector2i(x, z)
					if not routes.is_in_boundsv(pixel) or routes.is_point_solid(pixel):
						continue
					var strength := clampf(1.0 - Vector2(x, z).length() * 0.33, 0.0, 1.0)
					if strength > mask.get_pixelv(pixel).r:
						mask.set_pixelv(pixel, Color(strength, strength, strength))
	return mask
