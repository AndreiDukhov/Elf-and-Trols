extends MeshInstance3D

const Terrain = preload("res://simulation/terrain.gd")
const ForestModels = preload("res://view/forest_models.gd")
const TERRAIN_SHADER := preload("res://view/terrain_surface.gdshader")

var terrain: Terrain
var fog_layers: Dictionary = {}
var _vertices: Dictionary = {}
var _biome: String
var _map_material: ShaderMaterial
const BIOMES := ["woodland", "moor", "alpine"]


func configure(map_terrain: Terrain, size: int, outpost: Vector2, biome: String = "woodland") -> void:
	terrain = map_terrain
	_biome = biome
	_map_material = ShaderMaterial.new()
	_map_material.shader = TERRAIN_SHADER
	_map_material.set_shader_parameter("board_size", float(size))
	_map_material.set_shader_parameter("trail_mask", _trail_texture(size, Vector2i(outpost)))
	_map_material.set_shader_parameter("biome", maxi(0, BIOMES.find(biome)))
	var regions: Dictionary = {}
	const MESH_CHUNK := 32
	for top: int in range(0, size, MESH_CHUNK):
		for left: int in range(0, size, MESH_CHUNK):
			var area := Rect2i(left, top, mini(MESH_CHUNK, size - left), mini(MESH_CHUNK, size - top))
			_add_ground_chunk(area, regions)
	_add_fog_layers(regions)
	_vertices.clear()
	_add_ground_cover(size, outpost)
	_add_map_surroundings(size)


func _add_ground_chunk(area: Rect2i, regions: Dictionary) -> void:
	var surface := ImmediateMesh.new()
	surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _map_material)
	for z: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var cell := Vector2i(x, z)
			var center := Vector2(cell) + Vector2(0.5, 0.5)
			var region := terrain.region_at(center)
			var cliff := terrain.cliffs.has(cell)
			var ramp := _is_ramp(region)
			var curved := cliff or ramp or _is_ramp(terrain.region_at(center + Vector2.UP)) or _is_ramp(terrain.region_at(center + Vector2.DOWN)) or _is_ramp(terrain.region_at(center + Vector2.LEFT)) or _is_ramp(terrain.region_at(center + Vector2.RIGHT))
			var color := Color(0.68 + 0.26 * sin(center.x * 0.12 + center.y * 0.18), 0.74, 0.63)
			if ramp:
				color = Color(0.64, 0.74, 0.63)
			elif region >= 0:
				color.r += 0.12
			var steps := 2 if curved else 1
			_add_cell(surface, Vector2(cell), steps, color)
			if region >= 0:
				if not regions.has(region):
					regions[region] = []
				regions[region].append(Vector3i(x, z, steps))
	surface.surface_end()
	var chunk := MeshInstance3D.new()
	chunk.mesh = surface
	add_child(chunk)


func point(position_2d: Vector2) -> Vector3:
	return Vector3(position_2d.x, terrain.elevation(position_2d), position_2d.y)


func _is_ramp(region: int) -> bool:
	return region >= 0 and region % 2 == 0


func _vertex(position_2d: Vector2) -> Vector3:
	if not _vertices.has(position_2d):
		_vertices[position_2d] = point(position_2d)
	return _vertices[position_2d]


func _add_cell(surface: ImmediateMesh, origin: Vector2, steps: int, color: Color, height_offset: float = 0.0) -> void:
	var step := 1.0 / steps
	var offset := Vector3.UP * height_offset
	for z: int in range(steps):
		for x: int in range(steps):
			var corner := origin + Vector2(x, z) * step
			var a := _vertex(corner) + offset
			var b := _vertex(corner + Vector2.RIGHT * step) + offset
			var c := _vertex(corner + Vector2.DOWN * step) + offset
			var d := _vertex(corner + Vector2.ONE * step) + offset
			_triangle(surface, a, b, c, color)
			_triangle(surface, b, d, c, color)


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


func _add_ground_cover(size: int, outpost: Vector2) -> void:
	var stones: Array[Transform3D] = []
	var grass: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	for z: int in range(1, size - 1):
		for x: int in range(1, size - 1):
			var variation := posmod(x * 173 + z * 311 + x * z * 19, 101)
			var cell := Vector2i(x, z)
			if variation >= 35 or Vector2(cell).distance_squared_to(outpost) < 33.0:
				continue
			var center := Vector2(cell) + Vector2(0.19 + float(variation % 9) * 0.07, 0.26 + float(variation % 5) * 0.09)
			var ground := point(center)
			if terrain.cliffs.has(cell) and variation < 32:
				var rock_size := 0.25 + float(variation) * 0.025
				var basis := Basis(Vector3.UP, variation * 0.4).scaled(Vector3(rock_size * 1.25, rock_size * 0.58, rock_size))
				stones.append(Transform3D(basis, ground + Vector3.UP * 0.06))
			elif ground.y > terrain.height * 0.83 and variation < 24 or ground.y < 0.27 and variation < 19:
				var basis := Basis(Vector3.UP, variation * 0.6).scaled(Vector3(0.24, 0.31 + variation * 0.012, 0.24))
				grass.append(Transform3D(basis, ground + Vector3.UP * basis.get_scale().y * 0.44))
				if variation % 4 == 0:
					flowers.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.115), ground + Vector3.UP * 0.32))
	var rock := SphereMesh.new()
	rock.radial_segments = 6
	rock.rings = 2
	_detail_instances(rock, stones, Color("#7e8475"))
	var grass_color := Color("#637e35") if _biome == "woodland" else Color("#92834c")
	if _biome == "alpine":
		grass_color = Color("#7d8264")
	_detail_instances(_grass_mesh(), grass, grass_color)
	var flower := SphereMesh.new()
	flower.radial_segments = 5
	flower.rings = 1
	_detail_instances(flower, flowers, Color("#a07aa0") if _biome == "moor" else Color("#d0b876"))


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


func _detail_instances(detail: Mesh, transforms: Array[Transform3D], color: Color) -> void:
	if transforms.is_empty():
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 1.0
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = detail
	instances.instance_count = transforms.size()
	for index: int in range(transforms.size()):
		var variation := float(posmod(index * 97, 23)) / 22.0
		instances.set_instance_transform(index, transforms[index])
		instances.set_instance_color(index, color.darkened(variation * 0.22).lightened((1.0 - variation) * 0.06))
	var node := MultiMeshInstance3D.new()
	node.multimesh = instances
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _add_fog_layers(regions: Dictionary) -> void:
	for region: int in regions:
		var fog := MeshInstance3D.new()
		var surface := ImmediateMesh.new()
		var material := StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		fog.material_override = material
		fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for cell: Vector3i in regions[region]:
			_add_cell(surface, Vector2(cell.x, cell.y), cell.z, Color.WHITE, 0.037)
		surface.surface_end()
		fog.mesh = surface
		fog.hide()
		add_child(fog)
		fog_layers[region] = fog


func update_fog(enabled: bool, visible_regions: Array[int], explored: Dictionary) -> void:
	for region: int in fog_layers:
		var layer: MeshInstance3D = fog_layers[region]
		layer.visible = enabled and not visible_regions.has(region)
		if layer.visible:
			var material: StandardMaterial3D = layer.material_override
			material.albedo_color = Color(0.04, 0.09, 0.12, 0.36 if explored.has(region) else 0.63)


func _trail_texture(size: int, outpost: Vector2i) -> ImageTexture:
	var routes := AStarGrid2D.new()
	routes.region = Rect2i(0, 0, size, size)
	routes.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	routes.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	routes.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	routes.update()
	for site: Dictionary in terrain.sites:
		var hill: Rect2i = site["area"]
		routes.fill_solid_region(hill)
		var margin := hill.grow(2).intersection(routes.region)
		routes.fill_weight_scale_region(margin, 1.65)
	var mask := Image.create_empty(size, size, false, Image.FORMAT_L8)
	for site: Dictionary in terrain.sites:
		var ramp: Rect2i = site["ramp"]
		var direction: Vector2i = site["direction"]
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
	return ImageTexture.create_from_image(mask)


func _grass_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in range(4):
		var rotation := Basis(Vector3.UP, index * 1.45)
		var half_width := 0.09 + index * 0.021
		var height := 0.44 + index * 0.14
		surface.set_normal(Vector3.UP)
		surface.add_vertex(rotation * Vector3(-half_width, -0.46, 0))
		surface.add_vertex(rotation * Vector3(half_width * 0.85, -0.46, 0))
		surface.add_vertex(rotation * Vector3(0.17 + index * 0.065, height, 0))
	return surface.commit()
